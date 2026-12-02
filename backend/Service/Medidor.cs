using Microsoft.EntityFrameworkCore;
using Ringolingo.Data;
using Ringolingo.Service.XpService;

namespace Ringolingo.Service
{
    /// <summary>
    /// Mede o progresso do usuário para missões (só hoje) e conquistas (desde sempre),
    /// a partir do que já fica registrado: histórico de XP, sessões, amizades e missões.
    /// </summary>
    public static class Medidor
    {
        public static async Task<int> Medir(AppDbContext db, IXpService xp, int usuarioId, Medida medida, bool soHoje)
        {
            var hoje = Horario.Hoje;
            var amanha = hoje.AddDays(1);
            var historico = db.HistoricoXps.Where(h => h.UsuarioId == usuarioId);
            if (soHoje) historico = historico.Where(h => h.Data >= hoje && h.Data < amanha);

            switch (medida)
            {
                case Medida.MensagensEnviadas:
                    return await historico.CountAsync(h => h.Motivo == "Mensagem enviada");

                case Medida.RingosDiferentes:
                    if (soHoje)
                        return await historico.Where(h => h.Motivo == "Mensagem enviada")
                            .Select(h => h.PersonaId).Distinct().CountAsync();
                    return await db.Sessaos.Where(s => s.UsuarioId == usuarioId)
                        .Select(s => s.PersonaId).Distinct().CountAsync();

                case Medida.PalavrasConsultadas:
                    return await historico.CountAsync(h => h.Motivo == "Palavra consultada");

                case Medida.CenasConcluidas:
                    return await historico.CountAsync(h => h.Motivo.StartsWith("Cena:"));

                case Medida.XpTotal:
                    return await db.Usuarios.Where(u => u.Id == usuarioId).Select(u => u.XpTotal).FirstOrDefaultAsync();

                case Medida.Nivel:
                    return await db.Usuarios.Where(u => u.Id == usuarioId).Select(u => u.Nivel).FirstOrDefaultAsync();

                case Medida.Sequencia:
                    return await xp.CalcularStreakAsync(usuarioId);

                case Medida.IdiomasPraticados:
                    return await db.Sessaos
                        .Where(s => s.UsuarioId == usuarioId && db.Mensagens.Any(m => m.SessaoId == s.Id))
                        .Select(s => s.Idioma).Distinct().CountAsync();

                case Medida.Amigos:
                    return await db.Amizades.CountAsync(a => a.UsuarioId == usuarioId);

                case Medida.MissoesConcluidas:
                    return await db.missaoUsuarios.CountAsync(m => m.UsuarioId == usuarioId && m.Concluida);

                default:
                    return 0;
            }
        }
    }
}
