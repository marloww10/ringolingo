import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:ringolingo/l10n/l10n.dart';
import 'package:ringolingo/pages/main_page.dart';
import 'package:ringolingo/services/idioma_service.dart';
import 'package:ringolingo/theme/cores.dart';
import 'package:ringolingo/widgets/bandeira_idioma.dart';

/// Escolha do idioma do app (pt/es/fr) e do idioma para aprender (en/es/fr).
class LanguageSelectionPage extends StatefulWidget {
  /// true logo depois do cadastro (sem botão de voltar).
  final bool primeiraVez;

  const LanguageSelectionPage({super.key, this.primeiraVez = false});

  @override
  State<LanguageSelectionPage> createState() => _LanguageSelectionPageState();
}

class _LanguageSelectionPageState extends State<LanguageSelectionPage> {
  late String _idiomaApp = IdiomaService.app.value;
  late String _aprendizado = IdiomaService.aprendizado;
  bool _salvando = false;

  // Cada idioma aparece escrito nele mesmo, como em qualquer seletor de idioma.
  static const _nomesNativos = {
    'pt': 'Português',
    'es': 'Español',
    'fr': 'Français',
  };

  void _escolherApp(String codigo) => setState(() => _idiomaApp = codigo);

  Future<void> _salvar() async {
    setState(() => _salvando = true);
    final ok = await IdiomaService.salvar(
      idiomaApp: _idiomaApp,
      idiomaAprendizado: _aprendizado,
    );
    if (!mounted) return;
    setState(() => _salvando = false);

    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.t.erroSalvarIdiomas),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }
    MainPage.irPara(MainPage.inicio);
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
        title: Text(t.idiomasTitulo),
        automaticallyImplyLeading: !widget.primeiraVez,
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
                children: [
                  _titulo(t.idiomaDoApp, t.idiomaDoAppDescricao),
                  for (final codigo in IdiomaService.idiomasApp)
                    _cartao(
                      codigo: codigo,
                      nome: _nomesNativos[codigo]!,
                      selecionado: _idiomaApp == codigo,
                      onTap: () => _escolherApp(codigo),
                    ),
                  const SizedBox(height: 24),
                  _titulo(t.queroAprender, t.queroAprenderDescricao),
                  for (final codigo in IdiomaService.idiomasAprendizado)
                    _cartao(
                      codigo: codigo,
                      nome: t.nomeIdioma(codigo),
                      selecionado: _aprendizado == codigo,
                      onTap: () => setState(() => _aprendizado = codigo),
                    ),
                  if (_aprendizado == _idiomaApp) ...[
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: context.corFundoAviso,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.headphones_rounded,
                            size: 18,
                            color: context.corTexto,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              t.modoImersao,
                              style: TextStyle(
                                fontSize: 13,
                                color: context.corTexto,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                  ],
                  const SizedBox(height: 8),
                  Text(
                    t.conversasSeparadasPorIdioma,
                    style: TextStyle(
                      fontSize: 12,
                      color: context.corTextoSuave,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
              child: SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton(
                  onPressed: _salvando ? null : _salvar,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Cores.azul,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: _salvando
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          widget.primeiraVez ? t.comecarAAprender : t.salvar,
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _titulo(String titulo, String descricao) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            titulo,
            style: GoogleFonts.poppins(
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            descricao,
            style: TextStyle(fontSize: 13, color: context.corTextoSuave),
          ),
        ],
      ),
    );
  }

  Widget _cartao({
    required String codigo,
    required String nome,
    required bool selecionado,
    required VoidCallback onTap,
    bool habilitado = true,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Opacity(
        opacity: habilitado ? 1 : 0.4,
        child: GestureDetector(
          onTap: habilitado ? onTap : null,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: selecionado ? Cores.azul : context.corBolha,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: selecionado ? Cores.azulEscuro : Colors.transparent,
                width: 2,
              ),
            ),
            child: Row(
              children: [
                BandeiraIdioma(codigo: codigo, altura: 24),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    nome,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: selecionado ? Colors.white : context.corTexto,
                    ),
                  ),
                ),
                if (selecionado)
                  const Icon(Icons.check_circle, color: Colors.white, size: 22),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
