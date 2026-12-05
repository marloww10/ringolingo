import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:ringolingo/l10n/l10n.dart';
import 'package:ringolingo/models/sequencia_model.dart';
import 'package:ringolingo/services/vibracao.dart';
import 'package:ringolingo/theme/cores.dart';
import 'package:ringolingo/widgets/botao_ringo.dart';
import 'package:ringolingo/widgets/celebracoes.dart';
import 'package:ringolingo/widgets/elo.dart';

/// Azul do elo (a cor da corrente antes do primeiro marco).
const corElo = Color(0xFF3F7FE8);

/// Card da corrente no início: dias seguidos (cada dia com a meta batida é um
/// elo), recorde, a meta de hoje (com a barra de pontos) e os últimos 7 dias.
/// Tocar abre a escolha da meta.
class CardCorrente extends StatelessWidget {
  final SequenciaModel sequencia;
  final VoidCallback aoMudarMeta;

  const CardCorrente({
    super.key,
    required this.sequencia,
    required this.aoMudarMeta,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final s = sequencia;
    final acesa = s.atual > 0;

    final String status;
    final Color corStatus;
    if (s.feitaHoje) {
      status = t.correnteMetaBatida;
      corStatus = const Color(0xFF2E9E5B);
    } else if (s.emRisco) {
      final horas = (s.segundosAteMeiaNoite / 3600).ceil().clamp(1, 24);
      status = '${t.correnteEmRisco} · ${t.correnteFaltamHoras('$horas')}';
      corStatus = corElo;
    } else {
      status = t.correnteComoAcender;
      corStatus = context.corTextoSuave;
    }

    return ToqueComEscala(
      onTap: aoMudarMeta,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(
          color: context.corSuperficie,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: acesa ? MaterialElo.para(s.atual).cor : Colors.grey.shade400,
            width: 2,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _EloVivo(dias: s.atual, viva: s.feitaHoje),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (acesa)
                        NumeroContando(
                          valor: s.atual,
                          formato: (n) =>
                              n == 1 ? t.correnteUmDia : t.correnteDias('$n'),
                          style: GoogleFonts.poppins(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: context.corTextoForte,
                          ),
                        )
                      else
                        Text(
                          t.correnteApagada,
                          style: GoogleFonts.poppins(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: context.corTextoForte,
                          ),
                        ),
                      Text(
                        status,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: corStatus,
                        ),
                      ),
                    ],
                  ),
                ),
                if (s.recorde > 0)
                  Column(
                    children: [
                      const Icon(
                        Icons.emoji_events_rounded,
                        color: Color(0xFFF2A900),
                        size: 22,
                      ),
                      Text(
                        t.correnteRecorde('${s.recorde}'),
                        style: TextStyle(
                          fontSize: 11,
                          color: context.corTextoSuave,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 14),
            _Semana(sequencia: s),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Text(
                    t.correnteMetaDoDia(
                      '${s.pontosHoje.clamp(0, s.meta)}',
                      '${s.meta}',
                    ),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: context.corTexto,
                    ),
                  ),
                ),
                Text(
                  t.correnteMudarMeta,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Cores.azul,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            TweenAnimationBuilder<double>(
              tween: Tween(end: s.progressoHoje),
              duration: const Duration(milliseconds: 800),
              curve: Curves.easeOutCubic,
              builder: (context, valor, _) => ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: LinearProgressIndicator(
                  value: valor,
                  minHeight: 9,
                  backgroundColor: corElo.withValues(alpha: 0.15),
                  valueColor: AlwaysStoppedAnimation(
                    s.feitaHoje ? const Color(0xFF2E9E5B) : corElo,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              t.correnteComoPontua,
              style: TextStyle(fontSize: 11, color: context.corTextoSuave),
            ),
          ],
        ),
      ),
    );
  }
}

/// O elo da corrente, no material dos dias seguidos (cinza se ainda não
/// começou). Quando a meta de hoje já foi batida, ele balança devagar.
class _EloVivo extends StatefulWidget {
  final int dias;
  final bool viva;
  const _EloVivo({required this.dias, required this.viva});

  @override
  State<_EloVivo> createState() => _EloVivoState();
}

