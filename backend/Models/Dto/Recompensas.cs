namespace Ringolingo.Models.Dto
{
    /// <summary>Uma missão concluída ou conquista desbloqueada (nome/título é a chave de tradução do app).</summary>
    public record RecompensaItem(string Nome, int Xp);

    /// <summary>
    /// O que uma mensagem trouxe de novo, para o app comemorar: XP ganho (da
    /// mensagem, missões e conquistas), nível antes e depois, barra do nível,
    /// missões concluídas, conquistas novas, a sequência de dias e a meta do
    /// dia (MetaConcluidaAgora só na mensagem que bateu a meta).
    /// </summary>
    public record Recompensas(
        int XpGanho,
        int NivelAnterior,
        int Nivel,
        int XpTotal,
        int XpDoNivel,
        int XpNecessario,
        List<RecompensaItem> Missoes,
        List<RecompensaItem> Conquistas,
        bool PrimeiraDoDia,
        int Sequencia,
        bool MetaConcluidaAgora,
        int PontosHoje,
        int Meta);
}
