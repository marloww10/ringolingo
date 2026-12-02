part of 'ringo_animado.dart';

// Cores do Ringo (as mesmas das imagens originais).
const _corMiolo = Color(0xFF4DA3FF);
const _corAnel = Color(0xFF5898FF);
const _corPe = Color(0xFF3B4CC5);
const _corBochecha = Color(0xFF7182CC);
const _corLingua = Color(0xFFE8607A);
const _corOuro = Color(0xFFFFC233);
const _corCoracao = Color(0xFFFF5DB1);
const _corSombra = Color(0xFF0B1A33);

/// Desenha o Ringo na pose atual do motor. Repinta a cada quadro (o
/// [quadro] muda), sem reconstruir widgets.
class _PintorRingo extends CustomPainter {
  final ValueNotifier<int> quadro;
  final _MotorRingo motor;
  final RingoDados dados;
  final String persona;
  final Map<String, ui.Image> imagens;
  final bool compacto;
  final bool detalhes;

  _PintorRingo({
    required this.quadro,
    required this.motor,
    required this.dados,
    required this.persona,
    required this.imagens,
    required this.compacto,
    required this.detalhes,
  }) : super(repaint: quadro);

  /// Área do desenho, em pixels da imagem original.
  Rect get _vista {
    final c = dados.centro;
    return compacto
        ? Rect.fromLTWH(c.dx - 290, c.dy - 290, 580, 640)
        : Rect.fromLTWH(c.dx - 430, c.dy - 480, 860, 860);
  }

  static final _cheio = Paint()..isAntiAlias = true;
  static Paint _traco(double largura, Color cor) => Paint()
    ..isAntiAlias = true
    ..style = PaintingStyle.stroke
    ..strokeWidth = largura
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..color = cor;

