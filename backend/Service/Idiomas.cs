namespace Ringolingo.Service
{
    /// <summary>
    /// Idiomas do app. "Aprendizado" = idioma praticado com os Ringos;
    /// "nativo" = idioma do app (interface, traduções e dicas).
    /// </summary>
    public static class Idiomas
    {
        public const string PadraoAprendizado = "en";
        public const string PadraoNativo = "pt";

        public static readonly IReadOnlySet<string> Aprendizado = new HashSet<string> { "en", "es", "fr" };
        public static readonly IReadOnlySet<string> Nativos = new HashSet<string> { "pt", "es", "fr" };

        /// <summary>Nome em inglês (os prompts da IA são em inglês).</summary>
        public static string NomeParaIa(string codigo) => codigo switch
        {
            "en" => "English",
            "es" => "Spanish",
            "fr" => "French",
            "pt" => "Brazilian Portuguese",
            _ => "English",
        };

        /// <summary>
        /// Valida a combinação. Pode usar o app no mesmo idioma que pratica
        /// (ex.: app em francês aprendendo francês, para imersão).
        /// </summary>
        public static bool CombinacaoValida(string? aprendizado, string? nativo) =>
            aprendizado != null && nativo != null &&
            Aprendizado.Contains(aprendizado) && Nativos.Contains(nativo);

        /// <summary>
        /// Idioma das traduções e dicas: o do app — a não ser que seja o mesmo
        /// idioma praticado (traduzir francês para francês não ajuda). Nesse
        /// caso, português, o idioma de quem usa o RingoLingo.
        /// </summary>
        public static string IdiomaDasTraducoes(string aprendizado, string nativo) =>
            aprendizado == nativo ? PadraoNativo : nativo;
    }
}
