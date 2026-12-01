using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;
using Microsoft.EntityFrameworkCore;
using Ringolingo.Data;
using Ringolingo.Models;
using Ringolingo.Models.Dto;
using Ringolingo.Service;
using Ringolingo.Service.IAService;
using Ringolingo.Service.XpService;

namespace Ringolingo.Controllers
{
    [ApiController]
    [Route("Chat")]
    public partial class ChatController : Controller
    {
        private readonly AppDbContext _context;
        private readonly IApiService _IaService;
        private readonly IXpService _xpService;
        private readonly IMissaoService _missaoService;

        private readonly IConquistaService _conquistaService;

        public ChatController(AppDbContext context, IApiService apiService, IXpService xpService, IMissaoService missaoService, IConquistaService conquistaService)
        {
            _context = context;
            _IaService = apiService; 
            _xpService = xpService;
            _missaoService = missaoService;
            _conquistaService = conquistaService;
        }

            [Authorize]
            [HttpPost]
            [Route("EnviarMensagem")]
            [EnableRateLimiting("chat")] // protege a cota do Gemini (ver Program.cs)
            public async Task<ActionResult> EnviarMensagem([FromBody] ChatDto chatDto)
            {
                var usuarioIdClaim = User.FindFirst("UserId"); 
                if (usuarioIdClaim == null) return Unauthorized();
                var usuarioId = int.Parse(usuarioIdClaim.Value);

                var conteudo = chatDto.Conteudo?.Trim();
                if (string.IsNullOrEmpty(conteudo))
                    return BadRequest(new { mensagem = "A mensagem não pode estar vazia." });
                if (conteudo.Length > 1000)
                    return BadRequest(new { mensagem = "A mensagem é longa demais (máx. 1000 caracteres)." });

                Persona persona = await _context.Personas.FirstOrDefaultAsync(x => x.Nome == chatDto.NomePersona);
                if (persona == null) return NotFound(new { mensagem = "Persona não encontrada" });

                // Nível e nome ajustam a conversa ao aluno.
                var aluno = await _context.Usuarios
                    .Where(u => u.Id == usuarioId)
                    .Select(u => new { u.Nome, u.Nivel })
                    .FirstOrDefaultAsync();

                // Ringo bloqueado não conversa (antes só o app impedia).
                if ((aluno?.Nivel ?? 1) < persona.NivelNecessario)
                    return StatusCode(403, new { mensagem = "Esse Ringo ainda está bloqueado." });

                var sessao = await _context.Sessaos
                    .FirstOrDefaultAsync(s => s.UsuarioId == usuarioId && s.PersonaId == persona.Id);

                if (sessao == null)
                {
                    sessao = new Sessao
                    {
                        UsuarioId = usuarioId,
                        PersonaId = persona.Id,
                        IniciadaEm = Horario.Agora
                    };
                    _context.Sessaos.Add(sessao);
                    await _context.SaveChangesAsync();
                }

                var historico = (await _context.Mensagens
                    .Where(m => m.SessaoId == sessao.Id)
                    .OrderByDescending(m => m.EnviadaEm)
                    .Take(10)
                    .ToListAsync())
                    .OrderBy(m => m.EnviadaEm)
                    .ToList();

                var mensagem = new Mensagem
                {
                    Conteudo = conteudo,
                    UsuarioId = usuarioId,
                    SessaoId = sessao.Id,
                    PersonaId = persona.Id,
                    EnviadaEm = Horario.Agora,
                    EhIa = false
                };

                // Se a IA falhar, nada é salvo e nenhum XP é dado: o app marca a
                // mensagem como "não enviada" e o usuário pode reenviar sem
                // duplicar a mensagem no histórico.
                var (resultado, erro) = await ChamarIa(persona, historico, conteudo, aluno?.Nivel ?? 1, aluno?.Nome,
                    Idiomas.PadraoAprendizado, Idiomas.PadraoNativo, null);
                if (erro != null) return erro;
                var respostaIa = resultado!.Texto;

                var respostaMensagem = new Mensagem
                {
                    UsuarioId = usuarioId,
                    Conteudo = respostaIa,
                    PersonaId = persona.Id,
                    SessaoId = sessao.Id,
                    EnviadaEm = Horario.Agora,
                    EhIa = true
                };

                _context.Mensagens.Add(mensagem);
                _context.Mensagens.Add(respostaMensagem);
                await _context.SaveChangesAsync();

                await RegistrarPratica(usuarioId, persona.Id);

                return Ok(new { mensagemUsuario = mensagem, respostaIa });
            }


