import 'package:flutter_test/flutter_test.dart';
import 'package:ringolingo/utils/parser_resposta_ringo.dart';

void main() {
  group('ParserRespostaRingo.parsear', () {
    test('separa as seções no formato que o backend gera', () {
      const texto = "English:\nHi! Table for two?\n\n"
          'Portuguese:\nOi! Mesa para dois?\n\n'
          'Correction:\nI would like a table.\n\n'
          "Teacher's Tip (English):\nUse 'table for'.\n\n"
          "Dica do Professor (Português):\nUse 'table for'.";

      final partes = ParserRespostaRingo.parsear(texto);

      expect(partes['english'], 'Hi! Table for two?');
      expect(partes['portuguese'], 'Oi! Mesa para dois?');
      expect(partes['correction'], 'I would like a table.');
      expect(partes['tipEnglish'], "Use 'table for'.");
      expect(partes['tipPortuguese'], "Use 'table for'.");
    });

    test('aceita markdown, apóstrofo curvo e rótulo sem parênteses', () {
      const texto = '**English:** Hello there!\n'
          '**Portuguese:** Olá!\n'
          '## Teacher’s Tip:\n'
          '* Use hello\n'
          '**Dica do Professor:** Use olá';

      final partes = ParserRespostaRingo.parsear(texto);

      expect(partes['english'], 'Hello there!');
      expect(partes['portuguese'], 'Olá!');
      expect(partes['tipEnglish'], '• Use hello');
      expect(partes['tipPortuguese'], 'Use olá');
      expect(partes['correction'], '');
    });

    test('texto sem rótulos vai inteiro para o inglês (sem bolha vazia)', () {
      final partes = ParserRespostaRingo.parsear('Just a plain reply');

      expect(partes['english'], 'Just a plain reply');
      expect(partes['portuguese'], '');
    });

    test('ignora \\r das quebras de linha do Windows', () {
      final partes =
          ParserRespostaRingo.parsear('English:\r\nSure!\r\nPortuguese:\r\nClaro!');

      expect(partes['english'], 'Sure!');
      expect(partes['portuguese'], 'Claro!');
    });
  });

  group('ParserRespostaRingo.pareceRespostaDoRingo', () {
    test('reconhece respostas da IA', () {
      expect(ParserRespostaRingo.pareceRespostaDoRingo('English:\nHi'), isTrue);
      expect(
        ParserRespostaRingo.pareceRespostaDoRingo('Erro ao chamar IA: 429'),
        isTrue,
      );
    });

    test('mensagem comum do usuário não é confundida', () {
      expect(
        ParserRespostaRingo.pareceRespostaDoRingo('Hi, how are you?'),
        isFalse,
      );
    });
  });

  test('ehErro detecta textos de erro antigos do backend', () {
    expect(ParserRespostaRingo.ehErro('Erro ao chamar IA: TooManyRequests'), isTrue);
    expect(ParserRespostaRingo.ehErro('Não foi possivel gerar a resposta'), isTrue);
    expect(ParserRespostaRingo.ehErro('English:\nHi'), isFalse);
  });
}
