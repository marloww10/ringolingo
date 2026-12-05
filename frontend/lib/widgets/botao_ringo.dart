import 'dart:async';

import 'package:flutter/material.dart';
import 'package:ringolingo/services/som_service.dart';
import 'package:ringolingo/services/vibracao.dart';
import 'package:ringolingo/theme/cores.dart';


/// Num toque muito rápido o dedo sai antes da animação aparecer; o botão
/// fica apertado pelo menos este tempo para o toque sempre "se sentir".
const _apertoMinimo = Duration(milliseconds: 80);

/// Diz se o celular pediu para reduzir animações (acessibilidade).
bool _semAnimacao(BuildContext context) =>
    MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// Botão principal do RingoLingo: uma "bolha" em forma de pílula que, ao ser
/// tocada, achata e alarga como o Ringo quando cai de um pulo, e volta com
/// mola. Vibração leve e o som de toque.
///
/// - [onTap] nulo deixa o botão desativado (mais apagado e sem toque).
/// - [carregando] mostra um indicador no lugar do conteúdo e bloqueia o toque.
/// - [cor] é o preenchimento; [corBorda], a sombra (ou o contorno, no vazado).
class BotaoRingo extends StatefulWidget {
  final VoidCallback? onTap;
  final Widget child;
  final Color cor;
  final Color corBorda;
  final double altura;
  final double? largura;
  final bool carregando;
  final EdgeInsetsGeometry padding;

  /// Cor do indicador de carregando (branco no botão cheio, azul no vazado).
  final Color corIndicador;

  const BotaoRingo({
    super.key,
    required this.onTap,
    required this.child,
    this.cor = Cores.azul,
    this.corBorda = Cores.azulEscuro,
    this.altura = 60,
    this.largura = double.infinity,
    this.carregando = false,
    this.padding = const EdgeInsets.symmetric(vertical: 10, horizontal: 20),
    this.corIndicador = Colors.white,
  });

  /// Botão "vazado": fundo quase transparente e borda azul.
  const BotaoRingo.contorno({
    super.key,
    required this.onTap,
    required this.child,
    this.altura = 60,
    this.largura = double.infinity,
    this.carregando = false,
    this.padding = const EdgeInsets.symmetric(vertical: 10, horizontal: 20),
  }) : cor = const Color.fromARGB(15, 255, 255, 255),
       corBorda = Cores.azul,
       corIndicador = Cores.azul;

  /// Quanto a bolha achata e alarga ao ser tocada (10% e 4,5%).
  static const achatar = 0.10;
  static const alargar = 0.045;

  @override
  State<BotaoRingo> createState() => _BotaoRingoState();
}

class _BotaoRingoState extends State<BotaoRingo> {
  bool _apertado = false;
  DateTime _apertouEm = DateTime.now();
  Timer? _soltar;

  bool get _ativo => widget.onTap != null && !widget.carregando;

  void _mudarApertado(bool apertado) {
    if (apertado) {
      _soltar?.cancel();
      if (!_ativo || _apertado) return;
      _apertouEm = DateTime.now();
      setState(() => _apertado = true);
      Vibracao.leve();
      SomService.tocar(Som.toque);
      return;
    }
    final falta = _apertoMinimo - DateTime.now().difference(_apertouEm);
    _soltar?.cancel();
    _soltar = Timer(falta.isNegative ? Duration.zero : falta, () {
      if (mounted && _apertado) setState(() => _apertado = false);
    });
  }

  @override
  void dispose() {
    _soltar?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final semAnimacao = _semAnimacao(context);
    final raio = BorderRadius.circular(widget.altura / 2);
    // Vazado: fundo quase transparente, só o contorno de anel.
    final vazado = widget.cor.a < 0.2;

    return SizedBox(
      width: widget.largura,
      height: widget.altura,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 150),
        opacity: widget.onTap == null ? 0.5 : 1,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: _apertado ? 1 : 0),
          duration: semAnimacao
              ? Duration.zero
              : Duration(milliseconds: _apertado ? 90 : 450),
          // Aperta rápido e volta com mola, como o Ringo quando cai do pulo.
          curve: _apertado ? Curves.easeOut : Curves.elasticOut,
          builder: (context, t, filho) {
            final firme = t.clamp(0.0, 1.0);
            return Transform(
              key: const ValueKey('bolha'),
              alignment: Alignment.bottomCenter,
              transform: Matrix4.diagonal3Values(
                1 + BotaoRingo.alargar * t,
                1 - BotaoRingo.achatar * t,
                1,
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: widget.cor,
                  borderRadius: raio,
                  border: vazado
                      ? Border.all(color: widget.corBorda, width: 2)
                      : null,
                  boxShadow: vazado
                      ? null
                      : [
                          BoxShadow(
                            color: widget.corBorda.withValues(
                              alpha: 0.35 * (1 - firme),
                            ),
                            blurRadius: 14 * (1 - 0.5 * firme),
                            offset: Offset(0, 6 * (1 - firme)),
                          ),
                        ],
                ),
                child: filho,
              ),
            );
          },
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: raio,
              onTap: _ativo ? widget.onTap : null,
              onHighlightChanged: _mudarApertado,
              splashFactory: NoSplash.splashFactory,
              highlightColor: Colors.transparent,
              child: Container(
                padding: widget.padding,
                alignment: Alignment.center,
                child: widget.carregando
                    ? SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: widget.corIndicador,
                        ),
                      )
                    : widget.child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Deixa qualquer card "apertável": encolhe um pouco enquanto o dedo está em
/// cima e volta com uma mola, com vibração leve. Substitui o GestureDetector.
class ToqueComEscala extends StatefulWidget {
  final VoidCallback? onTap;
  final Widget child;
  final double escala;

  const ToqueComEscala({
    super.key,
    required this.onTap,
    required this.child,
    this.escala = 0.96,
  });

  @override
  State<ToqueComEscala> createState() => _ToqueComEscalaState();
}

class _ToqueComEscalaState extends State<ToqueComEscala> {
  bool _apertado = false;
  DateTime _apertouEm = DateTime.now();
  Timer? _soltar;

  void _mudar(bool apertado) {
    if (apertado) {
      _soltar?.cancel();
      if (widget.onTap == null || _apertado) return;
      _apertouEm = DateTime.now();
      setState(() => _apertado = true);
      Vibracao.leve();
      return;
    }
    final falta = _apertoMinimo - DateTime.now().difference(_apertouEm);
    _soltar?.cancel();
    _soltar = Timer(falta.isNegative ? Duration.zero : falta, () {
      if (mounted && _apertado) setState(() => _apertado = false);
    });
  }

  @override
  void dispose() {
    _soltar?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final semAnimacao = _semAnimacao(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      onTapDown: (_) => _mudar(true),
      onTapUp: (_) => _mudar(false),
      onTapCancel: () => _mudar(false),
      child: AnimatedScale(
        scale: _apertado && !semAnimacao ? widget.escala : 1,
        duration: semAnimacao
            ? Duration.zero
            : Duration(milliseconds: _apertado ? 90 : 220),
        curve: _apertado ? Curves.easeOut : Curves.elasticOut,
        child: widget.child,
      ),
    );
  }
}
