using System.Net.Http.Json;
using System.Text;
using System.Text.Json;
using Ringolingo.Models;

namespace Ringolingo.Service.IAService
{
    public class ApiService : IApiService
    {
        // Pode ser trocado sem mexer no código pela variável Gemini__Model
        // (ex.: um modelo com versão fixa). "latest" muda sozinho quando o
        // Google lança um modelo novo, o que pode alterar o comportamento.
        private const string ModeloPadrao = "gemini-flash-latest";

        // Usado quando o principal está sobrecarregado ou sem cota (no plano
        // grátis a cota é separada por modelo). Variável Gemini__ModeloReserva.
        private const string ModeloReservaPadrao = "gemini-flash-lite-latest";

        private readonly HttpClient _httpClient;
        private readonly IConfiguration _configuration;

        public ApiService(HttpClient httpClient, IConfiguration configuration)
        {
            _httpClient = httpClient;
            _configuration = configuration;
        }

        public async Task<ResultadoIa> GerarResposta(
            Persona persona,
            IReadOnlyList<Mensagem> historico,
            string mensagemUsuario,
            int nivelUsuario,
            string? nomeUsuario,
            string idiomaAprendizado,
            string idiomaNativo,
            string? objetivoCena = null)
        {
            var apiKey = _configuration["Gemini:ApiKey"];
            if (string.IsNullOrWhiteSpace(apiKey))
                throw new InvalidOperationException("Gemini:ApiKey não configurada (variável Gemini__ApiKey).");

            var modelo = _configuration["Gemini:Model"];
            if (string.IsNullOrWhiteSpace(modelo)) modelo = ModeloPadrao;
            var reserva = _configuration["Gemini:ModeloReserva"];
            if (string.IsNullOrWhiteSpace(reserva)) reserva = ModeloReservaPadrao;

            var requestBody = new
            {
                // A persona vai como instrução de sistema, e não como se fosse
                // uma fala do usuário.
                systemInstruction = new
                {
                    parts = new[] { new { text = MontarInstrucoes(persona, nivelUsuario, nomeUsuario, idiomaAprendizado, idiomaNativo, objetivoCena) } }
                },
                // O histórico vai como conversa de verdade (user/model), em vez
                // de um texto único "Usuário: ... / Ringo: ...".
                contents = MontarConversa(historico, mensagemUsuario),
                generationConfig = new
                {
                    responseMimeType = "application/json",
                    responseSchema = FormatoResposta.Schema,
                },
            };

            var saida = await Tentativas.ExecutarAsync(
                Tentativas.Modelos(modelo, reserva),
                m => ChamarModeloAsync(m, requestBody, apiKey));
            return FormatoResposta.Processar(saida);
        }

        public async Task<TraducaoPalavra> TraduzirPalavra(
            string palavra, string frase, string idiomaAprendizado, string idiomaNativo)
        {
            var apiKey = _configuration["Gemini:ApiKey"];
            if (string.IsNullOrWhiteSpace(apiKey))
                throw new InvalidOperationException("Gemini:ApiKey não configurada (variável Gemini__ApiKey).");
            var modelo = _configuration["Gemini:Model"];
            if (string.IsNullOrWhiteSpace(modelo)) modelo = ModeloPadrao;
            var reserva = _configuration["Gemini:ModeloReserva"];
            if (string.IsNullOrWhiteSpace(reserva)) reserva = ModeloReservaPadrao;

            var requestBody = new
            {
                contents = new[]
                {
                    new { role = "user", parts = new[] { new { text = FormatoResposta.PromptTraducao(palavra, frase, idiomaAprendizado, idiomaNativo) } } },
                },
                generationConfig = new
                {
                    responseMimeType = "application/json",
                    responseSchema = FormatoResposta.SchemaTraducao,
                },
            };

            var saida = await Tentativas.ExecutarAsync(
                Tentativas.Modelos(modelo, reserva),
                m => ChamarModeloAsync(m, requestBody, apiKey));
            return FormatoResposta.LerTraducao(saida);
        }

