// Testes das telas principais. A API é simulada com `http.runWithClient`
// (nenhuma chamada sai para a internet).
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ringolingo/l10n/l10n.dart';
import 'package:ringolingo/models/cena_model.dart';
import 'package:ringolingo/models/ringo_model.dart';
import 'package:ringolingo/pages/cadastro_page.dart';
import 'package:ringolingo/pages/chat_page.dart';
import 'package:ringolingo/pages/language_selection_page.dart';
import 'package:ringolingo/pages/login_page.dart';
import 'package:ringolingo/pages/termos_page.dart';
import 'package:ringolingo/providers/auth_provider.dart';
import 'package:ringolingo/services/idioma_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _app(Widget tela) => MaterialApp(
  locale: Locale(IdiomaService.app.value),
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  home: tela,
);

/// API falsa: responde conforme o caminho, e guarda o que foi pedido.
class _ApiFalsa {
  final pedidos = <http.Request>[];
  final Map<String, http.Response Function(http.Request)> rotas;

  _ApiFalsa(this.rotas);

  MockClient get cliente => MockClient((pedido) async {
    pedidos.add(pedido);
    for (final rota in rotas.entries) {
      if (pedido.url.path.endsWith(rota.key)) return rota.value(pedido);
    }
    return http.Response('[]', 200);
  });
}

