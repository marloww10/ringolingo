namespace Ringolingo.Service.IAService
{
    /// <summary>
    /// Tenta o modelo principal, de novo após 1s (picos de demanda passam
    /// rápido) e depois o de reserva. Usado por todos os serviços de IA.
    /// </summary>
    internal static class Tentativas
    {
        public static List<string> Modelos(string principal, string? reserva)
        {
            var modelos = new List<string> { principal, principal };
            if (!string.IsNullOrWhiteSpace(reserva) &&
                !string.Equals(reserva, principal, StringComparison.OrdinalIgnoreCase))
                modelos.Add(reserva);
            return modelos;
        }

        public static async Task<string> ExecutarAsync(
            IReadOnlyList<string> modelos, Func<string, Task<string>> chamar)
        {
            HttpRequestException? ultimoErro = null;
            for (var i = 0; i < modelos.Count; i++)
            {
                if (i > 0 && modelos[i] == modelos[i - 1])
                    await Task.Delay(TimeSpan.FromSeconds(1));
                try
                {
                    return await chamar(modelos[i]);
                }
                catch (HttpRequestException ex) when (PodeTentarDeNovo(ex.StatusCode))
                {
                    ultimoErro = ex;
                    // 429 (cota do modelo) não melhora repetindo o mesmo modelo.
                    if (ex.StatusCode == System.Net.HttpStatusCode.TooManyRequests &&
                        i + 1 < modelos.Count && modelos[i + 1] == modelos[i])
                        i++;
                }
            }
            throw ultimoErro!;
        }

        private static bool PodeTentarDeNovo(System.Net.HttpStatusCode? status) =>
            status is System.Net.HttpStatusCode.ServiceUnavailable
                or System.Net.HttpStatusCode.InternalServerError
                or System.Net.HttpStatusCode.BadGateway
                or System.Net.HttpStatusCode.TooManyRequests;
    }

    /// <summary>Tradução de uma palavra no contexto da frase.</summary>
    public record TraducaoPalavra(string Traducao, string Explicacao);
}