class _EloVivoState extends State<_EloVivo>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ajustar();
  }

  @override
  void didUpdateWidget(_EloVivo antigo) {
    super.didUpdateWidget(antigo);
    _ajustar();
  }

  void _ajustar() {
    final parado = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (widget.viva && !parado) {
      if (!_c.isAnimating) _c.repeat(reverse: true);
    } else {
      _c.stop();
      _c.value = 0;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final material = MaterialElo.para(widget.dias);
    return Container(
      width: 54,
      height: 54,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: material.cor.withValues(alpha: 0.12),
      ),
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, filho) {
          // Balança de leve, como um elo pendurado.
          final v = Curves.easeInOut.transform(_c.value);
          return Transform.rotate(angle: (v - 0.5) * 0.22, child: filho);
        },
        child: Center(child: Elo(material: material, tamanho: 40)),
      ),
    );
  }
}

/// Os últimos 7 dias como uma corrente: cada dia com a meta batida é um anel
/// cheio, e dias seguidos ficam ligados por um elo.
class _Semana extends StatelessWidget {
  final SequenciaModel sequencia;
  const _Semana({required this.sequencia});

  @override
  Widget build(BuildContext context) {
    final letras = context.t.correnteSemana.split(',');
    final dias = sequencia.semana;
    final cor = MaterialElo.para(math.max(1, sequencia.atual)).cor;
    final cinza = Colors.grey.withValues(alpha: 0.35);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var i = 0; i < dias.length; i++) ...[
          if (i > 0)
            // O elo entre dois dias seguidos com a meta batida.
            Expanded(
              child: Container(
                height: 5,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: dias[i].feito && dias[i - 1].feito
                      ? cor
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          Column(
            children: [
              Text(
                letras.length == 7 ? letras[dias[i].dia.weekday % 7] : '',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: dias[i].hoje ? FontWeight.w800 : FontWeight.w500,
                  color: dias[i].hoje
                      ? context.corTextoForte
                      : context.corTextoSuave,
                ),
              ),
              const SizedBox(height: 4),
              AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: dias[i].feito ? cor.withValues(alpha: 0.15) : null,
                  border: Border.all(
                    color: dias[i].feito
                        ? cor
                        : (dias[i].hoje ? cor.withValues(alpha: 0.6) : cinza),
                    width: dias[i].feito ? 5 : 2,
                  ),
                ),
                child: dias[i].feito
                    ? Icon(Icons.check_rounded, size: 13, color: cor)
                    : null,
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Folha para escolher a meta diária. Devolve a meta escolhida (3, 5 ou 10),
/// ou null se a pessoa fechar sem escolher.
Future<int?> escolherMetaDiaria(BuildContext context, int atual) {
  final t = context.t;
  final opcoes = [
    (SequenciaModel.metaLeve, t.metaLeve, t.metaLeveDesc),
    (SequenciaModel.metaNormal, t.metaNormal, t.metaNormalDesc),
    (SequenciaModel.metaPuxada, t.metaPuxada, t.metaPuxadaDesc),
  ];
  return showModalBottomSheet<int>(
    context: context,
    showDragHandle: true,
    // Rola em telas baixas ou com fonte grande, em vez de cortar as opções.
    isScrollControlled: true,
    backgroundColor: context.corSuperficie,
    builder: (contexto) => SafeArea(
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t.metaTitulo,
                style: GoogleFonts.poppins(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                t.metaDescricao,
                style: TextStyle(color: context.corTextoSuave),
              ),
              const SizedBox(height: 16),
              for (final (meta, nome, desc) in opcoes) ...[
                ToqueComEscala(
                  onTap: () {
                    Vibracao.selecao();
                    Navigator.pop(contexto, meta);
                  },
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: meta == atual
                          ? corElo.withValues(alpha: 0.10)
                          : context.corBolha,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: meta == atual ? corElo : Colors.transparent,
                        width: 2,
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    nome,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  if (meta == SequenciaModel.metaNormal) ...[
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Cores.azul.withValues(
                                          alpha: 0.12,
                                        ),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Text(
                                        t.metaRecomendada,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: Cores.azulEscuro,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              Text(
                                desc,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: context.corTextoSuave,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (meta == atual)
                          const Icon(Icons.check_circle_rounded, color: corElo),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}
