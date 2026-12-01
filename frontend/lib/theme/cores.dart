import 'package:flutter/material.dart';

/// Cores do RingoLingo num lugar só. Para mudar o tom do app, mude aqui.
class Cores {
  Cores._();

  /// Azul principal (botões, destaques, bolhas do usuário).
  static const azul = Color(0xFF4DA3FF);

  /// Azul bem claro (bolhas do Ringo, campos de texto).
  static const azulClaro = Color(0xFFEEF4FF);

  /// Azul escuro (bordas inferiores de botões, sombras).
  static const azulEscuro = Color(0xFF2C68A9);

  /// Texto principal escuro.
  static const texto = Color(0xFF1A1A2E);

  /// Fundo padrão das telas.
  static const fundo = Color(0xFFF7FAFF);
}

/// Cores que mudam entre o tema claro e o escuro. Use `context.corSuperficie`
/// etc. (em vez de Colors.white / Colors.black87), assim o modo escuro funciona.
extension CoresDoTema on BuildContext {
  bool get temaEscuro => Theme.of(this).brightness == Brightness.dark;

  /// Fundo de cards, caixas e do campo de mensagem.
  Color get corSuperficie => temaEscuro ? const Color(0xFF1E242C) : Colors.white;

  /// Fundo das telas.
  Color get corFundo => temaEscuro ? const Color(0xFF12161C) : Cores.fundo;

  /// Azul clarinho (bolhas do Ringo, ícones) — azul escuro no tema escuro.
  Color get corBolha => temaEscuro ? const Color(0xFF233247) : Cores.azulClaro;

  /// Texto principal.
  Color get corTexto => temaEscuro ? const Color(0xFFE6EAF0) : Colors.black87;

  /// Texto de destaque (títulos).
  Color get corTextoForte => temaEscuro ? Colors.white : Cores.texto;

  /// Texto secundário (legendas, horários, dicas).
  Color get corTextoSuave => temaEscuro ? const Color(0xFFA3ADBA) : Colors.black54;

  /// Fundo levemente verde (missão concluída) / dourado (conquista).
  Color get corFundoSucesso => temaEscuro ? const Color(0xFF1D3527) : const Color(0xFFE8F5E9);
  Color get corFundoConquista => temaEscuro ? const Color(0xFF3A3018) : const Color(0xFFFFF8E7);
  Color get corFundoAviso => temaEscuro ? const Color(0xFF3A3218) : const Color(0xFFFFF8E1);
  Color get corFundoErro => temaEscuro ? const Color(0xFF3A1F22) : const Color(0xFFFFEEEE);
}
