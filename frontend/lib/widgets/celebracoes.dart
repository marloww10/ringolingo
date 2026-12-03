import 'dart:async';
import 'dart:math' as math;

import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:ringolingo/l10n/l10n.dart';
import 'package:ringolingo/models/recompensas_model.dart';
import 'package:ringolingo/pages/level_up_page.dart';
import 'package:ringolingo/services/som_service.dart';
import 'package:ringolingo/services/vibracao.dart';
import 'package:ringolingo/theme/cores.dart';
import 'package:ringolingo/widgets/botao_ringo.dart';
import 'package:ringolingo/widgets/icones.dart';

/// Sequências que ganham uma comemoração maior.
const marcosDeSequencia = {7, 14, 30, 50, 100, 200, 365};

bool _semAnimacao(BuildContext context) =>
    MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// Comemora o que uma mensagem trouxe, uma coisa de cada vez:
/// missões (aviso no topo) → conquistas (tela cheia) → nível (tela de
/// nível) → chama do dia, quando a meta é batida (aviso, ou tela cheia nos
/// marcos).
Future<void> celebrar(BuildContext context, Recompensas r) async {
  for (final missao in r.missoes) {
    if (!context.mounted) return;
    await mostrarAvisoNoTopo(
      context,
      icone: Icones.missao(missao.nome),
      corIcone: const Color(0xFF2E9E5B),
      titulo: context.t.missaoConcluida,
      texto: context.t.nomeMissao(missao.nome),
      xp: missao.xp,
      som: Som.missao,
    );
  }
  for (final conquista in r.conquistas) {
    if (!context.mounted) return;
    await mostrarConquista(context, conquista);
  }
  if (r.subiuDeNivel && context.mounted) {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => LevelUpPage(novoNivel: r.nivel)));
  }
  // A chama cresce quando a meta do dia é batida (não na primeira mensagem).
  if (r.metaConcluidaAgora && r.sequencia > 0 && context.mounted) {
    if (marcosDeSequencia.contains(r.sequencia)) {
      await mostrarMarcoDeSequencia(context, r.sequencia);
    } else {
      await mostrarAvisoNoTopo(
        context,
        icone: Icons.local_fire_department_rounded,
        corIcone: const Color(0xFFFF7A00),
        titulo: r.sequencia == 1
            ? context.t.sequenciaComecou
            : context.t.sequenciaDias('${r.sequencia}'),
        texto: context.t.sequenciaVolteAmanha,
        som: Som.passo,
        chama: r.sequencia,
      );
    }
  }
}

// ---------------------------------------------------------------------------
// Aviso que desce do topo (missão concluída, sequência do dia)
// ---------------------------------------------------------------------------

/// Um cartão que desce do topo, fica ~2 segundos e sobe de novo, sem
/// bloquear a tela. Termina quando o cartão some.
Future<void> mostrarAvisoNoTopo(
  BuildContext context, {
  required IconData icone,
  required Color corIcone,
  required String titulo,
  required String texto,
  int xp = 0,
  Som? som,
  int? chama,
}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return Future.value();
  final fim = Completer<void>();
  late final OverlayEntry entrada;
  entrada = OverlayEntry(
    builder: (_) => _AvisoNoTopo(
      icone: icone,
      corIcone: corIcone,
      titulo: titulo,
      texto: texto,
      xp: xp,
      chama: chama,
      aoTerminar: () {
        entrada.remove();
        if (!fim.isCompleted) fim.complete();
      },
    ),
  );
  overlay.insert(entrada);
  if (som != null) SomService.tocar(som);
  Vibracao.forte();
  return fim.future;
}

class _AvisoNoTopo extends StatefulWidget {
  final IconData icone;
  final Color corIcone;
  final String titulo;
  final String texto;
  final int xp;
  final int? chama;
  final VoidCallback aoTerminar;

  const _AvisoNoTopo({
    required this.icone,
    required this.corIcone,
    required this.titulo,
    required this.texto,
    required this.xp,
    required this.chama,
    required this.aoTerminar,
  });

  @override
  State<_AvisoNoTopo> createState() => _AvisoNoTopoState();
}