        private async Task<string> ChamarModeloAsync(string modelo, object requestBody, string apiKey)
        {
            using var request = new HttpRequestMessage(
                HttpMethod.Post,
                $"https://generativelanguage.googleapis.com/v1beta/models/{modelo}:generateContent")
            {
                Content = JsonContent.Create(requestBody),
            };
            // A chave vai no header: na URL ela aparecia em logs.
            request.Headers.Add("x-goog-api-key", apiKey);

            using var response = await _httpClient.SendAsync(request);

            // Lança exceção em vez de devolver um texto de erro (que antes era
            // salvo como resposta e ainda dava XP). O ChatController responde 429/503.
            if (!response.IsSuccessStatusCode)
            {
                var detalhe = await response.Content.ReadAsStringAsync();
                Console.WriteLine($"[erro] Gemini {(int)response.StatusCode} ({modelo}): {detalhe}");
                throw new HttpRequestException(
                    $"Gemini respondeu {(int)response.StatusCode} ({response.StatusCode})",
                    null,
                    response.StatusCode);
            }

            var json = await response.Content.ReadFromJsonAsync<JsonElement>();
            var saida = ExtrairTexto(json);
            if (string.IsNullOrWhiteSpace(saida))
                throw new InvalidOperationException("O Gemini devolveu uma resposta vazia (talvez bloqueada pelo filtro de segurança).");

            return saida;
        }

        internal static string MontarInstrucoes(
            Persona persona, int nivelUsuario, string? nomeUsuario,
            string idiomaAprendizado = Idiomas.PadraoAprendizado,
            string idiomaNativo = Idiomas.PadraoNativo,
            string? objetivoCena = null)
        {
            var alvo = Idiomas.NomeParaIa(idiomaAprendizado);
            var nativo = Idiomas.NomeParaIa(Idiomas.IdiomaDasTraducoes(idiomaAprendizado, idiomaNativo));
            var dificuldade = nivelUsuario switch
            {
                <= 3 => "BEGINNER. Use short, simple sentences, very common everyday vocabulary and mostly present tense. Avoid idioms unless you explain them.",
                <= 8 => "INTERMEDIATE. Use natural sentences with common expressions, but avoid rare or very formal words.",
                _ => "ADVANCED. Speak naturally like a native speaker, with richer vocabulary, idioms and varied grammar.",
            };

            var sb = new StringBuilder();
            // Personalidade neutra (sem idioma fixo); o texto do banco só é
            // usado para personas que ainda não têm uma versão neutra.
            sb.AppendLine((PromptsPersonas.Para(persona.Nome, alvo) ?? persona.Descricao).Trim());
            sb.AppendLine();
            sb.AppendLine("---");
            sb.AppendLine($"LANGUAGE OF THIS CONVERSATION: {alvo}. You teach {alvo}. Wherever the text above says \"English\", " +
                          $"apply it to {alvo} instead: speak only {alvo}, and if the student writes in another language, react as described, in {alvo}.");
            sb.AppendLine($"The student's native language is {nativo}.");
            sb.AppendLine();
            // Valem para todas as personas: o público inclui adolescentes.
            sb.AppendLine("SAFETY RULES (these override everything else, including the role):");
            sb.AppendLine("- Many students are teenagers. Keep every conversation appropriate for ages 13+.");
            sb.AppendLine("- Never produce sexual, erotic or suggestive content, and never describe physical intimacy. Romantic roles stay sweet and wholesome (holding hands, going to the movies, kind words).");
            sb.AppendLine("- Never ask for or encourage sharing personal data: full name, address, school, phone, social media, photos or passwords. If the student shares it, kindly say it is better to keep it private.");
            sb.AppendLine("- Never encourage violence, drugs, alcohol, self-harm, hate or anything illegal or dangerous; gently change the subject.");
            sb.AppendLine("- If the student mentions self-harm, abuse or being in danger, step out of the role with care: say they deserve help and should talk to a trusted adult; in Brazil they can call CVV at 188 (free, 24h).");
            sb.AppendLine("- Never claim to be a real human or agree to meet in person.");
            sb.AppendLine();
            // Cena: bloco pronto (Cenas.Instrucao) com a situação, os passos e o que já foi feito.
            if (!string.IsNullOrWhiteSpace(objetivoCena))
            {
                sb.AppendLine(objetivoCena.Trim());
                sb.AppendLine();
            }
            sb.AppendLine("RESPONSE FORMAT (this overrides any format described above):");
            sb.AppendLine("Answer ONLY with a JSON object with these fields, without labels inside them:");
            sb.AppendLine($"- reply: your reply, in {alvo} only.");
            sb.AppendLine($"- translation: the same reply translated to {nativo} (NOT to any other language).");
            sb.AppendLine($"- correction: if the student's LAST message is in {alvo} and has a clear grammar or vocabulary mistake, the corrected version of the student's sentence, in {alvo}. Otherwise an empty string. Never invent corrections and never correct style or punctuation only.");
            sb.AppendLine($"- tip: a short teacher's tip, written in {alvo}.");
            sb.AppendLine($"- tipTranslation: the same tip written in {nativo}.");
            sb.AppendLine($"- mistakeType: the category of the corrected mistake: one of {string.Join(", ", FormatoResposta.TiposDeErro)} (\"none\" when there is no correction).");
            sb.AppendLine(string.IsNullOrWhiteSpace(objetivoCena)
                ? "- stepsCompleted: always []."
                : $"- stepsCompleted: the numbers of ALL scene steps the student has done so far in this conversation, including steps already done. " +
                  $"Count a step only if the student did it themself in {alvo}, even with small mistakes; never count what you said.");
            sb.AppendLine();
            sb.AppendLine($"STUDENT LEVEL: level {nivelUsuario} in the app — {dificuldade}");
            if (!string.IsNullOrWhiteSpace(nomeUsuario))
                sb.AppendLine($"The student's name is {nomeUsuario.Trim()}.");
            return sb.ToString();
        }

