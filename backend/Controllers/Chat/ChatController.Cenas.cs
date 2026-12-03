using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;
using Microsoft.EntityFrameworkCore;
using Ringolingo.Models;
using Ringolingo.Models.Dto;
using Ringolingo.Service;
using Ringolingo.Service.IAService;

namespace Ringolingo.Controllers
{
    /// <summary>
    /// Cenas: cada tentativa é uma conversa própria (fora do chat normal). O Ringo
    /// abre a cena, a IA marca os passos cumpridos e a cena termina quando todos
    /// estão feitos. XP cheio uma vez por dia por cena.
    /// </summary>
    public partial class ChatController
    {
        /// <summary>Todas as cenas, com o estado de cada uma para o usuário.</summary>
        [Authorize]
        [HttpGet("Cenas")]
        public async Task<IActionResult> ListarCenas()
        {
            var usuarioIdClaim = User.FindFirst("UserId");
            if (usuarioIdClaim == null) return Unauthorized();
            var usuarioId = int.Parse(usuarioIdClaim.Value);

            var aluno = await _context.Usuarios
                .Where(u => u.Id == usuarioId)
                .Select(u => new { u.Nivel, u.IdiomaAprendizado })
                .FirstOrDefaultAsync();
            var nivel = aluno?.Nivel ?? 1;
            var idioma = aluno?.IdiomaAprendizado ?? Idiomas.PadraoAprendizado;

            var personas = await _context.Personas
                .Select(p => new { p.Id, p.Nome, p.NivelNecessario })
                .ToListAsync();

            // Em andamento = começou e já mandou pelo menos uma mensagem.
            var emAndamento = await _context.Sessaos
                .Where(s => s.UsuarioId == usuarioId && s.Idioma == idioma && s.CenaId != null && !s.CenaConcluida
                         && _context.Mensagens.Any(m => m.SessaoId == s.Id && m.EhIa != true))
                .Select(s => new { s.PersonaId, s.CenaId })
                .ToListAsync();

            var hoje = Horario.Hoje;
            var amanha = hoje.AddDays(1);
            var feitasHoje = await _context.HistoricoXps
                .Where(h => h.UsuarioId == usuarioId && h.Motivo.StartsWith("Cena:") && h.Data >= hoje && h.Data < amanha)
                .Select(h => h.Motivo)
                .ToListAsync();

            // Trilha: quantas vezes cada cena foi concluída e a melhor nota
            // (3 estrelas sem correções, 2 com até 2, 1 com mais), por idioma.
            var concluidas = await _context.Sessaos
                .Where(s => s.UsuarioId == usuarioId && s.Idioma == idioma && s.CenaId != null && s.CenaConcluida)
                .Select(s => new { s.Id, s.PersonaId, s.CenaId })
                .ToListAsync();
            var idsConcluidas = concluidas.Select(s => s.Id).ToList();
            var correcoesPorSessao = (await CorrecoesDe(_context.Mensagens.Where(m => idsConcluidas.Contains(m.SessaoId))))
                .GroupBy(c => c.Resposta.SessaoId)
                .ToDictionary(g => g.Key, g => g.Count());
            int Melhor(int personaId, string cenaId) => concluidas
                .Where(s => s.PersonaId == personaId && s.CenaId == cenaId)
                .Select(s => Cenas.Estrelas(correcoesPorSessao.GetValueOrDefault(s.Id)))
                .DefaultIfEmpty(0)
                .Max();

            var lista = Cenas.Todas
                .Select((cena, ordem) => (cena, ordem, persona: personas.FirstOrDefault(p => p.Nome == cena.Persona)))
                .Where(x => x.persona != null)
                .OrderBy(x => nivel < x.persona!.NivelNecessario) // bloqueadas por último
                .ThenBy(x => x.ordem)
                .Select(x => new
                {
                    id = x.cena.Id,
                    nomePersona = x.cena.Persona,
                    dificuldade = x.cena.Dificuldade,
                    passos = x.cena.Passos.Length,
                    xp = x.cena.Xp,
                    nivelNecessario = x.persona!.NivelNecessario,
                    bloqueada = nivel < x.persona.NivelNecessario,
                    concluidaHoje = feitasHoje.Contains(Cenas.MotivoXp(x.cena)),
                    emAndamento = emAndamento.Any(a => a.PersonaId == x.persona.Id && a.CenaId == x.cena.Id),
                    vezesConcluida = concluidas.Count(s => s.PersonaId == x.persona.Id && s.CenaId == x.cena.Id),
                    estrelas = Melhor(x.persona.Id, x.cena.Id),
                });
            return Ok(lista);
        }

