import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:ringolingo/providers/auth_provider.dart';
import 'package:ringolingo/services/api_service.dart';
import 'package:ringolingo/theme/cores.dart';
import 'package:ringolingo/l10n/l10n.dart';
import 'package:ringolingo/services/idioma_service.dart';

/// context.t.minhasCorrecoes: todas as frases que o Ringo corrigiu, para revisar.
class CorrecoesPage extends StatefulWidget {
  const CorrecoesPage({super.key});

  @override
  State<CorrecoesPage> createState() => _CorrecoesPageState();
}

class _CorrecoesPageState extends State<CorrecoesPage> {
  static const _tamanhoPagina = 30;

  final List<Map<String, dynamic>> _correcoes = [];
  final FlutterTts _tts = FlutterTts();
  bool _carregando = true;
  bool _carregandoMais = false;
  bool _erro = false;
  bool _temMais = false;
  int _pagina = 1;

  @override
  void initState() {
    super.initState();
    _tts.setLanguage(IdiomaService.vozTts(IdiomaService.aprendizado));
    _tts.setSpeechRate(0.45);
    _carregar();
  }

  @override
  void dispose() {
    _tts.stop();
    super.dispose();
  }

  Future<void> _carregar({bool proximaPagina = false}) async {
    final token = AuthProvider().token;
    if (token == null) return;
    final pagina = proximaPagina ? _pagina + 1 : 1;

    setState(() {
      if (proximaPagina) {
        _carregandoMais = true;
      } else {
        _carregando = true;
        _erro = false;
      }
    });

    final lista = await ApiService.buscarCorrecoes(
      token,
      page: pagina,
      pageSize: _tamanhoPagina,
    );
    if (!mounted) return;

    setState(() {
      _carregando = false;
      _carregandoMais = false;
      if (lista == null) {
        if (!proximaPagina) _erro = true;
        return;
      }
      if (!proximaPagina) _correcoes.clear();
      _correcoes.addAll(lista);
      _pagina = pagina;
      _temMais = lista.length == _tamanhoPagina;
    });
  }

  String _data(dynamic valor) {
    final dt = DateTime.tryParse(valor?.toString() ?? '');
    if (dt == null) return '';
    String dois(int n) => n.toString().padLeft(2, '0');
    return '${dois(dt.day)}/${dois(dt.month)}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Cores.azul,
        foregroundColor: Colors.white,
        title: Text(
          context.t.minhasCorrecoes,
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
      body: _corpo(),
    );
  }

  Widget _corpo() {
    if (_carregando) {
      return const Center(child: CircularProgressIndicator(color: Cores.azul));
    }
    if (_erro) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(context.t.erroCorrecoes),
            TextButton(
              onPressed: _carregar,
              child: Text(context.t.tentarNovamente),
            ),
          ],
        ),
      );
    }
    if (_correcoes.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ExcludeSemantics(
                child: Lottie.asset(
                  'lib/assets/ringoSaudacao.json',
                  height: 140,
                  repeat: false,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                context.t.correcoesVazio(context.t.idiomaPraticado),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 15, height: 1.4),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _carregar,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: _correcoes.length + (_temMais ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, i) {
          if (i == _correcoes.length) {
            return Center(
              child: _carregandoMais
                  ? const CircularProgressIndicator(color: Cores.azul)
                  : TextButton(
                      onPressed: () => _carregar(proximaPagina: true),
                      child: Text(context.t.carregarMais),
                    ),
            );
          }
          return _cartao(_correcoes[i]);
        },
      ),
    );
  }

  Widget _cartao(Map<String, dynamic> c) {
    final original = (c['original'] ?? '').toString();
    final correcao = (c['correcao'] ?? '').toString();
    final dica = (c['dicaPortugues'] ?? '').toString();
    final persona = (c['nomePersona'] ?? '').toString();
    final data = _data(c['data']);
    final tema = Theme.of(context);

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: tema.dividerColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              [
                if (persona.isNotEmpty)
                  context.t.comRingo(context.t.nomeRingo(persona)),
                if (data.isNotEmpty) data,
              ].join(' • '),
              style: tema.textTheme.bodySmall,
            ),
            if (original.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(context.t.voceEscreveu, style: tema.textTheme.labelMedium),
              const SizedBox(height: 2),
              Text(
                original,
                style: const TextStyle(
                  fontSize: 15,
                  color: Colors.redAccent,
                  decoration: TextDecoration.lineThrough,
                ),
              ),
            ],
            const SizedBox(height: 10),
            Text(context.t.formaCorreta, style: tema.textTheme.labelMedium),
            const SizedBox(height: 2),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: SelectableText(
                    correcao,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF2E9E5B),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: context.t.ouvir,
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.volume_up_rounded, color: Cores.azul),
                  onPressed: () async {
                    await _tts.stop();
                    await _tts.speak(correcao);
                  },
                ),
              ],
            ),
            if (dica.isNotEmpty) ...[
              const SizedBox(height: 6),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 1, right: 6),
                    child: Icon(
                      Icons.lightbulb_outline_rounded,
                      size: 16,
                      color: tema.textTheme.bodySmall?.color,
                    ),
                  ),
                  Expanded(child: Text(dica, style: tema.textTheme.bodySmall)),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
