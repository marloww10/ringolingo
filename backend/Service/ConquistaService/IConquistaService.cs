namespace Ringolingo.Service
{
    public interface IConquistaService
    {
        /// <summary>Confere todas as conquistas que o usuário ainda não tem e libera as cumpridas.</summary>
        Task VerificarTodas(int usuarioId);
    }
}
