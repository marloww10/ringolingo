namespace Ringolingo.Models.Dto
{
    public class DenunciaDto
    {
        public string? NomePersona { get; set; }
        public string? Conteudo { get; set; }
        /// <summary>inapropriado, ofensivo, perigoso, dados_pessoais ou outro.</summary>
        public string? Motivo { get; set; }
    }

    public class AdicionarAmigoDto
    {
        public string? Codigo { get; set; }
    }
}