        /// <summary>
        /// Começa uma cena (o Ringo manda a primeira fala) ou continua a tentativa
        /// em andamento. Com <c>recomecar</c>, descarta a tentativa e começa de novo.
        /// </summary>
        [Authorize]
        [HttpPost("Cenas/Iniciar")]
        [EnableRateLimiting("chat")]
        public async Task<IActionResult> IniciarCena([FromBody] IniciarCenaDto dto)
        {
            var usuarioIdClaim = User.FindFirst("UserId");
            if (usuarioIdClaim == null) return Unauthorized();
            var usuarioId = int.Parse(usuarioIdClaim.Value);

            var persona = await _context.Personas.FirstOrDefaultAsync(p => p.Nome == dto.NomePersona);
            var cena = persona == null ? null : Cenas.Buscar(dto.CenaId, persona.Nome);
            if (persona == null || cena == null) return NotFound(new { mensagem = "Cena não encontrada." });

            var aluno = await _context.Usuarios
                .Where(u => u.Id == usuarioId)
                .Select(u => new { u.Nome, u.Nivel, u.IdiomaAprendizado, u.IdiomaNativo })
                .FirstOrDefaultAsync();
            if ((aluno?.Nivel ?? 1) < persona.NivelNecessario)
                return StatusCode(403, new { mensagem = "Esse Ringo ainda está bloqueado." });
            var idioma = aluno?.IdiomaAprendizado ?? Idiomas.PadraoAprendizado;

            var sessao = await _context.Sessaos
                .Where(s => s.UsuarioId == usuarioId && s.PersonaId == persona.Id && s.Idioma == idioma
                         && s.CenaId == cena.Id && !s.CenaConcluida)
                .OrderByDescending(s => s.IniciadaEm)
                .FirstOrDefaultAsync();

            if (sessao != null && dto.Recomecar)
            {
                _context.Mensagens.RemoveRange(_context.Mensagens.Where(m => m.SessaoId == sessao.Id));
                _context.Sessaos.Remove(sessao);
                await _context.SaveChangesAsync();
                sessao = null;
            }

            if (sessao == null)
            {
                sessao = new Sessao
                {
                    UsuarioId = usuarioId,
                    PersonaId = persona.Id,
                    IniciadaEm = Horario.Agora,
                    Idioma = idioma,
                    CenaId = cena.Id,
                };
                _context.Sessaos.Add(sessao);
                await _context.SaveChangesAsync();
            }

            // Primeira fala do Ringo (também cobre uma abertura que falhou antes).
            if (!await _context.Mensagens.AnyAsync(m => m.SessaoId == sessao.Id))
            {
                var (resultado, erro) = await ChamarIa(persona, new List<Mensagem>(), Cenas.SinalInicio,
                    aluno?.Nivel ?? 1, aluno?.Nome, idioma, aluno?.IdiomaNativo ?? Idiomas.PadraoNativo,
                    Cenas.Instrucao(cena, [], null));
                if (erro != null) return erro;

                _context.Mensagens.Add(new Mensagem
                {
                    Conteudo = resultado!.Texto,
                    UsuarioId = usuarioId,
                    PersonaId = persona.Id,
                    SessaoId = sessao.Id,
                    EnviadaEm = Horario.Agora,
                    EhIa = true,
                });
                await _context.SaveChangesAsync();
            }

            var mensagens = await _context.Mensagens
                .Where(m => m.SessaoId == sessao.Id)
                .OrderByDescending(m => m.EnviadaEm)
                .ThenByDescending(m => m.Id)
                .Select(m => new { m.Id, m.Conteudo, m.EhIa, m.EnviadaEm })
                .ToListAsync();

            return Ok(new
            {
                sessaoId = sessao.Id,
                passosFeitos = Cenas.LerPassos(sessao.PassosFeitos, cena).ToArray(),
                concluida = sessao.CenaConcluida,
                mensagens, // mais recentes primeiro, como no histórico do chat
            });
        }

