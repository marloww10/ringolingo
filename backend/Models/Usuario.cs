using Ringolingo.Service;
namespace Ringolingo.Models
{

    public class Usuario
    {
        public int Id { get; set; }
        public string SupabaseId { get; set; } = null;
        public string Nome { get; set; } = null!;    
        public string Email { get; set; } = null!;
        public byte[] SenhaSalt { get; set; } = null!;
        public byte[] SenhaHash { get; set; } = null!;
        public int XpDoNivel { get; set; } = 0;
        public int XpTotal { get; set; } = 0;
        public int Nivel { get; set; } = 1;
        public bool Premium { get; set; } = false;
        public bool Ativo { get; set; } = true;
        public string FotoUrl { get; set; } = string.Empty;
        /// <summary>Código aleatório para adicionar como amigo (gerado na primeira vez que é pedido).</summary>
        public string? CodigoAmigo { get; set; }
        /// <summary>Quando e qual versão dos Termos/Política a pessoa aceitou (prova do consentimento, LGPD).</summary>
        public DateTime? TermosAceitosEm { get; set; }
        public string? VersaoTermos { get; set; }

        // Sequência de dias: meta diária em pontos (3, 5 ou 10) e o maior número de dias seguidos.
        public int MetaDiaria { get; set; } = 5;
        public int RecordeSequencia { get; set; } = 0;
        // Idioma praticado com os Ringos (en/es/fr) e idioma do app (pt/es/fr).
        public string IdiomaAprendizado { get; set; } = Idiomas.PadraoAprendizado;
        public string IdiomaNativo { get; set; } = Idiomas.PadraoNativo;

        public DateTime TokenCriacao { get; set; } = Horario.Agora;

        public ICollection<Mensagem> Mensagens { get; set; } = new List<Mensagem>();
        public ICollection<Sessao> Sessoes { get; set; } = new List<Sessao>();
        public ICollection<ConquistaUsuario> Conquistas { get; set; } = new List<ConquistaUsuario>();
        public ICollection<HistoricoXp> HistoricoXp { get; set; } = new List<HistoricoXp>();
    }
}
