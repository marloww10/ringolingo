namespace Ringolingo.Models.Dto
{
    public class RespostaLogin
    {
        public int Id { get; set; }
        public string Nome { get; set; }
        public int Nivel { get; set; }
        public int XPTotal { get; set; }
        public int XpDoNivel { get; set; }
        public string Token { get; set; }
        public string? FotoUrl { get; set; }
        public string IdiomaAprendizado { get; set; } = "en";
        public string IdiomaNativo { get; set; } = "pt";

    }
}
