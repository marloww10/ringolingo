namespace Ringolingo.Models
{
    /// <summary>Resposta do Ringo denunciada por um usuário (para revisão).</summary>
    public class Denuncia
    {
        public int Id { get; set; }
        public int UsuarioId { get; set; }
        public string PersonaNome { get; set; } = "";
        public string Conteudo { get; set; } = "";
        public string Motivo { get; set; } = "";
        public DateTime CriadaEm { get; set; }
    }
}
