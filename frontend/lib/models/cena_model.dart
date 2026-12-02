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
  });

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
  );
}
