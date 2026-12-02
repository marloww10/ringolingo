import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:ringolingo/services/api_service.dart';

/// Estado compartilhado do login com Google entre o listener do Supabase
/// (main.dart) e as telas de login.
class LoginSocialService {
  /// true só enquanto o app troca a sessão do Google pela sessão do backend.
  /// As telas mostram o carregamento a partir disso — antes cada tela ligava
  /// o próprio carregamento ao abrir o Google e nunca mais desligava se o
  /// usuário fechasse a janela ou se algo desse errado.
  static final carregando = ValueNotifier<bool>(false);

  /// O servidor no Render "dorme" sem uso e leva ~50s para acordar. Faz uma
  /// requisição qualquer enquanto o usuário escolhe a conta do Google, para
  /// ele já estar acordado quando o login chegar.
  static void acordarServidor() {
    http
        .get(Uri.parse('${ApiService.baseUrl}/Personas'))
        .timeout(const Duration(seconds: 70))
        .then(
          (r) => debugPrint('[loginSocial] servidor acordado (${r.statusCode})'),
          onError: (e) => debugPrint('[loginSocial] falha ao acordar servidor: $e'),
        );
  }
}