class _AvisoNoTopoState extends State<_AvisoNoTopo>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
    reverseDuration: const Duration(milliseconds: 260),
  );
  Timer? _espera;

  @override
  void initState() {
    super.initState();
    _controle.forward();
    _espera = Timer(const Duration(milliseconds: 2400), _sair);
  }

  Future<void> _sair() async {
    _espera?.cancel();
    if (!mounted) return;
    await _controle.reverse();
    widget.aoTerminar();
  }

  @override
  void dispose() {
    _espera?.cancel();
    _controle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final semAnimacao = _semAnimacao(context);
    final entrada = CurvedAnimation(
      parent: _controle,
      curve: semAnimacao ? Curves.linear : Curves.easeOutBack,
      reverseCurve: Curves.easeIn,
    );
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        child: AnimatedBuilder(
          animation: entrada,
          builder: (context, filho) => Transform.translate(
            offset: Offset(0, semAnimacao ? 0 : -120 * (1 - entrada.value)),
            child: Opacity(
              opacity: _controle.value.clamp(0.0, 1.0),
              child: filho,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: GestureDetector(
              onTap: _sair, // toque para fechar antes
              child: Material(
                elevation: 6,
                shadowColor: Colors.black26,
                borderRadius: BorderRadius.circular(16),
                color: context.corSuperficie,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border(
                      bottom: BorderSide(color: widget.corIcone, width: 4),
                      left: BorderSide(color: widget.corIcone, width: 1.5),
                      right: BorderSide(color: widget.corIcone, width: 1.5),
                      top: BorderSide(color: widget.corIcone, width: 1.5),
                    ),
                  ),
                  child: Row(
                    children: [
                      _IconePulando(
                        icone: widget.icone,
                        cor: widget.corIcone,
                        numero: widget.chama,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              widget.titulo,
                              style: GoogleFonts.poppins(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                                color: context.corTextoForte,
                              ),
                            ),
                            Text(
                              widget.texto,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                color: context.corTextoSuave,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (widget.xp > 0) _SeloXp(xp: widget.xp),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Ícone num círculo que entra "pulando". Com [numero], mostra o número
/// em cima (a chama da sequência).
class _IconePulando extends StatelessWidget {
  final IconData icone;
  final Color cor;
  final int? numero;

  const _IconePulando({required this.icone, required this.cor, this.numero});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.3, end: 1),
      duration: _semAnimacao(context)
          ? Duration.zero
          : const Duration(milliseconds: 650),
      curve: Curves.elasticOut,
      builder: (context, escala, _) => Transform.scale(
        scale: escala,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: cor.withValues(alpha: 0.15),
          ),
          child: numero == null
              ? Icon(icone, color: cor, size: 26)
              : Stack(
                  alignment: Alignment.center,
                  children: [
                    Icon(icone, color: cor, size: 34),
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        '$numero',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _SeloXp extends StatelessWidget {
  final int xp;
  const _SeloXp({required this.xp});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: Cores.azul.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      '+$xp XP',
      style: const TextStyle(
        color: Cores.azul,
        fontWeight: FontWeight.w800,
        fontSize: 13,
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// Tela cheia: conquista e marcos de sequência
// ---------------------------------------------------------------------------

/// Conquista desbloqueada: ícone que gira e cresce, confete e fanfarra.
Future<void> mostrarConquista(BuildContext context, RecompensaItem conquista) {
  SomService.tocar(Som.conquista);
  Vibracao.forte();
  return _telaDeFesta(
    context,
    cor: const Color(0xFFF2A900),
    icone: Icones.conquista(conquista.nome),
    titulo: context.t.conquistaDesbloqueada,
    nome: context.t.nomeConquista(conquista.nome),
    texto: context.t.descricaoConquista(conquista.nome, ''),
    xp: conquista.xp,
  );
}

/// Marco de sequência (7, 30, 100 dias...): a chama grande com o número.
Future<void> mostrarMarcoDeSequencia(BuildContext context, int dias) {
  SomService.tocar(Som.conquista);
  Vibracao.forte();
  return _telaDeFesta(
    context,
    cor: const Color(0xFFFF7A00),
    icone: Icons.local_fire_department_rounded,
    titulo: context.t.sequenciaDias('$dias'),
    nome: context.t.sequenciaMarco,
    texto: context.t.sequenciaVolteAmanha,
  );
}

Future<void> _telaDeFesta(
  BuildContext context, {
  required Color cor,
  required IconData icone,
  required String titulo,
  required String nome,
  required String texto,
  int xp = 0,
}) {
  final semAnimacao = _semAnimacao(context);
  return showGeneralDialog(
    context: context,
    barrierDismissible: true,
    barrierLabel: titulo,
    barrierColor: Colors.black54,
    transitionDuration: semAnimacao
        ? Duration.zero
        : const Duration(milliseconds: 380),
    pageBuilder: (_, _, _) => _TelaDeFesta(
      cor: cor,
      icone: icone,
      titulo: titulo,
      nome: nome,
      texto: texto,
      xp: xp,
    ),
    transitionBuilder: (context, animacao, _, filho) => ScaleTransition(
      scale: CurvedAnimation(parent: animacao, curve: Curves.easeOutBack),
      child: FadeTransition(opacity: animacao, child: filho),
    ),
  );
}

class _TelaDeFesta extends StatefulWidget {
  final Color cor;
  final IconData icone;
  final String titulo;
  final String nome;
  final String texto;
  final int xp;

  const _TelaDeFesta({
    required this.cor,
    required this.icone,
    required this.titulo,
    required this.nome,
    required this.texto,
    required this.xp,
  });

  @override
  State<_TelaDeFesta> createState() => _TelaDeFestaState();
}

class _TelaDeFestaState extends State<_TelaDeFesta> {
  final _confete = ConfettiController(
    duration: const Duration(milliseconds: 1200),
  );

  @override
  void initState() {
    super.initState();
    _confete.play();
  }

  @override
  void dispose() {
    _confete.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final semAnimacao = _semAnimacao(context);
    return Stack(
      alignment: Alignment.topCenter,
      children: [
        Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Material(
              color: context.corSuperficie,
              borderRadius: BorderRadius.circular(24),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: 1),
                      duration: semAnimacao
                          ? Duration.zero
                          : const Duration(milliseconds: 900),
                      curve: Curves.elasticOut,
                      builder: (context, t, _) => Transform.rotate(
                        angle: (1 - t) * math.pi,
                        child: Transform.scale(
                          scale: 0.4 + 0.6 * t,
                          child: Container(
                            width: 104,
                            height: 104,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: widget.cor.withValues(alpha: 0.15),
                              border: Border.all(color: widget.cor, width: 3),
                            ),
                            child: Icon(
                              widget.icone,
                              size: 56,
                              color: widget.cor,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      widget.titulo,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                        color: widget.cor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      widget.nome,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: context.corTextoForte,
                      ),
                    ),
                    if (widget.texto.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        widget.texto,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: context.corTextoSuave),
                      ),
                    ],
                    if (widget.xp > 0) ...[
                      const SizedBox(height: 14),
                      _SeloXp(xp: widget.xp),
                    ],
                    const SizedBox(height: 22),
                    BotaoRingo(
                      onTap: () => Navigator.of(context).pop(),
                      altura: 54,
                      child: Text(
                        context.t.continuar,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (!semAnimacao)
          ConfettiWidget(
            confettiController: _confete,
            blastDirectionality: BlastDirectionality.explosive,
            numberOfParticles: 24,
            gravity: 0.25,
            shouldLoop: false,
            colors: const [
              Cores.azul,
              Color(0xFFF2A900),
              Color(0xFF2E9E5B),
              Color(0xFFFF7A00),
              Color(0xFF7B61FF),
            ],
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Número que "conta" até o valor novo
// ---------------------------------------------------------------------------

/// Mostra um número que conta do valor anterior até o novo quando muda
/// (na primeira vez, aparece direto).
class NumeroContando extends StatelessWidget {
  final int valor;
  final String Function(int) formato;
  final TextStyle? style;

  /// De onde a contagem começa na primeira vez (sem ele, aparece direto).
  final int? desde;

  const NumeroContando({
    super.key,
    required this.valor,
    required this.formato,
    this.style,
    this.desde,
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: desde?.toDouble(), end: valor.toDouble()),
      duration: _semAnimacao(context)
          ? Duration.zero
          : const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => Text(formato(v.round()), style: style),
    );
  }
}

// ---------------------------------------------------------------------------
// Estrelas do fim de cena
// ---------------------------------------------------------------------------

/// Estrelas da cena: 3 sem correções, 2 com até 2, 1 com mais.
int estrelasDaCena(int correcoes) => correcoes == 0
    ? 3
    : correcoes <= 2
    ? 2
    : 1;

/// As 3 estrelas aparecendo uma a uma, com um som por estrela conquistada.
class EstrelasDaCena extends StatefulWidget {
  final int estrelas;
  const EstrelasDaCena({super.key, required this.estrelas});

  @override
  State<EstrelasDaCena> createState() => _EstrelasDaCenaState();
}

class _EstrelasDaCenaState extends State<EstrelasDaCena>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  );

  @override
  void initState() {
    super.initState();
    _controle.forward();
    for (var i = 0; i < widget.estrelas; i++) {
      SomService.tocar(
        Som.passo,
        atraso: Duration(milliseconds: 250 + 330 * i),
      );
    }
  }

  @override
  void dispose() {
    _controle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final semAnimacao = _semAnimacao(context);
    return Semantics(
      label: context.t.estrelasCena('${widget.estrelas}'),
      excludeSemantics: true,
      child: AnimatedBuilder(
        animation: _controle,
        builder: (context, _) => Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < 3; i++)
              Padding(
                padding: EdgeInsets.only(
                  left: 6,
                  right: 6,
                  // A do meio fica um pouco mais alta.
                  bottom: i == 1 ? 12 : 0,
                ),
                child: Transform.scale(
                  scale: semAnimacao
                      ? 1
                      : Curves.elasticOut.transform(
                          Interval(
                            0.15 + 0.25 * i,
                            (0.15 + 0.25 * i + 0.45).clamp(0, 1),
                          ).transform(_controle.value),
                        ),
                  child: Icon(
                    i < widget.estrelas
                        ? Icons.star_rounded
                        : Icons.star_outline_rounded,
                    size: i == 1 ? 64 : 52,
                    color: i < widget.estrelas
                        ? const Color(0xFFF2A900)
                        : Colors.grey.withValues(alpha: 0.4),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
