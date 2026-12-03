using Microsoft.EntityFrameworkCore;
using Ringolingo.Data;
using Ringolingo.Models;
using Ringolingo.Service.XpService;

namespace Ringolingo.Service
{
    /// <summary>
    /// A sequência de dias (a "chama"). Só conta o dia em que a pessoa
    /// pratica de verdade: bater a meta diária em pontos, onde cada mensagem
    /// vale 1 ponto e cada cena concluída vale 5. Abrir o app não conta.
    /// </summary>
    public static class Sequencia
    {
        public const int PontosPorMensagem = 1;
        public const int PontosPorCena = 5;

        /// <summary>Metas diárias: leve, normal (padrão) e puxada.</summary>
        public const int MetaLeve = 3, MetaNormal = 5, MetaPuxada = 10;
        public static readonly int[] Metas = [MetaLeve, MetaNormal, MetaPuxada];

        public static bool MetaValida(int meta) => Metas.Contains(meta);

        /// <summary>Pontos de prática no dia: mensagens enviadas e cenas concluídas.</summary>
        public static async Task<int> PontosDoDia(AppDbContext db, int usuarioId, DateTime dia)
        {
            var inicio = dia.Date;
            var fim = inicio.AddDays(1);
            var mensagens = await db.Mensagens.CountAsync(m =>
                m.UsuarioId == usuarioId && m.EhIa != true && m.EnviadaEm >= inicio && m.EnviadaEm < fim);
            var cenas = await db.HistoricoXps.CountAsync(h =>
                h.UsuarioId == usuarioId && h.Motivo.StartsWith("Cena:") && h.Data >= inicio && h.Data < fim);
            return mensagens * PontosPorMensagem + cenas * PontosPorCena;
        }

        /// <summary>Dias seguidos com a meta batida, terminando hoje ou ontem.</summary>
        public static async Task<int> Calcular(AppDbContext db, int usuarioId)
        {
            var dias = await db.DiasPraticados
                .Where(d => d.UsuarioId == usuarioId)
                .OrderByDescending(d => d.Data)
                .Select(d => d.Data)
                .ToListAsync();
            if (dias.Count == 0 || dias[0].Date < Horario.Hoje.AddDays(-1)) return 0;
            var seguidos = 1;
            for (var i = 1; i < dias.Count; i++)
            {
                if (dias[i].Date == dias[i - 1].Date.AddDays(-1)) seguidos++;
                else break;
            }
            return seguidos;
        }

        /// <summary>
        /// Depois de uma prática: se a meta de hoje acabou de ser batida, marca o
        /// dia, atualiza o recorde e dá o bônus de sequência. Devolve true só na
        /// vez em que a meta é batida.
        /// </summary>
        public static async Task<bool> RegistrarPratica(AppDbContext db, IXpService xp, int usuarioId)
        {
            var hoje = Horario.Hoje;
            if (await db.DiasPraticados.AnyAsync(d => d.UsuarioId == usuarioId && d.Data == hoje)) return false;

            var usuario = await db.Usuarios.FirstOrDefaultAsync(u => u.Id == usuarioId);
            if (usuario == null) return false;
            var meta = MetaValida(usuario.MetaDiaria) ? usuario.MetaDiaria : MetaNormal;
            if (await PontosDoDia(db, usuarioId, hoje) < meta) return false;

            db.DiasPraticados.Add(new DiaPraticado { UsuarioId = usuarioId, Data = hoje, CriadoEm = Horario.Agora });
            await db.SaveChangesAsync();

            var atual = await Calcular(db, usuarioId);
            if (atual > usuario.RecordeSequencia)
            {
                usuario.RecordeSequencia = atual;
                await db.SaveChangesAsync();
            }
            // +200 XP a cada 5 dias seguidos (uma vez por dia).
            await xp.VerificarSequenciaDiasAsync(usuarioId);
            return true;
        }

        /// <summary>Tudo o que o card da chama mostra.</summary>
        public static async Task<object> Resumo(AppDbContext db, int usuarioId)
        {
            var usuario = await db.Usuarios.AsNoTracking()
                .Where(u => u.Id == usuarioId)
                .Select(u => new { u.MetaDiaria, u.RecordeSequencia })
                .FirstOrDefaultAsync();
            var hoje = Horario.Hoje;
            var meta = usuario != null && MetaValida(usuario.MetaDiaria) ? usuario.MetaDiaria : MetaNormal;
            var atual = await Calcular(db, usuarioId);
            var inicioSemana = hoje.AddDays(-6);
            var feitos = await db.DiasPraticados.AsNoTracking()
                .Where(d => d.UsuarioId == usuarioId && d.Data >= inicioSemana)
                .Select(d => d.Data)
                .ToListAsync();
            var feitaHoje = feitos.Any(d => d.Date == hoje);
            return new
            {
                atual,
                recorde = Math.Max(usuario?.RecordeSequencia ?? 0, atual),
                meta,
                pontosHoje = await PontosDoDia(db, usuarioId, hoje),
                feitaHoje,
                emRisco = atual > 0 && !feitaHoje,
                // Segundos até a meia-noite (horário de Brasília): o fim do prazo de hoje.
                segundosAteMeiaNoite = (int)(hoje.AddDays(1) - Horario.Agora).TotalSeconds,
                semana = Enumerable.Range(0, 7).Select(i =>
                {
                    var dia = inicioSemana.AddDays(i);
                    return new { dia = dia.ToString("yyyy-MM-dd"), feito = feitos.Any(d => d.Date == dia), hoje = dia == hoje };
                }),
            };
        }
    }
}
