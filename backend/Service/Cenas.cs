using System.Text;

namespace Ringolingo.Service
{
    /// <summary>
    /// Uma cena: situação curta com passos. O Ringo abre a cena, a IA marca os
    /// passos que o aluno cumpriu e a cena termina quando todos estão feitos.
    /// Título, passos e dicas exibidos ficam nas traduções do app (pela Id);
    /// aqui fica o texto em inglês que vai para a IA.
    /// </summary>
    public record Cena(string Id, string Persona, string Objetivo, string Dificuldade, string[] Passos, int Xp = 50);

    public static class Cenas
    {
        public const string Facil = "facil";
        public const string Medio = "medio";

        /// <summary>Sinal que o app manda para o Ringo abrir a cena (não é fala do aluno).</summary>
        public const string SinalInicio = "[START]";

        private static readonly string[] PassosPasseio =
        [
            "Suggest an outing to do together.",
            "Choose the place.",
            "Choose the day and the time.",
        ];

        private static readonly string[] PassosDia =
        [
            "Say what you did in the morning, in the past tense.",
            "Say something that happened later in the day, in the past tense.",
            "Say how you felt about your day.",
        ];

        public static readonly IReadOnlyList<Cena> Todas = new List<Cena>
        {
            new("pedir_cafe", "Garçom", "Order something at a café and pay.", Facil,
            [
                "Order a drink.",
                "Ask how much it costs.",
                "Ask for the bill.",
            ]),
            new("reservar_mesa", "Garçom", "Book a table at the restaurant by phone.", Medio,
            [
                "Say for how many people the table is.",
                "Say the day and the time.",
                "Give a name for the reservation.",
                "Ask one question about the restaurant (for example the menu, parking or a table by the window).",
            ]),
            new("apresentar_se", "Entrevistador", "Introduce yourself at the start of a job interview.", Facil,
            [
                "Say your name.",
                "Say what you study or what you do.",
                "Describe one of your strengths with an example.",
            ]),
            new("perguntar_empresa", "Entrevistador", "Show interest in the job at the end of an interview.", Medio,
            [
                "Explain why you want this job.",
                "Ask one question about the company.",
                "Ask one question about the job itself (tasks, team or schedule).",
            ]),
            new("planejar_fds", "BestFriend", "Make plans with your friend for the weekend.", Facil,
            [
                "Suggest an activity.",
                "Agree on a day.",
                "Agree on a time and a place to meet.",
            ]),
            new("recomendar_filme", "BestFriend", "Recommend a movie or series to your friend.", Medio,
            [
                "Say the name of a movie or series.",
                "Say what it is about.",
                "Explain why your friend should watch it.",
            ]),
            new("planejar_passeio", "Boyfriend", "Plan a wholesome outing together.", Facil, PassosPasseio),
            new("contar_dia", "Boyfriend", "Tell about your day.", Medio, PassosDia),
            new("planejar_passeio", "Girlfriend", "Plan a wholesome outing together.", Facil, PassosPasseio),
            new("contar_dia", "Girlfriend", "Tell about your day.", Medio, PassosDia),
        };

        public static IEnumerable<Cena> DoRingo(string persona) => Todas.Where(c => c.Persona == persona);

        public static Cena? Buscar(string? id, string persona) =>
            id == null ? null : Todas.FirstOrDefault(c => c.Id == id && c.Persona == persona);

        /// <summary>Motivo no HistoricoXp — também marca a cena como feita no dia.</summary>
        public static string MotivoXp(Cena cena) => $"Cena:{cena.Persona}:{cena.Id}";

        /// <summary>Nota da cena: 3 estrelas sem correções, 2 com até 2, 1 com mais.</summary>
        public static int Estrelas(int correcoes) => correcoes == 0 ? 3 : correcoes <= 2 ? 2 : 1;

        /// <summary>Passos feitos guardados na sessão ("1,3") → conjunto de números.</summary>
        public static SortedSet<int> LerPassos(string? texto, Cena cena)
        {
            var feitos = new SortedSet<int>();
            foreach (var parte in (texto ?? "").Split(',', StringSplitOptions.RemoveEmptyEntries))
                if (int.TryParse(parte, out var n) && n >= 1 && n <= cena.Passos.Length)
                    feitos.Add(n);
            return feitos;
        }

        public static string GravarPassos(IEnumerable<int> feitos) => string.Join(",", feitos.Order());

        /// <summary>Bloco do prompt com a cena, os passos e o que já foi feito.</summary>
        public static string Instrucao(Cena cena, IReadOnlyCollection<int> feitos, string? abertura)
        {
            var sb = new StringBuilder();
            sb.AppendLine($"CURRENT SCENE — {cena.Objetivo}");
            sb.AppendLine("You are acting out this situation with the student, in character. The student must do these steps (in any order):");
            for (var i = 0; i < cena.Passos.Length; i++)
                sb.AppendLine($"{i + 1}. {cena.Passos[i]}");
            sb.AppendLine(feitos.Count == 0
                ? "Steps already done: none yet."
                : $"Steps already done: {string.Join(", ", feitos.Order())}.");
            if (!string.IsNullOrWhiteSpace(abertura))
                sb.AppendLine($"You opened the scene by saying: \"{abertura.Trim()}\"");
            sb.AppendLine("Lead the conversation so the student can do the next step, but never say the student's sentence for them " +
                          "and never list the steps. Keep each reply short (1 to 3 sentences).");
            sb.AppendLine("If the student's current message completes the last missing step, your reply must already close the scene: " +
                          "react to it and say a short, friendly goodbye in character. Do not ask any new question then.");
            sb.AppendLine($"A message that is exactly {SinalInicio} is a signal from the app, not from the student: open the scene in character " +
                          "(greet and set up the situation in one or two sentences) and invite the student to start. For it, correction is empty, " +
                          "mistakeType is none and stepsCompleted is [].");
            return sb.ToString();
        }
    }
}
