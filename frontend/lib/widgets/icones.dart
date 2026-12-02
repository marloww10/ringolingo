import 'package:flutter/material.dart';
import 'package:ringolingo/theme/cores.dart';

/// Ícones do app num lugar só (no lugar dos emojis que vinham do servidor).
/// Todos da família "rounded" do Material, para manter um traço só.
abstract final class Icones {
  static IconData missao(String nome) => switch (nome) {
    'Conversador' => Icons.chat_bubble_outline_rounded,
    'Tagarela' => Icons.forum_outlined,
    'Explorador' => Icons.explore_outlined,
    'Maratonista' => Icons.directions_run_rounded,
    'Investigador' => Icons.translate_rounded,
    'Em cena' => Icons.theater_comedy_outlined,
    'Viajante' => Icons.public_rounded,
    _ => Icons.flag_outlined,
  };

  static IconData conquista(String titulo) => switch (titulo) {
    'Primeiros passos' => Icons.waving_hand_outlined,
    'Mensageiro' => Icons.mark_chat_read_outlined,
    'Orador' => Icons.record_voice_over_outlined,
    'Acumulador' => Icons.savings_outlined,
    'Veterano' => Icons.military_tech_outlined,
    'Dedicado' => Icons.local_fire_department_outlined,
    'Aprendiz' => Icons.school_outlined,
    'Evoluído' => Icons.trending_up_rounded,
    'Colecionador' => Icons.groups_outlined,
    'Curioso' => Icons.translate_rounded,
    'Ator' => Icons.theater_comedy_outlined,
    'Poliglota' => Icons.language_rounded,
    'Turma' => Icons.handshake_outlined,
    'Disciplinado' => Icons.task_alt_rounded,
    _ => Icons.emoji_events_outlined,
  };

  /// Cor da sequência (fogo).
  static const corSequencia = Color(0xFFFF6B00);

  /// Cor das conquistas desbloqueadas.
  static const corConquista = Color(0xFFE69500);
}

/// Ícone dentro de um quadrado com fundo da mesma cor, bem clarinho.
class BlocoIcone extends StatelessWidget {
  final IconData icone;
  final Color cor;
  final double tamanho;

  /// Bloqueado: cinza e com um cadeado pequeno no canto.
  final bool bloqueado;

  const BlocoIcone(
    this.icone, {
    super.key,
    this.cor = Cores.azul,
    this.tamanho = 44,
    this.bloqueado = false,
  });

  @override
  Widget build(BuildContext context) {
    final escuro = Theme.of(context).brightness == Brightness.dark;
    final corFinal = bloqueado ? Colors.grey : cor;
    final bloco = Container(
      width: tamanho,
      height: tamanho,
      decoration: BoxDecoration(
        color: corFinal.withValues(alpha: escuro ? 0.22 : 0.12),
        borderRadius: BorderRadius.circular(tamanho * 0.3),
      ),
      child: Icon(icone, size: tamanho * 0.52, color: corFinal),
    );
    if (!bloqueado) return bloco;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        bloco,
        Positioned(
          right: -3,
          bottom: -3,
          child: Container(
            padding: const EdgeInsets.all(2.5),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.lock_rounded,
              size: tamanho * 0.28,
              color: Colors.grey,
            ),
          ),
        ),
      ],
    );
  }
}
