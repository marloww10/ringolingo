using Ringolingo.Service;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;
using Microsoft.EntityFrameworkCore;
using Ringolingo.Data;
using Ringolingo.Models;
using Ringolingo.Models.Dto;
using Ringolingo.Service.XpService;
using Ringolingo.Service.IAService;

namespace Ringolingo.Controllers
{
    [ApiController]
    [Route("Usuario")]
    public class UsuarioController : ControllerBase
    {
        private readonly IXpService _xpService;
        private readonly AppDbContext _context;

        public UsuarioController(IXpService xpService, AppDbContext context)
        {
            _xpService = xpService;
            _context = context;
        }

        [Authorize]
        [HttpGet]
        public ActionResult<Response<int>> GetUsuarioToken()
        {
            var userIdClaim = User.FindFirst("UserId");
            if (userIdClaim == null)
                return Unauthorized(new Response<int> { Mensagem = "Token sem dados" });

            int usuarioId = int.Parse(userIdClaim.Value);
            return Ok(new Response<int> { Mensagem = "Usuário autenticado", Dados = usuarioId });
        }

        [Authorize]
        [HttpGet("Streak")]
        public async Task<IActionResult> GetStreak()
        {
            var usuarioIdClaim = User.FindFirst("UserId");
            if (usuarioIdClaim == null) return Unauthorized();
            var usuarioId = int.Parse(usuarioIdClaim.Value);

            var streak = await _xpService.CalcularStreakAsync(usuarioId);
            return Ok(new { UsuarioId = usuarioId, Streak = streak });
        }

        /// <summary>A chama: dias seguidos, recorde, meta do dia e a última semana.</summary>
        [Authorize]
        [HttpGet("Sequencia")]
        public async Task<IActionResult> GetSequencia()
        {
            var usuarioIdClaim = User.FindFirst("UserId");
            if (usuarioIdClaim == null) return Unauthorized();
            return Ok(await Sequencia.Resumo(_context, int.Parse(usuarioIdClaim.Value)));
        }

        /// <summary>Muda a meta diária (3 = leve, 5 = normal, 10 = puxada).</summary>
        [Authorize]
        [HttpPut("MetaDiaria")]
        public async Task<IActionResult> DefinirMetaDiaria([FromBody] MetaDiariaDto dto)
        {
            var usuarioIdClaim = User.FindFirst("UserId");
            if (usuarioIdClaim == null) return Unauthorized();
            var usuarioId = int.Parse(usuarioIdClaim.Value);
            if (!Sequencia.MetaValida(dto.Meta))
                return BadRequest(new { mensagem = "Meta inválida. Use 3, 5 ou 10." });
            var usuario = await _context.Usuarios.FirstOrDefaultAsync(u => u.Id == usuarioId);
            if (usuario == null) return NotFound();
            usuario.MetaDiaria = dto.Meta;
            await _context.SaveChangesAsync();
            // Baixou a meta e já tinha pontos suficientes hoje: o dia conta agora.
            await Sequencia.RegistrarPratica(_context, _xpService, usuarioId);
            return Ok(await Sequencia.Resumo(_context, usuarioId));
        }

        [Authorize]
        [HttpGet("XP")]
        public async Task<IActionResult> GetXp()
        {
            var usuarioIdClaim = User.FindFirst("UserId");
            if (usuarioIdClaim == null) return Unauthorized();
            var usuarioId = int.Parse(usuarioIdClaim.Value);

            var xpInfo = await _xpService.ObterXpAtualAsync(usuarioId);
            return Ok(xpInfo);
        }

