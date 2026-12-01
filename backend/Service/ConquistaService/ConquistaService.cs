using Microsoft.EntityFrameworkCore;
using Ringolingo.Data;
using Ringolingo.Models;
using Ringolingo.Service.XpService;

namespace Ringolingo.Service
{
    public class ConquistaService : IConquistaService
    {
        private readonly AppDbContext _context;
        private readonly IXpService _xpService;

        public ConquistaService(AppDbContext context, IXpService xpService)
        {
            _context = context; _xpService = xpService;
        }

        public async Task VerificarTodas(int usuarioId)
        {
            var jaTem = await _context.conquistaUsuarios
                .Where(cu => cu.UsuarioId == usuarioId)
                .Select(cu => cu.ConquistaId)
                .ToListAsync();
            var pendentes = await _context.Conquistas
                .Where(c => !jaTem.Contains(c.Id))
                .ToListAsync();

            // Cada medida é consultada uma vez só, mesmo que várias conquistas usem.
            var medidas = new Dictionary<Medida, int>();
            foreach (var conquista in pendentes)
            {
                var def = Catalogo.Conquista(conquista.Titulo);
                if (def == null) continue;
                if (!medidas.TryGetValue(def.Medida, out var valor))
                    medidas[def.Medida] = valor = await Medidor.Medir(_context, _xpService, usuarioId, def.Medida, soHoje: false);
                if (valor < def.Meta) continue;

                _context.conquistaUsuarios.Add(new ConquistaUsuario
                {
                    UsuarioId = usuarioId,
                    ConquistaId = conquista.Id,
                    DataConquista = Horario.Agora
                });
                // Salva a conquista junto com o XP e sobe quantos níveis precisar.
                await _xpService.GanharXpAsync(usuarioId, conquista.xpGanhado, "Conquista" + def.Titulo.Replace(" ", ""));
                // XP e nível mudaram: medir de novo se outra conquista depender deles.
                medidas.Remove(Medida.XpTotal);
                medidas.Remove(Medida.Nivel);
            }
        }
    }
}
