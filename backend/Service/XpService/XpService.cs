using Microsoft.EntityFrameworkCore;
using Ringolingo.Data;
using Ringolingo.Models;

namespace Ringolingo.Service.XpService
{
    public class XpService : IXpService
    {
        private readonly AppDbContext _context;

        public XpService(AppDbContext context)
        {
            _context = context;
        }


        private static readonly Dictionary<int, int> XpPorNivel = new Dictionary<int, int>
    {
        { 1, 200 },
        { 2, 300 },
        { 3, 450 },
        { 4, 550 },
        { 5, 700 },
        { 6, 900 },
        { 7, 1200 },
        { 8, 1600 },
        { 9, 2100 },
        { 10, 2800 },
        { 11, 3700 },
        { 12, 5000 },
        { 13, 6800 },
        { 14, 9000 },
        { 15, 12000 },
        { 16, 16000 },
        { 17, 21000 },
        { 18, 28000 },
        { 19, 37000 },
        { 20, 50000 }
    };

        public async Task GanharXpAsync(int usuarioId, int quantidade, string motivo, int personaId = 0)
        {
            var perfil = await _context.Usuarios.FindAsync(usuarioId);

            if (perfil == null)
            {
                throw new Exception("Usuário não encontrado");
            }

            perfil.XpTotal += quantidade;

            perfil.XpDoNivel += quantidade;

            while (XpPorNivel.ContainsKey(perfil.Nivel) && perfil.XpDoNivel >= XpPorNivel[perfil.Nivel])
            {
                perfil.XpDoNivel -= XpPorNivel[perfil.Nivel];
                perfil.Nivel++;
            }

            var historico = new HistoricoXp
            {
                UsuarioId = usuarioId,
                Quantidade = quantidade,
                Motivo = motivo,
                Data = Horario.Agora,
                PersonaId = personaId
            };

            _context.HistoricoXps.Add(historico);

            await _context.SaveChangesAsync();
        }


        public async Task GanharXpPorMensagemAsync(int usuarioId, int personaId)
        {
            await GanharXpAsync(usuarioId, 10, "Mensagem enviada", personaId);
        }

        public async Task GanharXpPorLoginAsync(int usuarioId)
        {
            await GanharXpAsync(usuarioId, 20, "Login diário");
        }

        public async Task GanharXpPorPrimeiraInteracaoAsync(int usuarioId)
        {
            await GanharXpAsync(usuarioId, 30, "Primeira interação do dia");
        }

        public async Task GanharXpPorSequenciaDiasAsync(int usuarioId)
        {
            await GanharXpAsync(usuarioId, 200, "Sequência de dias ativos");
        }

        public async Task VerificarSequenciaDiasAsync(int usuarioId)
        {
            var streak = await CalcularStreakAsync(usuarioId);
            if (streak == 0 || streak % 5 != 0)
                return;

            // Antes o bônus era dado a cada login nesse dia — bastava sair e
            // entrar várias vezes para ganhar +200 XP infinitamente.
            var hoje = Horario.Hoje;
            var amanha = hoje.AddDays(1);
            var jaGanhouHoje = await _context.HistoricoXps
                .AnyAsync(h => h.UsuarioId == usuarioId
                            && h.Motivo == "Sequência de dias ativos"
                            && h.Data >= hoje
                            && h.Data < amanha);

            if (!jaGanhouHoje)
                await GanharXpPorSequenciaDiasAsync(usuarioId);
        }

        public async Task<int> CalcularStreakAsync(int usuarioId)
        {
            var dias = await _context.HistoricoXps
                .Where(h => h.UsuarioId == usuarioId)
                .Select(h => h.Data.Date)
                .Distinct()
                .OrderByDescending(d => d)
                .ToListAsync();

            if (!dias.Any())
                return 0;

            // A sequência só continua valendo se a última atividade foi hoje
            // ou ontem. Antes quem parou há semanas ainda via a sequência antiga.
            if (dias[0] < Horario.Hoje.AddDays(-1))
                return 0;

            int streak = 1;
            for (int i = 1; i < dias.Count; i++)
            {
                if (dias[i] == dias[i - 1].AddDays(-1))
                    streak++;
                else
                    break;
            }

            return streak;
        }

        public async Task<object> ObterXpAtualAsync(int usuarioId)
        {
            var usuario = await _context.Usuarios.FindAsync(usuarioId);
            if (usuario == null)
                throw new Exception("Usuário não encontrado");

            return new
            {
                UsuarioId = usuario.Id,
                Nivel = usuario.Nivel,
                XpTotal = usuario.XpTotal,
                XpDoNivel = usuario.XpDoNivel,
                XpNecessarioProximoNivel = XpNecessarioParaProximoNivel(usuario.Nivel)
            };
        }



        public int XpNecessarioParaProximoNivel(int nivel)
        {
            return XpPorNivel.ContainsKey(nivel) ? XpPorNivel[nivel] : XpPorNivel.Values.Last();
        }


        
    }
}