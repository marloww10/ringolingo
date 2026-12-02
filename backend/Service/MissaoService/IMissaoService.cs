namespace Ringolingo.Service
{
    public interface IMissaoService
    {
        /// <summary>Atualiza o progresso das missões de hoje e dá o XP das que foram concluídas.</summary>
        Task AtualizarMissoesDoDia(int usuarioId);

        Task ProcessarMissao(int usuarioId, string nomeMissao, string motivoHistorico, int progresso);
    }
}
