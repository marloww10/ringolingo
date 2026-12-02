namespace Ringolingo.Models.Dto
{
    /// <summary>Começar (ou continuar) uma cena.</summary>
    public class IniciarCenaDto
    {
        public string? NomePersona { get; set; }
        public string? CenaId { get; set; }
        /// <summary>true = descarta a tentativa em andamento e começa de novo.</summary>
        public bool Recomecar { get; set; }
    }

    /// <summary>Mensagem do aluno dentro de uma cena.</summary>
    public class EnviarCenaDto
    {
        public int SessaoId { get; set; }
        public string? Conteudo { get; set; }
    }
}
