using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using Ringolingo.Models;

namespace Ringolingo.Service.IAService
{
    /// <summary>
    /// Fala com qualquer IA que use o formato de API da OpenAI
    /// (/v1/chat/completions): Groq, Ollama local, OpenRouter...
    /// Escolhido com IA__Provedor=openai (ver Program.cs). Configuração:
    ///   IA__BaseUrl        ex.: https://api.groq.com/openai/v1 ou http://localhost:11434/v1
    ///   IA__ApiKey         chave do serviço (o Ollama não precisa)
    ///   IA__Modelo         modelo principal
    ///   IA__ModeloReserva  usado quando o principal falha ou estoura a cota (opcional)
    /// </summary>
    public class OpenAiCompativelService : IApiService
    {
        private readonly HttpClient _httpClient;
        private readonly IConfiguration _configuration;

        public OpenAiCompativelService(HttpClient httpClient, IConfiguration configuration)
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
            var (baseUrl, apiKey, modelo, reserva) = LerConfiguracao();

            var mensagens = new List<object>
            {
                new { role = "system", content = ApiService.MontarInstrucoes(persona, nivelUsuario, nomeUsuario, idiomaAprendizado, idiomaNativo, objetivoCena) },
            };
            mensagens.AddRange(ApiService.MontarTurnos(historico, mensagemUsuario)
                .Select(t => (object)new { role = t.DoRingo ? "assistant" : "user", content = t.Texto }));

            var saida = await Tentativas.ExecutarAsync(
                Tentativas.Modelos(modelo, reserva),
                m => ChamarModeloAsync(baseUrl, apiKey, m, mensagens, 0.7));
            return FormatoResposta.Processar(saida);
        }

        public async Task<TraducaoPalavra> TraduzirPalavra(
            string palavra, string frase, string idiomaAprendizado, string idiomaNativo)
        {
            var (baseUrl, apiKey, modelo, reserva) = LerConfiguracao();
            var mensagens = new List<object>
            {
                new { role = "user", content = FormatoResposta.PromptTraducao(palavra, frase, idiomaAprendizado, idiomaNativo) },
            };
            var saida = await Tentativas.ExecutarAsync(
                Tentativas.Modelos(modelo, reserva),
                m => ChamarModeloAsync(baseUrl, apiKey, m, mensagens, 0.2));
            return FormatoResposta.LerTraducao(saida);
        }

        private (string BaseUrl, string? ApiKey, string Modelo, string? Reserva) LerConfiguracao()
        {
            var baseUrl = _configuration["IA:BaseUrl"]?.TrimEnd('/');
            if (string.IsNullOrWhiteSpace(baseUrl))
                throw new InvalidOperationException("IA:BaseUrl não configurada (variável IA__BaseUrl).");
            var modelo = _configuration["IA:Modelo"];
            if (string.IsNullOrWhiteSpace(modelo))
                throw new InvalidOperationException("IA:Modelo não configurado (variável IA__Modelo).");
            return (baseUrl, _configuration["IA:ApiKey"], modelo, _configuration["IA:ModeloReserva"]);
        }

        private async Task<string> ChamarModeloAsync(
            string baseUrl, string? apiKey, string modelo, List<object> mensagens, double temperatura)
        {
            var corpo = new Dictionary<string, object>
            {
                ["model"] = modelo,
                ["messages"] = mensagens,
                ["temperature"] = temperatura,
                // Força a resposta a ser um JSON (o prompt descreve os campos).
                ["response_format"] = new { type = "json_object" },
            };
            AjustarParaModelo(corpo, baseUrl, modelo);

            using var request = new HttpRequestMessage(HttpMethod.Post, $"{baseUrl}/chat/completions")
            {
                Content = JsonContent.Create(corpo),
            };
            if (!string.IsNullOrWhiteSpace(apiKey))
                request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", apiKey);

            using var response = await _httpClient.SendAsync(request);
            if (!response.IsSuccessStatusCode)
            {
                var detalhe = await response.Content.ReadAsStringAsync();
                Console.WriteLine($"[erro] IA {(int)response.StatusCode} ({modelo}): {detalhe}");
                throw new HttpRequestException(
                    $"IA respondeu {(int)response.StatusCode} ({response.StatusCode})",
                    null,
                    response.StatusCode);
            }

            var json = await response.Content.ReadFromJsonAsync<JsonElement>();
            var saida = ExtrairTexto(json);
            if (string.IsNullOrWhiteSpace(saida))
                throw new InvalidOperationException($"A IA ({modelo}) devolveu uma resposta vazia.");

            return saida;
        }

        /// <summary>
        /// Modelos que "pensam" antes de responder: pede pouco raciocínio (mais
        /// rápido) e que ele não venha misturado na resposta.
        /// </summary>
        internal static void AjustarParaModelo(Dictionary<string, object> corpo, string baseUrl, string modelo)
        {
            var ehGroq = baseUrl.Contains("groq.com", StringComparison.OrdinalIgnoreCase);
            if (modelo.Contains("gpt-oss", StringComparison.OrdinalIgnoreCase))
                corpo["reasoning_effort"] = "low";
            else if (ehGroq && modelo.Contains("qwen", StringComparison.OrdinalIgnoreCase))
                corpo["reasoning_format"] = "hidden";
        }

        private static string ExtrairTexto(JsonElement json)
        {
            if (!json.TryGetProperty("choices", out var escolhas) ||
                escolhas.ValueKind != JsonValueKind.Array ||
                escolhas.GetArrayLength() == 0)
                return "";

            return escolhas[0].TryGetProperty("message", out var msg) &&
                   msg.TryGetProperty("content", out var conteudo) &&
                   conteudo.ValueKind == JsonValueKind.String
                ? conteudo.GetString() ?? ""
                : "";
        }
    }
}