        [Authorize]
        [HttpPut("Foto")]
        public async Task<IActionResult> AtualizarFoto([FromBody] AtualizarFotoDto dto)
        {
            var usuarioIdClaim = User.FindFirst("UserId");
            if (usuarioIdClaim == null) return Unauthorized();
            var usuarioId = int.Parse(usuarioIdClaim.Value);

            // O app já chamava este endpoint, mas ele não existia (404) e a
            // foto nunca era salva.
            var url = dto.FotoUrl?.Trim() ?? "";

            // Imagem de um dos Ringos: guarda o caminho ("/personas/x.png"), não
            // o endereço completo, para funcionar no servidor local e no Render.
            var nivel = await _context.Usuarios.Where(u => u.Id == usuarioId).Select(u => u.Nivel).FirstOrDefaultAsync();
            var ehImagemDeRingo = url.StartsWith("/personas/")
                && await _context.Personas.AnyAsync(p => p.ImagemUrl == url && p.NivelNecessario <= nivel);

            if (!ehImagemDeRingo && !Seguranca.FotoExternaPermitida(url))
                return BadRequest(new { mensagem = "Escolha a foto de um dos Ringos." });

            var usuario = await _context.Usuarios.FindAsync(usuarioId);
            if (usuario == null) return Unauthorized();

            usuario.FotoUrl = url;
            await _context.SaveChangesAsync();
            return Ok(new { fotoUrl = url });
        }

        // ------------------------------------------------------------------
        // Excluir conta (exigência da Google Play e da LGPD)
        // ------------------------------------------------------------------

        /// <summary>
        /// Apaga a conta e TODOS os dados do usuário: conversas, XP, missões,
        /// conquistas, amizades e denúncias. Não dá para desfazer.
        /// </summary>
        [Authorize]
        [HttpDelete]
        public async Task<IActionResult> ExcluirConta()
        {
            var usuarioIdClaim = User.FindFirst("UserId");
            if (usuarioIdClaim == null) return Unauthorized();
            var usuarioId = int.Parse(usuarioIdClaim.Value);

            await using var transacao = await _context.Database.BeginTransactionAsync();
            var sessoes = _context.Sessaos.Where(s => s.UsuarioId == usuarioId).Select(s => s.Id);
            await _context.Mensagens.Where(m => sessoes.Contains(m.SessaoId) || m.UsuarioId == usuarioId).ExecuteDeleteAsync();
            await _context.Sessaos.Where(s => s.UsuarioId == usuarioId).ExecuteDeleteAsync();
            await _context.HistoricoXps.Where(h => h.UsuarioId == usuarioId).ExecuteDeleteAsync();
            await _context.missaoUsuarios.Where(m => m.UsuarioId == usuarioId).ExecuteDeleteAsync();
            await _context.conquistaUsuarios.Where(c => c.UsuarioId == usuarioId).ExecuteDeleteAsync();
            await _context.Amizades.Where(a => a.UsuarioId == usuarioId || a.AmigoId == usuarioId).ExecuteDeleteAsync();
            await _context.Denuncias.Where(d => d.UsuarioId == usuarioId).ExecuteDeleteAsync();
            await _context.DiasPraticados.Where(d => d.UsuarioId == usuarioId).ExecuteDeleteAsync();
            var apagados = await _context.Usuarios.Where(u => u.Id == usuarioId).ExecuteDeleteAsync();
            await transacao.CommitAsync();

            Console.WriteLine($"[conta] Conta {usuarioId} excluída a pedido do usuário.");
            return apagados > 0 ? Ok(new { ok = true }) : NotFound();
        }

        // ------------------------------------------------------------------
        // LGPD: aceite dos termos, acesso aos dados e correção do nome
        // ------------------------------------------------------------------

