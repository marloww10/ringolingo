import 'dart:async';

import 'package:flutter/material.dart';
import 'package:ringolingo/services/som_service.dart';
import 'package:ringolingo/services/vibracao.dart';
import 'package:ringolingo/theme/cores.dart';

/// Tempo do "afundar" e do "voltar" dos botões e cards.
const _duracaoToque = Duration(milliseconds: 90);

/// Num toque muito rápido o dedo sai antes da animação aparecer; o botão
/// fica apertado pelo menos este tempo para o toque sempre "se sentir".
const _apertoMinimo = Duration(milliseconds: 80);

/// Diz se o celular pediu para reduzir animações (acessibilidade).
bool _semAnimacao(BuildContext context) =>
    MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// Botão principal do RingoLingo: uma "tecla" com borda de baixo mais grossa
/// que afunda quando é tocada e volta, com vibração leve.
///
/// - [onTap] nulo deixa o botão desativado (mais apagado e sem toque).
/// - [carregando] mostra um indicador no lugar do conteúdo e bloqueia o toque.
/// - [cor] é o preenchimento; [corBorda], a borda e a "base" da tecla.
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

  /// Quanto a tecla desce ao ser tocada (a base vai de 6 para 2 pixels).
  static const afundar = 4.0;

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
    final duracao = _semAnimacao(context) ? Duration.zero : _duracaoToque;
    final baixo = _apertado ? 6 - BotaoRingo.afundar : 6.0;
    final raio = BorderRadius.circular(12);

    return SizedBox(
      width: widget.largura,
      height: widget.altura,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 150),
        opacity: widget.onTap == null ? 0.5 : 1,
        child: AnimatedPadding(
          duration: duracao,
          // Sem curvas que passam do ponto: padding e borda não podem ficar
          // negativos.
          curve: Curves.easeOut,
          // A face da tecla desce o mesmo tanto que a base encolhe, então o
          // botão não muda de tamanho nem empurra o resto da tela.
          padding: EdgeInsets.only(top: _apertado ? BotaoRingo.afundar : 0),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: raio,
              onTap: _ativo ? widget.onTap : null,
              onHighlightChanged: _mudarApertado,
              splashFactory: NoSplash.splashFactory,
              highlightColor: Colors.transparent,
              child: AnimatedContainer(
                duration: duracao,
                decoration: BoxDecoration(
                  color: widget.cor,
                  borderRadius: raio,
                  border: Border(
                    bottom: BorderSide(width: baixo, color: widget.corBorda),
                    left: BorderSide(width: 2, color: widget.corBorda),
                    right: BorderSide(width: 2, color: widget.corBorda),
                    top: BorderSide(width: 2, color: widget.corBorda),
                  ),
                ),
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
