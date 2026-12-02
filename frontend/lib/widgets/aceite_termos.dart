import 'package:flutter/material.dart';
import 'package:ringolingo/l10n/l10n.dart';
import 'package:ringolingo/services/api_service.dart';
import 'package:ringolingo/services/vibracao.dart';
import 'package:ringolingo/theme/cores.dart';
import 'package:url_launcher/url_launcher.dart';

/// Abre uma das páginas legais do servidor (termos.html, privacidade.html...)
/// no navegador do celular.
Future<void> abrirPaginaLegal(String pagina) => launchUrl(
  Uri.parse('${ApiService.baseUrl}/$pagina'),
  mode: LaunchMode.externalApplication,
);

/// As duas confirmações que a LGPD e as lojas pedem: aceitar os Termos e a
/// Política, e ter 13 anos ou mais. Usado no cadastro e na tela de aceite.
class AceiteTermos extends StatelessWidget {
  final bool aceito;
  final bool tem13Anos;
  final ValueChanged<bool> aoMudarAceite;
  final ValueChanged<bool> aoMudarIdade;

  const AceiteTermos({
    super.key,
    required this.aceito,
    required this.tem13Anos,
    required this.aoMudarAceite,
    required this.aoMudarIdade,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    Widget caixa(bool valor, ValueChanged<bool> aoMudar, String texto) =>
        CheckboxListTile(
          value: valor,
          onChanged: (v) {
        Vibracao.selecao();
        aoMudar(v ?? false);
      },
          title: Text(
            texto,
            style: TextStyle(fontSize: 14, color: context.corTexto),
          ),
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: EdgeInsets.zero,
          dense: true,
          activeColor: Cores.azul,
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        caixa(aceito, aoMudarAceite, t.aceitoTermos),
        caixa(tem13Anos, aoMudarIdade, t.tenho13Anos),
        Wrap(
          spacing: 4,
          children: [
            TextButton(
              onPressed: () => abrirPaginaLegal('termos.html'),
              child: Text(t.verTermos),
            ),
            TextButton(
              onPressed: () => abrirPaginaLegal('privacidade.html'),
              child: Text(t.verPolitica),
            ),
          ],
        ),
      ],
    );
  }
}