        /// <summary>Registra o aceite dos Termos de Uso e da Política de Privacidade (versão atual).</summary>
        [Authorize]
        [HttpPost("AceitarTermos")]
        public async Task<IActionResult> AceitarTermos([FromBody] AceitarTermosDto dto)
        {
            var usuarioIdClaim = User.FindFirst("UserId");
            if (usuarioIdClaim == null) return Unauthorized();
            var usuario = await _context.Usuarios.FindAsync(int.Parse(usuarioIdClaim.Value));
            if (usuario == null) return Unauthorized();

            if (!dto.Tem13AnosOuMais)
                return BadRequest(new { mensagem = $"O RingoLingo é para quem tem {Lgpd.IdadeMinima} anos ou mais." });

            Lgpd.RegistrarAceite(usuario);
            await _context.SaveChangesAsync();
            return Ok(new { versao = Lgpd.VersaoTermos, aceitoEm = usuario.TermosAceitosEm });
        }

        /// <summary>
        /// Tudo o que guardamos sobre a pessoa, num arquivo JSON (direito de
        /// acesso e portabilidade, art. 18 da LGPD).
        /// </summary>
        [Authorize]
        [HttpGet("MeusDados")]
        [EnableRateLimiting("dados")]
        public async Task<IActionResult> MeusDados()
        {
            var usuarioIdClaim = User.FindFirst("UserId");
            if (usuarioIdClaim == null) return Unauthorized();

            var dados = await Lgpd.MeusDados(_context, int.Parse(usuarioIdClaim.Value));
            if (dados == null) return Unauthorized();

            Response.Headers.ContentDisposition = "attachment; filename=\"meus-dados-ringolingo.json\"";
            return Ok(dados);
        }

        /// <summary>Corrige o nome (direito de correção, art. 18 da LGPD).</summary>
        [Authorize]
        [HttpPut("Nome")]
        public async Task<IActionResult> AtualizarNome([FromBody] AtualizarNomeDto dto)
        {
            var usuarioIdClaim = User.FindFirst("UserId");
            if (usuarioIdClaim == null) return Unauthorized();
            var usuarioId = int.Parse(usuarioIdClaim.Value);
            var usuario = await _context.Usuarios.FindAsync(usuarioId);
            if (usuario == null) return Unauthorized();

            var nome = Seguranca.NormalizarNome(dto.Nome);
            if (nome.Length < Seguranca.NomeMinimo || nome.Length > Seguranca.NomeMaximo)
                return BadRequest(new { mensagem = $"O nome deve ter entre {Seguranca.NomeMinimo} e {Seguranca.NomeMaximo} caracteres." });

            var minusculo = nome.ToLower();
            if (await _context.Usuarios.AnyAsync(u => u.Id != usuarioId && u.Nome.ToLower() == minusculo))
                return BadRequest(new { mensagem = "Esse nome já está em uso." });

            usuario.Nome = nome;
            await _context.SaveChangesAsync();
            return Ok(new { nome });
        }

        // ------------------------------------------------------------------
        // Resumo semanal
        // ------------------------------------------------------------------

        /// <summary>Últimos 7 dias: mensagens, XP, dias ativos, palavras, correções e erro mais comum.</summary>
        [Authorize]
        [HttpGet("Resumo")]
        public async Task<IActionResult> ResumoSemanal()
        {
            var usuarioIdClaim = User.FindFirst("UserId");
            if (usuarioIdClaim == null) return Unauthorized();
            var usuarioId = int.Parse(usuarioIdClaim.Value);
            var inicio = Horario.Hoje.AddDays(-6); // hoje + 6 dias anteriores

            var historico = await _context.HistoricoXps
                .Where(h => h.UsuarioId == usuarioId && h.Data >= inicio)
                .Select(h => new { h.Motivo, h.Quantidade, Dia = h.Data.Date })
                .ToListAsync();

            var sessoes = _context.Sessaos.Where(s => s.UsuarioId == usuarioId).Select(s => s.Id);
            var respostas = await _context.Mensagens
                .Where(m => sessoes.Contains(m.SessaoId) && m.EhIa == true && m.EnviadaEm >= inicio
                         && m.Conteudo.Contains("\nCorrection:\n"))
                .Select(m => m.Conteudo)
                .ToListAsync();

            var tiposDeErro = respostas
                .Select(c => FormatoResposta.Secoes(c).GetValueOrDefault("mistake", ""))
                .Where(t => t.Length > 0 && t != "none")
                .GroupBy(t => t)
                .OrderByDescending(g => g.Count())
                .FirstOrDefault();

            return Ok(new
            {
                mensagens = historico.Count(h => h.Motivo == "Mensagem enviada"),
                xp = historico.Sum(h => h.Quantidade),
                diasAtivos = historico.Select(h => h.Dia).Distinct().Count(),
                palavrasConsultadas = historico.Count(h => h.Motivo == "Palavra consultada"),
                correcoes = respostas.Count,
                erroMaisComum = tiposDeErro?.Key,
                erroMaisComumVezes = tiposDeErro?.Count() ?? 0,
            });
        }

