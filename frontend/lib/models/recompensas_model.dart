/// Uma missão concluída ou conquista desbloqueada numa mensagem.
/// [nome] é a chave de tradução (ex.: "Conversador", "Primeiros passos").
class RecompensaItem {
  final String nome;
  final int xp;

  const RecompensaItem(this.nome, this.xp);

  factory RecompensaItem.fromJson(Map<String, dynamic> json) => RecompensaItem(
    json['nome']?.toString() ?? '',
    (json['xp'] as num?)?.toInt() ?? 0,
  );
}

/// O que uma mensagem trouxe de novo, vindo do servidor em `recompensas`.
class Recompensas {
  final int xpGanho;
  final int nivelAnterior;
  final int nivel;
  final int xpTotal;
  final int xpDoNivel;
  final int xpNecessario;
  final List<RecompensaItem> missoes;
  final List<RecompensaItem> conquistas;
  final bool primeiraDoDia;
  final int sequencia;

  const Recompensas({
    required this.xpGanho,
    required this.nivelAnterior,
    required this.nivel,
    required this.xpTotal,
    required this.xpDoNivel,
    required this.xpNecessario,
    required this.missoes,
    required this.conquistas,
    required this.primeiraDoDia,
    required this.sequencia,
  });

  bool get subiuDeNivel => nivel > nivelAnterior;

  /// Null se o servidor (versão antiga) não mandou nada.
  static Recompensas? deResposta(Map<String, dynamic>? dados) {
    final r = dados?['recompensas'];
    if (r is! Map) return null;
    final json = Map<String, dynamic>.from(r);
    int inteiro(String chave) => (json[chave] as num?)?.toInt() ?? 0;
    List<RecompensaItem> itens(String chave) =>
        (json[chave] as List? ?? const [])
            .whereType<Map>()
            .map((m) => RecompensaItem.fromJson(Map<String, dynamic>.from(m)))
            .where((i) => i.nome.isNotEmpty)
            .toList();
    return Recompensas(
      xpGanho: inteiro('xpGanho'),
      nivelAnterior: inteiro('nivelAnterior'),
      nivel: inteiro('nivel'),
      xpTotal: inteiro('xpTotal'),
      xpDoNivel: inteiro('xpDoNivel'),
      xpNecessario: inteiro('xpNecessario'),
      missoes: itens('missoes'),
      conquistas: itens('conquistas'),
      primeiraDoDia: json['primeiraDoDia'] == true,
      sequencia: inteiro('sequencia'),
    );
  }
}
