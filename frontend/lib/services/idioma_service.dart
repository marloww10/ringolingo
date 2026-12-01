import 'package:flutter/foundation.dart';
import 'package:ringolingo/providers/auth_provider.dart';
import 'package:ringolingo/services/api_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Idioma do app (interface, traduções e dicas: pt/es/fr) e idioma que a
/// pessoa pratica com os Ringos (en/es/fr).
class IdiomaService {
  IdiomaService._();

  static const idiomasApp = ['pt', 'es', 'fr'];
  static const idiomasAprendizado = ['en', 'es', 'fr'];

  static const _chaveApp = 'idioma_app';
  static const _chaveAprendizado = 'idioma_aprendizado';

  /// Idioma do app. O MaterialApp escuta e troca os textos na hora.
  static final app = ValueNotifier<String>('pt');

  /// Idioma praticado com os Ringos.
  static String aprendizado = 'en';

  static Future<void> carregar() async {
    final prefs = await SharedPreferences.getInstance();
    final doCelular = PlatformDispatcher.instance.locale.languageCode;
    final salvo = prefs.getString(_chaveApp);
    app.value = idiomasApp.contains(salvo)
        ? salvo!
        : (idiomasApp.contains(doCelular) ? doCelular : 'pt');
    aprendizado = _valido(prefs.getString(_chaveAprendizado), app.value);
  }

  static String _valido(String? aprendizado, String app) =>
      idiomasAprendizado.contains(aprendizado) ? aprendizado! : 'en';

  /// Idioma das traduções e dicas: o do app, a não ser que seja o mesmo
  /// idioma praticado (imersão) — aí é português, como no servidor.
  static String get idiomaTraducao =>
      aprendizado == app.value ? 'pt' : app.value;

  /// App e conversas no mesmo idioma.
  static bool get imersao => aprendizado == app.value;

  /// Salva a escolha (no aparelho e, se estiver logado, no servidor).
  /// Devolve true se deu certo.
  static Future<bool> salvar({
    required String idiomaApp,
    required String idiomaAprendizado,
  }) async {
    if (!idiomasApp.contains(idiomaApp) ||
        !idiomasAprendizado.contains(idiomaAprendizado)) {
      return false;
    }
    final token = AuthProvider().token;
    if (token != null) {
      final ok = await ApiService.atualizarIdiomas(
        token,
        aprendizado: idiomaAprendizado,
        nativo: idiomaApp,
      );
      if (!ok) return false;
    }
    await _guardar(idiomaApp, idiomaAprendizado);
    return true;
  }

  /// Depois do login: o idioma do app é o deste aparelho; o idioma praticado
  /// vem da conta. Se algo divergir, atualiza o servidor.
  static Future<void> sincronizarAposLogin(Map<String, dynamic> dados) async {
    final doServidor = dados['idiomaAprendizado']?.toString();
    final novoAprendizado = _valido(doServidor ?? aprendizado, app.value);
    await _guardar(app.value, novoAprendizado);

    final token = AuthProvider().token;
    if (token != null &&
        (dados['idiomaNativo'] != app.value || doServidor != novoAprendizado)) {
      ApiService.atualizarIdiomas(
        token,
        aprendizado: novoAprendizado,
        nativo: app.value,
      );
    }
  }

  /// Ao abrir o app: o idioma praticado salvo na conta vale (pode ter sido
  /// trocado em outro aparelho). Devolve true se algo mudou aqui.
  static Future<bool> sincronizarComServidor() async {
    final token = AuthProvider().token;
    if (token == null) return false;
    final idiomas = await ApiService.buscarIdiomas(token);
    if (idiomas == null) return false;
    final antes = aprendizado;
    await sincronizarAposLogin({
      'idiomaAprendizado': idiomas['aprendizado'],
      'idiomaNativo': idiomas['nativo'],
    });
    return aprendizado != antes;
  }

  static Future<void> _guardar(String idiomaApp, String idiomaAprendizado) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_chaveApp, idiomaApp);
    await prefs.setString(_chaveAprendizado, idiomaAprendizado);
    aprendizado = idiomaAprendizado;
    app.value = idiomaApp;
  }

  static String imagemBandeira(String codigo) => switch (codigo) {
    'pt' => 'lib/assets/bandeiraBrasil.png',
    'en' => 'lib/assets/bandeiraEua.png',
    'es' => 'lib/assets/bandeiraEspanha.png',
    'fr' => 'lib/assets/bandeiraFranca.png',
    _ => 'lib/assets/bandeiraEua.png',
  };

  /// Voz usada no botão "Ouvir".
  static String vozTts(String codigo) => switch (codigo) {
    'es' => 'es-ES',
    'fr' => 'fr-FR',
    _ => 'en-US',
  };

  /// Idioma do reconhecimento de voz (microfone).
  static String localeFala(String codigo) => switch (codigo) {
    'es' => 'es_ES',
    'fr' => 'fr_FR',
    _ => 'en_US',
  };

  /// Primeira frase sugerida numa conversa vazia.
  static String saudacao(String codigo) => switch (codigo) {
    'es' => '¡Hola!',
    'fr' => 'Bonjour !',
    _ => 'Hi!',
  };
}