        // ------------------------------------------------------------------
        // Amigos (ranking entre amigos)
        // ------------------------------------------------------------------

        /// <summary>
        /// Código de amigo do usuário (aleatório, gerado na primeira vez). Antes
        /// era calculado a partir do Id e dava para adicionar qualquer pessoa.
        /// </summary>
        private async Task<string> CodigoDe(Usuario usuario)
        {
            if (!string.IsNullOrEmpty(usuario.CodigoAmigo)) return usuario.CodigoAmigo;
            for (var tentativa = 0; ; tentativa++)
            {
                usuario.CodigoAmigo = Seguranca.NovoCodigoAmigo();
                try
                {
                    await _context.SaveChangesAsync();
                    return usuario.CodigoAmigo;
                }
                catch (DbUpdateException) when (tentativa < 3)
                {
                    // Colisão (rarríssima) com o código de outra pessoa: sorteia de novo.
                }
            }
        }

        [Authorize]
        [HttpGet("Amigos")]
        public async Task<IActionResult> ListarAmigos()
        {
            var usuarioIdClaim = User.FindFirst("UserId");
            if (usuarioIdClaim == null) return Unauthorized();
            var usuarioId = int.Parse(usuarioIdClaim.Value);

            var usuario = await _context.Usuarios.FindAsync(usuarioId);
            if (usuario == null) return Unauthorized();

            var amigos = await _context.Amizades
                .Where(a => a.UsuarioId == usuarioId)
                .Join(_context.Usuarios, a => a.AmigoId, u => u.Id,
                      (a, u) => new { usuarioId = u.Id, nome = u.Nome, fotoUrl = u.FotoUrl, nivel = u.Nivel, xpTotal = u.XpTotal })
                .ToListAsync();
            return Ok(new { codigo = await CodigoDe(usuario), amigos });
        }

        /// <summary>Adiciona um amigo pelo código dele (a amizade vale para os dois).</summary>
        [Authorize]
        [HttpPost("Amigos")]
        [EnableRateLimiting("amigos")]
        public async Task<IActionResult> AdicionarAmigo([FromBody] AdicionarAmigoDto dto, [FromServices] IConquistaService? conquistas = null)
        {
            var usuarioIdClaim = User.FindFirst("UserId");
            if (usuarioIdClaim == null) return Unauthorized();
            var usuarioId = int.Parse(usuarioIdClaim.Value);

            var codigo = Seguranca.NormalizarCodigoAmigo(dto.Codigo);
            var amigoId = codigo == null ? null : await _context.Usuarios
                .Where(u => u.CodigoAmigo == codigo && u.Ativo)
                .Select(u => (int?)u.Id)
                .FirstOrDefaultAsync();
            if (amigoId == null || amigoId == usuarioId)
                return BadRequest(new { mensagem = "Código de amigo inválido." });

            if (await _context.Amizades.AnyAsync(a => a.UsuarioId == usuarioId && a.AmigoId == amigoId))
                return Ok(new { jaEraAmigo = true });

            var agora = Horario.Agora;
            _context.Amizades.Add(new Amizade { UsuarioId = usuarioId, AmigoId = amigoId.Value, CriadaEm = agora });
            _context.Amizades.Add(new Amizade { UsuarioId = amigoId.Value, AmigoId = usuarioId, CriadaEm = agora });
            try
            {
                await _context.SaveChangesAsync();
            }
            catch (DbUpdateException)
            {
                return Ok(new { jaEraAmigo = true }); // dois toques ao mesmo tempo
            }
            // Conquista "Turma" para os dois.
            if (conquistas != null)
            {
                await conquistas.VerificarTodas(usuarioId);
                await conquistas.VerificarTodas(amigoId.Value);
            }
            return Ok(new { jaEraAmigo = false });
        }

