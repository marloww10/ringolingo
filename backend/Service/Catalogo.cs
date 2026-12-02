using Ringolingo.Models;

namespace Ringolingo.Service
{
    /// <summary>O que cada missão diária e cada conquista mede.</summary>
    public enum Medida
    {
        MensagensEnviadas,
        RingosDiferentes,
        PalavrasConsultadas,
        CenasConcluidas,
        XpTotal,
        Nivel,
        Sequencia,
        IdiomasPraticados,
        Amigos,
        MissoesConcluidas,
    }

    /// <summary>
    /// Lista única de missões e conquistas. Serve para o HasData (banco novo)
    /// e para completar um banco que já existe (Program.cs), já que o
    /// EnsureCreated não insere linhas novas depois que o banco foi criado.
    /// O Titulo/Nome é a chave que o app usa para traduzir.
    /// </summary>
    public static class Catalogo
    {
        public record DefMissao(int Id, string Nome, string Descricao, Medida Medida, int Meta, int Xp);
        public record DefConquista(int Id, string Titulo, string Descricao, Medida Medida, int Meta, int Xp);

        public static readonly DefMissao[] DefMissoes =
        [
            new(1, "Conversador", "Envie 5 mensagens para qualquer Ringo", Medida.MensagensEnviadas, 5, 30),
            new(2, "Tagarela", "Envie 10 mensagens para qualquer Ringo", Medida.MensagensEnviadas, 10, 50),
            new(3, "Explorador", "Converse com pelo menos 2 Ringos diferentes", Medida.RingosDiferentes, 2, 25),
            new(4, "Maratonista", "Envie 20 mensagens hoje", Medida.MensagensEnviadas, 20, 80),
            new(5, "Investigador", "Toque em 3 palavras para ver a tradução", Medida.PalavrasConsultadas, 3, 30),
            new(6, "Em cena", "Conclua uma cena com objetivo", Medida.CenasConcluidas, 1, 40),
            new(7, "Viajante", "Converse com 3 Ringos diferentes", Medida.RingosDiferentes, 3, 45),
        ];

        public static readonly DefConquista[] DefConquistas =
        [
            new(1, "Mensageiro", "Envie 100 mensagens para suas personas", Medida.MensagensEnviadas, 100, 100),
            new(2, "Acumulador", "Acumule 5.000 XP no total", Medida.XpTotal, 5000, 300),
            new(3, "Veterano", "Use o app por 30 dias consecutivos", Medida.Sequencia, 30, 500),
            new(4, "Evoluído", "Chegue ao nível 20", Medida.Nivel, 20, 400),
            new(5, "Colecionador", "Converse com 5 personas diferentes", Medida.RingosDiferentes, 5, 250),
            new(6, "Primeiros passos", "Envie sua primeira mensagem", Medida.MensagensEnviadas, 1, 25),
            new(7, "Dedicado", "Pratique 7 dias seguidos", Medida.Sequencia, 7, 150),
            new(8, "Orador", "Envie 500 mensagens", Medida.MensagensEnviadas, 500, 400),
            new(9, "Aprendiz", "Chegue ao nível 5", Medida.Nivel, 5, 100),
            new(10, "Curioso", "Consulte a tradução de 50 palavras", Medida.PalavrasConsultadas, 50, 150),
            new(11, "Ator", "Conclua 5 cenas com objetivo", Medida.CenasConcluidas, 5, 200),
            new(12, "Poliglota", "Pratique dois idiomas diferentes", Medida.IdiomasPraticados, 2, 150),
            new(13, "Turma", "Adicione um amigo", Medida.Amigos, 1, 50),
            new(14, "Disciplinado", "Conclua 20 missões diárias", Medida.MissoesConcluidas, 20, 200),
        ];

        public static Missao[] Missoes() => DefMissoes
            .Select(m => new Missao
            {
                Id = m.Id,
                Nome = m.Nome,
                Descricao = m.Descricao,
                Emoji = "",
                QuantidadeNecessaria = m.Meta,
                XpRecompensa = m.Xp,
            })
            .ToArray();

        public static Conquista[] Conquistas() => DefConquistas
            .Select(c => new Conquista { Id = c.Id, Titulo = c.Titulo, Descricao = c.Descricao, xpGanhado = c.Xp })
            .ToArray();

        /// <summary>
        /// Missões do dia: "Conversador" sempre, mais 3 que mudam a cada dia
        /// (6 combinações diferentes, em rodízio).
        /// </summary>
        public static DefMissao[] MissoesDoDia(DateTime dia)
        {
            var fixa = DefMissoes[0];
            var outras = DefMissoes.Skip(1).ToArray();
            var inicio = DateOnly.FromDateTime(dia).DayNumber % outras.Length;
            int[] passos = [0, 1, 3];
            return [fixa, .. passos.Select(p => outras[(inicio + p) % outras.Length]).OrderBy(m => m.Id)];
        }

        public static DefMissao? Missao(string nome) => DefMissoes.FirstOrDefault(m => m.Nome == nome);
        public static DefConquista? Conquista(string titulo) => DefConquistas.FirstOrDefault(c => c.Titulo == titulo);

        public static string MotivoMissao(DefMissao m) => "Missao" + m.Nome.Replace(" ", "");
    }
}
