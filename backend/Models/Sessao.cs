namespace Ringolingo.Models
{
    public class Sessao
    {
        public int Id { get; set; }
        public DateTime IniciadaEm { get; set; }
        public int PersonaId { get; set; }
        public int UsuarioId { get; set; }
        // Cada idioma tem a sua própria conversa com cada Ringo.
        public string Idioma { get; set; } = Ringolingo.Service.Idiomas.PadraoAprendizado;

        // Cena (null = conversa normal com o Ringo). Cada tentativa de uma cena
        // é uma sessão própria, fora do chat normal.
        public string? CenaId { get; set; }
        /// <summary>Passos da cena já cumpridos, ex.: "1,3".</summary>
        public string PassosFeitos { get; set; } = "";
        public bool CenaConcluida { get; set; }

    }

}
