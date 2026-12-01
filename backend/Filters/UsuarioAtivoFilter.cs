using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.Filters;
using Microsoft.EntityFrameworkCore;
using Ringolingo.Data;

namespace Ringolingo.Filters
{
    /// <summary>
    /// Para requisições com o nosso token (claim "UserId"), confere se o
    /// usuário ainda existe e está ativo. Se não, responde 401 e o app manda
    /// a pessoa fazer login de novo. Sem isso, um token de um banco antigo
    /// causava erro 500 (usuário não encontrado / chave estrangeira).
    /// </summary>
    public class UsuarioAtivoFilter : IAsyncActionFilter
    {
        private readonly AppDbContext _context;

        public UsuarioAtivoFilter(AppDbContext context)
        {
            _context = context;
        }

        public async Task OnActionExecutionAsync(ActionExecutingContext context, ActionExecutionDelegate next)
        {
            var claim = context.HttpContext.User.FindFirst("UserId");
            if (claim != null)
            {
                var valido = int.TryParse(claim.Value, out var usuarioId)
                    && await _context.Usuarios.AnyAsync(u => u.Id == usuarioId && u.Ativo);

                if (!valido)
                {
                    context.Result = new UnauthorizedObjectResult(
                        new { mensagem = "Sessão inválida. Faça login novamente." });
                    return;
                }
            }

            await next();
        }
    }
}
