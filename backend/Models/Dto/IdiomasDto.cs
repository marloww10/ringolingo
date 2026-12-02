namespace Ringolingo.Models.Dto
{
    public class IdiomasDto
    {
        /// <summary>Idioma praticado com os Ringos: en, es ou fr.</summary>
        public string? Aprendizado { get; set; }

        /// <summary>Idioma do app (interface, traduções e dicas): pt, es ou fr.</summary>
        public string? Nativo { get; set; }
    }
}
