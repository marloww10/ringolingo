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

        /// <summary>Idiomas do usuário (aprendizado, nativo). Cada idioma tem a
        /// sua própria conversa com cada Ringo.</summary>
        private async Task<(string Aprendizado, string Nativo)> IdiomasDoUsuario(int usuarioId)
        {
            var idiomas = await _context.Usuarios
                .Where(u => u.Id == usuarioId)
                .Select(u => new { u.IdiomaAprendizado, u.IdiomaNativo })
                .FirstOrDefaultAsync();
            return (idiomas?.IdiomaAprendizado ?? Idiomas.PadraoAprendizado,
                    idiomas?.IdiomaNativo ?? Idiomas.PadraoNativo);
        }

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

                // Nível, nome e idiomas ajustam a conversa ao aluno.
                var aluno = await _context.Usuarios
                    .Where(u => u.Id == usuarioId)
                    .Select(u => new { u.Nome, u.Nivel, u.IdiomaAprendizado, u.IdiomaNativo })
                    .FirstOrDefaultAsync();
                var idioma = aluno?.IdiomaAprendizado ?? Idiomas.PadraoAprendizado;

                // Ringo bloqueado não conversa (antes só o app impedia).
                if ((aluno?.Nivel ?? 1) < persona.NivelNecessario)
                    return StatusCode(403, new { mensagem = "Esse Ringo ainda está bloqueado." });

                var sessao = await _context.Sessaos
                    .FirstOrDefaultAsync(s => s.UsuarioId == usuarioId && s.PersonaId == persona.Id && s.Idioma == idioma && s.CenaId == null);

                if (sessao == null)
                {
                    sessao = new Sessao
                    {
                        UsuarioId = usuarioId,
                        PersonaId = persona.Id,
                        IniciadaEm = Horario.Agora,
                        Idioma = idioma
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
                    idioma, aluno?.IdiomaNativo ?? Idiomas.PadraoNativo, null);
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

                var recompensas = await RegistrarPratica(usuarioId, persona.Id);

                return Ok(new { mensagemUsuario = mensagem, respostaIa, recompensas });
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

        /// <summary>
        /// XP da mensagem (e da primeira do dia), missões e conquistas. Devolve
        /// o que mudou com esta mensagem para o app comemorar: XP ganho, nível,
        /// missões concluídas, conquistas novas e a sequência de dias.
        /// </summary>
        private async Task<Recompensas> RegistrarPratica(int usuarioId, int personaId, FotoProgresso? antesDaCena = null)
        {
            var hoje = Horario.Hoje;
            var amanha = hoje.AddDays(1);
            var primeiraInteracaoHoje = !await _context.HistoricoXps
                .AnyAsync(h => h.UsuarioId == usuarioId
                            && h.Motivo == "Primeira interação do dia"
                            && h.Data >= hoje
                            && h.Data < amanha);

            // "Antes": para saber o que esta mensagem trouxe de novo.
            var metaConcluidaAgora = false;
            // Nas cenas, a foto é tirada antes do XP da cena, que também conta.
            var antes = antesDaCena ?? await FotoDoProgresso(usuarioId);

            try
            {
                if (primeiraInteracaoHoje)
                    await _xpService.GanharXpPorPrimeiraInteracaoAsync(usuarioId);

                await _xpService.GanharXpPorMensagemAsync(usuarioId, personaId);
                await _missaoService.AtualizarMissoesDoDia(usuarioId);
                // A sequência vem antes das conquistas: "Dedicado" e "Veterano" dependem dela.
                metaConcluidaAgora = await Sequencia.RegistrarPratica(_context, _xpService, usuarioId);
                await _conquistaService.VerificarTodas(usuarioId);
            }
            catch (DbUpdateException ex)
            {
                // Duas mensagens ao mesmo tempo tentaram dar a mesma missão/conquista:
                // o índice único barrou a segunda. A mensagem já foi salva; segue.
                Console.WriteLine("[aviso] XP repetido barrado pelo banco: " + ex.InnerException?.Message);
                _context.ChangeTracker.Clear();
            }

            var depois = await FotoDoProgresso(usuarioId);
            var missoes = await _context.missaoUsuarios
                .Where(mu => mu.UsuarioId == usuarioId && mu.Data == hoje && mu.Concluida
                          && !antes.MissoesConcluidas.Contains(mu.MissaoId))
                .Join(_context.missaos, mu => mu.MissaoId, m => m.Id,
                      (mu, m) => new RecompensaItem(m.Nome, m.XpRecompensa))
                .ToListAsync();
            var conquistas = await _context.conquistaUsuarios
                .Where(cu => cu.UsuarioId == usuarioId && !antes.Conquistas.Contains(cu.ConquistaId))
                .Join(_context.Conquistas, cu => cu.ConquistaId, c => c.Id,
                      (cu, c) => new RecompensaItem(c.Titulo, c.xpGanhado))
                .ToListAsync();

            return new Recompensas(
                XpGanho: Math.Max(0, depois.XpTotal - antes.XpTotal),
                NivelAnterior: antes.Nivel,
                Nivel: depois.Nivel,
                XpTotal: depois.XpTotal,
                XpDoNivel: depois.XpDoNivel,
                XpNecessario: _xpService.XpNecessarioParaProximoNivel(depois.Nivel),
                Missoes: missoes,
                Conquistas: conquistas,
                PrimeiraDoDia: primeiraInteracaoHoje,
                Sequencia: await _xpService.CalcularStreakAsync(usuarioId),
                MetaConcluidaAgora: metaConcluidaAgora,
                PontosHoje: await Sequencia.PontosDoDia(_context, usuarioId, Horario.Hoje),
                Meta: await _context.Usuarios.Where(u => u.Id == usuarioId).Select(u => u.MetaDiaria).FirstOrDefaultAsync());
        }

        private record FotoProgresso(int Nivel, int XpTotal, int XpDoNivel, List<int> MissoesConcluidas, List<int> Conquistas);

        private async Task<FotoProgresso> FotoDoProgresso(int usuarioId)
        {
            var hoje = Horario.Hoje;
            var usuario = await _context.Usuarios.AsNoTracking()
                .Where(u => u.Id == usuarioId)
                .Select(u => new { u.Nivel, u.XpTotal, u.XpDoNivel })
                .FirstOrDefaultAsync();
            var missoes = await _context.missaoUsuarios.AsNoTracking()
                .Where(mu => mu.UsuarioId == usuarioId && mu.Data == hoje && mu.Concluida)
                .Select(mu => mu.MissaoId).ToListAsync();
            var conquistas = await _context.conquistaUsuarios.AsNoTracking()
                .Where(cu => cu.UsuarioId == usuarioId)
                .Select(cu => cu.ConquistaId).ToListAsync();
            return new FotoProgresso(usuario?.Nivel ?? 1, usuario?.XpTotal ?? 0, usuario?.XpDoNivel ?? 0, missoes, conquistas);
        }

        /// <summary>Correções de uma conversa: frase do aluno + forma correta.</summary>
        private async Task<List<(Mensagem Resposta, string Original, string Correcao, Dictionary<string, string> Secoes)>> CorrecoesDe(
            IQueryable<Mensagem> respostasDaIa)
        {
            var respostas = await respostasDaIa
                .Where(m => m.EhIa == true && m.Conteudo.Contains("\nCorrection:\n"))
                .ToListAsync();

            var lista = new List<(Mensagem, string, string, Dictionary<string, string>)>();
            foreach (var resposta in respostas)
            {
                var secoes = FormatoResposta.Secoes(resposta.Conteudo);
                if (!secoes.TryGetValue("correction", out var correcao) || correcao.Length == 0) continue;

                // A mensagem do usuário é salva junto, logo antes da resposta.
                var original = await _context.Mensagens
                    .Where(m => m.SessaoId == resposta.SessaoId && m.EhIa != true && m.Id < resposta.Id)
                    .OrderByDescending(m => m.Id)
                    .Select(m => m.Conteudo)
                    .FirstOrDefaultAsync();
                lista.Add((resposta, original ?? "", correcao, secoes));
            }
            return lista;
        }

        /// <summary>Última mensagem de cada conversa (prévia nos cards da home).</summary>
        [Authorize]
        [HttpGet("Ultimas")]
        public async Task<IActionResult> UltimasMensagens()
        {
            var usuarioIdClaim = User.FindFirst("UserId");
            if (usuarioIdClaim == null) return Unauthorized();
            var usuarioId = int.Parse(usuarioIdClaim.Value);

            var nomes = await _context.Personas
                .Select(p => new { p.Id, p.Nome })
                .ToDictionaryAsync(p => p.Id, p => p.Nome);
            var (idioma, _) = await IdiomasDoUsuario(usuarioId);
            var sessoes = await _context.Sessaos
                .Where(s => s.UsuarioId == usuarioId && s.Idioma == idioma && s.CenaId == null)
                .Select(s => new { s.Id, s.PersonaId })
                .ToListAsync();

            var resultado = new List<object>();
            foreach (var sessao in sessoes) // no máximo uma por Ringo
            {
                var ultima = await _context.Mensagens
                    .Where(m => m.SessaoId == sessao.Id)
                    .OrderByDescending(m => m.EnviadaEm)
                    .Select(m => new { m.Conteudo, m.EhIa, m.EnviadaEm })
                    .FirstOrDefaultAsync();
                if (ultima == null || !nomes.TryGetValue(sessao.PersonaId, out var nome)) continue;

                resultado.Add(new
                {
                    nomePersona = nome,
                    conteudo = ultima.Conteudo,
                    ehIa = ultima.EhIa == true,
                    enviadaEm = ultima.EnviadaEm,
                });
            }
            return Ok(resultado);
        }

        /// <summary>
        /// "Minhas correções": cada frase que o Ringo corrigiu, com o que o
        /// usuário tinha escrito. (Reiniciar uma conversa apaga as dela.)
        /// </summary>
        [Authorize]
        [HttpGet("Correcoes")]
        public async Task<IActionResult> Correcoes(int page = 1, int pageSize = 30)
        {
            var usuarioIdClaim = User.FindFirst("UserId");
            if (usuarioIdClaim == null) return Unauthorized();
            var usuarioId = int.Parse(usuarioIdClaim.Value);
            page = Math.Max(1, page);
            pageSize = Math.Clamp(pageSize, 1, 100);

            var nomes = await _context.Personas
                .Select(p => new { p.Id, p.Nome })
                .ToDictionaryAsync(p => p.Id, p => p.Nome);
            var (idioma, _) = await IdiomasDoUsuario(usuarioId);
            var sessoes = await _context.Sessaos
                .Where(s => s.UsuarioId == usuarioId && s.Idioma == idioma)
                .Select(s => s.Id)
                .ToListAsync();

            var pagina = _context.Mensagens
                .Where(m => sessoes.Contains(m.SessaoId)
                         && m.EhIa == true
                         && m.Conteudo.Contains("\nCorrection:\n"))
                .OrderByDescending(m => m.EnviadaEm)
                .Skip((page - 1) * pageSize)
                .Take(pageSize);

            var resultado = (await CorrecoesDe(pagina))
                .OrderByDescending(c => c.Resposta.EnviadaEm)
                .Select(c => (object)new
                {
                    id = c.Resposta.Id,
                    original = c.Original,
                    correcao = c.Correcao,
                    dicaPortugues = c.Secoes.GetValueOrDefault("tipPortuguese", ""),
                    dicaIngles = c.Secoes.GetValueOrDefault("tipEnglish", ""),
                    nomePersona = nomes.GetValueOrDefault(c.Resposta.PersonaId, ""),
                    data = c.Resposta.EnviadaEm,
                })
                .ToList();
            return Ok(resultado);
        }

        private Task<bool> CenaFeitaHoje(int usuarioId, Cena cena)
        {
            var hoje = Horario.Hoje;
            var amanha = hoje.AddDays(1);
            var motivo = Cenas.MotivoXp(cena);
            return _context.HistoricoXps.AnyAsync(h => h.UsuarioId == usuarioId
                && h.Motivo == motivo && h.Data >= hoje && h.Data < amanha);
        }

        private static readonly HashSet<string> MotivosDenuncia =
            new() { "inapropriado", "ofensivo", "perigoso", "dados_pessoais", "outro" };

        /// <summary>Denuncia uma resposta do Ringo (fica salva para a equipe revisar).</summary>
        [Authorize]
        [HttpPost("Denunciar")]
        [EnableRateLimiting("denuncia")]
        public async Task<IActionResult> Denunciar([FromBody] DenunciaDto dto)
        {
            var usuarioIdClaim = User.FindFirst("UserId");
            if (usuarioIdClaim == null) return Unauthorized();

            var conteudo = dto.Conteudo?.Trim() ?? "";
            var motivo = dto.Motivo?.Trim() ?? "";
            if (conteudo.Length == 0 || conteudo.Length > 5000 || !MotivosDenuncia.Contains(motivo))
                return BadRequest(new { mensagem = "Denúncia inválida." });

            _context.Denuncias.Add(new Denuncia
            {
                UsuarioId = int.Parse(usuarioIdClaim.Value),
                PersonaNome = dto.NomePersona?.Trim() ?? "",
                Conteudo = conteudo,
                Motivo = motivo,
                CriadaEm = Horario.Agora,
            });
            await _context.SaveChangesAsync();
            Console.WriteLine($"[aviso] DENÚNCIA ({motivo}) de uma resposta do {dto.NomePersona}");
            return Ok(new { ok = true });
        }

        /// <summary>Tradução de uma palavra tocada numa resposta do Ringo.</summary>
        [Authorize]
        [HttpPost("Traduzir")]
        [EnableRateLimiting("traducao")]
        public async Task<IActionResult> Traduzir([FromBody] TraduzirDto dto)
        {
            var palavra = dto.Palavra?.Trim() ?? "";
            var frase = dto.Frase?.Trim() ?? "";
            if (palavra.Length == 0 || palavra.Length > 60 || frase.Length > 1000)
                return BadRequest(new { mensagem = "Palavra inválida." });

            var usuarioIdClaim = User.FindFirst("UserId");
            if (usuarioIdClaim == null) return Unauthorized();
            var (aprendizado, nativo) = await IdiomasDoUsuario(int.Parse(usuarioIdClaim.Value));

            try
            {
                var traducao = await _IaService.TraduzirPalavra(
                    palavra, frase.Length > 0 ? frase : palavra, aprendizado, nativo);

                // Conta para o resumo semanal ("palavras consultadas"), sem XP.
                _context.HistoricoXps.Add(new HistoricoXp
                {
                    UsuarioId = int.Parse(usuarioIdClaim.Value),
                    Quantidade = 0,
                    Motivo = "Palavra consultada",
                    Data = Horario.Agora,
                });
                await _context.SaveChangesAsync();
                var usuarioId = int.Parse(usuarioIdClaim.Value);
                await _missaoService.AtualizarMissoesDoDia(usuarioId);
                await _conquistaService.VerificarTodas(usuarioId);
                return Ok(new { palavra, traducao = traducao.Traducao, explicacao = traducao.Explicacao });
            }
            catch (Exception ex)
            {
                Console.WriteLine("[erro] ERRO NA TRADUÇÃO: " + ex.Message);
                return StatusCode(503, new { mensagem = "Não foi possível traduzir agora." });
            }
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

            var (idioma, _) = await IdiomasDoUsuario(usuarioId);
            var sessao = await _context.Sessaos
                .FirstOrDefaultAsync(s => s.UsuarioId == usuarioId && s.PersonaId == persona.Id && s.Idioma == idioma && s.CenaId == null);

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

            var (idioma, _) = await IdiomasDoUsuario(usuarioId);
            var sessao = await _context.Sessaos
                .FirstOrDefaultAsync(s => s.UsuarioId == usuarioId && s.PersonaId == persona.Id && s.Idioma == idioma && s.CenaId == null);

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
