using Ringolingo.Service;
using System.Text;
using System.Text.Json;

namespace Ringolingo.Service.IAService
{
    /// <summary>Resposta do Ringo já separada em campos (vinda do JSON do Gemini).</summary>
    public record RespostaRingo(
        string English,
        string Portuguese,
        string Correction,
        string TipEnglish,
        string TipPortuguese,
        string TipoErro = "",
        int[]? PassosFeitos = null);

    /// <summary>Texto final (com rótulos) + passos da cena que o aluno já cumpriu.</summary>
    public record ResultadoIa(string Texto, int[] PassosFeitos);

    /// <summary>
    /// O Gemini agora responde em JSON (garantido pelo responseSchema), então
    /// não dependemos mais de ele escrever "English:" certinho. Para manter o
    /// histórico e o app compatíveis, o JSON é convertido para o texto com
    /// rótulos de sempre antes de ser salvo/enviado.
    /// </summary>
    public static class FormatoResposta
    {
        /// <summary>Schema enviado ao Gemini (formato da API REST).</summary>
        public static readonly object Schema = new
        {
            type = "OBJECT",
            properties = new Dictionary<string, object>
            {
                ["reply"] = new { type = "STRING", description = "Your reply in the conversation language, plain text, no labels." },
                ["translation"] = new { type = "STRING", description = "The same reply translated to the student's native language." },
                ["correction"] = new { type = "STRING", description = "Corrected version of the student's last message if it had a clear mistake; otherwise an empty string." },
                ["tip"] = new { type = "STRING", description = "A short teacher's tip in the conversation language." },
                ["tipTranslation"] = new { type = "STRING", description = "The same tip in the student's native language." },
                ["mistakeType"] = new { type = "STRING", description = "Category of the corrected mistake, or none.", @enum = TiposDeErro },
                ["stepsCompleted"] = new { type = "ARRAY", items = new { type = "INTEGER" }, description = "Numbers of the scene steps the student has done so far; empty when there is no scene." },
            },
            required = new[] { "reply", "translation", "correction", "tip", "tipTranslation", "mistakeType", "stepsCompleted" },
            propertyOrdering = new[] { "reply", "translation", "correction", "tip", "tipTranslation", "mistakeType", "stepsCompleted" },
        };

        /// <summary>Categorias de erro (usadas no resumo semanal).</summary>
        public static readonly string[] TiposDeErro =
            { "none", "tense", "article", "preposition", "agreement", "word_order", "vocabulary", "spelling", "other" };

        public static readonly object SchemaTraducao = new
        {
            type = "OBJECT",
            properties = new Dictionary<string, object>
            {
                ["traducao"] = new { type = "STRING", description = "Translation of the word, as used in the sentence, to the student's native language." },
                ["explicacao"] = new { type = "STRING", description = "One short sentence in the student's native language about its meaning or usage here." },
            },
            required = new[] { "traducao", "explicacao" },
        };

        public static string PromptTraducao(
            string palavra, string frase,
            string idiomaAprendizado = Idiomas.PadraoAprendizado,
            string idiomaNativo = Idiomas.PadraoNativo)
        {
            var alvo = Idiomas.NomeParaIa(idiomaAprendizado);
            var nativo = Idiomas.NomeParaIa(Idiomas.IdiomaDasTraducoes(idiomaAprendizado, idiomaNativo));
            return $"Translate the {alvo} word or expression \"{palavra}\" as it is used in this sentence: \"{frase}\". " +
                   $"Answer ONLY with a JSON object with the fields \"traducao\" (the {nativo} translation, 1 to 4 words) " +
                   $"and \"explicacao\" (one short sentence in {nativo} about the meaning or usage in this sentence).";
        }

        public static TraducaoPalavra LerTraducao(string saida)
        {
            try
            {
                using var doc = JsonDocument.Parse(LimparCercaMarkdown(RemoverRaciocinio(saida)));
                string Campo(string nome) =>
                    doc.RootElement.TryGetProperty(nome, out var v) && v.ValueKind == JsonValueKind.String
                        ? v.GetString()!.Trim()
                        : "";
                var traducao = Campo("traducao");
                if (traducao.Length > 0) return new TraducaoPalavra(traducao, Campo("explicacao"));
            }
            catch (JsonException) { }
            throw new InvalidOperationException("A IA não devolveu uma tradução válida.");
        }

        /// <summary>
        /// Separa um texto já no formato do Ringo (rótulo sozinho na linha, como
        /// <see cref="ParaTexto"/> gera) nas suas seções. Usado em "Minhas correções".
        /// </summary>
        public static Dictionary<string, string> Secoes(string texto)
        {
            var rotulos = new Dictionary<string, string>
            {
                ["English:"] = "english",
                ["Portuguese:"] = "portuguese",
                ["Correction:"] = "correction",
                ["Mistake:"] = "mistake",
                ["Teacher's Tip (English):"] = "tipEnglish",
                ["Dica do Professor (Português):"] = "tipPortuguese",
            };
            var secoes = new Dictionary<string, StringBuilder>();
            string? atual = null;
            foreach (var linha in texto.Replace("\r\n", "\n").Split('\n'))
            {
                if (rotulos.TryGetValue(linha.Trim(), out var chave))
                {
                    atual = chave;
                    secoes[chave] = new StringBuilder();
                }
                else if (atual != null)
                {
                    secoes[atual].AppendLine(linha);
                }
            }
            return secoes.ToDictionary(s => s.Key, s => s.Value.ToString().Trim());
        }

