using Microsoft.IdentityModel.Tokens;
using Ringolingo.Models;
using System.IdentityModel.Tokens.Jwt;
using System.Security.Claims;
using System.Security.Cryptography;
namespace Ringolingo.Service.SenhaService
{
  

    public class SenhaService : ISenhaService
    {
        private readonly IConfiguration _configuration;
        public SenhaService(IConfiguration configuration)
        {
            _configuration = configuration;
        }



        // PBKDF2 (padrão recomendado para senhas). O formato antigo era um único
        // HMAC-SHA512: rápido demais, o que facilita ataques de força bruta se o
        // banco vazar. Hash novo = 32 bytes; o antigo tem 64, então dá para
        // diferenciar sem mudar o banco. Senhas antigas continuam funcionando e
        // são convertidas no próximo login (ver AuthService.LoginUsuario).
        private const int Iteracoes = 310_000;
        private const int TamanhoSalt = 16;
        private const int TamanhoHash = 32;
        private static readonly HashAlgorithmName Algoritmo = HashAlgorithmName.SHA256;

        public void CriarSenhaHash (string senha, out byte[] SenhaHash, out byte[] SenhaSalt)
        {
            SenhaSalt = RandomNumberGenerator.GetBytes(TamanhoSalt);
            SenhaHash = Rfc2898DeriveBytes.Pbkdf2(senha, SenhaSalt, Iteracoes, Algoritmo, TamanhoHash);
        }

        public bool VerificarSenhaHash (string senha, byte[] SenhaHash, byte[] SenhaSalt)
        {
            // Usuários do Google não têm senha.
            if (SenhaHash.Length == 0 || SenhaSalt.Length == 0) return false;

            byte[] calculado;
            if (SenhaHash.Length == TamanhoHash)
            {
                calculado = Rfc2898DeriveBytes.Pbkdf2(senha, SenhaSalt, Iteracoes, Algoritmo, TamanhoHash);
            }
            else
            {
                using var hmac = new HMACSHA512(SenhaSalt); // formato antigo
                calculado = hmac.ComputeHash(System.Text.Encoding.UTF8.GetBytes(senha));
            }
            // Comparação em tempo constante (não vaza quantos bytes bateram).
            return CryptographicOperations.FixedTimeEquals(calculado, SenhaHash);
        }

        public bool PrecisaAtualizarHash(byte[] SenhaHash) =>
            SenhaHash.Length > 0 && SenhaHash.Length != TamanhoHash;

        public string CriarToken(Usuario usuario)
        {
            // Só o necessário: o token fica guardado no celular, então nada de
            // e-mail ou outros dados pessoais dentro dele.
            List<Claim> claims = new List<Claim>()
            {
                new Claim("UserId", usuario.Id.ToString()),
            };

            var key = new SymmetricSecurityKey(Ringolingo.Service.Seguranca.ChaveDoToken(_configuration));
            var cred = new SigningCredentials(key, SecurityAlgorithms.HmacSha512);

            var agora = DateTime.UtcNow;
            var token = new JwtSecurityToken(
                    issuer: Ringolingo.Service.Seguranca.EmissorToken,
                    audience: Ringolingo.Service.Seguranca.PublicoToken,
                    claims: claims,
                    notBefore: agora,
                    expires: agora.Add(Ringolingo.Service.Seguranca.ValidadeToken), // antes: 1 ano
                    signingCredentials: cred
                );

            var jwt = new JwtSecurityTokenHandler().WriteToken(token);

            return jwt;
        }
    }

    
}
