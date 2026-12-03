/// Uma cena (situação curta com passos) com o estado dela para o usuário.
/// Título, passos e dicas ficam nas traduções do app, pela [id].
class CenaModel {
  final String id;
  final String nomePersona;

  /// 'facil' ou 'medio'.
  final String dificuldade;
  final int passos;
  final int xp;
  final int nivelNecessario;
  final bool bloqueada;
  final bool concluidaHoje;

  /// Começou e ainda não terminou: ao abrir, pergunta se continua.
  final bool emAndamento;

  /// Quantas vezes já foi concluída (no idioma praticado), em qualquer dia.
  final int vezesConcluida;

  /// Melhor nota: 3 estrelas sem correções, 2 com até 2, 1 com mais; 0 = nunca concluída.
  final int estrelas;

  const CenaModel({
    required this.id,
    required this.nomePersona,
    required this.dificuldade,
    required this.passos,
    required this.xp,
    this.nivelNecessario = 0,
    this.bloqueada = false,
    this.concluidaHoje = false,
    this.emAndamento = false,
    this.vezesConcluida = 0,
    this.estrelas = 0,
  });

  /// Identifica a cena: o mesmo id pode existir em Ringos diferentes.
  String get chave => '$nomePersona:$id';

  factory CenaModel.fromJson(Map<String, dynamic> json) => CenaModel(
    id: json['id']?.toString() ?? '',
    nomePersona: json['nomePersona']?.toString() ?? '',
    dificuldade: json['dificuldade']?.toString() ?? 'facil',
    passos: json['passos'] as int? ?? 3,
    xp: json['xp'] as int? ?? 0,
    nivelNecessario: json['nivelNecessario'] as int? ?? 0,
    bloqueada: json['bloqueada'] == true,
    concluidaHoje: json['concluidaHoje'] == true,
    emAndamento: json['emAndamento'] == true,
    vezesConcluida: json['vezesConcluida'] as int? ?? 0,
    estrelas: json['estrelas'] as int? ?? 0,
  );
}
