import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:ringolingo/theme/cores.dart';
import 'package:ringolingo/l10n/l10n.dart';

class QuemSomosPage extends StatelessWidget {
  const QuemSomosPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.corFundo,
      appBar: AppBar(
        backgroundColor: Cores.azul,
        foregroundColor: Colors.white,
        title: Text(context.t.quemSomos, style: TextStyle(color: Colors.white)),
        elevation: 0,
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                color: Cores.azul,
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(40),
                  bottomRight: Radius.circular(40),
                ),
              ),
              padding: const EdgeInsets.fromLTRB(28, 10, 28, 36),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.t.quemSomosSlogan,
                    style: GoogleFonts.poppins(
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    context.t.quemSomosIntro,
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      color: Colors.white.withOpacity(0.85),
                      height: 1.6,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 28),

            _secao(
              context,
              icone: Icons.lightbulb_outline_rounded,
              cor: Cores.azul,
              corFundo: context.corBolha,
              titulo: context.t.comoComecouTitulo,
              texto:
                  context.t.comoComecouTexto,
            ),

            _divider(),

            _secao(
              context,
              icone: Icons.flag_rounded,
              cor: const Color(0xFF34C759),
              corFundo: const Color(0xFFEAF7EE),
              titulo: context.t.nossaMissaoTitulo,
              texto:
                  context.t.nossaMissaoTexto,
            ),

            _divider(),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.t.diferenciaTitulo,
                    style: GoogleFonts.poppins(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: context.corTextoForte,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _diferencialCard(
                    context,
                    icone: Icons.chat_bubble_outline_rounded,
                    titulo: context.t.difConversaTitulo,
                    descricao:
                        context.t.difConversaTexto,
                  ),
                  const SizedBox(height: 12),
                  _diferencialCard(
                    context,
                    icone: Icons.sentiment_satisfied_alt_rounded,
                    titulo: context.t.difJulgamentoTitulo,
                    descricao:
                        context.t.difJulgamentoTexto,
                  ),
                  const SizedBox(height: 12),
                  _diferencialCard(
                    context,
                    icone: Icons.access_time_rounded,
                    titulo: context.t.difDisponivelTitulo,
                    descricao:
                        context.t.difDisponivelTexto,
                  ),
                  const SizedBox(height: 12),
                  _diferencialCard(
                    context,
                    icone: Icons.trending_up_rounded,
                    titulo: context.t.difProgressoTitulo,
                    descricao:
                        context.t.difProgressoTexto,
                  ),
                ],
              ),
            ),

            _divider(),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: context.corSuperficie,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: const Color(0xFFE8F0FE),
                    width: 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.04),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: context.corBolha,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.info_outline_rounded,
                        color: Cores.azul,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "RingoLingo",
                          style: GoogleFonts.poppins(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: context.corTextoForte,
                          ),
                        ),
                        Text(
                          context.t.versao('1.0.0'),
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: Colors.grey.shade500,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 36),
          ],
        ),
      ),
    );
  }

  Widget _secao(
    BuildContext context, {
    required IconData icone,
    required Color cor,
    required Color corFundo,
    required String titulo,
    required String texto,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: corFundo,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icone, color: cor, size: 20),
              ),
              const SizedBox(width: 12),
              Text(
                titulo,
                style: GoogleFonts.poppins(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: context.corTextoForte,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            texto,
            style: GoogleFonts.poppins(
              fontSize: 14,
              color: const Color(0xFF555555),
              height: 1.7,
            ),
          ),
        ],
      ),
    );
  }

  Widget _diferencialCard(
    BuildContext context, {
    required IconData icone,
    required String titulo,
    required String descricao,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.corSuperficie,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE8F0FE), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: context.corBolha,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icone, color: Cores.azul, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titulo,
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: context.corTextoForte,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  descricao,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    color: const Color(0xFF777777),
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _divider() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 24),
      child: Divider(color: Colors.grey.shade200, thickness: 1),
    );
  }
}
