// Testes das comemorações (missão, conquista, sequência) e das estrelas.
// Nas telas com confete, o confete segue animando, então os testes avançam
// um tempo fixo em vez de esperar tudo parar (pumpAndSettle).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ringolingo/l10n/l10n.dart';
import 'package:ringolingo/models/recompensas_model.dart';
import 'package:ringolingo/services/idioma_service.dart';
import 'package:ringolingo/widgets/celebracoes.dart';

Recompensas _recompensas({
  List<RecompensaItem> missoes = const [],
  List<RecompensaItem> conquistas = const [],
  bool metaConcluidaAgora = false,
  int sequencia = 0,
}) => Recompensas(
  xpGanho: 10,
  nivelAnterior: 1,
  nivel: 1,
  xpTotal: 10,
  xpDoNivel: 10,
  xpNecessario: 200,
  missoes: missoes,
  conquistas: conquistas,
  primeiraDoDia: false,
  metaConcluidaAgora: metaConcluidaAgora,
  sequencia: sequencia,
);

/// Tela com um botão que dispara a comemoração.
Widget _tela(Recompensas r) => MaterialApp(
  locale: const Locale('pt'),
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  home: Scaffold(
    body: Builder(
      builder: (context) => Center(
        child: TextButton(
          onPressed: () => celebrar(context, r),
          child: const Text('festa'),
        ),
      ),
    ),
  ),
);

void main() {
  setUp(() => IdiomaService.app.value = 'pt');

  group('Recompensas.deResposta', () {
    test('lê o que o servidor manda', () {
      final r = Recompensas.deResposta({
        'recompensas': {
          'xpGanho': 55,
          'nivelAnterior': 1,
          'nivel': 2,
          'xpTotal': 210,
          'xpDoNivel': 10,
          'xpNecessario': 300,
          'missoes': [
            {'nome': 'Conversador', 'xp': 30},
          ],
          'conquistas': [
            {'nome': 'Primeiros passos', 'xp': 25},
          ],
          'primeiraDoDia': true,
          'metaConcluidaAgora': true,
          'pontosHoje': 6,
          'meta': 5,
          'sequencia': 3,
        },
      })!;
      expect(r.xpGanho, 55);
      expect(r.subiuDeNivel, isTrue);
      expect(r.missoes.single.nome, 'Conversador');
      expect(r.conquistas.single.xp, 25);
      expect(r.primeiraDoDia, isTrue);
      expect(r.metaConcluidaAgora, isTrue);
      expect(r.metaDeHojeBatida, isTrue);
      expect(r.sequencia, 3);
    });

    test('servidor antigo (sem recompensas) não quebra', () {
      expect(Recompensas.deResposta({'respostaIa': 'oi'}), isNull);
      expect(Recompensas.deResposta(null), isNull);
    });
  });

  testWidgets('missão concluída: aviso desce do topo e some sozinho', (
    tester,
  ) async {
    await tester.pumpWidget(
      _tela(_recompensas(missoes: const [RecompensaItem('Conversador', 30)])),
    );
    await tester.tap(find.text('festa'));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Missão concluída!'), findsOneWidget);
    expect(find.text('+30 XP'), findsOneWidget);

    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('Missão concluída!'), findsNothing);
  });

  testWidgets('conquista: tela cheia que fecha no Continuar', (tester) async {
    await tester.pumpWidget(
      _tela(
        _recompensas(
          conquistas: const [RecompensaItem('Primeiros passos', 25)],
        ),
      ),
    );
    await tester.tap(find.text('festa'));
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('CONQUISTA DESBLOQUEADA'), findsOneWidget);
    expect(find.text('+25 XP'), findsOneWidget);

    await tester.tap(find.text('Continuar'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('CONQUISTA DESBLOQUEADA'), findsNothing);
  });

  testWidgets('bateu a meta do dia: aviso da chama', (tester) async {
    await tester.pumpWidget(
      _tela(_recompensas(metaConcluidaAgora: true, sequencia: 4)),
    );
    await tester.tap(find.text('festa'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('4 dias seguidos!'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
  });

  testWidgets('marco de 7 dias: tela cheia', (tester) async {
    await tester.pumpWidget(
      _tela(_recompensas(metaConcluidaAgora: true, sequencia: 7)),
    );
    await tester.tap(find.text('festa'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('7 dias seguidos!'), findsOneWidget);
    expect(find.text('Que sequência!'), findsOneWidget);
    await tester.tap(find.text('Continuar'));
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('sem nada novo, nada aparece', (tester) async {
    await tester.pumpWidget(_tela(_recompensas()));
    await tester.tap(find.text('festa'));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
    expect(find.textContaining('seguidos'), findsNothing);
  });

  test('estrelas da cena: menos correções, mais estrelas', () {
    expect(estrelasDaCena(0), 3);
    expect(estrelasDaCena(2), 2);
    expect(estrelasDaCena(5), 1);
  });
}
