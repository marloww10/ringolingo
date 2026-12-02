namespace Ringolingo.Models
{
    /// <summary>Amizade para o ranking entre amigos (salva nos dois sentidos).</summary>
    public class Amizade
    {
        public int Id { get; set; }
        public int UsuarioId { get; set; }
        public int AmigoId { get; set; }
        public DateTime CriadaEm { get; set; }
    }
}
