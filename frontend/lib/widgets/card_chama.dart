import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:ringolingo/l10n/l10n.dart';
import 'package:ringolingo/models/sequencia_model.dart';
import 'package:ringolingo/services/vibracao.dart';
import 'package:ringolingo/theme/cores.dart';
import 'package:ringolingo/widgets/botao_ringo.dart';
import 'package:ringolingo/widgets/celebracoes.dart';

/// Laranja da chama (o mesmo das comemorações de sequência).
const corChama = Color(0xFFFF7A00);

/// Card da chama no início: dias seguidos, recorde, a meta de hoje (com a
/// barra de pontos) e os últimos 7 dias. Tocar abre a escolha da meta.
class CardChama extends StatelessWidget {
  final SequenciaModel sequencia;
  final VoidCallback aoMudarMeta;

  const CardChama({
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
      status = t.chamaMetaBatida;
      corStatus = const Color(0xFF2E9E5B);
    } else if (s.emRisco) {
      final horas = (s.segundosAteMeiaNoite / 3600).ceil().clamp(1, 24);
      status = '${t.chamaEmRisco} · ${t.chamaFaltamHoras('$horas')}';
      corStatus = corChama;
    } else {
      status = t.chamaComoAcender;
      corStatus = context.corTextoSuave;
    }

    return ToqueComEscala(
      onTap: aoMudarMeta,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(
          color: context.corSuperficie,
          borderRadius: BorderRadius.circular(16),
          border: Border(
            bottom: BorderSide(
              color: acesa ? corChama : Colors.grey.shade400,
              width: 5,
            ),
            left: BorderSide(
              color: acesa ? corChama : Colors.grey.shade400,
              width: 1.5,
            ),
            right: BorderSide(
              color: acesa ? corChama : Colors.grey.shade400,
              width: 1.5,
            ),
            top: BorderSide(
              color: acesa ? corChama : Colors.grey.shade400,
              width: 1.5,
            ),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _Chama(acesa: acesa, viva: s.feitaHoje),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (acesa)
                        NumeroContando(
                          valor: s.atual,
                          formato: (n) =>
                              n == 1 ? t.chamaUmDia : t.chamaDias('$n'),
                          style: GoogleFonts.poppins(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: context.corTextoForte,
                          ),
                        )
                      else
                        Text(
                          t.chamaApagada,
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
                        t.chamaRecorde('${s.recorde}'),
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
                    t.chamaMetaDoDia(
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
                  t.chamaMudarMeta,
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
                  backgroundColor: corChama.withValues(alpha: 0.15),
                  valueColor: AlwaysStoppedAnimation(
                    s.feitaHoje ? const Color(0xFF2E9E5B) : corChama,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              t.chamaComoPontua,
              style: TextStyle(fontSize: 11, color: context.corTextoSuave),
            ),
          ],
        ),
      ),
    );
  }
}

/// A chama: acesa (laranja) ou apagada (cinza). Quando a meta de hoje já foi
/// batida, ela "dança" devagar.
class _Chama extends StatefulWidget {
  final bool acesa;
  final bool viva;
  const _Chama({required this.acesa, required this.viva});

  @override
  State<_Chama> createState() => _ChamaState();
}

class _ChamaState extends State<_Chama> with SingleTickerProviderStateMixin {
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
  void didUpdateWidget(_Chama antigo) {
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
    final cor = widget.acesa ? corChama : Colors.grey.shade400;
    return Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: cor.withValues(alpha: 0.14),
      ),
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, filho) {
          final v = Curves.easeInOut.transform(_c.value);
          return Transform.scale(
            scaleX: 1 - 0.05 * v,
            scaleY: 1 + 0.08 * v,
            alignment: Alignment.bottomCenter,
            child: filho,
          );
        },
        child: Icon(Icons.local_fire_department_rounded, size: 34, color: cor),
      ),
    );
  }
}

/// Os últimos 7 dias: bolinha laranja com check nos dias com a meta batida.
class _Semana extends StatelessWidget {
  final SequenciaModel sequencia;
  const _Semana({required this.sequencia});

  @override
  Widget build(BuildContext context) {
    final letras = context.t.chamaSemana.split(',');
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (final d in sequencia.semana)
          Column(
            children: [
              Text(
                letras.length == 7 ? letras[d.dia.weekday % 7] : '',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: d.hoje ? FontWeight.w800 : FontWeight.w500,
                  color: d.hoje ? context.corTextoForte : context.corTextoSuave,
                ),
              ),
              const SizedBox(height: 4),
              AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: d.feito
                      ? corChama
                      : (d.hoje ? Colors.transparent : context.corBolha),
                  border: d.hoje && !d.feito
                      ? Border.all(color: corChama, width: 2)
                      : null,
                ),
                child: d.feito
                    ? const Icon(
                        Icons.check_rounded,
                        size: 17,
                        color: Colors.white,
                      )
                    : null,
              ),
            ],
          ),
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
                          ? corChama.withValues(alpha: 0.10)
                          : context.corBolha,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: meta == atual ? corChama : Colors.transparent,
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
                          const Icon(
                            Icons.check_circle_rounded,
                            color: corChama,
                          ),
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
