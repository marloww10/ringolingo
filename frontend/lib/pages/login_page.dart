import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:ringolingo/pages/cadastro_page.dart';
import 'package:ringolingo/pages/esqueci_senha_page.dart';
import 'package:ringolingo/pages/main_page.dart';
import 'package:ringolingo/pages/teladecarregamento_page.dart';
import 'package:ringolingo/services/login_social_service.dart';
import 'package:ringolingo/providers/auth_provider.dart';
import 'package:ringolingo/services/analytics_service.dart';
import 'package:ringolingo/services/api_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:ringolingo/theme/cores.dart';
import 'package:ringolingo/l10n/l10n.dart';
import 'package:ringolingo/services/idioma_service.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _emailController = TextEditingController();
  final _senhaController = TextEditingController();
  bool carregando = false;
  bool _ocultarSenha = true;

  @override
  void dispose() {
    _emailController.dispose();
    _senhaController.dispose();
    super.dispose();
  }

  Future<void> _fazerLogin() async {
    setState(() => carregando = true);
    final resposta = await ApiService.loginUsuario(
      email: _emailController.text.trim(),
      senha: _senhaController.text.trim(),
    );
    setState(() => carregando = false);

    if (resposta.sucesso) {
      await AnalyticsService.loginSucesso();
      final dados = resposta.dados;
      AuthProvider().salvarSessao(
        token: dados['token'],
        nome: dados['nome'],
        id: dados['id'] as int,
        nivel: (dados['nivel'] ?? 1) as int,
        xpTotal: (dados['xpTotal'] ?? 0) as int,
        xpDoNivel: (dados['xpDoNivel'] ?? 0) as int,
      );
      final foto = dados['fotoUrl'];
      if (foto is String && foto.isNotEmpty) AuthProvider().atualizarFoto(foto);
      await IdiomaService.sincronizarAposLogin(dados);
      if (mounted) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const MainPage()),
          (route) => false,
        );
      }
    } else {
      await AnalyticsService.erroLogin(resposta.mensagem); // ← NOVO
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(resposta.mensagem),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: LoginSocialService.carregando,
      builder: (context, carregandoSocial, _) => carregando || carregandoSocial
          ? const TeladecarregamentoPage()
          : _conteudo(context),
    );
  }

  Widget _conteudo(BuildContext context) {
    return Scaffold(
      appBar: AppBar(centerTitle: true, title: Text(context.t.login)),
      body: // Rola quando a tela é baixa (celular pequeno, teclado aberto ou fonte
          // grande); quando sobra espaço, o Spacer mantém o layout de antes.
          LayoutBuilder(
            builder: (context, limites) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: limites.maxHeight),
                child: IntrinsicHeight(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 50,
                      horizontal: 20,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        TextField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          decoration: InputDecoration(
                            hintText: context.t.email,
                          ),
                        ),
                        const SizedBox(height: 15),
                        TextField(
                          controller: _senhaController,
                          obscureText: _ocultarSenha,
                          decoration: InputDecoration(
                            hintText: context.t.senha,
                            suffixIcon: IconButton(
                              onPressed: () {
                                setState(() => _ocultarSenha = !_ocultarSenha);
                              },
                              icon: Icon(
                                _ocultarSenha
                                    ? Icons.visibility
                                    : Icons.visibility_off,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        InkWell(
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => EsquecisenhaPage(),
                              ),
                            );
                          },
                          child: Text(
                            context.t.esqueciMinhaSenha,
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        const SizedBox(height: 30),
                        SizedBox(
                          width: double.infinity,
                          height: 60,
                          child: Material(
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: carregando ? null : _fazerLogin,
                              child: Ink(
                                decoration: BoxDecoration(
                                  color: const Color.fromARGB(
                                    15,
                                    255,
                                    255,
                                    255,
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                  border: const Border(
                                    bottom: BorderSide(
                                      width: 6,
                                      color: Cores.azul,
                                    ),
                                    left: BorderSide(
                                      width: 2,
                                      color: Cores.azul,
                                    ),
                                    right: BorderSide(
                                      width: 2,
                                      color: Cores.azul,
                                    ),
                                    top: BorderSide(
                                      width: 2,
                                      color: Cores.azul,
                                    ),
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      context.t.entrar,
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
                        SizedBox(height: 45),
                        Row(
                          children: [
                            // 1. Linha da esquerda
                            Expanded(
                              child: Divider(
                                color: context.corTextoForte, // Cor da linha
                                thickness: 2, // Grossura da linha
                              ),
                            ),

                            // 2. O Texto no meio (com um espacinho do lado)
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16.0,
                              ),
                              child: Text(
                                "ou",
                                style: TextStyle(
                                  color: context.corTextoForte,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Divider(
                                color: context.corTextoForte,
                                thickness: 2,
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 45),
                        Material(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () async {
                              // O carregamento só aparece quando o Google devolver o
                              // login (ver LoginSocialService).
                              LoginSocialService.acordarServidor();

                              try {
                                await Supabase.instance.client.auth
                                    .signInWithOAuth(
                                      OAuthProvider.google,
                                      redirectTo: 'ringolingo://login-callback',
                                      authScreenLaunchMode:
                                          LaunchMode.inAppWebView,
                                    );
                              } catch (erro) {
                                if (mounted) {
                                  setState(() => carregando = false);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(context.t.erroAbrirGoogle),
                                      backgroundColor: Colors.redAccent,
                                    ),
                                  );
                                }
                              }
                            },
                            child: Ink(
                              decoration: BoxDecoration(
                                color: Color.fromARGB(15, 255, 255, 255),
                                borderRadius: BorderRadius.circular(12),
                                border: Border(
                                  bottom: BorderSide(
                                    width: 6,
                                    color: Cores.azul,
                                  ),
                                  left: BorderSide(width: 2, color: Cores.azul),
                                  right: BorderSide(
                                    width: 2,
                                    color: Cores.azul,
                                  ),
                                  top: BorderSide(width: 2, color: Cores.azul),
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                  horizontal: 20,
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.start,
                                  children: [
                                    SvgPicture.asset(
                                      "lib/assets/google-icon.svg",
                                      height: 25,
                                    ),
                                    SizedBox(width: 40),
                                    Flexible(
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          context.t.continuarGoogle,
                                          style: TextStyle(
                                            fontSize: 20,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        SizedBox(height: 15),
                        Material(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () {},
                            child: Ink(
                              decoration: BoxDecoration(
                                color: Color.fromARGB(15, 255, 255, 255),
                                borderRadius: BorderRadius.circular(12),
                                border: Border(
                                  bottom: BorderSide(
                                    width: 6,
                                    color: Cores.azul,
                                  ),
                                  left: BorderSide(width: 2, color: Cores.azul),
                                  right: BorderSide(
                                    width: 2,
                                    color: Cores.azul,
                                  ),
                                  top: BorderSide(width: 2, color: Cores.azul),
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                  horizontal: 20,
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.start,
                                  children: [
                                    SvgPicture.asset(
                                      "lib/assets/facebook.svg",
                                      height: 25,
                                    ),
                                    SizedBox(width: 40),
                                    Flexible(
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          context.t.continuarFacebook,
                                          style: TextStyle(
                                            fontSize: 20,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        SizedBox(height: 45),
                        Spacer(),
                        Center(
                          child: RichText(
                            text: TextSpan(
                              text: context.t.naoTemCadastro,
                              style: TextStyle(
                                color: context.corTexto,
                                fontSize: 16,
                              ),
                              children: [
                                TextSpan(
                                  recognizer: TapGestureRecognizer()
                                    ..onTap = () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (context) => CadastroPage(),
                                        ),
                                      );
                                    },
                                  text: ' ${context.t.cadastreSe}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: Cores.azul,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
    );
  }
}