        /// <summary>Lê o JSON devolvido pelo Gemini. Retorna null se não for válido.</summary>
        public static RespostaRingo? DeJson(string json)
        {
            try
            {
                using var doc = JsonDocument.Parse(LimparCercaMarkdown(RemoverRaciocinio(json)));
                var raiz = doc.RootElement;
                if (raiz.ValueKind != JsonValueKind.Object) return null;

                // Aceita os nomes novos (neutros) e os antigos.
                string Campo(params string[] nomes)
                {
                    foreach (var nome in nomes)
                        if (raiz.TryGetProperty(nome, out var v) && v.ValueKind == JsonValueKind.String)
                            return NormalizarLinhas(v.GetString() ?? "");
                    return "";
                }

                var tipoErro = Campo("mistakeType").ToLowerInvariant();
                var resposta = new RespostaRingo(
                    Campo("reply", "english"),
                    Campo("translation", "portuguese"),
                    Campo("correction"),
                    Campo("tip", "tipEnglish"),
                    Campo("tipTranslation", "tipPortuguese"),
                    TiposDeErro.Contains(tipoErro) ? tipoErro : "",
                    LerPassos(raiz));

                return string.IsNullOrWhiteSpace(resposta.English) ? null : resposta;
            }
            catch (JsonException)
            {
                return null;
            }
        }

        /// <summary>Números em "stepsCompleted" (aceita também números escritos como texto).</summary>
        private static int[] LerPassos(JsonElement raiz)
        {
            if (!raiz.TryGetProperty("stepsCompleted", out var lista) || lista.ValueKind != JsonValueKind.Array)
                return [];
            var passos = new List<int>();
            foreach (var item in lista.EnumerateArray())
            {
                if (item.ValueKind == JsonValueKind.Number && item.TryGetInt32(out var n)) passos.Add(n);
                else if (item.ValueKind == JsonValueKind.String && int.TryParse(item.GetString(), out var m)) passos.Add(m);
            }
            return passos.Distinct().ToArray();
        }

        /// <summary>Monta o texto com rótulos que o app e o histórico já entendem.</summary>
        public static string ParaTexto(RespostaRingo r)
        {
            var sb = new StringBuilder();
            void Secao(string rotulo, string conteudo)
            {
                if (string.IsNullOrWhiteSpace(conteudo)) return;
                if (sb.Length > 0) sb.Append("\n\n");
                sb.Append(rotulo).Append('\n').Append(conteudo.Trim());
            }

            Secao("English:", r.English);
            Secao("Portuguese:", r.Portuguese);
            Secao("Correction:", r.Correction);
            // Categoria do erro (não aparece no app; alimenta o resumo semanal).
            if (!string.IsNullOrWhiteSpace(r.Correction) && r.TipoErro is not ("" or "none"))
                Secao("Mistake:", r.TipoErro);
            Secao("Teacher's Tip (English):", r.TipEnglish);
            Secao("Dica do Professor (Português):", r.TipPortuguese);
            return sb.ToString();
        }

        /// <summary>
        /// Converte a saída do Gemini no texto final. Se por algum motivo não
        /// vier um JSON válido, devolve o texto como veio (o app ainda sabe
        /// mostrar texto sem rótulos).
        /// </summary>
        public static ResultadoIa Processar(string saidaIa)
        {
            var resposta = DeJson(saidaIa);
            return resposta != null
                ? new ResultadoIa(ParaTexto(resposta), resposta.PassosFeitos ?? [])
                : new ResultadoIa(NormalizarLinhas(RemoverRaciocinio(saidaIa)), []);
        }

        public static string Formatar(string saidaGemini)
        {
            var resposta = DeJson(saidaGemini);
            return resposta != null ? ParaTexto(resposta) : NormalizarLinhas(RemoverRaciocinio(saidaGemini));
        }

        private static string NormalizarLinhas(string texto) =>
            texto.Replace("\\r\\n", "\n").Replace("\r\n", "\n").Replace("\\n", "\n").Trim();

        // Modelos que "pensam" (ex.: qwen3 no Ollama) podem mandar o raciocínio
        // antes da resposta, entre <think> e </think>.
        private static string RemoverRaciocinio(string texto)
        {
            var fim = texto.IndexOf("</think>", StringComparison.OrdinalIgnoreCase);
            return fim >= 0 ? texto[(fim + "</think>".Length)..] : texto;
        }

        // Às vezes o modelo embrulha o JSON em ```json ... ```.
        private static string LimparCercaMarkdown(string texto)
        {
            var t = texto.Trim();
            if (!t.StartsWith("```")) return t;
            var inicio = t.IndexOf('\n');
            var fim = t.LastIndexOf("```", StringComparison.Ordinal);
            return inicio >= 0 && fim > inicio ? t[(inicio + 1)..fim].Trim() : t;
        }
    }
}