http.Response _json(Object corpo, [int status = 200]) => http.Response(
  jsonEncode(corpo),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  // Tela de celular comum (360x800).
  void telaDeCelular(WidgetTester tester) {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    IdiomaService.app.value = 'pt';
    IdiomaService.aprendizado = 'en';
    AuthProvider().encerrarSessao();
  });

  group('Login', () {
    testWidgets('senha errada mostra a mensagem traduzida', (tester) async {
      telaDeCelular(tester);
      final api = _ApiFalsa({
        '/Controller/LoginUsuario': (_) =>
            _json({'status': false, 'mensagem': 'Credencias inválidadas'}),
      });

      await http.runWithClient(() async {
        await tester.pumpWidget(_app(const LoginPage()));
        await tester.enterText(find.byType(TextField).at(0), 'ana@teste.com');
        await tester.enterText(find.byType(TextField).at(1), 'errada');
        await tester.tap(find.text('Entrar'));
        await tester.pumpAndSettle();
      }, () => api.cliente);

      expect(find.text('Email ou senha incorretos.'), findsOneWidget);
      expect(AuthProvider().estaLogado, isFalse);
      final corpo = jsonDecode(api.pedidos.single.body) as Map;
      expect(corpo['email'], 'ana@teste.com');
    });

    testWidgets('a tela aparece em espanhol quando o app está em espanhol', (
      tester,
    ) async {
      telaDeCelular(tester);
      IdiomaService.app.value = 'es';
      await tester.pumpWidget(_app(const LoginPage()));
      await tester.pumpAndSettle();

      expect(find.text('Olvidé mi contraseña'), findsOneWidget);
      expect(find.text('Entrar'), findsOneWidget);
    });
  });

  group('LGPD', () {
    testWidgets('cadastro só envia com os termos aceitos e 13+', (
      tester,
    ) async {
      telaDeCelular(tester);
      final api = _ApiFalsa({
        '/Controller/CadastroUsuario': (_) =>
            _json({'status': false, 'mensagem': 'Email já cadastrado'}),
      });

      await http.runWithClient(() async {
        await tester.pumpWidget(_app(const CadastroPage()));
        await tester.enterText(find.byType(TextField).at(0), 'Ana');
        await tester.enterText(find.byType(TextField).at(1), 'ana@teste.com');
        await tester.enterText(find.byType(TextField).at(2), 'senha1234');
        await tester.enterText(find.byType(TextField).at(3), 'senha1234');
        final botao = find.text('Cadastrar');
        await tester.ensureVisible(botao);
        await tester.tap(botao);
        await tester.pumpAndSettle();
        expect(
          find.text(
            'Para continuar, aceite os Termos e confirme que tem 13 anos ou mais.',
          ),
          findsOneWidget,
        );
        expect(api.pedidos, isEmpty);

        for (final caixa in [
          'Li e aceito os Termos de Uso e a Política de Privacidade',
          'Tenho 13 anos ou mais',
        ]) {
          await tester.ensureVisible(find.text(caixa));
          await tester.tap(find.text(caixa));
        }
        await tester.pump();
        await tester.ensureVisible(botao);
        await tester.tap(botao);
        await tester.pumpAndSettle();
      }, () => api.cliente);

      final corpo = jsonDecode(api.pedidos.single.body) as Map;
      expect(corpo['aceitouTermos'], isTrue);
      expect(corpo['tem13AnosOuMais'], isTrue);
    });

    testWidgets('login com termos pendentes abre a tela de aceite', (
      tester,
    ) async {
      telaDeCelular(tester);
      final api = _ApiFalsa({
        '/Controller/LoginUsuario': (_) => _json({
          'status': true,
          'dados': {
            'token': 'token-de-teste',
            'nome': 'Ana',
            'id': 1,
            'idiomaNativo': 'pt',
            'idiomaAprendizado': 'en',
            'termosPendentes': true,
          },
        }),
      });

      await http.runWithClient(() async {
        await tester.pumpWidget(_app(const LoginPage()));
        await tester.enterText(find.byType(TextField).at(0), 'ana@teste.com');
        await tester.enterText(find.byType(TextField).at(1), 'senha1234');
        await tester.tap(find.text('Entrar'));
        await tester.pumpAndSettle();
      }, () => api.cliente);

      expect(find.byType(TermosPage), findsOneWidget);
      expect(AuthProvider().termosPendentes, isTrue);
    });
  });

  testWidgets('login cabe em tela baixa com fonte grande (rola)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(720, 1100);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
        child: _app(const LoginPage()),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull); // sem overflow
    expect(find.byType(SingleChildScrollView), findsWidgets);
  });

  group('Chat', () {
    final ringo = RingoModel(
      id: 2,
      nome: 'BestFriend',
      imagemUrl: '',
      nivelNecessario: 0,
    );

    Future<void> logar() => AuthProvider().salvarSessao(
      token: 'token-de-teste',
      nome: 'Ana',
      id: 1,
      nivel: 1,
      xpTotal: 0,
      xpDoNivel: 0,
    );

    testWidgets('envia a mensagem e mostra resposta, correção e cena', (
      tester,
    ) async {
      telaDeCelular(tester);
      await logar();
      final api = _ApiFalsa({
        '/Chat/Historico': (_) => _json([]),
        '/Chat/EnviarMensagem': (_) => _json({
          'respostaIa':
              'English:\nNice to meet you, Ana!\n\nPortuguese:\nPrazer, Ana!\n\n'
              'Correction:\nI am 20 years old.\n\nMistake:\ntense',
          'cenaConcluida': false,
          'xpCena': 0,
        }),
      });

      await http.runWithClient(() async {
        await tester.pumpWidget(_app(ChatPage(ringo: ringo)));
        await tester.pumpAndSettle();

        // Conversa vazia: sugere começar no idioma praticado.
        expect(find.textContaining('Diga "Hi!"'), findsOneWidget);

        await tester.enterText(find.byType(TextField), 'I have 20 years');
        await tester.pump();
        await tester.tap(find.byTooltip('Enviar mensagem'));
        await tester.pump(); // mensagem aparece + "digitando"
        await tester.pump(
          const Duration(seconds: 2),
        ); // resposta + animação de XP
      }, () => api.cliente);

      expect(find.text('I have 20 years'), findsOneWidget);
      expect(find.text('Nice to meet you, Ana!'), findsOneWidget);
      expect(find.text('I am 20 years old.'), findsOneWidget);
      // A categoria do erro é interna: não pode aparecer na tela.
      expect(find.textContaining('tense'), findsNothing);

      final envio = api.pedidos.firstWhere(
        (p) => p.url.path.endsWith('/Chat/EnviarMensagem'),
      );
      final corpo = jsonDecode(envio.body) as Map;
      expect(corpo['conteudo'], 'I have 20 years');
      expect(corpo['nomePersona'], 'BestFriend');
      expect(corpo.containsKey('cenaId'), isFalse); // sem cena escolhida
      expect(envio.headers['Authorization'], 'Bearer token-de-teste');
    });

    testWidgets('campo vazio mostra o microfone; com texto, o enviar', (
      tester,
    ) async {
      telaDeCelular(tester);
      await logar();
      final api = _ApiFalsa({'/Chat/Historico': (_) => _json([])});

      await http.runWithClient(() async {
        await tester.pumpWidget(_app(ChatPage(ringo: ringo)));
        await tester.pumpAndSettle();
        expect(find.byTooltip('Falar'), findsOneWidget);

        await tester.enterText(find.byType(TextField), 'Hello');
        await tester.pump();
        expect(find.byTooltip('Enviar mensagem'), findsOneWidget);
      }, () => api.cliente);
    });

    testWidgets('botões do chat seguem as regras de acessibilidade', (
      tester,
    ) async {
      telaDeCelular(tester);
      await logar();
      final semantica = tester.ensureSemantics();
      final api = _ApiFalsa({'/Chat/Historico': (_) => _json([])});

      await http.runWithClient(() async {
        await tester.pumpWidget(_app(ChatPage(ringo: ringo)));
        await tester.pumpAndSettle();
      }, () => api.cliente);

      // Todo botão tem nome para o leitor de tela e área de toque suficiente.
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      semantica.dispose();
    });
  });

  group('Cenas', () {
    final garcom = RingoModel(
      id: 3,
      nome: 'Garçom',
      imagemUrl: '',
      nivelNecessario: 0,
    );
    const cena = CenaModel(
      id: 'pedir_cafe',
      nomePersona: 'Garçom',
      dificuldade: 'facil',
      passos: 3,
      xp: 50,
    );

    String fala(String texto, {String correcao = ''}) =>
        'English:\n$texto\n\nPortuguese:\ntradução'
        '${correcao.isEmpty ? '' : '\n\nCorrection:\n$correcao'}';

    testWidgets('o Ringo abre a cena, os passos avançam e o resumo aparece', (
      tester,
    ) async {
      telaDeCelular(tester);
      await AuthProvider().salvarSessao(
        token: 'token-de-teste',
        nome: 'Ana',
        id: 1,
        nivel: 1,
        xpTotal: 0,
        xpDoNivel: 0,
      );

      final respostas = [
        {
          'respostaIa': fala('One coffee!'),
          'passosFeitos': [1],
          'concluida': false,
          'xpGanho': 0,
        },
        {
          'respostaIa': fala('Here is the bill. Bye!'),
          'passosFeitos': [1, 2, 3],
          'concluida': true,
          'xpGanho': 50,
          'xpJaGanhoHoje': false,
          'resumo': {
            'mensagens': 2,
            'minutos': 3,
            'correcoes': [
              {
                'original': 'How much cost?',
                'correcao': 'How much does it cost?',
              },
            ],
          },
        },
      ];
      final api = _ApiFalsa({
        '/Chat/Cenas/Iniciar': (_) => _json({
          'sessaoId': 7,
          'passosFeitos': [],
          'concluida': false,
          'mensagens': [
            {
              'id': 1,
              'conteudo': fala('Welcome to Café Ringo!'),
              'ehIa': true,
              'enviadaEm': '2026-11-24T10:00:00',
            },
          ],
        }),
        '/Chat/Cenas/Enviar': (_) => _json(respostas.removeAt(0)),
      });

      await http.runWithClient(() async {
        await tester.pumpWidget(_app(ChatPage(ringo: garcom, cena: cena)));
        await tester.pumpAndSettle();

        // Título da cena, fala de abertura e o primeiro passo.
        expect(find.text('Pedir um café'), findsOneWidget);
        expect(find.text('Welcome to Café Ringo!'), findsOneWidget);
        expect(find.text('Passo 1 de 3'), findsOneWidget);
        expect(find.text('Pedir uma bebida'), findsOneWidget);
        expect(find.byTooltip('Reiniciar conversa'), findsNothing);

        // A dica explica o passo, sem a frase pronta.
        await tester.tap(find.text('Dica do passo'));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Diga o que você quer beber'),
          findsOneWidget,
        );

        await tester.enterText(find.byType(TextField), 'A coffee, please');
        await tester.pump();
        await tester.tap(find.byTooltip('Enviar mensagem'));
        await tester.pump();
        await tester.pump(const Duration(seconds: 2));
        expect(find.text('Passo 2 de 3'), findsOneWidget);
        expect(find.text('Perguntar o preço'), findsOneWidget);

        await tester.enterText(find.byType(TextField), 'How much? The bill');
        await tester.pump();
        await tester.tap(find.byTooltip('Enviar mensagem'));
        await tester.pump();
        await tester.pump(const Duration(seconds: 2)); // abre o resumo
        await tester.pumpAndSettle();
      }, () => api.cliente);

      expect(find.text('Cena concluída'), findsOneWidget);
      expect(find.text('+50 XP'), findsOneWidget);
      expect(find.text('How much does it cost?'), findsOneWidget);
      expect(find.text('Repetir cena'), findsOneWidget);

      final envio = api.pedidos.firstWhere(
        (p) => p.url.path.endsWith('/Chat/Cenas/Enviar'),
      );
      final corpo = jsonDecode(envio.body) as Map;
      expect(corpo['sessaoId'], 7);
      expect(corpo['conteudo'], 'A coffee, please');
      // Nada foi para o chat normal.
      expect(
        api.pedidos.where((p) => p.url.path.endsWith('/Chat/EnviarMensagem')),
        isEmpty,
      );
    });

    testWidgets('se não der para abrir a cena, mostra tentar de novo', (
      tester,
    ) async {
      telaDeCelular(tester);
      await AuthProvider().salvarSessao(
        token: 'token-de-teste',
        nome: 'Ana',
        id: 1,
        nivel: 1,
        xpTotal: 0,
        xpDoNivel: 0,
      );
      final api = _ApiFalsa({
        '/Chat/Cenas/Iniciar': (_) => _json({'mensagem': 'fora do ar'}, 503),
      });

      await http.runWithClient(() async {
        await tester.pumpWidget(_app(ChatPage(ringo: garcom, cena: cena)));
        await tester.pumpAndSettle();
      }, () => api.cliente);

      expect(find.text('Não foi possível começar a cena.'), findsOneWidget);
      expect(find.text('Tentar novamente'), findsOneWidget);
    });
  });

  group('Idiomas', () {
    testWidgets('troca o idioma do app e o idioma praticado', (tester) async {
      telaDeCelular(tester);
      await tester.pumpWidget(_app(const LanguageSelectionPage()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Español'));
      await tester.tap(find.text('Francês'));
      await tester.pump();
      await tester.tap(find.text('Salvar'));
      await tester.pump();

      expect(IdiomaService.app.value, 'es');
      expect(IdiomaService.aprendizado, 'fr');
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('idioma_app'), 'es');
      expect(prefs.getString('idioma_aprendizado'), 'fr');
    });

    testWidgets('mesmo idioma nos dois mostra o aviso de imersão', (
      tester,
    ) async {
      telaDeCelular(tester);
      await tester.pumpWidget(_app(const LanguageSelectionPage()));
      await tester.pumpAndSettle();
      expect(find.textContaining('Modo imersão'), findsNothing);

      await tester.tap(find.text('Français'));
      await tester.tap(find.text('Francês'));
      await tester.pump();

      expect(find.textContaining('Modo imersão'), findsOneWidget);
    });
  });
}
