namespace Ringolingo.Models
{
    /// <summary>
    /// Um dia em que a pessoa bateu a meta diária. A sequência (a "chama") é
    /// a quantidade de dias seguidos aqui, terminando hoje ou ontem.
    /// </summary>
    public class DiaPraticado
    {
        public int Id { get; set; }
        public int UsuarioId { get; set; }
        /// <summary>O dia (00:00, horário de Brasília).</summary>
        public DateTime Data { get; set; }
        public DateTime CriadoEm { get; set; }
    }
}