        /// <summary>Mensagem do aluno dentro da cena.</summary>
        [Authorize]
        [HttpPost("Cenas/Enviar")]
        [EnableRateLimiting("chat")]
        public async Task<IActionResult> EnviarNaCena([FromBody] EnviarCenaDto dto)
        {
            var usuarioIdClaim = User.FindFirst("UserId");
            if (usuarioIdClaim == null) return Unauthorized();
            var usuarioId = int.Parse(usuarioIdClaim.Value);

            var conteudo = dto.Conteudo?.Trim();
            if (string.IsNullOrEmpty(conteudo))
                return BadRequest(new { mensagem = "A mensagem não pode estar vazia." });
            if (conteudo.Length > 1000)
                return BadRequest(new { mensagem = "A mensagem é longa demais (máx. 1000 caracteres)." });

            var sessao = await _context.Sessaos
                .FirstOrDefaultAsync(s => s.Id == dto.SessaoId && s.UsuarioId == usuarioId && s.CenaId != null);
            var persona = sessao == null ? null : await _context.Personas.FirstOrDefaultAsync(p => p.Id == sessao.PersonaId);
            var cena = persona == null ? null : Cenas.Buscar(sessao!.CenaId, persona.Nome);
            if (sessao == null || persona == null || cena == null)
                return NotFound(new { mensagem = "Cena não encontrada." });
            if (sessao.CenaConcluida)
                return Conflict(new { mensagem = "Essa cena já terminou. Comece de novo para repetir." });

            var aluno = await _context.Usuarios
                .Where(u => u.Id == usuarioId)
                .Select(u => new { u.Nome, u.Nivel, u.IdiomaNativo })
                .FirstOrDefaultAsync();

            var daSessao = _context.Mensagens.Where(m => m.SessaoId == sessao.Id);
            var abertura = await daSessao.Where(m => m.EhIa == true).OrderBy(m => m.Id)
                .Select(m => m.Conteudo).FirstOrDefaultAsync();
            var historico = (await daSessao.OrderByDescending(m => m.EnviadaEm).ThenByDescending(m => m.Id).Take(10).ToListAsync())
                .OrderBy(m => m.EnviadaEm).ThenBy(m => m.Id)
                .ToList();

            var mensagem = new Mensagem
            {
                Conteudo = conteudo,
                UsuarioId = usuarioId,
                SessaoId = sessao.Id,
                PersonaId = persona.Id,
                EnviadaEm = Horario.Agora,
                EhIa = false,
            };

            var feitos = Cenas.LerPassos(sessao.PassosFeitos, cena);
            var (resultado, erro) = await ChamarIa(persona, historico, conteudo, aluno?.Nivel ?? 1, aluno?.Nome,
                sessao.Idioma, aluno?.IdiomaNativo ?? Idiomas.PadraoNativo,
                Cenas.Instrucao(cena, feitos, abertura == null ? null : ApiService.SoAFala(abertura)));
            if (erro != null) return erro;

            // A IA devolve todos os passos feitos até agora; nunca "desmarca" um passo.
            foreach (var n in resultado!.PassosFeitos)
                if (n >= 1 && n <= cena.Passos.Length) feitos.Add(n);
            var concluiu = feitos.Count == cena.Passos.Length;

            sessao.PassosFeitos = Cenas.GravarPassos(feitos);
            sessao.CenaConcluida = concluiu;
            _context.Mensagens.Add(mensagem);
            _context.Mensagens.Add(new Mensagem
            {
                Conteudo = resultado.Texto,
                UsuarioId = usuarioId,
                SessaoId = sessao.Id,
                PersonaId = persona.Id,
                EnviadaEm = Horario.Agora,
                EhIa = true,
            });
            await _context.SaveChangesAsync();

            var xpGanho = 0;
            var xpJaGanhoHoje = false;
            var antesDaCena = await FotoDoProgresso(usuarioId);
            if (concluiu)
            {
                if (await CenaFeitaHoje(usuarioId, cena))
                {
                    xpJaGanhoHoje = true;
                }
                else
                {
                    await _xpService.GanharXpAsync(usuarioId, cena.Xp, Cenas.MotivoXp(cena), persona.Id);
                    xpGanho = cena.Xp;
                }
            }
            var recompensas = await RegistrarPratica(usuarioId, persona.Id, antesDaCena);

            object? resumo = null;
            if (concluiu)
            {
                var correcoes = (await CorrecoesDe(_context.Mensagens.Where(m => m.SessaoId == sessao.Id)))
                    .OrderBy(c => c.Resposta.Id)
                    .Select(c => new { original = c.Original, correcao = c.Correcao })
                    .ToList();
                resumo = new
                {
                    mensagens = await _context.Mensagens.CountAsync(m => m.SessaoId == sessao.Id && m.EhIa != true),
                    minutos = Math.Max(1, (int)Math.Round((Horario.Agora - sessao.IniciadaEm).TotalMinutes)),
                    correcoes,
                };
            }

            return Ok(new
            {
                mensagemUsuario = mensagem,
                respostaIa = resultado.Texto,
                passosFeitos = feitos.ToArray(),
                concluida = concluiu,
                xpGanho,
                xpJaGanhoHoje,
                resumo,
                recompensas,
            });
        }
    }
}
