import 'package:flutter/material.dart';
import 'package:ringolingo/widgets/celebracoes.dart';
import 'package:ringolingo/services/som_service.dart';
import 'package:ringolingo/services/vibracao.dart';
import 'package:ringolingo/widgets/botao_ringo.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lottie/lottie.dart';
import 'package:confetti/confetti.dart';
import 'package:ringolingo/theme/cores.dart';
import 'package:ringolingo/l10n/l10n.dart';

class LevelUpPage extends StatefulWidget {
  final int novoNivel;

  const LevelUpPage({super.key, required this.novoNivel});

  @override
  State<LevelUpPage> createState() => _LevelUpPageState();
}

class _LevelUpPageState extends State<LevelUpPage> {
  late ConfettiController _confettiController;

  @override
  void initState() {
    super.initState();
    _confettiController = ConfettiController(
      duration: const Duration(seconds: 3),
    );
    _confettiController.play(); // Começa a soltar confetes assim que entra
    SomService.tocar(Som.nivel);
    Vibracao.forte();
  }

  @override
  void dispose() {
    _confettiController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.corFundo,
      body: Stack(
        alignment: Alignment.topCenter,
        children: [
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 30),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    context.t.novoNivel,
                    style: GoogleFonts.poppins(
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                      color: Cores.azul,
                    ),
                  ),
                  const SizedBox(height: 16),
                  // O número do nível "pula" e conta do anterior até o novo.
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0.2, end: 1),
                    duration:
                        MediaQuery.maybeDisableAnimationsOf(context) ?? false
                        ? Duration.zero
                        : const Duration(milliseconds: 1100),
                    curve: Curves.elasticOut,
                    builder: (context, escala, _) => Transform.scale(
                      scale: escala,
                      child: Container(
                        width: 120,
                        height: 120,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Cores.azul,
                          border: const Border(
                            bottom: BorderSide(
                              color: Cores.azulEscuro,
                              width: 8,
                            ),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Cores.azul.withValues(alpha: 0.35),
                              blurRadius: 24,
                            ),
                          ],
                        ),
                        child: NumeroContando(
                          valor: widget.novoNivel,
                          desde: widget.novoNivel - 1,
                          formato: (n) => '$n',
                          style: GoogleFonts.poppins(
                            fontSize: 52,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    context.t.levelUpTexto(
                      '${widget.novoNivel}',
                      context.t.idiomaPraticado,
                    ),
                    textAlign: TextAlign.center,
                    style: GoogleFonts.poppins(
                      fontSize: 16,
                      color: Colors.grey[700],
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    height: 200,
                    child: Lottie.asset(
                      'lib/assets/ringo_happy.json',
                      repeat: true,
                    ),
                  ),
                  const SizedBox(height: 20),
                  BotaoRingo.contorno(
                    onTap: () => Navigator.pop(context),
                    padding: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 10,
                        horizontal: 20,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            context.t.continuar,
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          ConfettiWidget(
            confettiController: _confettiController,
            shouldLoop: true,
            blastDirectionality: BlastDirectionality.explosive,
            colors: const [
              Colors.green,
              Colors.blue,
              Colors.pink,
              Colors.orange,
              Colors.purple,
              Cores.azul,
            ],
            numberOfParticles: 25,
            gravity: 0.1,
          ),
        ],
      ),
    );
  }
}
