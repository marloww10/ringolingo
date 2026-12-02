/// Lê a resposta da IA e separa as seções
/// (English / Portuguese / Correction / Teacher's Tip / Dica do Professor).
///
/// O backend agora pede a resposta ao Gemini em JSON e monta este texto com
/// os rótulos sempre certinhos, mas o parser continua tolerante para as
/// mensagens antigas do histórico.
class ParserRespostaRingo {
  // Os rótulos são procurados no começo da linha, ignorando maiúsculas,
  // apóstrofo "curvo" (’) e o que vier entre parênteses — a IA nem sempre
  // segue o formato à risca.
  static final _rotulos = <String, RegExp>{
    'english': RegExp(r'^english\s*:', caseSensitive: false),
    'portuguese': RegExp(r'^portugu(?:ese|ês|es)\s*:', caseSensitive: false),
    // Frase do usuário corrigida (vazia/ausente quando ele acertou).
    'correction': RegExp(r'^(?:correction|corre[çc][ãa]o)\s*:', caseSensitive: false),
    // Categoria do erro (usada só no resumo semanal).
    'mistake': RegExp(r'^mistake\s*:', caseSensitive: false),
    'tipEnglish': RegExp(
      r"^teacher[’'`]?s\s+tip\s*(?:\([^)]*\))?\s*:",
      caseSensitive: false,
    ),
    'tipPortuguese': RegExp(
      r'^dica\s+do\s+professor\s*(?:\([^)]*\))?\s*:',
      caseSensitive: false,
    ),
  };

  /// Textos de erro que o backend salva/devolve como se fossem resposta da IA.
  static final _erroBackend = RegExp(
    r'^(erro ao chamar ia|n[ãa]o foi poss[íi]vel gerar a resposta)',
    caseSensitive: false,
  );

  static String _limparLinha(String linha) {
    final l = linha
        .replaceAll('**', '')
        .replaceAll('__', '')
        .replaceFirst(RegExp(r'^[\s#>]+'), '')
        .trim();
    return l.startsWith('* ') ? '• ${l.substring(2).trim()}' : l;
  }

  static bool ehErro(String texto) => _erroBackend.hasMatch(texto.trim());

  /// true se o texto parece ter sido gerado pela IA.
  static bool pareceRespostaDoRingo(String texto) {
    if (ehErro(texto)) return true;
    for (final linha in texto.split('\n')) {
      final l = _limparLinha(linha);
      if (_rotulos.values.any((r) => r.hasMatch(l))) return true;
    }
    return false;
  }

  static Map<String, String> parsear(String texto) {
    final bruto = texto.trim();
    final secoes = <String, StringBuffer>{
      for (final k in _rotulos.keys) k: StringBuffer(),
    };
    // Texto antes de qualquer rótulo (ou sem rótulo nenhum) vai para o
    // inglês — antes isso gerava uma bolha vazia.
    var secaoAtual = 'english';

    for (final linha in bruto.split('\n')) {
      var l = _limparLinha(linha);
      if (l.isEmpty) continue;
      for (final entrada in _rotulos.entries) {
        final match = entrada.value.firstMatch(l);
        if (match != null) {
          secaoAtual = entrada.key;
          l = l.substring(match.end).trim();
          break;
        }
      }
      if (l.isNotEmpty) secoes[secaoAtual]!.writeln(l);
    }

    final english = secoes['english']!.toString().trim();
    return {
      'english': english.isNotEmpty ? english : bruto,
      'portuguese': secoes['portuguese']!.toString().trim(),
      'correction': secoes['correction']!.toString().trim(),
      'tipEnglish': secoes['tipEnglish']!.toString().trim(),
      'tipPortuguese': secoes['tipPortuguese']!.toString().trim(),
    };
  }
}