        /// <summary>
        /// Chama a IA e converte as falhas em respostas amigáveis (429 quando o
        /// provedor limita, 503 nos outros erros).
        /// </summary>
        private async Task<(ResultadoIa? Resultado, ActionResult? Erro)> ChamarIa(
            Persona persona, List<Mensagem> historico, string conteudo, int nivel, string? nome,
            string idioma, string nativo, string? instrucaoCena)
        {
            try
            {
                var resultado = await _IaService.GerarResposta(
                    persona, historico, conteudo, nivel, nome, idioma, nativo, instrucaoCena);
                return (resultado, null);
            }
            catch (HttpRequestException ex) when (ex.StatusCode == System.Net.HttpStatusCode.TooManyRequests)
            {
                Console.WriteLine("[erro] IA: limite de requisições atingido (429)");
                return (null, StatusCode(429, new { mensagem = "O Ringo atingiu o limite de mensagens. Tente novamente em 1 minuto!" }));
            }
            catch (Exception ex)
            {
                Console.WriteLine("[erro] IA: " + ex.Message);
                if (ex.InnerException != null)
                    Console.WriteLine("[erro] detalhe: " + ex.InnerException.Message);
                return (null, StatusCode(503, new { mensagem = "O Ringo está indisponível agora. Tente novamente." }));
            }
        }

        /// <summary>XP da mensagem (e da primeira do dia), missões e conquistas.</summary>
        private async Task RegistrarPratica(int usuarioId, int personaId)
        {
            var hoje = Horario.Hoje;
            var amanha = hoje.AddDays(1);
            var primeiraInteracaoHoje = !await _context.HistoricoXps
                .AnyAsync(h => h.UsuarioId == usuarioId
                            && h.Motivo == "Primeira interação do dia"
                            && h.Data >= hoje
                            && h.Data < amanha);

            if (primeiraInteracaoHoje)
                await _xpService.GanharXpPorPrimeiraInteracaoAsync(usuarioId);

            await _xpService.GanharXpPorMensagemAsync(usuarioId, personaId);

            await _missaoService.Conversador(usuarioId);
            await _missaoService.Tagarela(usuarioId);
            await _missaoService.Explorador(usuarioId);

            await _conquistaService.Mensageiro(usuarioId);
            await _conquistaService.Veterano(usuarioId);
            await _conquistaService.Acumulador(usuarioId);
            await _conquistaService.Evoluido(usuarioId);
            await _conquistaService.Colecionador(usuarioId);
        }

        [Authorize]
        [HttpGet("Historico")]
        public async Task<IActionResult> GetHistorico( string NomePersona,int page = 1, int pageSize = 20)
        {
            // page=0 ou pageSize negativo derrubavam o endpoint (erro 500), e
            // pageSize sem teto devolvia o histórico inteiro de uma vez.
            page = Math.Max(1, page);
            pageSize = Math.Clamp(pageSize, 1, 50);

            var usuarioIdClaim = User.FindFirst("UserId");
            if (usuarioIdClaim == null) return Unauthorized();
            var usuarioId = int.Parse(usuarioIdClaim.Value);

            Persona persona = await _context.Personas.FirstOrDefaultAsync(x=> x.Nome == NomePersona);
            if (persona == null)
            {
                return NotFound("Persona não encontrada");
            }

            var sessao = await _context.Sessaos
                .FirstOrDefaultAsync(s => s.UsuarioId == usuarioId && s.PersonaId == persona.Id);

            if (sessao == null)
                return Ok(new List<Mensagem>());

            var mensagens = await _context.Mensagens
                .Where(m => m.SessaoId == sessao.Id)
                .OrderByDescending(m => m.EnviadaEm)
                .Skip((page - 1) * pageSize)
                .Take(pageSize)
                .ToListAsync();

            return Ok(mensagens);
        }
    


        [Authorize]
        [HttpDelete]
        [Route("ReiniciarChat")]
        public async Task<IActionResult> ReiniciarChat([FromQuery] string nomePersona)
        {
            var usuarioIdClaim = User.FindFirst("UserId");
            if (usuarioIdClaim == null) return Unauthorized();
            var usuarioId = int.Parse(usuarioIdClaim.Value);

            var persona = await _context.Personas.FirstOrDefaultAsync(x => x.Nome == nomePersona);
            if (persona == null) return NotFound("Persona não encontrada");

            var sessao = await _context.Sessaos
                .FirstOrDefaultAsync(s => s.UsuarioId == usuarioId && s.PersonaId == persona.Id);

            if (sessao == null) return Ok("Nenhuma sessão para reiniciar");

            var mensagens = await _context.Mensagens
                .Where(m => m.SessaoId == sessao.Id)
                .ToListAsync();

            _context.Mensagens.RemoveRange(mensagens);
            _context.Sessaos.Remove(sessao);

            await _context.SaveChangesAsync();

            return Ok("Chat reiniciado com sucesso");
        }
}
}
