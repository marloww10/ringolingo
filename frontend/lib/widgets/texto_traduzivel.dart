import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// Texto em que cada palavra pode ser tocada (para traduzir).
class TextoTraduzivel extends StatefulWidget {
  /// Uma palavra em qualquer idioma (letras com acento, ñ, ç...), incluindo
  /// contrações e hífens: "don't", "j'aime", "peut-être".
  static final palavra = RegExp(r"\p{L}+(?:['’\-]\p{L}+)*", unicode: true);

  final String texto;
  final TextStyle? estilo;
  final void Function(String palavra) onPalavra;

  const TextoTraduzivel({
    super.key,
    required this.texto,
    required this.onPalavra,
    this.estilo,
  });

  @override
  State<TextoTraduzivel> createState() => _TextoTraduzivelState();
}

class _TextoTraduzivelState extends State<TextoTraduzivel> {
  final List<TapGestureRecognizer> _reconhecedores = [];
  List<InlineSpan> _trechos = const [];

  @override
  void initState() {
    super.initState();
    _montar();
  }

  @override
  void didUpdateWidget(TextoTraduzivel antigo) {
    super.didUpdateWidget(antigo);
    if (antigo.texto != widget.texto) _montar();
  }

  @override
  void dispose() {
    _liberar();
    super.dispose();
  }

  void _liberar() {
    for (final r in _reconhecedores) {
      r.dispose();
    }
    _reconhecedores.clear();
  }

  void _montar() {
    _liberar();
    final trechos = <InlineSpan>[];
    var inicio = 0;
    for (final m in TextoTraduzivel.palavra.allMatches(widget.texto)) {
      if (m.start > inicio) {
        trechos.add(TextSpan(text: widget.texto.substring(inicio, m.start)));
      }
      final palavra = m.group(0)!;
      final toque = TapGestureRecognizer()
        ..onTap = () => widget.onPalavra(palavra);
      _reconhecedores.add(toque);
      trechos.add(TextSpan(text: palavra, recognizer: toque));
      inicio = m.end;
    }
    if (inicio < widget.texto.length) {
      trechos.add(TextSpan(text: widget.texto.substring(inicio)));
    }
    _trechos = trechos;
  }

  @override
  Widget build(BuildContext context) {
    return Text.rich(TextSpan(style: widget.estilo, children: _trechos));
  }
}
