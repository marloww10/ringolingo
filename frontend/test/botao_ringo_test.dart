// Testes do BotaoRingo (a "tecla" que afunda) e do ToqueComEscala (cards).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ringolingo/widgets/botao_ringo.dart';

Widget _tela(Widget filho, {bool reduzirMovimento = false}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: reduzirMovimento),
    child: Scaffold(body: Center(child: filho)),
  ),
);

/// Largura da borda de baixo da tecla (6 solta, 2 apertada).
double _base(WidgetTester tester) {
  final caixa = tester.widget<AnimatedContainer>(
    find.byType(AnimatedContainer),
  );
  final borda = (caixa.decoration! as BoxDecoration).border! as Border;
  return borda.bottom.width;
}

void main() {
  group('BotaoRingo', () {
    testWidgets('toque chama o onTap', (tester) async {
      var toques = 0;
      await tester.pumpWidget(
        _tela(BotaoRingo(onTap: () => toques++, child: const Text('Entrar'))),
      );
      await tester.tap(find.text('Entrar'));
      await tester.pumpAndSettle();
      expect(toques, 1);
    });

    testWidgets('afunda enquanto o dedo está em cima e volta ao soltar', (
      tester,
    ) async {
      await tester.pumpWidget(
        _tela(BotaoRingo(onTap: () {}, child: const Text('Entrar'))),
      );
      expect(_base(tester), 6);

      final dedo = await tester.startGesture(
        tester.getCenter(find.text('Entrar')),
      );
      await tester.pumpAndSettle();
      expect(_base(tester), 6 - BotaoRingo.afundar);

      await dedo.up();
      await tester.pumpAndSettle();
      expect(_base(tester), 6);
    });

    testWidgets('o tamanho do botão não muda ao apertar', (tester) async {
      await tester.pumpWidget(
        _tela(
          BotaoRingo(onTap: () {}, largura: 200, child: const Text('Entrar')),
        ),
      );
      final antes = tester.getSize(find.byType(BotaoRingo));
      final dedo = await tester.startGesture(
        tester.getCenter(find.text('Entrar')),
      );
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(BotaoRingo)), antes);
      await dedo.up();
      await tester.pumpAndSettle();
    });

    testWidgets('desativado: não reage ao toque e fica apagado', (
      tester,
    ) async {
      await tester.pumpWidget(
        _tela(const BotaoRingo(onTap: null, child: Text('Entrar'))),
      );
      final dedo = await tester.startGesture(
        tester.getCenter(find.text('Entrar')),
      );
      await tester.pumpAndSettle();
      expect(_base(tester), 6);
      await dedo.up();
      final opacidade = tester.widget<AnimatedOpacity>(
        find.byType(AnimatedOpacity),
      );
      expect(opacidade.opacity, lessThan(1));
    });

    testWidgets('carregando: mostra o indicador e bloqueia o toque', (
      tester,
    ) async {
      var toques = 0;
      await tester.pumpWidget(
        _tela(
          BotaoRingo(
            onTap: () => toques++,
            carregando: true,
            child: const Text('Entrar'),
          ),
        ),
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Entrar'), findsNothing);
      await tester.tap(find.byType(BotaoRingo));
      await tester.pump(const Duration(milliseconds: 200));
      expect(toques, 0);
    });
  });

  group('ToqueComEscala', () {
    double escala(WidgetTester tester) =>
        tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale;

    testWidgets('encolhe ao apertar, volta ao soltar e chama o onTap', (
      tester,
    ) async {
      var toques = 0;
      await tester.pumpWidget(
        _tela(
          ToqueComEscala(
            onTap: () => toques++,
            child: const SizedBox(width: 120, height: 80, child: Text('Card')),
          ),
        ),
      );
      final dedo = await tester.startGesture(
        tester.getCenter(find.text('Card')),
      );
      await tester.pump(const Duration(milliseconds: 150));
      expect(escala(tester), lessThan(1));

      await dedo.up();
      await tester.pumpAndSettle();
      expect(escala(tester), 1);
      expect(toques, 1);
    });

    testWidgets('com "reduzir movimento" o card não encolhe', (tester) async {
      await tester.pumpWidget(
        _tela(
          ToqueComEscala(
            onTap: () {},
            child: const SizedBox(width: 120, height: 80, child: Text('Card')),
          ),
          reduzirMovimento: true,
        ),
      );
      final dedo = await tester.startGesture(
        tester.getCenter(find.text('Card')),
      );
      await tester.pump(const Duration(milliseconds: 150));
      expect(escala(tester), 1);
      await dedo.up();
      await tester.pumpAndSettle();
    });
  });
}