        [Authorize]
        [HttpDelete("Amigos/{amigoId:int}")]
        public async Task<IActionResult> RemoverAmigo(int amigoId)
        {
            var usuarioIdClaim = User.FindFirst("UserId");
            if (usuarioIdClaim == null) return Unauthorized();
            var usuarioId = int.Parse(usuarioIdClaim.Value);

            await _context.Amizades
                .Where(a => (a.UsuarioId == usuarioId && a.AmigoId == amigoId) ||
                            (a.UsuarioId == amigoId && a.AmigoId == usuarioId))
                .ExecuteDeleteAsync();
            return Ok(new { ok = true });
        }

        [Authorize]
        [HttpGet("Idiomas")]
        public async Task<IActionResult> GetIdiomas()
        {
            var usuarioIdClaim = User.FindFirst("UserId");
            if (usuarioIdClaim == null) return Unauthorized();
            var usuarioId = int.Parse(usuarioIdClaim.Value);

            var idiomas = await _context.Usuarios
                .Where(u => u.Id == usuarioId)
                .Select(u => new { aprendizado = u.IdiomaAprendizado, nativo = u.IdiomaNativo })
                .FirstOrDefaultAsync();
            return idiomas == null ? Unauthorized() : Ok(idiomas);
        }

        /// <summary>Muda o idioma praticado e/ou o idioma do app.</summary>
        [Authorize]
        [HttpPut("Idiomas")]
        public async Task<IActionResult> AtualizarIdiomas([FromBody] IdiomasDto dto)
        {
            var usuarioIdClaim = User.FindFirst("UserId");
            if (usuarioIdClaim == null) return Unauthorized();
            var usuarioId = int.Parse(usuarioIdClaim.Value);

            var usuario = await _context.Usuarios.FindAsync(usuarioId);
            if (usuario == null) return Unauthorized();

            var aprendizado = dto.Aprendizado?.Trim().ToLowerInvariant() ?? usuario.IdiomaAprendizado;
            var nativo = dto.Nativo?.Trim().ToLowerInvariant() ?? usuario.IdiomaNativo;
            if (!Idiomas.CombinacaoValida(aprendizado, nativo))
                return BadRequest(new { mensagem = "Combinação de idiomas inválida." });

            usuario.IdiomaAprendizado = aprendizado;
            usuario.IdiomaNativo = nativo;
            await _context.SaveChangesAsync();
            return Ok(new { aprendizado, nativo });
        }

