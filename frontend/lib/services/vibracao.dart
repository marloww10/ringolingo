import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Vibrações curtas do app, uma para cada tipo de ação.
///
/// - [selecao]: trocar de aba, marcar uma opção (quase imperceptível).
/// - [leve]: tocar num botão ou card.
/// - [media]: confirmar algo (enviar, salvar).
/// - [forte]: ganhar algo (XP, missão, conquista, nível).
///
/// No navegador e nos testes não há vibração; as chamadas são ignoradas.
class Vibracao {
  Vibracao._();

  static void selecao() => _vibrar(HapticFeedback.selectionClick);
  static void leve() => _vibrar(HapticFeedback.lightImpact);
  static void media() => _vibrar(HapticFeedback.mediumImpact);
  static void forte() => _vibrar(HapticFeedback.heavyImpact);

  static void _vibrar(Future<void> Function() vibracao) {
    if (kIsWeb) return;
    // Nunca deixa uma falha de vibração atrapalhar o toque.
    vibracao().catchError((_) {});
  }
}
