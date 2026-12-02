import 'package:flutter/material.dart';

/// Chaves globais para navegar e mostrar avisos de fora de uma tela
/// (listener do Supabase, sessão expirada na ApiService...).
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
final GlobalKey<ScaffoldMessengerState> scaffoldMessengerKey =
    GlobalKey<ScaffoldMessengerState>();

void mostrarAviso(String texto, {bool erro = false, bool longo = false}) {
  scaffoldMessengerKey.currentState
    ?..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(texto),
        backgroundColor: erro ? Colors.redAccent : null,
        duration: longo
            ? const Duration(seconds: 60)
            : const Duration(seconds: 4),
      ),
    );
}