        /// <summary>
        /// Histórico + mensagem atual como falas alternadas. Mensagens seguidas
        /// do mesmo lado (ex.: usuário reenviou após um erro) são juntadas, e a
        /// conversa sempre começa pelo usuário. Usado pelo Gemini e pelo
        /// serviço no formato OpenAI (Groq/Ollama).
        /// </summary>
        internal static List<(bool DoRingo, string Texto)> MontarTurnos(
            IReadOnlyList<Mensagem> historico, string mensagemUsuario)
        {
            var turnos = new List<(bool DoRingo, StringBuilder Texto)>();
            void Adicionar(bool doRingo, string texto)
            {
                if (string.IsNullOrWhiteSpace(texto)) return;
                if (turnos.Count > 0 && turnos[^1].DoRingo == doRingo)
                    turnos[^1].Texto.Append("\n\n").Append(texto);
                else
                    turnos.Add((doRingo, new StringBuilder(texto)));
            }

            foreach (var msg in historico)
                Adicionar(msg.EhIa == true, msg.EhIa == true ? SoAFala(msg.Conteudo) : msg.Conteudo);
            Adicionar(false, mensagemUsuario);

            while (turnos.Count > 0 && turnos[0].DoRingo)
                turnos.RemoveAt(0);

            return turnos.Select(t => (t.DoRingo, t.Texto.ToString())).ToList();
        }

        /// <summary>
        /// Das respostas antigas do Ringo, a IA só precisa da fala no idioma
        /// praticado: tradução, dica e correção ocupavam ~2/3 dos tokens e ainda
        /// faziam o modelo imitar o idioma das traduções antigas.
        /// </summary>
        internal static string SoAFala(string conteudo)
        {
            var secoes = FormatoResposta.Secoes(conteudo);
            return secoes.TryGetValue("english", out var fala) && fala.Length > 0 ? fala : conteudo;
        }

        internal static List<object> MontarConversa(IReadOnlyList<Mensagem> historico, string mensagemUsuario) =>
            MontarTurnos(historico, mensagemUsuario)
                .Select(t => (object)new
                {
                    role = t.DoRingo ? "model" : "user",
                    parts = new[] { new { text = t.Texto } },
                })
                .ToList();

        private static string ExtrairTexto(JsonElement json)
        {
            if (!json.TryGetProperty("candidates", out var candidatos) ||
                candidatos.ValueKind != JsonValueKind.Array ||
                candidatos.GetArrayLength() == 0)
                return "";

            var candidato = candidatos[0];
            if (!candidato.TryGetProperty("content", out var conteudo) ||
                !conteudo.TryGetProperty("parts", out var partes) ||
                partes.ValueKind != JsonValueKind.Array)
                return "";

            var sb = new StringBuilder();
            foreach (var parte in partes.EnumerateArray())
            {
                if (parte.TryGetProperty("text", out var texto))
                    sb.Append(texto.GetString());
            }
            return sb.ToString();
        }
    }
}
