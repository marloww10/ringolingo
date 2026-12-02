// Testes da chave "Sons" (o som em si não toca nos testes).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ringolingo/services/som_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('os sons começam ligados', () async {
    SharedPreferences.setMockInitialValues({});
    await SomService.carregar();
    expect(SomService.ligado.value, isTrue);
  });

  test('desligar fica salvo e é lido ao abrir o app de novo', () async {
    SharedPreferences.setMockInitialValues({});
    await SomService.carregar();
    await SomService.definirLigado(false);
    expect(SomService.ligado.value, isFalse);

    SomService.ligado.value = true; // "fecha" o app
    await SomService.carregar();
    expect(SomService.ligado.value, isFalse);

    await SomService.definirLigado(true);
  });

  test('tocar nunca lança erro, com ou sem atraso', () {
    for (final som in Som.values) {
      SomService.tocar(som);
      SomService.tocar(som, atraso: const Duration(milliseconds: 10));
    }
  });

  test('cada som tem o seu arquivo', () {
    for (final som in Som.values) {
      expect(
        File('lib/assets/sons/${som.name}.mp3').existsSync(),
        isTrue,
        reason: 'falta lib/assets/sons/${som.name}.mp3',
      );
    }
  });
}
