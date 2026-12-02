using Ringolingo.Models;

namespace Ringolingo.Service.SenhaService
{
    public interface ISenhaService
    {
        void CriarSenhaHash(string senha, out byte[] SenhaHash, out byte[] SenhaSalt);
        bool VerificarSenhaHash(string senha, byte[] SenhaHash, byte[] SenhaSalt);

        /// <summary>true se o hash ainda está no formato antigo (HMAC) e deve ser refeito.</summary>
        bool PrecisaAtualizarHash(byte[] SenhaHash);

        string CriarToken(Usuario usuario);
    }
}
