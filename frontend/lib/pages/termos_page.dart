import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:ringolingo/l10n/l10n.dart';
import 'package:ringolingo/pages/main_page.dart';
import 'package:ringolingo/providers/auth_provider.dart';
import 'package:ringolingo/services/api_service.dart';
import 'package:ringolingo/services/sessao_service.dart';
import 'package:ringolingo/theme/cores.dart';
import 'package:ringolingo/widgets/aceite_termos.dart';

/// Primeira tela depois do login: a de aceite, se a pessoa ainda não aceitou
/// a versão atual dos Termos/Política (conta antiga, login com Google ou
/// termos atualizados); senão, o app normal.
Widget telaDepoisDoLogin() =>
    AuthProvider().termosPendentes ? const TermosPage() : const MainPage();

/// Pede o aceite dos Termos de Uso e da Política de Privacidade (LGPD).
class TermosPage extends StatefulWidget {
  const TermosPage({super.key});

  @override
  State<TermosPage> createState() => _TermosPageState();
}

class _TermosPageState extends State<TermosPage> {
  bool _aceito = false;
  bool _tem13Anos = false;
  bool _enviando = false;

  Future<void> _aceitar() async {
    final t = context.t;
    if (!_aceito || !_tem13Anos) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(t.precisaAceitarTermos)));
      return;
    }
    final token = AuthProvider().token;
    if (token == null) return;

    setState(() => _enviando = true);
    final ok = await ApiService.aceitarTermos(token);
    if (!mounted) return;
    setState(() => _enviando = false);

    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(t.erroAceitarTermos),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }
    AuthProvider().marcarTermosAceitos();
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const MainPage()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Scaffold(
      appBar: AppBar(
        title: Text(t.termosTitulo),
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          children: [
            const Icon(Icons.privacy_tip_outlined, size: 48, color: Cores.azul),
            const SizedBox(height: 16),
            Text(
              t.termosExplicacao,
              style: GoogleFonts.poppins(
                fontSize: 15,
                height: 1.5,
                color: context.corTexto,
              ),
            ),
            const SizedBox(height: 16),
            AceiteTermos(
              aceito: _aceito,
              tem13Anos: _tem13Anos,
              aoMudarAceite: (v) => setState(() => _aceito = v),
              aoMudarIdade: (v) => setState(() => _tem13Anos = v),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 52,
              child: FilledButton(
                onPressed: _enviando ? null : _aceitar,
                style: FilledButton.styleFrom(backgroundColor: Cores.azul),
                child: _enviando
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(t.aceitarEContinuar),
              ),
            ),
            const SizedBox(height: 8),
            // Quem não quiser aceitar pode sair (e excluir a conta depois, se quiser).
            TextButton(
              onPressed: _enviando ? null : () => SessaoService.sair(),
              child: Text(t.sair),
            ),
          ],
        ),
      ),
    );
  }
}
