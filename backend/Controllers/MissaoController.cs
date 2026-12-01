using Ringolingo.Service;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using Ringolingo.Data;

namespace Ringolingo.Controllers
{

    [ApiController]
    [Route("Missões")]
    public class MissaoController : ControllerBase
    {
        private readonly AppDbContext _context;

        public MissaoController(AppDbContext context)
        {
           _context = context; 
        }

        [Authorize]
        [HttpGet]
        public async Task<IActionResult> GetMissoes([FromServices] IMissaoService? missoes = null)
        {
            var usuarioIdClaim = User.FindFirst("UserId");
            if (usuarioIdClaim == null) return Unauthorized();
            var usuarioId = int.Parse(usuarioIdClaim.Value);

            // Progresso em dia (as missões do dia mudam e algumas só eram medidas ao enviar mensagem).
            if (missoes != null) await missoes.AtualizarMissoesDoDia(usuarioId);

            // Só as missões de hoje (o conjunto muda a cada dia).
            var doDia = Catalogo.MissoesDoDia(Horario.Hoje).Select(m => m.Nome).ToList();
            var lista = (await _context.missaos.Where(m => doDia.Contains(m.Nome)).ToListAsync())
                .OrderBy(m => doDia.IndexOf(m.Nome));

            var progresso = await _context.missaoUsuarios
                .Where(mu => mu.UsuarioId == usuarioId && mu.Data == Horario.Hoje)
                .ToListAsync();

            var resultado = lista.Select(m => new
            {
                m.Id,
                m.Nome,
                m.Descricao,
                m.XpRecompensa,
                m.QuantidadeNecessaria,
                Progresso = Math.Min(progresso.FirstOrDefault(p => p.MissaoId == m.Id)?.Progresso ?? 0, m.QuantidadeNecessaria),
                Concluida = progresso.FirstOrDefault(p => p.MissaoId == m.Id)?.Concluida ?? false
            });

            return Ok(resultado);
        }
    }
}