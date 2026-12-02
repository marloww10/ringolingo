import 'dart:io' show Platform;
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

part 'ringo_dados.dart';
part 'ringo_motor.dart';
part 'ringo_pintor.dart';

/// O que o Ringo está fazendo.
enum RingoEstado {
  /// Respira, pisca e olha em volta.
  parado,

  /// Pulinho e aceno com uma das mãozinhas.
  oi,

  /// A boca acompanha a voz (app lendo a resposta em voz alta).
  falando,

  /// Inclina e presta atenção (microfone ligado).
  ouvindo,

  /// Olha para cima com os balõezinhos (preparando a resposta).
  pensando,

  /// Pulo de alegria (frase sem correção).
  acertou,

  /// "Hmm", acena com a cabeça e sorri (veio uma correção).
  corrigindo,

  /// Dancinha com as mãos para cima (missão, conquista, nível).
  comemorando,

  /// Sonolento (sequência de dias em risco).
  saudade,
}

/// Uma camada com os pixels originais (acessório ou lábios) e onde ela fica,
/// em pixels da imagem original.
class RingoCamada {
  final String asset;
  final double x, y, largura, altura;
  const RingoCamada(this.asset, this.x, this.y, this.largura, this.altura);
}

/// Medidas de um Ringo, em pixels da imagem original
/// (backend/wwwroot/personas/). Geradas por tool/gerar_ringos.py.
class RingoDados {
  final Offset centro;
  final List<Offset> olhos;
  final List<Offset> pes;
  final bool bocaReta;
  final Offset deslocamento;
  final RingoCamada? acessorio;
  final RingoCamada? labios;

  const RingoDados({
    required this.centro,
    required this.olhos,
    required this.pes,
    required this.bocaReta,
    required this.deslocamento,
    required this.acessorio,
    required this.labios,
  });

  static RingoDados de(String persona) =>
      _dadosRingos[persona] ?? _dadosRingos['BestFriend']!;
}

/// Um Ringo desenhado por código, igual à imagem original, e animado.
///
/// - [estado]: o que ele está fazendo agora (parado, falando...).
/// - [reacao] + [reacaoId]: uma reação curta (oi, acertou, corrigindo,
///   comemorando). Toda vez que [reacaoId] muda, a reação toca uma vez e o
///   Ringo volta ao [estado].
/// - [compacto]: sem espaço para os efeitos (estrelas, balões, ondas); para
///   cards e avatares.
/// - [animar]: falso desenha uma pose parada, sem gastar bateria.
/// - [detalhes]: brilho nos olhos, sombra no chão e bochechas coradas.
///
/// Respeita o "reduzir movimento" do celular: aí ele fica parado.
class RingoAnimado extends StatefulWidget {
  final String persona;
  final RingoEstado estado;
  final RingoEstado? reacao;
  final int reacaoId;
  final double tamanho;
  final bool compacto;
  final bool animar;
  final bool detalhes;

  const RingoAnimado({
    super.key,
    required this.persona,
    this.estado = RingoEstado.parado,
    this.reacao,
    this.reacaoId = 0,
    required this.tamanho,
    this.compacto = true,
    this.animar = true,
    this.detalhes = true,
  });

  /// Nos testes automáticos o Ringo fica parado (senão a tela nunca
  /// "assenta"). Um teste da própria animação liga com isto.
  @visibleForTesting
  static bool animarEmTestes = false;

  static bool get _emTeste =>
      !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

  /// Proporção largura/altura do desenho.
  static double proporcao(bool compacto) => compacto ? 580 / 640 : 1;

  @override
  State<RingoAnimado> createState() => RingoAnimadoState();
}

class RingoAnimadoState extends State<RingoAnimado>
    with SingleTickerProviderStateMixin {
  late final _MotorRingo _motor = _MotorRingo(math.Random());
  final _quadro = ValueNotifier<int>(0);
  final Map<String, ui.Image> _imagens = {};
  final List<ImageStream> _fluxos = [];
  final List<ImageStreamListener> _ouvintes = [];
  Ticker? _ticker;
  Duration _ultimo = Duration.zero;

  /// O estado que o Ringo está mostrando agora (a reação, se houver).
  @visibleForTesting
  RingoEstado get estadoAtual => _motor.estadoEfetivo;

  bool get _semMovimento =>
      !widget.animar ||
      (RingoAnimado._emTeste && !RingoAnimado.animarEmTestes) ||
      (MediaQuery.maybeDisableAnimationsOf(context) ?? false);

  @override
  void initState() {
    super.initState();
    _motor.trocarEstado(widget.estado);
    if (widget.reacao != null && widget.reacaoId != 0) {
      _motor.reagir(widget.reacao!);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _carregarImagens();
    _ajustarTicker();
  }

  @override
  void didUpdateWidget(RingoAnimado oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.persona != widget.persona) _carregarImagens();
    if (oldWidget.estado != widget.estado) _motor.trocarEstado(widget.estado);
    if (oldWidget.reacaoId != widget.reacaoId && widget.reacao != null) {
      _motor.reagir(widget.reacao!);
    }
    _ajustarTicker();
    if (_semMovimento) _poseParada();
  }

  void _ajustarTicker() {
    if (_semMovimento) {
      _ticker?.stop();
      _poseParada();
      return;
    }
    _ticker ??= createTicker(_aoTicar);
    if (!_ticker!.isActive) {
      _ultimo = Duration.zero;
      _ticker!.start();
    }
  }

  void _aoTicar(Duration agora) {
    final dt = _ultimo == Duration.zero
        ? 1 / 60
        : ((agora - _ultimo).inMicroseconds / 1e6).clamp(0.0, 0.1);
    _ultimo = agora;
    _motor.avancar(dt, persona: widget.persona);
    _quadro.value++;
  }

  void _poseParada() {
    _motor.posePronta(persona: widget.persona);
    _quadro.value++;
  }

  void _carregarImagens() {
    for (var i = 0; i < _fluxos.length; i++) {
      _fluxos[i].removeListener(_ouvintes[i]);
    }
    _fluxos.clear();
    _ouvintes.clear();
    final dados = RingoDados.de(widget.persona);
    for (final camada in [dados.acessorio, dados.labios]) {
      if (camada == null || _imagens.containsKey(camada.asset)) continue;
      final fluxo = AssetImage(
        camada.asset,
      ).resolve(createLocalImageConfiguration(context));
      final ouvinte = ImageStreamListener((info, _) {
        if (!mounted) return;
        _imagens[camada.asset] = info.image;
        _quadro.value++;
      }, onError: (_, _) {});
      fluxo.addListener(ouvinte);
      _fluxos.add(fluxo);
      _ouvintes.add(ouvinte);
    }
  }

  @override
  void dispose() {
    _ticker?.dispose();
    for (var i = 0; i < _fluxos.length; i++) {
      _fluxos[i].removeListener(_ouvintes[i]);
    }
    _quadro.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final altura = widget.tamanho;
    return ExcludeSemantics(
      child: SizedBox(
        width: altura * RingoAnimado.proporcao(widget.compacto),
        height: altura,
        child: RepaintBoundary(
          child: CustomPaint(
            painter: _PintorRingo(
              quadro: _quadro,
              motor: _motor,
              dados: RingoDados.de(widget.persona),
              persona: widget.persona,
              imagens: _imagens,
              compacto: widget.compacto,
              detalhes: widget.detalhes,
            ),
          ),
        ),
      ),
    );
  }
}
