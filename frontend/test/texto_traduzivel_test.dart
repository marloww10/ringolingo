import 'package:flutter_test/flutter_test.dart';
import 'package:ringolingo/widgets/texto_traduzivel.dart';

List<String> palavras(String texto) =>
    TextoTraduzivel.palavra.allMatches(texto).map((m) => m.group(0)!).toList();

void main() {
  test('palavras com acento não são quebradas', () {
    expect(palavras('Je suis allé au cinéma hier.'), ['Je', 'suis', 'allé', 'au', 'cinéma', 'hier']);
    expect(palavras('¿Fuiste al parque? ¡Qué niño!'), ['Fuiste', 'al', 'parque', 'Qué', 'niño']);
  });

  test('contrações e hífens ficam juntos', () {
    expect(palavras("I don't know, j'aime peut-être"), ['I', "don't", 'know', "j'aime", 'peut-être']);
  });
}
