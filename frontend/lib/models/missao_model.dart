class MissaoModel {
  final int id;
  final String titulo;
  final String descricao;
  final int xpRecompensa;
  final int meta;
  int progressoAtual;
  bool concluida;

  MissaoModel({
    required this.id,
    required this.titulo,
    required this.descricao,
    required this.xpRecompensa,
    required this.meta,
    this.progressoAtual = 0,
    this.concluida = false,
  });

  double get progresso => (progressoAtual / meta).clamp(0.0, 1.0);

  factory MissaoModel.fromJson(Map<String, dynamic> json) {
    final nome = json['nome'] as String? ?? '';
    // Servidor antigo não mandava a meta: cai no valor de cada missão.
    final meta = json['quantidadeNecessaria'] as int? ??
        switch (nome) {
          'Tagarela' => 10,
          'Explorador' => 2,
          _ => 5,
        };

    return MissaoModel(
      id: json['id'] as int,
      titulo: nome,
      descricao: json['descricao'] as String? ?? '',
      xpRecompensa: json['xpRecompensa'] as int? ?? 0,
      meta: meta,
      progressoAtual: json['progresso'] as int? ?? 0,
      concluida: json['concluida'] as bool? ?? false,
    );
  }
}