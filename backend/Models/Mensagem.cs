using System.Text.Json.Serialization;

namespace Ringolingo.Models
{
    public class Mensagem
    {
        public int Id { get; set; }
        public string Conteudo { get; set; } = null!;
        public DateTime EnviadaEm { get; set; }

        public int SessaoId {get; set;}
        public int UsuarioId { get; set; }
        public int PersonaId {get; set;}

        // true = resposta do Ringo (IA), false = mensagem do usuário.
        // Antes as duas eram salvas iguais (mesmo UsuarioId) e não dava para
        // saber quem tinha enviado. Nullable só para não quebrar linhas antigas.
        public bool? EhIa { get; set; }
        [JsonIgnore]
        public Usuario Usuario { get; set; } = null!;
        [JsonIgnore]
        public Persona persona {get; set;} = null!;

    }

}
