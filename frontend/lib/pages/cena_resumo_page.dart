import 'package:flutter/material.dart';
import 'package:ringolingo/widgets/botao_ringo.dart';
import 'package:ringolingo/widgets/celebracoes.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lottie/lottie.dart';
import 'package:ringolingo/l10n/l10n.dart';
import 'package:ringolingo/models/cena_model.dart';
import 'package:ringolingo/theme/cores.dart';

/// Fim da cena: passos feitos, XP e as correções da conversa.
/// Fecha com [repetir] ou [voltar] (ou null, se a pessoa só voltar).
class CenaResumoPage extends StatelessWidget {
  static const repetir = 'repetir';
  static const voltar = 'voltar';

  final CenaModel cena;
  final int xpGanho;
  final bool xpJaGanhoHoje;

  /// {mensagens, minutos, correcoes: [{original, correcao}]}
  final Map<String, dynamic> resumo;

  const CenaResumoPage({
    super.key,
    required this.cena,
    required this.xpGanho,
    required this.xpJaGanhoHoje,
    required this.resumo,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final correcoes = (resumo['correcoes'] as List? ?? const [])
        .whereType<Map>()
        .toList();
    final mensagens = resumo['mensagens'] as int? ?? 0;
    final minutos = resumo['minutos'] as int? ?? 1;

    return Scaffold(
      appBar: AppBar(title: Text(t.tituloCena(cena.id))),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                children: [
                  ExcludeSemantics(
                    child: Lottie.asset(
                      'lib/assets/ringo_happy.json',
                      height: 110,
                      repeat: false,
                    ),
                  ),
                  EstrelasDaCena(estrelas: estrelasDaCena(correcoes.length)),
                  const SizedBox(height: 12),
                  Text(
                    t.cenaConcluidaTitulo,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.poppins(
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    t.cenaMensagensEMinutos('$mensagens', '$minutos'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: context.corTextoSuave),
                  ),
                  const SizedBox(height: 20),

                  // XP
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Cores.azul.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: xpGanho > 0
                        ? Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.bolt_rounded,
                                color: Cores.azul,
                                size: 28,
                              ),
                              Text(
                                '+$xpGanho XP',
                                style: GoogleFonts.poppins(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w600,
                                  color: Cores.azul,
                                ),
                              ),
                            ],
                          )
                        : Text(
                            xpJaGanhoHoje ? t.xpCenaJaGanhoHoje : '',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: context.corTexto),
                          ),
                  ),
                  const SizedBox(height: 24),

                  // Correções
                  Text(
                    t.oQueCorrigir,
                    style: GoogleFonts.poppins(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (correcoes.isEmpty)
                    Text(
                      t.semCorrecoesNaCena,
                      style: TextStyle(color: context.corTextoSuave),
                    )
                  else
                    for (final c in correcoes)
                      Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: context.corSuperficie,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Theme.of(context).dividerColor,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${c['original'] ?? ''}',
                              style: TextStyle(
                                color: context.corTextoSuave,
                                decoration: TextDecoration.lineThrough,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${c['correcao'] ?? ''}',
                              style: TextStyle(
                                color: context.corTexto,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
              child: Row(
                children: [
                  Expanded(
                    child: BotaoRingo.contorno(
                      onTap: () => Navigator.pop(context, repetir),
                      altura: 54,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Text(
                        t.repetirCena,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Cores.azul,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: BotaoRingo(
                      onTap: () => Navigator.pop(context, voltar),
                      altura: 54,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Text(
                        t.voltar,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
