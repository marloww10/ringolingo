import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:ringolingo/l10n/l10n.dart';
import 'package:ringolingo/theme/cores.dart';

/// O resumo dos últimos 7 dias (mensagens, XP, dias ativos, palavras,
/// correções e o erro mais comum), na tela da corrente.
class CartaoResumoSemana extends StatelessWidget {
  final Map<String, dynamic> resumo;
  const CartaoResumoSemana({super.key, required this.resumo});

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final r = resumo;
    int n(String chave) => r[chave] is int ? r[chave] as int : 0;
    final numeros = [
      ('${n('mensagens')}', t.resumoMensagens),
      ('${n('xp')}', t.resumoXp),
      ('${n('diasAtivos')}/7', t.resumoDias),
      ('${n('palavrasConsultadas')}', t.resumoPalavras),
      ('${n('correcoes')}', t.resumoCorrecoes),
    ];
    final erro = r['erroMaisComum'];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.corSuperficie,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Cores.azul.withValues(alpha: 0.25),
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.insights_rounded, color: Cores.azul, size: 22),
              const SizedBox(width: 8),
              Text(
                t.resumoTitulo,
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final (valor, rotulo) in numeros)
                MergeSemantics(
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 88),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: context.corBolha,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      children: [
                        Text(
                          valor,
                          style: GoogleFonts.poppins(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Cores.azul,
                          ),
                        ),
                        Text(
                          rotulo,
                          style: TextStyle(
                            fontSize: 12,
                            color: context.corTextoSuave,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          if (erro is String || n('correcoes') > 0) ...[
            const SizedBox(height: 12),
            Text(
              erro is String
                  ? t.resumoErroComum(
                      t.tipoDeErro(erro),
                      '${n('erroMaisComumVezes')}',
                    )
                  : t.resumoSemErros,
              style: TextStyle(fontSize: 13.5, color: context.corTexto),
            ),
          ],
        ],
      ),
    );
  }
}
