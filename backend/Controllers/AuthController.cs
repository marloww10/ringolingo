using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;
using Ringolingo.Service;
using Ringolingo.Models.Dto;
using Ringolingo.Service.AuthService;
using System.Security.Claims;

namespace Ringolingo.Controllers
{
    [ApiController]
    [Route("Controller")]
    [EnableRateLimiting("auth")] // limita tentativas por IP (força bruta e cadastro em massa)
    public class AuthController : ControllerBase
    {
        private readonly IAuthService _authService;

        public AuthController(IAuthService authService)
        {
            _authService = authService;
        }

        [HttpPost]
        [Route("CadastroUsuario")]
        public async Task<ActionResult> CadastrarUsuario([FromBody] UsuarioCadastrar usuarioCadastrar)
        {
            var resposta = await _authService.CadastroUsuario(usuarioCadastrar);
            return Ok(resposta);
        }

        [HttpPost]
        [Route("LoginUsuario")]
        public async Task<ActionResult> LoginUsuario([FromBody] UsuarioLogin usuarioLogin)
        {
            var resposta = await _authService.LoginUsuario(usuarioLogin);
            return Ok(resposta);
        }

        [Authorize(AuthenticationSchemes = "Supabase")]
        [HttpGet("loginSocial")]
        public async Task<ActionResult> LoginSocial([FromQuery] string? nome)
        {
            // Captura as informações vindas do token do Supabase/Google
            var email = User.FindFirst(ClaimTypes.Email)?.Value ?? User.FindFirst("email")?.Value;
            var supabaseId = User.FindFirst(ClaimTypes.NameIdentifier)?.Value ?? User.FindFirst("sub")?.Value;
            var nomeFinal = nome ?? User.FindFirst("full_name")?.Value ?? User.FindFirst("name")?.Value;

            if (string.IsNullOrEmpty(email) || string.IsNullOrEmpty(supabaseId))
                return Unauthorized("Token inválido ou incompleto.");

            var resposta = await _authService.LoginSocial(email, supabaseId, nomeFinal,
                Seguranca.EmailVerificadoNoSupabase(User));
            return Ok(resposta);
        }
    }
}