  @override
  void paint(Canvas canvas, Size size) {
    final vista = _vista;
    final escala = size.height / vista.height;
    canvas.save();
    canvas.scale(escala);
    canvas.translate(-vista.left, -vista.top);

    final p = motor.pose;
    final c = dados.centro;
    final cx = c.dx, cy = c.dy;
    final base = cy + 253;

    // Sombra no chão.
    final noAr = _clamp(-p.y / 180);
    if (detalhes) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(cx, dados.pes[0].dy + 66),
          width: 2 * 205 * (1 - 0.45 * noAr),
          height: 36,
        ),
        _cheio..color = _corSombra.withValues(alpha: 0.13 * (1 - 0.6 * noAr)),
      );
    }

    canvas.save();
    canvas.translate(0, p.y);

    // Corpo (inclina e "amassa" a partir de baixo).
    canvas.save();
    canvas.translate(cx, base);
    canvas.rotate(p.tilt * math.pi / 180);
    canvas.scale(p.sx, p.sy);
    canvas.translate(-cx, -base);
    _corpo(canvas, p);
    canvas.restore();

    // Pés / mãozinhas (por cima do corpo, como no desenho original).
    _pes(canvas, p);
    canvas.restore();

    if (!compacto) _efeitos(canvas);
    canvas.restore();
  }

  void _corpo(Canvas canvas, _Pose p) {
    final c = dados.centro;
    canvas.drawCircle(c, 253, _cheio..color = _corAnel);
    canvas.drawCircle(c, 225, _cheio..color = _corMiolo);

    // Bochechas coradas quando fica feliz (o Boyfriend já é corado).
    if (detalhes && persona != 'Boyfriend' && p.bochecha > 0.01) {
      final cor = _corBochecha.withValues(alpha: 0.55 * p.bochecha);
      canvas.drawCircle(c + const Offset(-162, 57), 29, _cheio..color = cor);
      canvas.drawCircle(c + const Offset(168, 55), 29, _cheio..color = cor);
    }

    _olhos(canvas, p);
    _boca(canvas, p);

    final acessorio = dados.acessorio;
    if (acessorio != null) _camada(canvas, acessorio);

    _sobrancelhas(canvas, p);
  }

  void _camada(Canvas canvas, RingoCamada camada, {double opacidade = 1}) {
    final img = imagens[camada.asset];
    if (img == null || opacidade <= 0) return;
    canvas.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
      Rect.fromLTWH(camada.x, camada.y, camada.largura, camada.altura),
      Paint()
        ..filterQuality = FilterQuality.medium
        ..color = Colors.black.withValues(alpha: opacidade),
    );
  }

  void _olhos(Canvas canvas, _Pose p) {
    final cobre = motor.cobre;
    final abertos = 1 - p.feliz;
    for (final o in dados.olhos) {
      if (abertos > 0.01) {
        final camada = abertos < 0.99;
        if (camada) {
          canvas.saveLayer(
            Rect.fromCircle(center: o, radius: 60),
            Paint()..color = Colors.black.withValues(alpha: abertos),
          );
        }
        canvas.save();
        canvas.clipPath(
          Path()..addOval(Rect.fromCircle(center: o, radius: 50)),
        );
        canvas.drawCircle(o, 50, _cheio..color = Colors.white);
        final pupila = o + Offset(p.px, p.py + 0.5);
        canvas.drawOval(
          Rect.fromCenter(center: pupila, width: 41, height: 51),
          _cheio..color = Colors.black,
        );
        if (detalhes) {
          canvas.drawCircle(
            pupila + const Offset(8, -10.5),
            6.5,
            _cheio..color = Colors.white,
          );
        }
        if (cobre > 0.001) {
          canvas.drawRect(
            Rect.fromLTWH(o.dx - 55, o.dy - 55, 110, 110 * cobre),
            _cheio..color = _corMiolo,
          );
        }
        canvas.restore();
        final fechado = _suave(_janela(cobre, 0.82, 0.98));
        if (fechado > 0.01) {
          canvas.drawPath(
            Path()
              ..moveTo(o.dx - 38, o.dy + 2)
              ..quadraticBezierTo(o.dx, o.dy + 22, o.dx + 38, o.dy + 2),
            _traco(11, Colors.black.withValues(alpha: fechado)),
          );
        }
        if (camada) canvas.restore();
      }
      if (p.feliz > 0.01) {
        canvas.drawPath(
          Path()
            ..moveTo(o.dx - 36, o.dy + 14)
            ..quadraticBezierTo(o.dx, o.dy - 36, o.dx + 36, o.dy + 14),
          _traco(11, Colors.black.withValues(alpha: _clamp(p.feliz))),
        );
      }
    }
  }

  void _boca(Canvas canvas, _Pose p) {
    final d = dados.deslocamento;
    final reta = dados.bocaReta;
    final p0 = reta
        ? const Offset(180, 353.5)
        : Offset(186.5 + d.dx, 325 + d.dy);
    final p3 = reta ? const Offset(333, 353.5) : Offset(324 + d.dx, 321 + d.dy);
    final c1x = reta ? 200.0 : 195 + d.dx;
    final c2x = reta ? 313.0 : 318 + d.dx;
    final largura = reta ? 12.0 : 10.5;
    final baseK = reta ? 0.0 : 69.0;
    final meio = Offset((p0.dx + p3.dx) / 2, (p0.dy + p3.dy) / 2);

    final k = baseK * p.sorriso + 60 * p.extra;
    final bot = k + 58 * p.abre;
    final top = k * (1 - 0.9 * p.abre) - 6 * p.abre;
    final visivel = _clamp(1 - p.onda - p.o);

    // Lábios da Girlfriend: acompanham a parte de baixo da boca.
    final labios = dados.labios;
    if (labios != null && visivel > 0.01) {
      canvas.save();
      canvas.translate(0, (bot - baseK) * 0.72);
      _camada(canvas, labios, opacidade: visivel);
      canvas.restore();
    }

    if (visivel > 0.01) {
      final preto = Colors.black.withValues(alpha: visivel);
      if (p.abre < 0.03) {
        canvas.drawPath(
          Path()
            ..moveTo(p0.dx, p0.dy)
            ..cubicTo(c1x, p0.dy + k, c2x, p3.dy + k, p3.dx, p3.dy),
          _traco(largura, preto),
        );
      } else {
        final boca = Path()
          ..moveTo(p0.dx, p0.dy)
          ..cubicTo(c1x, p0.dy + bot, c2x, p3.dy + bot, p3.dx, p3.dy)
          ..cubicTo(c2x - 12, p3.dy + top, c1x + 12, p0.dy + top, p0.dx, p0.dy)
          ..close();
        canvas.drawPath(boca, _cheio..color = preto);
        canvas.drawPath(boca, _traco(largura, preto));
        canvas.save();
        canvas.clipPath(boca);
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(meio.dx, meio.dy + bot * 0.75 - 10 * p.abre),
            width: 68 * p.abre,
            height: 34 * p.abre,
          ),
          _cheio..color = _corLingua.withValues(alpha: visivel),
        );
        canvas.restore();
      }
    }
    if (p.onda > 0.01) {
      final y = meio.dy + baseK * 0.55;
      final onda = Path()..moveTo(meio.dx - 58, y);
      for (var i = 0; i < 4; i++) {
        onda.relativeQuadraticBezierTo(
          i.isEven ? 14 : 15,
          i.isEven ? -14 : 14,
          29,
          0,
        );
      }
      canvas.drawPath(
        onda,
        _traco(largura, Colors.black.withValues(alpha: _clamp(p.onda))),
      );
    }
    if (p.o > 0.01) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(meio.dx, meio.dy + baseK * 0.6),
          width: 32,
          height: 40 * p.o,
        ),
        _cheio..color = Colors.black.withValues(alpha: _clamp(p.o * 1.5)),
      );
    }
  }

  void _sobrancelhas(Canvas canvas, _Pose p) {
    final visivel = _suave(_janela(math.max(p.sobE, p.sobD), 0.05, 0.3));
    if (visivel < 0.01) return;
    final alt = persona == 'Entrevistador' ? 92.0 : 72.0;
    for (var i = 0; i < 2; i++) {
      final o = dados.olhos[i];
      final v = i == 0 ? p.sobE : p.sobD;
      final y = o.dy - alt - 14 * v;
      final incl = (i == 0 ? -1 : 1) * 6 * v;
      canvas.drawPath(
        Path()
          ..moveTo(o.dx - 30, y + incl)
          ..quadraticBezierTo(o.dx, y - 12 - 6 * v, o.dx + 30, y - incl),
        _traco(10, Colors.black.withValues(alpha: visivel)),
      );
    }
  }

  void _pes(Canvas canvas, _Pose p) {
    final c = dados.centro;
    for (var i = 0; i < 2; i++) {
      final pe = dados.pes[i];
      final lado = i == 0 ? -1.0 : 1.0;
      final lev = i == 0 ? p.maoE : p.maoD;
      // Mão levantada ao lado do corpo (ou bem alta na comemoração),
      // num arco: sai do chão, vai para fora e sobe.
      final alta = p.maoAlta;
      final mx = c.dx + lado * (262 + 14 * alta);
      final my = c.dy + _lerp(40, -70, alta);
      final u = _suave(lev);
      final ctrlx = c.dx + lado * 335, ctrly = c.dy + 250;
      var x = (1 - u) * (1 - u) * pe.dx + 2 * (1 - u) * u * ctrlx + u * u * mx;
      var y = (1 - u) * (1 - u) * pe.dy + 2 * (1 - u) * u * ctrly + u * u * my;
      x += lado * 16 * p.acena * u;
      y -= 7 * p.acena.abs() * u;
      x += -lado * 10 * p.pesJuntos * (1 - u);
      y -= 8 * p.pesJuntos * (1 - u);
      canvas.drawCircle(
        Offset(x, y),
        62 * (1 - 0.12 * u),
        _cheio..color = _corPe,
      );
    }
  }

  void _efeitos(Canvas canvas) {
    final fx = motor.efeitos;
    final c = dados.centro;
    final centro = Offset(c.dx, c.dy - 40);
    final T = motor.relogio;

    // Estrelas (comemoração, acerto).
    for (var i = 0; i < 8; i++) {
      for (final t0 in fx.estrelas) {
        final q = t0 / 0.9;
        if (q <= 0 || q >= 1) continue;
        final ang = (i * 45 + 22) * math.pi / 180;
        final dist = 250 + 150 * _saiu(q);
        final esc =
            (q < 0.25 ? q / 0.25 * 1.15 : 1.15 * (1 - (q - 0.25) / 0.75)) *
            (i.isOdd ? 58 : 80);
        canvas.save();
        canvas.translate(
          centro.dx + math.cos(ang) * dist,
          centro.dy + math.sin(ang) * dist * 0.9,
        );
        canvas.rotate(q * math.pi / 2);
        canvas.scale(esc);
        canvas.drawPath(
          Path()
            ..moveTo(0, -1)
            ..quadraticBezierTo(0, 0, 1, 0)
            ..quadraticBezierTo(0, 0, 0, 1)
            ..quadraticBezierTo(0, 0, -1, 0)
            ..quadraticBezierTo(0, 0, 0, -1)
            ..close(),
          _cheio..color = _corOuro.withValues(alpha: 1 - _entrou(q)),
        );
        canvas.restore();
      }
    }

    // Corações (acerto do Boyfriend e da Girlfriend).
    final coracoes = fx.coracoes;
    if (coracoes != null) {
      for (var i = 0; i < 3; i++) {
        final q = (coracoes - 0.3 - i * 0.18) / 1.3;
        if (q <= 0 || q >= 1) continue;
        canvas.save();
        canvas.translate(
          c.dx + (i - 1) * 150 + 20 * math.sin(q * 6 + i),
          c.dy - 260 - 180 * _saiu(q),
        );
        canvas.scale(3.2 * math.min(1, q * 5));
        canvas.drawPath(
          Path()
            ..moveTo(0, 6)
            ..cubicTo(-18, -8, -10, -24, 0, -12)
            ..cubicTo(10, -24, 18, -8, 0, 6)
            ..close(),
          _cheio..color = _corCoracao.withValues(alpha: 1 - _entrou(q)),
        );
        canvas.restore();
      }
    }

    // Balõezinhos de pensamento.
    final baloes = fx.baloes;
    if (baloes != null) {
      const pos = [
        (205.0, -262.0, 16.0),
        (258.0, -318.0, 25.0),
        (340.0, -400.0, 52.0),
      ];
      for (var i = 0; i < 3; i++) {
        final ap = _saiu(_janela(baloes, 0.25 + 0.25 * i, 0.55 + 0.25 * i));
        if (ap <= 0.01) continue;
        final (x, y, r0) = pos[i];
        final r = r0 * (0.4 + 0.6 * ap) * (1 + 0.04 * math.sin(T * 3 + i));
        final centroB = c + Offset(x, y);
        canvas.drawCircle(
          centroB,
          r,
          _cheio..color = Colors.white.withValues(alpha: ap),
        );
        canvas.drawCircle(
          centroB,
          r,
          _traco(7, _corAnel.withValues(alpha: ap)),
        );
      }
      final apPontos = _janela(baloes, 0.9, 1.1);
      for (var i = 0; i < 3; i++) {
        final pisca =
            0.35 +
            0.65 * math.max(0, math.sin(2 * math.pi * 1.2 * T - i * 0.9));
        final alpha = apPontos * pisca;
        if (alpha <= 0.01) continue;
        canvas.drawCircle(
          c + Offset(340 + (i - 1) * 24, -400),
          7.5,
          _cheio..color = _corPe.withValues(alpha: alpha),
        );
      }
    }

    // Ondinhas de som (ouvindo).
    final ondas = fx.ondas;
    if (ondas != null) {
      for (var i = 0; i < 2; i++) {
        final q = (ondas * 0.8 + i * 0.5) % 1;
        final r = 55 + 75 * q;
        canvas.drawArc(
          Rect.fromCircle(center: c + const Offset(300, -40), radius: r),
          -0.75,
          1.5,
          false,
          _traco(10, _corPe.withValues(alpha: math.sin(math.pi * q))),
        );
      }
    }

    // "z z" (saudade).
    final zs = fx.zs;
    if (zs != null) {
      for (var i = 0; i < 2; i++) {
        final q = (zs / 2.8 + i * 0.5) % 1;
        final texto = TextPainter(
          text: TextSpan(
            text: 'z',
            style: TextStyle(
              fontSize: i == 1 ? 78 : 104,
              fontWeight: FontWeight.w800,
              color: _corPe.withValues(alpha: math.sin(math.pi * q)),
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        texto.paint(
          canvas,
          c + Offset(170 + 90 * q, -220 - 150 * q - texto.height * 0.8),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_PintorRingo antigo) =>
      antigo.persona != persona ||
      antigo.compacto != compacto ||
      antigo.detalhes != detalhes ||
      antigo.dados != dados;
}
