import 'package:flutter/material.dart';
import 'package:ringolingo/widgets/aceite_termos.dart';
import 'package:ringolingo/utils/validacao.dart';
import 'package:ringolingo/pages/language_selection_page.dart';
import 'package:ringolingo/pages/teladecarregamento_page.dart';
import 'package:ringolingo/providers/auth_provider.dart';
import 'package:ringolingo/services/api_service.dart';
import 'package:ringolingo/theme/cores.dart';
import 'package:ringolingo/l10n/l10n.dart';

class CadastroPage extends StatefulWidget {
  const CadastroPage({super.key});

  @override
  State<CadastroPage> createState() => _CadastroPageState();
}

class _CadastroPageState extends State<CadastroPage> {
  final _nomeController = TextEditingController();
  final _emailController = TextEditingController();
  final _senhaController = TextEditingController();
  final _confirmarSenhaController = TextEditingController();
  bool carregando = false;
  bool _ocultarSenha = true;
  bool _ocultarConfirmarSenha = true;
  bool _aceitouTermos = false;
  bool _tem13Anos = false;

  @override
  void dispose() {
    _nomeController.dispose();
    _emailController.dispose();
    _senhaController.dispose();
    super.dispose();
  }

  Future<void> _cadastrar() async {
    setState(() => carregando = true);

    final respostaCadastro = await ApiService.cadastrarUsuario(
      nome: _nomeController.text.trim(),
      email: _emailController.text.trim(),
      senha: _senhaController.text.trim(),
      aceitouTermos: _aceitouTermos,
      tem13AnosOuMais: _tem13Anos,
    );

    if (!respostaCadastro.sucesso) {
      setState(() => carregando = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(respostaCadastro.mensagem),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    final respostaLogin = await ApiService.loginUsuario(
      email: _emailController.text.trim(),
      senha: _senhaController.text.trim(),
    );

    setState(() => carregando = false);

    if (respostaLogin.sucesso) {
      AuthProvider().salvarSessao(
        token: respostaLogin.dados['token'],
        nome: respostaLogin.dados['nome'],
        id: respostaLogin.dados['id'],
        nivel: respostaLogin.dados['nivel'] ?? 1,
        xpTotal:
            respostaLogin.dados['xpTotal'] ??
            respostaLogin.dados['xPTotal'] ??
            0,
        xpDoNivel: respostaLogin.dados['xpDoNivel'] ?? 0,
        termosPendentes: respostaLogin.dados['termosPendentes'] == true,
      );
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => const LanguageSelectionPage(primeiraVez: true),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (carregando) return const TeladecarregamentoPage();
    return Scaffold(
      appBar: AppBar(
        title: Text(context.t.cadastro, style: TextStyle()),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        child: Center(
          child: Padding(
            padding: EdgeInsetsGeometry.symmetric(vertical: 50, horizontal: 20),
            child: Column(
              children: [
                TextField(
                  controller: _nomeController,
                  decoration: InputDecoration(hintText: context.t.nome),
                ),
                SizedBox(height: 15),
                TextField(
                  controller: _emailController,
                  decoration: InputDecoration(hintText: context.t.email),
                ),
                SizedBox(height: 15),
                TextField(
                  controller: _senhaController,
                  obscureText: _ocultarSenha,
                  decoration: InputDecoration(
                    hintText: context.t.senha,
                    suffixIcon: IconButton(
                      onPressed: () {
                        setState(() {
                          _ocultarSenha = !_ocultarSenha;
                        });
                      },
                      icon: Icon(
                        _ocultarSenha ? Icons.visibility : Icons.visibility_off,
                      ),
                    ),
                  ),
                ),
                SizedBox(height: 15),
                TextField(
                  controller: _confirmarSenhaController,
                  obscureText: _ocultarConfirmarSenha,
                  decoration: InputDecoration(
                    hintText: context.t.confirmarSenha,
                    suffixIcon: IconButton(
                      onPressed: () {
                        setState(() {
                          _ocultarConfirmarSenha = !_ocultarConfirmarSenha;
                        });
                      },
                      icon: Icon(
                        _ocultarConfirmarSenha
                            ? Icons.visibility
                            : Icons.visibility_off,
                      ),
                    ),
                  ),
                ),
                SizedBox(height: 15),
                // LGPD: aceite dos Termos/Política e idade mínima.
                AceiteTermos(
                  aceito: _aceitouTermos,
                  tem13Anos: _tem13Anos,
                  aoMudarAceite: (v) => setState(() => _aceitouTermos = v),
                  aoMudarIdade: (v) => setState(() => _tem13Anos = v),
                ),
                SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  height: 60,
                  child: Material(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: carregando
                          ? null
                          : () async {
                              final erro = Validacao.cadastro(
                                context.t,
                                nome: _nomeController.text,
                                email: _emailController.text,
                                senha: _senhaController.text.trim(),
                              );
                              if (erro != null) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(erro),
                                    backgroundColor: Colors.redAccent,
                                  ),
                                );
                                return;
                              }
                              if (!_aceitouTermos || !_tem13Anos) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      context.t.precisaAceitarTermos,
                                    ),
                                    backgroundColor: Colors.redAccent,
                                  ),
                                );
                                return;
                              }
                              if (_confirmarSenhaController.text !=
                                  _senhaController.text) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(context.t.senhasDiferentes),
                                    backgroundColor: Colors.redAccent,
                                  ),
                                );
                                return;
                              }
                              await _cadastrar();
                            },
                      child: Ink(
                        decoration: BoxDecoration(
                          color: Color.fromARGB(15, 255, 255, 255),
                          borderRadius: BorderRadius.circular(12),
                          border: Border(
                            bottom: BorderSide(width: 6, color: Cores.azul),
                            left: BorderSide(width: 2, color: Cores.azul),
                            right: BorderSide(width: 2, color: Cores.azul),
                            top: BorderSide(width: 2, color: Cores.azul),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              context.t.cadastrar,
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
