import 'package:flutter/material.dart';
import 'package:ringolingo/l10n/l10n.dart';
import 'package:ringolingo/services/api_service.dart';
import 'package:ringolingo/theme/cores.dart';

/// Resumo da política de privacidade. A versão completa fica em
/// `/privacidade.html` no backend: é o link a informar na Google Play.
class PrivacidadePage extends StatelessWidget {
  const PrivacidadePage({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Cores.azul,
        foregroundColor: Colors.white,
        title: Text(
          t.politicaPrivacidade,
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(t.privacidadeTexto, style: const TextStyle(fontSize: 15, height: 1.5)),
            const SizedBox(height: 24),
            SelectableText(
              '${ApiService.baseUrl}/privacidade.html',
              style: TextStyle(fontSize: 13, color: context.corTextoSuave),
            ),
          ],
        ),
      ),
    );
  }
}
