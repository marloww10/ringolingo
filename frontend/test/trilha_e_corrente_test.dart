// Testes da trilha de cenas e do card da corrente (sequência de dias).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ringolingo/l10n/l10n.dart';
import 'package:ringolingo/models/cena_model.dart';
import 'package:ringolingo/models/sequencia_model.dart';
import 'package:ringolingo/services/idioma_service.dart';
import 'package:ringolingo/widgets/card_corrente.dart';
import 'package:ringolingo/widgets/trilha_cenas.dart';

CenaModel _cena(
  String id,
  String persona, {
  String dificuldade = 'facil',
  int vezes = 0,
  int estrelas = 0,
  bool hoje = false,
  bool bloqueada = false,
  bool emAndamento = false,
}) => CenaModel(
  id: id,
  nomePersona: persona,
  dificuldade: dificuldade,
  passos: 3,
  xp: 50,
  nivelNecessario: bloqueada ? 4 : 0,
  bloqueada: bloqueada,
  concluidaHoje: hoje,
  emAndamento: emAndamento,
  vezesConcluida: vezes,
  estrelas: estrelas,
);

Widget _tela(Widget filho) => MaterialApp(
  locale: const Locale('pt'),
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  home: Scaffold(body: SingleChildScrollView(child: filho)),
);

SequenciaModel _sequencia({
  int atual = 3,
  int pontos = 2,
  bool feita = false,
  bool risco = true,
}) => SequenciaModel(
  atual: atual,
  recorde: 9,
  meta: 5,
  pontosHoje: pontos,
  feitaHoje: feita,
  emRisco: risco,
  segundosAteMeiaNoite: 5 * 3600,
  semana: [
    for (var i = 6; i >= 0; i--)
      DiaDaSemana(
        DateTime(2026, 12, 3).subtract(Duration(days: i)),
        i > 0 && i < 4,
        i == 0,
      ),
  ],
);

