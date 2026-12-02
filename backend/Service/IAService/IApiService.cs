using Ringolingo.Models;

namespace Ringolingo.Service.IAService
{
    public interface IApiService
    {
        /// <summary>
        /// Gera a resposta do Ringo. O histórico deve vir em ordem cronológica
        /// (sem a mensagem atual). Devolve o texto já no formato com rótulos
        /// (English: / Portuguese: / Correction: / Teacher's Tip...). Os rótulos
        /// têm esses nomes por histórico: "English" = idioma praticado e
        /// "Portuguese" = idioma nativo do aluno, seja qual for.
        /// </summary>
        Task<ResultadoIa> GerarResposta(
            Persona persona,
            IReadOnlyList<Mensagem> historico,
            string mensagemUsuario,
            int nivelUsuario,
            string? nomeUsuario,
            string idiomaAprendizado,
            string idiomaNativo,
            string? objetivoCena = null);

        /// <summary>Traduz uma palavra (ou expressão curta) como usada na frase.</summary>
        Task<TraducaoPalavra> TraduzirPalavra(string palavra, string frase, string idiomaAprendizado, string idiomaNativo);
    }
}
