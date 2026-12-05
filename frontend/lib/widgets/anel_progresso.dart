import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Um anel em volta de [child] que enche (no sentido do relógio, a partir do
/// topo) até [valor], de 0 a 1, com uma animação suave quando o valor muda.
///
/// É o "ring" do RingoLingo: aparece em volta do Ringo da cena do dia (meta
/// diária) e da foto no topo da home (nível).
class AnelProgresso extends StatelessWidget {
  final double valor;
  final Color cor;
  final Color? fundo;
  final double espessura;

  /// Espaço entre o anel e o [child].
  final double folga;
  final Widget child;

  const AnelProgresso({
    super.key,
    required this.valor,
    required this.cor,
    required this.child,
    this.fundo,
    this.espessura = 6,
    this.folga = 3,
  });

  @override
  Widget build(BuildContext context) {
    final parado = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return TweenAnimationBuilder<double>(
      tween: Tween(end: valor.clamp(0.0, 1.0)),
      duration: parado ? Duration.zero : const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (context, v, filho) => CustomPaint(
        painter: _PintorAnel(
          valor: v,
          cor: cor,
          fundo: fundo ?? Colors.grey.withValues(alpha: 0.22),
          espessura: espessura,
        ),
        child: Padding(
          padding: EdgeInsets.all(espessura + folga),
          child: filho,
        ),
      ),
      child: child,
    );
  }
}

class _PintorAnel extends CustomPainter {
  final double valor;
  final Color cor;
  final Color fundo;
  final double espessura;

  _PintorAnel({
    required this.valor,
    required this.cor,
    required this.fundo,
    required this.espessura,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final centro = size.center(Offset.zero);
    final raio = size.shortestSide / 2 - espessura / 2;
    final pincel = Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.stroke
      ..strokeWidth = espessura
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(centro, raio, pincel..color = fundo);
    if (valor <= 0) return;
    canvas.drawArc(
      Rect.fromCircle(center: centro, radius: raio),
      -math.pi / 2,
      2 * math.pi * valor,
      false,
      pincel..color = cor,
    );
  }

  @override
  bool shouldRepaint(_PintorAnel a) =>
      a.valor != valor ||
      a.cor != cor ||
      a.fundo != fundo ||
      a.espessura != espessura;
}
