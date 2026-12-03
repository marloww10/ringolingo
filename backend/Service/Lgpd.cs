using Microsoft.EntityFrameworkCore;
using Ringolingo.Data;

namespace Ringolingo.Service
{
    /// <summary>
    /// Regras da LGPD num lugar só: versão dos termos aceitos, idade mínima,
    /// por quanto tempo cada dado fica guardado e o pacote "meus dados".
    /// </summary>
    public static class Lgpd
    {
        /// <summary>
        /// Versão dos Termos de Uso e da Política de Privacidade (a data em que
        /// mudaram). Ao mudar, todo mundo precisa aceitar de novo.
        /// </summary>
        public const string VersaoTermos = "2026-12-01";

        public const int IdadeMinima = 13;

        /// <summary>Denúncias ficam guardadas 180 dias (tempo para a equipe revisar).</summary>
        public const int DiasDeDenuncia = 180;

        public static bool TermosPendentes(Models.Usuario usuario) => usuario.VersaoTermos != VersaoTermos;

        public static void RegistrarAceite(Models.Usuario usuario)
        {
            usuario.TermosAceitosEm = Horario.Agora;
            usuario.VersaoTermos = VersaoTermos;
        }

        /// <summary>Apaga o que passou do prazo de guarda (roda ao iniciar o servidor).</summary>
        public static async Task<int> ApagarDadosVencidos(AppDbContext db)
        {
            var limite = Horario.Agora.AddDays(-DiasDeDenuncia);
            var vencidas = await db.Denuncias.Where(d => d.CriadaEm < limite).ToListAsync();
            db.Denuncias.RemoveRange(vencidas);
            await db.SaveChangesAsync();
            return vencidas.Count;
        }

        /// <summary>
        /// Tudo o que o RingoLingo guarda sobre a pessoa (direito de acesso e
        /// portabilidade, art. 18 da LGPD), num formato legível (JSON). Não inclui
        /// a senha (só existe o hash dela) nem dados de outras pessoas além do
        /// nome dos amigos que ela mesma adicionou.
        /// </summary>
        public static async Task<object?> MeusDados(AppDbContext db, int usuarioId)
        {
            var u = await db.Usuarios.AsNoTracking().FirstOrDefaultAsync(x => x.Id == usuarioId);
            if (u == null) return null;

            var nomesDosRingos = await db.Personas.AsNoTracking().ToDictionaryAsync(p => p.Id, p => p.Nome);

            var sessoes = await db.Sessaos.AsNoTracking()
                .Where(s => s.UsuarioId == usuarioId)
                .OrderBy(s => s.IniciadaEm)
                .ToListAsync();
            var idsSessoes = sessoes.Select(s => s.Id).ToList();
            var mensagens = await db.Mensagens.AsNoTracking()
                .Where(m => idsSessoes.Contains(m.SessaoId))
                .OrderBy(m => m.EnviadaEm).ThenBy(m => m.Id)
                .Select(m => new { m.SessaoId, m.Conteudo, m.EhIa, m.EnviadaEm })
                .ToListAsync();

            var titulosConquistas = await db.Conquistas.AsNoTracking().ToDictionaryAsync(c => c.Id, c => c.Titulo);
            var nomesMissoes = await db.missaos.AsNoTracking().ToDictionaryAsync(m => m.Id, m => m.Nome);

            var amigos = await db.Amizades.AsNoTracking()
                .Where(a => a.UsuarioId == usuarioId)
                .Join(db.Usuarios, a => a.AmigoId, x => x.Id, (a, x) => new { nome = x.Nome, desde = a.CriadaEm })
                .ToListAsync();

            return new
            {
                geradoEm = Horario.Agora,
                conta = new
                {
                    u.Nome,
                    u.Email,
                    loginComGoogle = !string.IsNullOrEmpty(u.SupabaseId),
                    u.FotoUrl,
                    u.IdiomaAprendizado,
                    u.IdiomaNativo,
                    u.Nivel,
                    u.XpTotal,
                    u.XpDoNivel,
                    codigoDeAmigo = u.CodigoAmigo,
                    termosAceitosEm = u.TermosAceitosEm,
                    versaoDosTermos = u.VersaoTermos,
                    metaDiaria = u.MetaDiaria,
                    recordeDeSequencia = u.RecordeSequencia,
                },
                diasComMetaBatida = await db.DiasPraticados.AsNoTracking()
                    .Where(d => d.UsuarioId == usuarioId)
                    .OrderBy(d => d.Data)
                    .Select(d => d.Data)
                    .ToListAsync(),
                conversas = sessoes.Select(s => new
                {
                    ringo = nomesDosRingos.GetValueOrDefault(s.PersonaId, ""),
                    idioma = s.Idioma,
                    cena = s.CenaId,
                    iniciadaEm = s.IniciadaEm,
                    mensagens = mensagens
                        .Where(m => m.SessaoId == s.Id)
                        .Select(m => new { deQuem = m.EhIa == true ? "ringo" : "voce", texto = m.Conteudo, enviadaEm = m.EnviadaEm }),
                }),
                historicoDeXp = await db.HistoricoXps.AsNoTracking()
                    .Where(h => h.UsuarioId == usuarioId)
                    .OrderBy(h => h.Data)
                    .Select(h => new { h.Motivo, h.Quantidade, h.Data })
                    .ToListAsync(),
                missoes = (await db.missaoUsuarios.AsNoTracking()
                    .Where(m => m.UsuarioId == usuarioId)
                    .OrderBy(m => m.Data)
                    .ToListAsync())
                    .Select(m => new { missao = nomesMissoes.GetValueOrDefault(m.MissaoId, ""), m.Data, m.Progresso, m.Concluida }),
                conquistas = (await db.conquistaUsuarios.AsNoTracking()
                    .Where(c => c.UsuarioId == usuarioId)
                    .ToListAsync())
                    .Select(c => new { conquista = titulosConquistas.GetValueOrDefault(c.ConquistaId, ""), c.DataConquista }),
                amigos,
                denuncias = await db.Denuncias.AsNoTracking()
                    .Where(d => d.UsuarioId == usuarioId)
                    .Select(d => new { ringo = d.PersonaNome, d.Motivo, respostaDenunciada = d.Conteudo, d.CriadaEm })
                    .ToListAsync(),
            };
        }
    }
}
