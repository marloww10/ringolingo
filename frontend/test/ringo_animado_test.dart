// Testes do Ringo desenhado por código e animado (lib/widgets/ringo/).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ringolingo/widgets/ringo/ringo_animado.dart';

const _personas = [
  'BestFriend',
  'Garçom',
  'Entrevistador',
  'Boyfriend',
  'Girlfriend',
];

Widget _tela(Widget filho, {bool reduzirMovimento = false}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: reduzirMovimento),
    child: Scaffold(body: Center(child: filho)),
  ),
);

void main() {
  tearDown(() => RingoAnimado.animarEmTestes = false);

  testWidgets('todos os Ringos, em todos os estados, desenham sem erro', (
    tester,
  ) async {
    RingoAnimado.animarEmTestes = true;
    for (final persona in _personas) {
      for (final estado in RingoEstado.values) {
        for (final compacto in [true, false]) {
          await tester.pumpWidget(
            _tela(
              RingoAnimado(
                persona: persona,
                estado: estado,
                tamanho: 200,
                compacto: compacto,
              ),
            ),
          );
          // Alguns quadros ao longo da animação.
          for (var i = 0; i < 6; i++) {
            await tester.pump(const Duration(milliseconds: 250));
          }
          expect(tester.takeException(), isNull, reason: '$persona/$estado');
        }
      }
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a reação toca uma vez e o Ringo volta ao estado de antes', (
    tester,
  ) async {
    RingoAnimado.animarEmTestes = true;
    final chave = GlobalKey<RingoAnimadoState>();
    Widget ringo(int id) => _tela(
      RingoAnimado(
        key: chave,
        persona: 'BestFriend',
        estado: RingoEstado.falando,
        reacao: RingoEstado.acertou,
        reacaoId: id,
        tamanho: 120,
      ),
    );

    await tester.pumpWidget(ringo(0));
    expect(chave.currentState!.estadoAtual, RingoEstado.falando);

    await tester.pumpWidget(ringo(1));
    await tester.pump(const Duration(milliseconds: 500));
    expect(chave.currentState!.estadoAtual, RingoEstado.acertou);

    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(chave.currentState!.estadoAtual, RingoEstado.falando);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('com "reduzir movimento" fica parado (a tela assenta)', (
    tester,
  ) async {
    RingoAnimado.animarEmTestes = true;
    await tester.pumpWidget(
      _tela(
        const RingoAnimado(
          persona: 'Girlfriend',
          estado: RingoEstado.comemorando,
          tamanho: 150,
        ),
        reduzirMovimento: true,
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Ringo desconhecido usa o BestFriend', (tester) async {
    await tester.pumpWidget(
      _tela(const RingoAnimado(persona: 'Novo Ringo', tamanho: 100)),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('tamanho: altura pedida e largura proporcional', (tester) async {
    await tester.pumpWidget(
      _tela(const RingoAnimado(persona: 'BestFriend', tamanho: 128)),
    );
    final caixa = tester.getSize(find.byType(RingoAnimado));
    expect(caixa.height, 128);
    expect(caixa.width, closeTo(128 * RingoAnimado.proporcao(true), 0.01));
  });
}
