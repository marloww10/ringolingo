import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ringolingo/l10n/l10n.dart';

/// Tema escolhido pela pessoa: seguir o celular, sempre claro ou sempre escuro.
class TemaService {
  TemaService._();

  static const _chave = 'tema';
  static final modo = ValueNotifier<ThemeMode>(ThemeMode.system);

  static Future<void> carregar() async {
    final prefs = await SharedPreferences.getInstance();
    modo.value = switch (prefs.getString(_chave)) {
      'claro' => ThemeMode.light,
      'escuro' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  static Future<void> definir(ThemeMode novo) async {
    modo.value = novo;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_chave, switch (novo) {
      ThemeMode.light => 'claro',
      ThemeMode.dark => 'escuro',
      ThemeMode.system => 'sistema',
    });
  }

  static String nome(AppLocalizations t, ThemeMode m) => switch (m) {
    ThemeMode.light => t.temaClaro,
    ThemeMode.dark => t.temaEscuro,
    ThemeMode.system => t.temaSistema,
  };
}
