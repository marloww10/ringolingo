using Microsoft.EntityFrameworkCore;
using Ringolingo.Data;
using Ringolingo.Models;
using Ringolingo.Service.XpService;

namespace Ringolingo.Service
{
    public class MissaoService : IMissaoService
    {
        private readonly AppDbContext _context;
        private readonly IXpService _xpService;

        public MissaoService(AppDbContext context, IXpService xpService)
        {
            _context = context; _xpService = xpService;
        }

        public async Task ProcessarMissao(int usuarioId, string nomeMissao, string motivoHistorico, int progresso)
        {
            var missao = await _context.missaos.FirstOrDefaultAsync(m => m.Nome == nomeMissao);
            if (missao == null) return;

            var hoje = Horario.Hoje;
            var missaoUsuario = await _context.missaoUsuarios
                .FirstOrDefaultAsync(mu => mu.UsuarioId == usuarioId
                                        && mu.MissaoId == missao.Id
                                        && mu.Data == hoje);

            if (missaoUsuario == null)
            {
                missaoUsuario = new MissaoUsuario
                {
                    UsuarioId = usuarioId,
                    MissaoId = missao.Id,
                    Progresso = 0,
                    Data = hoje,
                    Concluida = false
                };
                _context.missaoUsuarios.Add(missaoUsuario);
            }

            missaoUsuario.Progresso = progresso;

            if (missaoUsuario.Progresso >= missao.QuantidadeNecessaria && !missaoUsuario.Concluida)
            {
                missaoUsuario.Concluida = true;
                // O XpService salva tudo (inclusive a missão) e sobe quantos
                // níveis forem necessários — antes cada lugar somava XP do seu
                // jeito e subia no máximo 1 nível.
                await _xpService.GanharXpAsync(usuarioId, missao.XpRecompensa, motivoHistorico);
                return;
            }

            await _context.SaveChangesAsync();
        }

        public async Task AtualizarMissoesDoDia(int usuarioId)
        {
            foreach (var def in Catalogo.MissoesDoDia(Horario.Hoje))
            {
                var progresso = await Medidor.Medir(_context, _xpService, usuarioId, def.Medida, soHoje: true);
                await ProcessarMissao(usuarioId, def.Nome, Catalogo.MotivoMissao(def), progresso);
            }
        }
    }
}
