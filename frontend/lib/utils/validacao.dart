import 'package:ringolingo/l10n/l10n.dart';

/// Mesmas regras do servidor (Service/Seguranca.cs), para avisar antes de enviar.
abstract final class Validacao {
  static final _email = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  /// Mensagem de erro do cadastro (no idioma do app), ou null se estiver ok.
  static String? cadastro(
    AppLocalizations t, {
    required String nome,
    required String email,
    required String senha,
  }) {
    final n = nome.trim();
    if (n.length < 2 || n.length > 40) return t.nomeTamanho;
    if (!_email.hasMatch(email.trim()) || email.trim().length > 254) {
      return t.emailInvalido;
    }
    if (senha.length < 8 ||
        senha.length > 128 ||
        !senha.contains(RegExp(r'\p{L}', unicode: true)) ||
        !senha.contains(RegExp(r'[0-9]'))) {
      return t.senhaFraca;
    }
    return null;
  }
}
