/// Um dia da última semana no card da corrente.
class DiaDaSemana {
  final DateTime dia;
  final bool feito;
  final bool hoje;

  const DiaDaSemana(this.dia, this.feito, this.hoje);
}

/// A corrente (sequência de dias), vinda de GET /Usuario/Sequencia.
///
/// A corrente só ganha um elo no dia em que a meta diária é batida:
/// cada mensagem vale 1 ponto e cada cena concluída vale 5.
class SequenciaModel {
  final int atual;
  final int recorde;
  final int meta;
  final int pontosHoje;
  final bool feitaHoje;
  final bool emRisco;
  final int segundosAteMeiaNoite;
  final List<DiaDaSemana> semana;

  const SequenciaModel({
    required this.atual,
    required this.recorde,
    required this.meta,
    required this.pontosHoje,
    required this.feitaHoje,
    required this.emRisco,
    required this.segundosAteMeiaNoite,
    required this.semana,
  });

  /// Metas que a pessoa pode escolher: leve, normal e puxada.
  static const metaLeve = 3, metaNormal = 5, metaPuxada = 10;

  double get progressoHoje => meta <= 0 ? 0 : (pontosHoje / meta).clamp(0, 1);

  factory SequenciaModel.fromJson(Map<String, dynamic> j) {
    int inteiro(String c) => (j[c] as num?)?.toInt() ?? 0;
    return SequenciaModel(
      atual: inteiro('atual'),
      recorde: inteiro('recorde'),
      meta: inteiro('meta') == 0 ? metaNormal : inteiro('meta'),
      pontosHoje: inteiro('pontosHoje'),
      feitaHoje: j['feitaHoje'] == true,
      emRisco: j['emRisco'] == true,
      segundosAteMeiaNoite: inteiro('segundosAteMeiaNoite'),
      semana: (j['semana'] as List? ?? const [])
          .whereType<Map>()
          .map(
            (d) => DiaDaSemana(
              DateTime.tryParse(d['dia']?.toString() ?? '') ?? DateTime.now(),
              d['feito'] == true,
              d['hoje'] == true,
            ),
          )
          .toList(),
    );
  }
}
