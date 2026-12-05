import 'dart:math' as math;

import 'package:flutter/material.dart';

/// O material do elo, que muda nos marcos da corrente (dias seguidos).
enum MaterialElo {
  apagado(Color(0xFFB4BCC8), Color(0xFFDCE1E8)),
  azul(Color(0xFF3F7FE8), Color(0xFF9CC2FF)),
  bronze(Color(0xFFB0662B), Color(0xFFF0B27A)),
  prata(Color(0xFF7D8896), Color(0xFFE6EBF1)),
  ouro(Color(0xFFD99A00), Color(0xFFFFE07A)),
  cristal(Color(0xFF2BB3CF), Color(0xFFCFF7FF));

  /// Cor principal (o anel) e o brilho (o reflexo por cima).
  final Color cor;
  final Color brilho;
  const MaterialElo(this.cor, this.brilho);

  /// Bronze aos 7 dias, prata aos 30, ouro aos 100 e cristal aos 365.
  static MaterialElo para(int dias) => dias <= 0
      ? apagado
      : dias >= 365
      ? cristal
      : dias >= 100
      ? ouro
      : dias >= 30
      ? prata
      : dias >= 7
      ? bronze
      : azul;
}

/// O símbolo da sequência do RingoLingo: dois anéis entrelaçados (um elo de
/// corrente). "Ringo" vem de *ring*, anel, como o anel em volta do Ringo.
class Elo extends StatelessWidget {
  final MaterialElo material;
  final double tamanho;

  const Elo({super.key, required this.material, this.tamanho = 28});

  /// O elo de quem tem [dias] seguidos.
  factory Elo.dias(int dias, {Key? key, double tamanho = 28}) =>
      Elo(key: key, material: MaterialElo.para(dias), tamanho: tamanho);

  @override
  Widget build(BuildContext context) => SizedBox(
    width: tamanho,
    height: tamanho,
    child: CustomPaint(painter: _PintorElo(material)),
  );
}

class _PintorElo extends CustomPainter {
  final MaterialElo material;
  _PintorElo(this.material);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final espessura = s * 0.13;
    final raio = s * 0.25;
    final centroE = Offset(
      size.width / 2 - raio * 0.62,
      size.height / 2 + s * 0.05,
    );
    final centroD = Offset(
      size.width / 2 + raio * 0.62,
      size.height / 2 - s * 0.05,
    );

    Paint anel(Color cor, double largura) => Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.stroke
      ..strokeWidth = largura
      ..strokeCap = StrokeCap.round
      ..color = cor;

    final principal = anel(material.cor, espessura);
    final brilho = anel(material.brilho, espessura * 0.35);

    // Anel da esquerda inteiro, depois o da direita; por fim, um pedaço do da
    // esquerda por cima do da direita: os dois ficam entrelaçados.
    canvas.drawCircle(centroE, raio, principal);
    canvas.drawArc(
      Rect.fromCircle(center: centroE, radius: raio),
      math.pi * 0.95,
      math.pi * 0.55,
      false,
      brilho,
    );
    canvas.drawCircle(centroD, raio, principal);
    canvas.drawArc(
      Rect.fromCircle(center: centroD, radius: raio),
      math.pi * 0.95,
      math.pi * 0.55,
      false,
      brilho,
    );
    canvas.drawArc(
      Rect.fromCircle(center: centroE, radius: raio),
      -math.pi * 0.42,
      math.pi * 0.42,
      false,
      principal,
    );
  }

  @override
  bool shouldRepaint(_PintorElo antigo) => antigo.material != material;
}
