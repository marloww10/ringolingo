import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/svg.dart';
import 'package:lottie/lottie.dart';
import 'package:ringolingo/pages/cadastro_page.dart';
import 'package:ringolingo/pages/login_page.dart';
import 'package:ringolingo/pages/teladecarregamento_page.dart';
import 'package:ringolingo/services/login_social_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:ringolingo/theme/cores.dart';
import 'package:ringolingo/l10n/l10n.dart';

class InicioPage extends StatefulWidget {
  const InicioPage({super.key});

  @override
  State<InicioPage> createState() => _InicioPageState();
}

class _InicioPageState extends State<InicioPage> {
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: LoginSocialService.carregando,
      builder: (context, carregandoSocial, _) => carregandoSocial
          ? const TeladecarregamentoPage()
          : _conteudo(context),
    );
  }

  Widget _conteudo(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        showDialog(
          context: context,
          builder: (BuildContext dialogContext) {
            return AlertDialog(
              title: Text(context.t.sairDoApp),
              content: Text(context.t.desejaSairDoApp),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: Text(
                    context.t.nao,
                    style: TextStyle(color: context.corTextoForte),
                  ),
                ),
                TextButton(
                  onPressed: () {
                    Navigator.pop(dialogContext);
                    SystemNavigator.pop();
                  },
                  child: Text(
                    context.t.simSair,
                    style: TextStyle(
                      color: Colors.redAccent,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
      child: Scaffold(
        body: SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: MediaQuery.of(context).size.height,
            ),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 20,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Lottie.asset(
                      'lib/assets/ringoSaudacao.json',
                      width: (MediaQuery.of(context).size.height * 0.40).clamp(
                        300.0,
                        double.infinity,
                      ),
                      height: (MediaQuery.of(context).size.height * 0.40).clamp(
                        300.0,
                        double.infinity,
                      ),
                    ),
                    Text(
                      context.t.bemVindo,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    SizedBox(
                      height: MediaQuery.of(context).size.height * 0.010,
                    ),
                    Text(
                      context.t.facaLogin,
                      style: TextStyle(fontSize: 20),
                      textAlign: TextAlign.center,
                    ),
                    SizedBox(
                      height: MediaQuery.of(context).size.height * 0.015,
                    ),
                    SizedBox(
                      width: double.infinity,
                      height: 60,
                      child: Material(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () async {
                            // O carregamento só aparece quando o Google
                            // devolver o login (ver LoginSocialService).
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
                                bottom: BorderSide(width: 6, color: Cores.azul),
                                left: BorderSide(width: 2, color: Cores.azul),
                                right: BorderSide(width: 2, color: Cores.azul),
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
                    ),
                    SizedBox(
                      height: MediaQuery.of(context).size.height * 0.015,
                    ),
                    SizedBox(
                      width: double.infinity,
                      height: 60,
                      child: Material(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => LoginPage(),
                              ),
                            );
                          },
                          child: Ink(
                            decoration: BoxDecoration(
                              color: Cores.azul,
                              borderRadius: BorderRadius.circular(12),
                              border: Border(
                                bottom: BorderSide(
                                  width: 6,
                                  color: Cores.azulEscuro,
                                ),
                                left: BorderSide(
                                  width: 2,
                                  color: Cores.azulEscuro,
                                ),
                                right: BorderSide(
                                  width: 2,
                                  color: Cores.azulEscuro,
                                ),
                                top: BorderSide(
                                  width: 2,
                                  color: Cores.azulEscuro,
                                ),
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
                                  Icon(
                                    Icons.email,
                                    size: 25,
                                    color: Color.fromARGB(255, 255, 255, 255),
                                  ),
                                  SizedBox(width: 40),
                                  Flexible(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        context.t.continuarEmail,
                                        style: TextStyle(
                                          fontSize: 20,
                                          fontWeight: FontWeight.bold,
                                          color: Color.fromARGB(
                                            255,
                                            255,
                                            255,
                                            255,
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
                      ),
                    ),
                    SizedBox(
                      height: MediaQuery.of(context).size.height * 0.015,
                    ),
                    SizedBox(
                      width: double.infinity,
                      height: 60,
                      child: Material(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () {},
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
                    ),
                    SizedBox(
                      height: MediaQuery.of(context).size.height * 0.015,
                    ),
                    RichText(
                      text: TextSpan(
                        text: context.t.naoTemCadastro,
                        style: TextStyle(color: context.corTexto, fontSize: 16),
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