        [Authorize]
        [HttpGet("Ranking")]
        public async Task<ActionResult<Response<RankingDto>>> GetRanking(
            [FromQuery] string tipo = "geral", [FromQuery] string escopo = "todos")
        {
            var userIdClaim = User.FindFirst("UserId");
            if (userIdClaim == null)
                return Unauthorized(new Response<RankingDto> { Mensagem = "Token sem dados" });

            int usuarioId = int.Parse(userIdClaim.Value);

            // Define o filtro de data conforme o tipo
            DateTime? dataInicio = tipo.ToLower() switch
            {
                "semanal" => Horario.Agora.AddDays(-7),
                "mensal"  => Horario.Agora.AddMonths(-1),
                _         => null // geral = sem filtro
            };

            IQueryable<Usuario> query = _context.Usuarios.Where(u => u.Ativo);

            // Ranking entre amigos: só o usuário e os amigos dele.
            var soAmigos = escopo.Equals("amigos", StringComparison.OrdinalIgnoreCase);
            if (soAmigos)
            {
                var ids = await _context.Amizades
                    .Where(a => a.UsuarioId == usuarioId)
                    .Select(a => a.AmigoId)
                    .ToListAsync();
                ids.Add(usuarioId);
                query = query.Where(u => ids.Contains(u.Id));
            }

            // Para semanal e mensal, filtra pelo XP ganho no período via HistoricoXp
            List<(int Id, string Nome, string? FotoUrl, int XpTotal, int Nivel)> usuariosOrdenados;

            if (dataInicio.HasValue)
            {
                // Soma o XP ganho no período para cada usuário
                var xpNoPeriodo = await _context.HistoricoXps
                    .Where(h => h.Data >= dataInicio.Value)
                    .GroupBy(h => h.UsuarioId)
                    .Select(g => new { UsuarioId = g.Key, XpPeriodo = g.Sum(h => h.Quantidade) })
                    .ToListAsync();

                var xpDict = xpNoPeriodo.ToDictionary(x => x.UsuarioId, x => x.XpPeriodo);

                var usuarios = await query
                    .Select(u => new { u.Id, u.Nome, u.FotoUrl, u.XpTotal, u.Nivel })
                    .ToListAsync();

                usuariosOrdenados = usuarios
                    .Select(u => (
                        u.Id,
                        u.Nome,
                        (string?)u.FotoUrl,
                        xpDict.GetValueOrDefault(u.Id, 0), // XP do período
                        u.Nivel
                    ))
                    .OrderByDescending(u => u.Item4)
                    .ToList();
            }
            else
            {
                // Geral: ordena pelo XpTotal acumulado
                var usuarios = await query
                    .OrderByDescending(u => u.XpTotal)
                    .Select(u => new { u.Id, u.Nome, u.FotoUrl, u.XpTotal, u.Nivel })
                    .ToListAsync();

                usuariosOrdenados = usuarios
                    .Select(u => (u.Id, u.Nome, (string?)u.FotoUrl, u.XpTotal, u.Nivel))
                    .ToList();
            }

            // Monta top3
            var top3 = usuariosOrdenados
                .Take(3)
                .Select((u, index) => new RankingItemDto
                {
                    Posicao = index + 1,
                    UsuarioId = u.Id,
                    Nome = u.Nome,
                    FotoUrl = u.Item3,
                    XpTotal = u.Item4,
                    Nivel = u.Nivel
                })
                .ToList();

            // Posição do usuário autenticado
            var posicaoAtual = usuariosOrdenados.FindIndex(u => u.Id == usuarioId);
            RankingItemDto? usuarioAtual = null;

            if (posicaoAtual >= 0)
            {
                var u = usuariosOrdenados[posicaoAtual];
                usuarioAtual = new RankingItemDto
                {
                    Posicao = posicaoAtual + 1,
                    UsuarioId = u.Id,
                    Nome = u.Nome,
                    FotoUrl = u.Item3,
                    XpTotal = u.Item4,
                    Nivel = u.Nivel
                };
            }

            return Ok(new Response<RankingDto>
            {
                Mensagem = "Ranking obtido com sucesso",
                Dados = new RankingDto
                {
                    Top3 = top3,
                    UsuarioAtual = usuarioAtual,
                    Lista = soAmigos
                        ? usuariosOrdenados.Select((u, i) => new RankingItemDto
                        {
                            Posicao = i + 1,
                            UsuarioId = u.Id,
                            Nome = u.Nome,
                            FotoUrl = u.Item3 ?? "",
                            XpTotal = u.Item4,
                            Nivel = u.Nivel,
                        }).ToList()
                        : new List<RankingItemDto>()
                }
            });
        }
    }
}