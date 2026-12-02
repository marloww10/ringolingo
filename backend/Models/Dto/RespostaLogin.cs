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
        /// <summary>true = o app precisa mostrar os Termos/Política para a pessoa aceitar.</summary>
        public bool TermosPendentes { get; set; }

    }
}
