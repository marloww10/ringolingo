import 'dart:convert';

import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:ringolingo/pages/termos_page.dart';
import 'package:ringolingo/pages/inicio_page.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:ringolingo/providers/auth_provider.dart';
import 'package:ringolingo/services/api_service.dart';
import 'package:ringolingo/services/login_social_service.dart';
import 'package:ringolingo/services/navegacao.dart';
import 'package:ringolingo/services/tema_service.dart';
import 'package:ringolingo/services/idioma_service.dart';
import 'package:ringolingo/services/som_service.dart';
import 'package:ringolingo/l10n/l10n.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:ringolingo/theme/cores.dart';

bool _loginSocialEmAndamento = false;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AuthProvider().carregarSessao();
  await TemaService.carregar();
  await IdiomaService.carregar();
  await SomService.carregar();
  SomService.preparar();
  // Configuráveis com --dart-define (ex.: um projeto Supabase de testes).
  // A anon key é pública por natureza: a segurança vem das regras do Supabase.
  await Supabase.initialize(
    url: const String.fromEnvironment(
      'SUPABASE_URL',
      defaultValue: 'https://bdzfsdduaqngcivxpplj.supabase.co',
    ),
    anonKey: const String.fromEnvironment(
      'SUPABASE_ANON_KEY',
      defaultValue:
          'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImJkemZzZGR1YXFuZ2NpdnhwcGxqIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzQ2MTQzMjIsImV4cCI6MjA5MDE5MDMyMn0.jPNVG_9tDcthrEw3okcsv6w9J3ljSfcLKbCVdwudr3Y',
    ),
  );

  // Listener do Supabase — captura o retorno do OAuth do Google
  Supabase.instance.client.auth.onAuthStateChange.listen(
    (data) async {
      final session = data.session;
      debugPrint(
        '[loginSocial] evento do Supabase: ${data.event.name} '
        '(sessão: ${session != null ? 'sim' : 'não'})',
      );
      if (session == null) return;

      // Evita processar se o usuário já está logado pelo nosso sistema
      if (AuthProvider().estaLogado) return;
      // O Supabase pode disparar mais de um evento seguido (signedIn,
      // tokenRefreshed...): processa um de cada vez.
      if (_loginSocialEmAndamento) return;
      _loginSocialEmAndamento = true;
      LoginSocialService.carregando.value = true;

      // O servidor no Render "dorme" sem uso e pode levar ~50s para acordar.
      mostrarAviso(Textos.atual.entrandoAguarde, longo: true);

      try {
        final nomeGoogle =
            session.user.userMetadata?['full_name']?.toString() ?? '';

        // queryParameters codifica espaços e acentos do nome corretamente.
        final uri = Uri.parse('${ApiService.baseUrl}/Controller/loginSocial')
            .replace(
              queryParameters: {if (nomeGoogle.isNotEmpty) 'nome': nomeGoogle},
            );

        debugPrint('[loginSocial] chamando o backend...');
        final response = await http
            .get(
              uri,
              headers: {'Authorization': 'Bearer ${session.accessToken}'},
            )
            .timeout(const Duration(seconds: 70));
        debugPrint('[loginSocial] backend respondeu ${response.statusCode}');

        if (response.statusCode == 200) {
          final body = jsonDecode(response.body);
          final dados = body['dados'];

          if (dados != null) {
            await AuthProvider().salvarSessao(
              token: dados['token'],
              nome: dados['nome'],
              id: dados['id'] as int,
              nivel: (dados['nivel'] ?? 1) as int,
              xpTotal: (dados['xpTotal'] ?? 0) as int,
              xpDoNivel: (dados['xpDoNivel'] ?? 0) as int,
              termosPendentes: dados['termosPendentes'] == true,
            );
            final foto = dados['fotoUrl'];
            if (foto is String && foto.isNotEmpty) {
              AuthProvider().atualizarFoto(foto);
            }
            await IdiomaService.sincronizarAposLogin(dados);

            scaffoldMessengerKey.currentState?.hideCurrentSnackBar();
            navigatorKey.currentState?.pushAndRemoveUntil(
              MaterialPageRoute(builder: (_) => telaDepoisDoLogin()),
              (route) => false,
            );
          } else {
            // Sem o corpo no log: ele pode ter dados pessoais (e o log do
            // Android aparece até no app de produção).
            debugPrint('[loginSocial] login recusado pelo servidor');
            final emailEmUso =
                body['mensagem']?.toString().startsWith(
                  'Este e-mail já tem uma conta',
                ) ==
                true;
            // Sai do Supabase para não ficar preso numa sessão que o servidor recusou.
            await Supabase.instance.client.auth.signOut();
            mostrarAviso(
              emailEmUso
                  ? Textos.atual.emailJaTemConta
                  : Textos.atual.erroLoginGoogle,
              erro: true,
            );
          }
        } else {
          debugPrint('[loginSocial] erro ${response.statusCode}');
          mostrarAviso(
            Textos.atual.erroLoginGoogleCodigo('${response.statusCode}'),
            erro: true,
          );
        }
      } catch (e) {
        debugPrint('Erro ao conectar com backend no loginSocial: $e');
        mostrarAviso(Textos.atual.servidorNaoRespondeu, erro: true);
      } finally {
        _loginSocialEmAndamento = false;
        LoginSocialService.carregando.value = false;
      }
    },
    onError: (Object e) {
      // Ex.: falha ao trocar o código do Google pela sessão do Supabase.
      debugPrint('[loginSocial] erro do Supabase: $e');
      mostrarAviso(Textos.atual.erroLoginGoogle, erro: true);
      LoginSocialService.carregando.value = false;
    },
  );

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  /// Mesmo visual nos dois temas; só as cores de fundo e texto mudam.
  static ThemeData _tema(Brightness brilho) {
    final escuro = brilho == Brightness.dark;
    return ThemeData(
      brightness: brilho,
      // Telas entram deslizando e esmaecendo; no iPhone, o padrão do iOS
      // (com o gesto de voltar arrastando).
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.fuchsia: FadeForwardsPageTransitionsBuilder(),
        },
      ),
      textTheme: TextTheme(
        bodyLarge: GoogleFonts.nunito(),
        bodyMedium: GoogleFonts.nunito(),
        titleLarge: GoogleFonts.poppins(
          fontWeight: FontWeight.bold,
          fontSize: 38,
          color: Cores.azul,
        ),
      ),
      appBarTheme: AppBarTheme(
        titleTextStyle: GoogleFonts.poppins(
          fontSize: 20,
          fontWeight: FontWeight.bold,
          color: escuro ? Colors.white : Colors.black,
        ),
        centerTitle: true,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        contentPadding: const EdgeInsets.symmetric(
          vertical: 15,
          horizontal: 20,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.grey, width: 2),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Cores.azul, width: 2),
        ),
      ),
      scaffoldBackgroundColor: escuro ? const Color(0xFF12161C) : Cores.fundo,
      cardColor: escuro ? const Color(0xFF1E242C) : Colors.white,
      colorScheme: ColorScheme.fromSeed(
        seedColor: Cores.azul,
        brightness: brilho,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Reconstrói o app ao trocar o tema ou o idioma.
    return ListenableBuilder(
      listenable: Listenable.merge([TemaService.modo, IdiomaService.app]),
      builder: (context, _) => MaterialApp(
        navigatorKey: navigatorKey,
        scaffoldMessengerKey: scaffoldMessengerKey,
        debugShowCheckedModeBanner: false,
        title: 'RingoLingo',
        theme: _tema(Brightness.light),
        darkTheme: _tema(Brightness.dark),
        themeMode: TemaService.modo.value,
        locale: Locale(IdiomaService.app.value),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        // Acompanha o tamanho de fonte do celular, mas até 130%: acima disso
        // cards, botões e a barra (que têm altura fixa) começam a cortar texto.
        builder: (context, child) => MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.3,
          child: child!,
        ),
        home: AuthProvider().estaLogado
            ? telaDepoisDoLogin()
            : const InicioPage(),
      ),
    );
  }
}
