import 'dart:async';
import 'dart:io' show Platform;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Os sons do app (arquivos em lib/assets/sons/, gerados por
/// tool/gerar_sons.py).
enum Som {
  /// Toque num botão principal (bem baixinho).
  toque,

  /// A pessoa enviou uma mensagem.
  enviar,

  /// O Ringo respondeu.
  resposta,

  /// O Ringo respondeu com uma correção (som neutro, nunca de "erro").
  correcao,

  /// Ganhou XP.
  xp,

  /// Concluiu um passo de uma cena.
  passo,

  /// Concluiu uma missão ou uma cena.
  missao,

  /// Desbloqueou uma conquista.
  conquista,

  /// Subiu de nível.
  nivel,
}

/// Toca os sons curtos do app.
///
/// - Liga e desliga pela chave "Sons" do Perfil ([ligado], salvo no celular).
/// - Respeita o modo silencioso do celular e não pausa a música que estiver
///   tocando em outro app.
/// - Nunca atrapalha o app: se um som falhar, ele é ignorado.
/// - Nos testes automáticos, nada toca.
class SomService {
  SomService._();

  static const _chave = 'sons_ligados';

  /// A chave "Sons" do Perfil. Ligada por padrão.
  static final ValueNotifier<bool> ligado = ValueNotifier(true);

  static final Map<Som, Future<AudioPlayer?>> _players = {};

  /// Nos testes do Flutter não existe tocador de áudio.
  static bool get _emTeste =>
      !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

  /// Volume de cada som (o toque é quase inaudível de propósito).
  static double _volume(Som som) => switch (som) {
    Som.toque => 0.35,
    Som.enviar || Som.resposta || Som.correcao => 0.6,
    _ => 0.8,
  };

  /// Lê a preferência salva. Chamado uma vez, ao abrir o app.
  static Future<void> carregar() async {
    // Os sons ficam em lib/assets/sons/ (caminho completo, sem o prefixo
    // "assets/" que o pacote usa por padrão).
    AudioCache.instance = AudioCache(prefix: '');
    try {
      final prefs = await SharedPreferences.getInstance();
      ligado.value = prefs.getBool(_chave) ?? true;
    } catch (_) {
      ligado.value = true;
    }
  }

  /// Liga ou desliga os sons e guarda a escolha.
  static Future<void> definirLigado(bool valor) async {
    ligado.value = valor;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_chave, valor);
    if (valor) tocar(Som.toque);
  }

  /// Toca um som, sem esperar e sem nunca lançar erro. Com [atraso], toca
  /// depois desse tempo (para os sons de uma mesma resposta não se
  /// atropelarem).
  static void tocar(Som som, {Duration atraso = Duration.zero}) {
    if (!ligado.value || _emTeste) return;
    if (atraso == Duration.zero) {
      unawaited(_tocar(som));
    } else {
      Timer(atraso, () {
        if (ligado.value) unawaited(_tocar(som));
      });
    }
  }

  static Future<void> _tocar(Som som) async {
    try {
      final player = await (_players[som] ??= _criar(som));
      if (player == null) return;
      await player.stop();
      await player.resume();
    } catch (_) {
      // Som é enfeite: falhou, segue sem ele.
    }
  }

  static Future<AudioPlayer?> _criar(Som som) async {
    try {
      final player = AudioPlayer(playerId: 'som_${som.name}');
      // Modo de baixa latência no Android: o som sai junto com o toque.
      if (!kIsWeb && Platform.isAndroid) {
        await player.setPlayerMode(PlayerMode.lowLatency);
      }
      if (!kIsWeb) await player.setAudioContext(_contexto);
      await player.setReleaseMode(ReleaseMode.stop);
      await player.setVolume(_volume(som));
      await player.setSource(AssetSource('lib/assets/sons/${som.name}.mp3'));
      return player;
    } catch (_) {
      return null;
    }
  }

  /// Sons de interface: obedecem o modo silencioso (Android: canal de
  /// sons do sistema; iPhone: categoria "ambient") e tocam por cima da
  /// música de outros apps, sem pausá-la.
  static final _contexto = AudioContext(
    android: const AudioContextAndroid(
      contentType: AndroidContentType.sonification,
      usageType: AndroidUsageType.assistanceSonification,
      audioFocus: AndroidAudioFocus.none,
    ),
    iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
  );

  /// Prepara os sons mais usados para o primeiro toque não atrasar.
  static void preparar() {
    if (_emTeste) return;
    for (final som in [Som.toque, Som.enviar, Som.resposta, Som.xp]) {
      _players[som] ??= _criar(som);
    }
  }
}
