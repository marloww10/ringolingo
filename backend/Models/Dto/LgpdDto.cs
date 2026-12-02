namespace Ringolingo.Models.Dto
{
    /// <summary>Aceite dos Termos de Uso e da Política de Privacidade.</summary>
    public class AceitarTermosDto
    {
        public bool Tem13AnosOuMais { get; set; }
    }

    /// <summary>Correção do nome (direito de correção, LGPD).</summary>
    public class AtualizarNomeDto
    {
        public string? Nome { get; set; }
    }
}
