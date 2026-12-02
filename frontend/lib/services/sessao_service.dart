import 'package:flutter/material.dart';
import 'package:ringolingo/pages/inicio_page.dart';
import 'package:ringolingo/pages/main_page.dart';
import 'package:ringolingo/providers/auth_provider.dart';
import 'package:ringolingo/services/envios_pendentes.dart';
import 'package:ringolingo/services/lembrete_service.dart';
import 'package:ringolingo/services/navegacao.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SessaoService {
  static bool _saindo = false;

  /// Encerra a sessão por completo e volta para a tela inicial.
  ///
  /// Também desloga do Supabase/Google: antes o "Sair" só limpava os dados
  /// locais, a sessão do Google continuava viva e o app fazia login sozinho
  /// de novo quando o Supabase renovava o token.
  static Future<void> sair({String? aviso, bool avisoDeErro = true}) async {
    if (_saindo) return;
    _saindo = true;
    try {
      try {
        await Supabase.instance.client.auth.signOut();
      } catch (e) {
        debugPrint('[sessao] falha ao sair do Supabase: $e');
      }
      AuthProvider().encerrarSessao();
      MainPage.irPara(MainPage.inicio);
      EnviosPendentes.limparTudo();
      LembreteService.cancelar();
      navigatorKey.currentState?.pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const InicioPage()),
        (route) => false,
      );
      if (aviso != null) mostrarAviso(aviso, erro: avisoDeErro);
    } finally {
      _saindo = false;
    }
  }
}