void main() {
  setUp(() => IdiomaService.app.value = 'pt');

  group('montarTrilha', () {
    test('temas em ordem; dentro de cada Ringo, fácil antes de médio', () {
      final trilha = montarTrilha([
        _cena('reservar_mesa', 'Garçom', dificuldade: 'medio'),
        _cena('pedir_cafe', 'Garçom'),
        _cena('planejar_fds', 'BestFriend'),
      ]);
      expect(trilha.map((u) => u.tema), ['amigos', 'cafe']);
      expect(trilha[1].paradas.map((p) => p.cena.id), [
        'pedir_cafe',
        'reservar_mesa',
      ]);
    });

    test('a segunda cena do Ringo só libera depois de concluir a primeira', () {
      var trilha = montarTrilha([
        _cena('pedir_cafe', 'Garçom'),
        _cena('reservar_mesa', 'Garçom', dificuldade: 'medio'),
      ]);
      expect(trilha.single.paradas[1].trancada, isTrue);

      trilha = montarTrilha([
        _cena('pedir_cafe', 'Garçom', vezes: 1, estrelas: 2),
        _cena('reservar_mesa', 'Garçom', dificuldade: 'medio'),
      ]);
      expect(trilha.single.paradas[1].liberada, isTrue);
      expect(trilha.single.feitas, 1);
    });

    test('cena já feita antes da trilha existir não fica trancada', () {
      final trilha = montarTrilha([
        _cena('planejar_fds', 'BestFriend'),
        _cena(
          'recomendar_filme',
          'BestFriend',
          dificuldade: 'medio',
          vezes: 1,
          estrelas: 1,
        ),
      ]);
      expect(trilha.single.paradas[1].trancada, isFalse);
    });

    test('Ringo bloqueado por nível fica fora da cena do dia', () {
      final trilha = montarTrilha([
        _cena('apresentar_se', 'Entrevistador', bloqueada: true),
        _cena('planejar_fds', 'BestFriend', vezes: 1, hoje: true, estrelas: 3),
      ]);
      expect(cenaDoDia(trilha), isNull);
    });
  });

  group('cenaDoDia', () {
    test('prefere a que está em andamento, depois a nunca feita', () {
      final cenas = [
        _cena('planejar_fds', 'BestFriend', vezes: 1, estrelas: 2),
        _cena('recomendar_filme', 'BestFriend', dificuldade: 'medio'),
        _cena('pedir_cafe', 'Garçom', emAndamento: true),
      ];
      expect(cenaDoDia(montarTrilha(cenas))!.id, 'pedir_cafe');
      expect(
        cenaDoDia(montarTrilha(cenas.take(2).toList()))!.id,
        'recomendar_filme',
      );
    });

    test('tudo feito: repetir a que não tem 3 estrelas', () {
      final trilha = montarTrilha([
        _cena('planejar_fds', 'BestFriend', vezes: 2, estrelas: 3),
        _cena(
          'recomendar_filme',
          'BestFriend',
          dificuldade: 'medio',
          vezes: 1,
          estrelas: 1,
        ),
      ]);
      expect(cenaDoDia(trilha)!.id, 'recomendar_filme');
    });
  });

  testWidgets('trilha: cena do dia abre; cena trancada explica o que falta', (
    tester,
  ) async {
    final abertas = <String>[];
    await tester.pumpWidget(
      _tela(
        TrilhaCenas(
          cenas: [
            _cena('pedir_cafe', 'Garçom'),
            _cena('reservar_mesa', 'Garçom', dificuldade: 'medio'),
          ],
          aoAbrir: (c) => abertas.add(c.id),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Sua trilha'), findsOneWidget);
    expect(find.text('CENA DO DIA'), findsOneWidget);
    expect(find.text('Café e restaurante'), findsOneWidget);

    await tester.tap(find.textContaining('Começar'));
    await tester.pump();
    expect(abertas, ['pedir_cafe']);

    final trancada = find.text(Textos.atual.tituloCena('reservar_mesa'));
    await tester.ensureVisible(trancada);
    await tester.tap(trancada);
    await tester.pump();
    expect(abertas, ['pedir_cafe']); // não abriu
    expect(find.byType(SnackBar), findsOneWidget);
  });

  testWidgets('card da corrente: dias, meta do dia e risco', (tester) async {
    var tocou = 0;
    await tester.pumpWidget(
      _tela(CardCorrente(sequencia: _sequencia(), aoMudarMeta: () => tocou++)),
    );
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('3 dias seguidos'), findsOneWidget);
    expect(find.text('Meta do dia: 2 de 5 pontos'), findsOneWidget);
    expect(find.textContaining('Pratique hoje'), findsOneWidget);
    expect(find.textContaining('faltam 5h'), findsOneWidget);
    expect(find.text('Recorde: 9'), findsOneWidget);

    await tester.tap(find.text('Mudar meta'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tocou, 1);
  });

  testWidgets('corrente vazia convida a começar', (tester) async {
    await tester.pumpWidget(
      _tela(
        CardCorrente(
          sequencia: _sequencia(atual: 0, pontos: 0, risco: false),
          aoMudarMeta: () {},
        ),
      ),
    );
    expect(find.text('Comece sua corrente hoje'), findsOneWidget);
    expect(
      find.text('Bata a meta de hoje para ganhar o primeiro elo'),
      findsOneWidget,
    );
  });

  testWidgets('escolher a meta diária devolve a opção tocada', (tester) async {
    int? escolhida;
    await tester.pumpWidget(
      _tela(
        Builder(
          builder: (context) => TextButton(
            onPressed: () async =>
                escolhida = await escolherMetaDiaria(context, 5),
            child: const Text('abrir'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    expect(find.text('Sua meta diária'), findsOneWidget);
    expect(find.text('Recomendada'), findsOneWidget);

    await tester.ensureVisible(find.text('Puxada'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Puxada'));
    await tester.pumpAndSettle();
    expect(escolhida, 10);
  });
}
