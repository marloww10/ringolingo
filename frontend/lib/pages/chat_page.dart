import 'dart:math' as math;
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:ringolingo/widgets/ringo/ringo_animado.dart';
import 'package:ringolingo/widgets/celebracoes.dart';
import 'package:ringolingo/models/recompensas_model.dart';
import 'package:ringolingo/services/som_service.dart';
import 'package:ringolingo/widgets/botao_ringo.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:ringolingo/models/cena_model.dart';
import 'package:ringolingo/models/ringo_model.dart';
import 'package:ringolingo/pages/cena_resumo_page.dart';
import 'package:ringolingo/providers/auth_provider.dart';
import 'package:ringolingo/services/api_service.dart';
import 'package:ringolingo/services/envios_pendentes.dart';
import 'package:ringolingo/services/lembrete_service.dart';
import 'package:ringolingo/utils/parser_resposta_ringo.dart';
import 'package:ringolingo/widgets/texto_traduzivel.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ringolingo/theme/cores.dart';
import 'package:ringolingo/l10n/l10n.dart';
import 'package:ringolingo/services/idioma_service.dart';
import 'package:ringolingo/widgets/bandeira_idioma.dart';

class ChatPage extends StatefulWidget {
  final RingoModel ringo;

  /// Modo cena: conversa própria (fora do chat normal) com passos no topo.
  final CenaModel? cena;

  /// Só no modo cena: descarta a tentativa em andamento e começa de novo.
  final bool recomecar;

  const ChatPage({
    super.key,
    required this.ringo,
    this.cena,
    this.recomecar = false,
  });

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> with TickerProviderStateMixin {
  final _mensagemController = TextEditingController();
  final _scrollController = ScrollController();
  final _focusNode = FocusNode();

  /// Cada idioma tem a sua conversa com cada Ringo (e cada cena, a sua).
  String get _chaveConversa => _emCena
      ? 'cena|${IdiomaService.aprendizado}|${widget.ringo.nome}|${widget.cena!.id}'
      : '${IdiomaService.aprendizado}|${widget.ringo.nome}';

  // Leitura em voz alta das respostas do Ringo (ajuda na pronúncia).
  final FlutterTts _tts = FlutterTts();
  Object? _chaveFalando; // mensagem sendo lida agora

  // Microfone (voz para texto, no idioma praticado).
  final SpeechToText _fala = SpeechToText();
  bool _falaPronta = false;
  bool _ouvindo = false;

  // Modo cena.
  bool get _emCena => widget.cena != null;
  int? _sessaoCena;
  Set<int> _passosFeitos = {};
  bool _cenaConcluida = false;
  bool _erroCena = false;
  bool _passosAbertos = false;
  bool _dicaAberta = false;
  Map<String, dynamic>?
  _resultadoCena; // resposta da última mensagem (com o resumo)

  // Tradução por palavra: cache (palavra|frase -> tradução) e a dica de uso,
  // mostrada até a pessoa traduzir a primeira palavra.
  final Map<String, Future<({String traducao, String explicacao})?>>
  _traducoes = {};
  bool _dicaTraducaoVista = true;

  /// Em ordem cronológica (mais antiga primeiro).
  final List<Map<String, dynamic>> _mensagens = [];
  final Set<int> _idsCarregados = {};
  int _proximaChave = 0; // chave estável de cada bolha (para a animação)

  bool _digitando = false;
  bool _reiniciando = false;
  bool _mostrarXp = false;
  int _xpDaAnimacao = 10;
  bool _carregandoHistorico = true;
  bool _carregandoMais = false;
  bool _temMaisHistorico = false;
  int _paginaHistorico = 1;

  static const _tamanhoPagina = 30;
  // O Ringo animado do cabeçalho: reage ao que está acontecendo no chat e
  // dá um "oi" ao abrir. Cada reação (acertou, corrigindo) toca uma vez.
  RingoEstado? _reacaoRingo = RingoEstado.oi;
  int _reacaoId = 1;

  RingoEstado get _estadoRingo {
    if (_ouvindo) return RingoEstado.ouvindo;
    if (_chaveFalando != null) return RingoEstado.falando;
    if (_digitando) return RingoEstado.pensando;
    return RingoEstado.parado;
  }

  void _reagir(RingoEstado reacao) {
    _reacaoRingo = reacao;
    _reacaoId++;
  }

  // Incrementado ao reiniciar o chat, para descartar respostas que chegarem
  // depois de a conversa ter sido apagada.
  int _geracao = 0;

  late AnimationController _xpController;
  late Animation<double> _xpOpacity;
  late Animation<double> _xpOffset;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_aoRolar);
    _carregarHistorico();
    _configurarVoz();
    SharedPreferences.getInstance().then((prefs) {
      if (mounted) {
        setState(
          () => _dicaTraducaoVista =
              prefs.getBool('dica_traducao_vista') ?? false,
        );
      }
    });

    _xpController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );

    _xpOpacity = TweenSequence([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.0), weight: 20),
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.0), weight: 50),
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.0), weight: 30),
    ]).animate(_xpController);

    _xpOffset = Tween(
      begin: 0.0,
      end: -24.0,
    ).animate(CurvedAnimation(parent: _xpController, curve: Curves.easeOut));
  }

  @override
  void dispose() {
    _mensagemController.dispose();
    _scrollController.dispose();
    _focusNode.dispose();
    _tts.stop();
    _fala.cancel();
    _xpController.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Voz
  // ---------------------------------------------------------------------------

  Future<void> _configurarVoz() async {
    try {
      await _tts.setLanguage(IdiomaService.vozTts(IdiomaService.aprendizado));
      await _tts.setSpeechRate(0.45); // um pouco mais devagar que o normal
      _tts.setCompletionHandler(() {
        if (mounted) setState(() => _chaveFalando = null);
      });
      _tts.setCancelHandler(() {
        if (mounted) setState(() => _chaveFalando = null);
      });
    } catch (e) {
      debugPrint('[voz] não foi possível configurar: $e');
    }
  }

  Future<void> _alternarVoz(Map<String, dynamic> msg, String texto) async {
    final chave = msg['chave'];
    await _tts.stop();
    if (_chaveFalando == chave) {
      setState(() => _chaveFalando = null);
      return;
    }
    setState(() => _chaveFalando = chave);
    final resultado = await _tts.speak(texto);
    if (resultado != 1 && mounted) {
      setState(() => _chaveFalando = null);
      _mostrarErro(context.t.erroAudio);
    }
  }

  // ---------------------------------------------------------------------------
  // Microfone
  // ---------------------------------------------------------------------------

  Future<void> _alternarMicrofone() async {
    if (_ouvindo) {
      await _fala.stop();
      if (mounted) setState(() => _ouvindo = false);
      return;
    }
    if (!_falaPronta) {
      try {
        // Na primeira vez o sistema pede a permissão do microfone.
        _falaPronta = await _fala.initialize(
          onStatus: (status) {
            if ((status == 'done' || status == 'notListening') && mounted) {
              setState(() => _ouvindo = false);
            }
          },
          onError: (_) {
            if (mounted) setState(() => _ouvindo = false);
          },
        );
      } catch (_) {
        _falaPronta = false;
      }
      if (!mounted) return;
      if (!_falaPronta) {
        _mostrarErro(context.t.erroMicrofone);
        return;
      }
    }
    await _tts.stop();
    setState(() => _ouvindo = true);
    await _fala.listen(
      localeId: IdiomaService.localeFala(IdiomaService.aprendizado),
      pauseFor: const Duration(seconds: 3),
      listenFor: const Duration(seconds: 30),
      listenOptions: SpeechListenOptions(
        partialResults: true,
        cancelOnError: true,
        listenMode: ListenMode.dictation,
      ),
      onResult: (resultado) {
        if (!mounted) return;
        // O texto vai para o campo: a pessoa confere antes de enviar.
        _mensagemController.text = resultado.recognizedWords;
        _mensagemController.selection = TextSelection.collapsed(
          offset: _mensagemController.text.length,
        );
        setState(() {
          if (resultado.finalResult) _ouvindo = false;
        });
      },
    );
  }

  // ---------------------------------------------------------------------------
  // Cena
  // ---------------------------------------------------------------------------

  /// Começa a cena (o Ringo manda a primeira fala) ou continua a tentativa
  /// em andamento.
  Future<void> _iniciarCena({bool recomecar = false}) async {
    final token = AuthProvider().token;
    if (token == null) return;
    setState(() {
      _carregandoHistorico = false;
      _erroCena = false;
      _digitando = true; // o Ringo "digitando" a fala de abertura
    });

    final geracao = _geracao;
    final resposta = await ApiService.iniciarCena(
      token: token,
      persona: widget.ringo.nome,
      cenaId: widget.cena!.id,
      recomecar: recomecar,
    );
    if (!mounted || geracao != _geracao) return;

    final dados = resposta.dados;
    if (!resposta.sucesso || dados == null) {
      setState(() {
        _digitando = false;
        _erroCena = true;
      });
      _mostrarErro(resposta.mensagem);
      return;
    }

    final mensagens = (dados['mensagens'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    setState(() {
      _digitando = false;
      _sessaoCena = dados['sessaoId'] as int;
      _passosFeitos = _lerPassos(dados['passosFeitos']);
      _cenaConcluida = dados['concluida'] == true;
      _mensagens.addAll(_converterHistorico(mensagens));
    });
    _scrollParaBaixo();
  }

  static Set<int> _lerPassos(dynamic lista) =>
      (lista is List ? lista.whereType<int>() : const <int>[]).toSet();

  /// Primeiro passo que falta (1, 2, ...), ou null se todos estão feitos.
  int? get _passoAtual {
    for (var n = 1; n <= widget.cena!.passos; n++) {
      if (!_passosFeitos.contains(n)) return n;
    }
    return null;
  }

  Future<void> _abrirResumoCena() async {
    final dados = _resultadoCena;
    if (dados == null) return;
    final escolha = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => CenaResumoPage(
          cena: widget.cena!,
          xpGanho: dados['xpGanho'] as int? ?? 0,
          xpJaGanhoHoje: dados['xpJaGanhoHoje'] == true,
          resumo: dados['resumo'] is Map
              ? Map<String, dynamic>.from(dados['resumo'] as Map)
              : const {},
        ),
      ),
    );
    if (!mounted) return;
    if (escolha == CenaResumoPage.repetir) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) =>
              ChatPage(ringo: widget.ringo, cena: widget.cena, recomecar: true),
        ),
      );
    } else if (escolha == CenaResumoPage.voltar) {
      Navigator.pop(context);
    }
  }

  /// Topo da cena: passo atual, progresso, lista de passos e a dica.
  Widget _painelCena() {
    final t = context.t;
    final cena = widget.cena!;
    final atual = _passoAtual;
    final feitos = _passosFeitos.length;

    Widget linhaPasso(int n) {
      final feito = _passosFeitos.contains(n);
      final eAtual = n == atual;
      return Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(
          children: [
            // O "check" entra com um pulo quando o passo é concluído.
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 400),
              transitionBuilder: (filho, animacao) => ScaleTransition(
                scale: CurvedAnimation(
                  parent: animacao,
                  curve: Curves.easeOutBack,
                ),
                child: filho,
              ),
              child: Icon(
                feito
                    ? Icons.check_circle_rounded
                    : eAtual
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_unchecked_rounded,
                key: ValueKey('$n-$feito-$eAtual'),
                size: 18,
                color: feito
                    ? Colors.green
                    : eAtual
                    ? Cores.azul
                    : context.corTextoSuave,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                t.passoCena(cena.id, n),
                style: TextStyle(
                  fontSize: 13,
                  color: feito ? context.corTextoSuave : context.corTexto,
                  fontWeight: eAtual ? FontWeight.w600 : FontWeight.normal,
                  decoration: feito ? TextDecoration.lineThrough : null,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
      decoration: BoxDecoration(
        color: _cenaConcluida ? context.corFundoSucesso : context.corSuperficie,
        border: Border(
          bottom: BorderSide(color: Theme.of(context).dividerColor),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // Progresso: um traço por passo.
              // Ao concluir um passo, o traço cresce e fica verde.
              for (var n = 1; n <= cena.passos; n++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 450),
                  curve: Curves.easeOutBack,
                  width: _passosFeitos.contains(n) ? 26 : 18,
                  height: 5,
                  margin: const EdgeInsets.only(right: 4),
                  decoration: BoxDecoration(
                    color: _passosFeitos.contains(n)
                        ? Colors.green
                        : Cores.azul.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  atual == null
                      ? t.todosOsPassos
                      : t.passoDeTotal('${feitos + 1}', '${cena.passos}'),
                  style: TextStyle(fontSize: 12, color: context.corTextoSuave),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: _passosAbertos ? t.ocultarPassos : t.verPassos,
                onPressed: () =>
                    setState(() => _passosAbertos = !_passosAbertos),
                icon: Icon(
                  _passosAbertos
                      ? Icons.expand_less_rounded
                      : Icons.expand_more_rounded,
                ),
              ),
            ],
          ),
          if (_passosAbertos)
            for (var n = 1; n <= cena.passos; n++) linhaPasso(n)
          else if (atual != null)
            linhaPasso(atual),
          if (atual != null) ...[
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(48, 40),
                  foregroundColor: context.corTextoSuave,
                ),
                onPressed: () => setState(() => _dicaAberta = !_dicaAberta),
                icon: const Icon(Icons.lightbulb_outline_rounded, size: 18),
                label: Text(t.dicaDoPasso),
              ),
            ),
            _SecaoExpandivel(
              visivel: _dicaAberta,
              child: Padding(
                padding: const EdgeInsets.only(right: 8, bottom: 2),
                child: Text(
                  t.dicaPassoCena(cena.id, atual),
                  style: TextStyle(fontSize: 13, color: context.corTexto),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Fim da cena: no lugar do campo de mensagem.
  Widget _barraCenaConcluida() {
    final t = context.t;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        10,
        16,
        MediaQuery.of(context).padding.bottom + 12,
      ),
      child: Row(
        children: [
          const Icon(Icons.check_circle_rounded, color: Colors.green),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              t.cenaConcluidaTitulo,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          if (_resultadoCena != null)
            FilledButton(
              onPressed: _abrirResumoCena,
              style: FilledButton.styleFrom(backgroundColor: Cores.azul),
              child: Text(t.verResumo),
            )
          else
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(t.voltar),
            ),
        ],
      ),
    );
  }

  /// Não deu para abrir a cena (sem conexão, IA fora do ar...).
  Widget _erroAoAbrirCena() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.cloud_off_rounded,
              size: 40,
              color: context.corTextoSuave,
            ),
            const SizedBox(height: 12),
            Text(
              context.t.erroIniciarCena,
              textAlign: TextAlign.center,
              style: TextStyle(color: context.corTextoSuave),
            ),
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: () => _iniciarCena(recomecar: widget.recomecar),
              icon: const Icon(Icons.refresh_rounded),
              label: Text(context.t.tentarNovamente),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Denunciar resposta
  // ---------------------------------------------------------------------------

  Future<void> _denunciar(Map<String, dynamic> msg) async {
    final token = AuthProvider().token;
    if (token == null) return;
    final t = context.t;
    final motivos = {
      'inapropriado': t.motivoInapropriado,
      'ofensivo': t.motivoOfensivo,
      'perigoso': t.motivoPerigoso,
      'dados_pessoais': t.motivoDadosPessoais,
      'outro': t.motivoOutro,
    };
    String? escolhido;

    final motivo = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setStateDialog) => AlertDialog(
          title: Text(t.denunciarTitulo),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t.denunciarDescricao),
              const SizedBox(height: 8),
              RadioGroup<String>(
                groupValue: escolhido,
                onChanged: (v) => setStateDialog(() => escolhido = v),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final entrada in motivos.entries)
                      RadioListTile<String>(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        value: entrada.key,
                        title: Text(entrada.value),
                      ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(t.cancelar),
            ),
            FilledButton(
              onPressed: escolhido == null
                  ? null
                  : () => Navigator.pop(dialogContext, escolhido),
              child: Text(t.enviar),
            ),
          ],
        ),
      ),
    );
    if (motivo == null || !mounted) return;

    final partes = Map<String, String>.from(msg['partes'] ?? {});
    final ok = await ApiService.denunciar(
      token,
      persona: widget.ringo.nome,
      conteudo: [
        partes['english'],
        partes['portuguese'],
      ].where((p) => (p ?? '').isNotEmpty).join('\n\n'),
      motivo: motivo,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(ok ? t.denunciaEnviada : t.erroDenuncia),
          backgroundColor: ok ? null : Colors.redAccent,
        ),
      );
  }

  // ---------------------------------------------------------------------------
  // Tradução por palavra
  // ---------------------------------------------------------------------------

  void _traduzir(String palavra, String frase) {
    final token = AuthProvider().token;
    if (token == null) return;

    if (!_dicaTraducaoVista) {
      setState(() => _dicaTraducaoVista = true);
      SharedPreferences.getInstance().then(
        (prefs) => prefs.setBool('dica_traducao_vista', true),
      );
    }

    final chave = '${palavra.toLowerCase()}|$frase';
    final futuro = _traducoes.putIfAbsent(
      chave,
      () => ApiService.traduzirPalavra(token, palavra, frase),
    );
    // Se falhou, não guarda: a próxima tentativa chama de novo.
    futuro.then((r) {
      if (r == null) _traducoes.remove(chave);
    });

    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (contexto) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: FutureBuilder(
            future: futuro,
            builder: (contexto, snapshot) {
              final tema = Theme.of(contexto);
              final resultado = snapshot.data;
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          palavra,
                          style: tema.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: context.t.ouvir,
                        icon: const Icon(
                          Icons.volume_up_rounded,
                          color: Cores.azul,
                        ),
                        onPressed: () async {
                          await _tts.stop();
                          await _tts.speak(palavra);
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (snapshot.connectionState != ConnectionState.done)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: LinearProgressIndicator(color: Cores.azul),
                    )
                  else if (resultado == null)
                    Text(
                      context.t.erroTraducao,
                      style: TextStyle(color: Colors.redAccent),
                    )
                  else ...[
                    Row(
                      children: [
                        BandeiraIdioma(
                          codigo: IdiomaService.idiomaTraducao,
                          altura: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            resultado.traducao,
                            style: tema.textTheme.titleLarge?.copyWith(
                              fontSize: 26,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (resultado.explicacao.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        resultado.explicacao,
                        style: tema.textTheme.bodyMedium,
                      ),
                    ],
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Histórico
  // ---------------------------------------------------------------------------

  Map<String, dynamic> _novaMensagemUsuario(
    String texto,
    String hora, {
    int? id,
  }) {
    return {
      'chave': _proximaChave++,
      'id': id,
      'remetente': 'usuario',
      'texto': texto,
      'hora': hora,
      'falhou': false,
    };
  }

  Map<String, dynamic> _novaMensagemRingo(
    String texto,
    String hora, {
    int? id,
  }) {
    final erro = ParserRespostaRingo.ehErro(texto);
    return {
      'chave': _proximaChave++,
      'id': id,
      'remetente': 'ringo',
      'erro': erro,
      'partes': erro
          ? {
              'english': context.t.ringoNaoRespondeu,
              'portuguese': '',
              'correction': '',
              'tipEnglish': '',
              'tipPortuguese': '',
            }
          : ParserRespostaRingo.parsear(texto),
      'mostrarTraducao': false,
      'mostrarDica': false,
      'hora': hora,
    };
  }

  /// Converte uma página do backend (mais recentes primeiro) em mensagens em
  /// ordem cronológica, ignorando as que já estão na tela.
  List<Map<String, dynamic>> _converterHistorico(
    List<Map<String, dynamic>> pagina,
  ) {
    final convertidas = <Map<String, dynamic>>[];
    for (final msg in pagina.reversed) {
      final id = msg['id'] is int ? msg['id'] as int : null;
      if (id != null && !_idsCarregados.add(id)) continue; // repetida

      final conteudo = msg['conteudo']?.toString() ?? '';
      if (conteudo.trim().isEmpty) continue;
      final hora = _extrairHora(msg['enviadaEm']);

      // O backend salva usuário e IA com o mesmo usuarioId, então hoje a
      // única forma de saber quem enviou é pelo formato do texto. Se o
      // backend passar a mandar um campo "ehIa", ele tem prioridade.
      final ehIa = msg['ehIa'] is bool
          ? msg['ehIa'] as bool
          : ParserRespostaRingo.pareceRespostaDoRingo(conteudo);

      convertidas.add(
        ehIa
            ? _novaMensagemRingo(conteudo, hora, id: id)
            : _novaMensagemUsuario(conteudo, hora, id: id),
      );
    }
    return convertidas;
  }

  Future<void> _carregarHistorico({bool retomarPendente = true}) async {
    final token = AuthProvider().token;
    if (token == null) {
      _carregandoHistorico = false; // ainda dentro do initState
      return;
    }
    if (_emCena) {
      // Só recomeça na primeira abertura; recarregar continua a tentativa.
      await Future<void>.delayed(Duration.zero); // setState fora do initState
      if (!mounted) return;
      await _iniciarCena(recomecar: widget.recomecar && _sessaoCena == null);
      if (retomarPendente) await _retomarEnvioPendente();
      return;
    }

    final geracao = _geracao;
    final pagina = await ApiService.buscarHistorico(
      widget.ringo.nome,
      token: token,
      page: 1,
      pageSize: _tamanhoPagina,
    );
    if (!mounted || geracao != _geracao) return;

    setState(() {
      _carregandoHistorico = false;
      if (pagina != null) {
        _mensagens.insertAll(0, _converterHistorico(pagina));
        _paginaHistorico = 1;
        _temMaisHistorico = pagina.length == _tamanhoPagina;
      }
    });

    if (pagina == null) {
      _mostrarErro(context.t.erroHistorico);
    } else {
      _verificarSePrecisaDeMais();
    }
    if (retomarPendente) await _retomarEnvioPendente();
  }

  Future<void> _recarregarHistorico() async {
    setState(() {
      _mensagens.clear();
      _idsCarregados.clear();
      _paginaHistorico = 1;
      _temMaisHistorico = false;
      _carregandoHistorico = true;
    });
    await _carregarHistorico(retomarPendente: false);
  }

  /// Se a pessoa saiu do chat enquanto o Ringo respondia, o envio continuou
  /// guardado em [EnviosPendentes]. Ao voltar, mostra a mensagem dela de novo
  /// (com o "digitando") e depois a resposta — ou o erro com "tentar de novo".
  Future<void> _retomarEnvioPendente() async {
    final envio = EnviosPendentes.de(_chaveConversa);
    if (envio == null || !mounted) return;

    if (envio.concluido && envio.resposta!.sucesso) {
      // O backend já salvou as duas mensagens. Se a resposta chegou enquanto
      // o histórico carregava, ele pode ter vindo sem elas: recarrega.
      EnviosPendentes.remover(envio);
      final ultimaDoUsuario = _mensagens.lastWhere(
        (m) => m['remetente'] == 'usuario',
        orElse: () => const {},
      );
      if (ultimaDoUsuario['texto'] != envio.texto) await _recarregarHistorico();
      return;
    }

    final msgUsuario = _novaMensagemUsuario(envio.texto, envio.hora);
    setState(() {
      _mensagens.add(msgUsuario);
      _digitando = !envio.concluido;
    });
    _scrollParaBaixo();
    await _acompanharEnvio(envio, msgUsuario, _geracao);
  }

  /// Se as mensagens ainda não enchem a tela não dá para rolar até o topo,
  /// então já busca a próxima página.
  void _verificarSePrecisaDeMais() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _aoRolar();
    });
  }

  void _aoRolar() {
    // A lista é invertida: o fim da rolagem é o topo (mensagens antigas).
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 200) _carregarMaisHistorico();
  }

  Future<void> _carregarMaisHistorico() async {
    if (_carregandoMais || !_temMaisHistorico || _carregandoHistorico) return;
    final token = AuthProvider().token;
    if (token == null) return;

    setState(() => _carregandoMais = true);
    final geracao = _geracao;
    final proxima = _paginaHistorico + 1;
    final pagina = await ApiService.buscarHistorico(
      widget.ringo.nome,
      token: token,
      page: proxima,
      pageSize: _tamanhoPagina,
    );
    if (!mounted) return;
    if (geracao != _geracao) {
      setState(() => _carregandoMais = false);
      return;
    }

    setState(() {
      _carregandoMais = false;
      if (pagina != null) {
        _mensagens.insertAll(0, _converterHistorico(pagina));
        _paginaHistorico = proxima;
        _temMaisHistorico = pagina.length == _tamanhoPagina;
      }
    });
    if (pagina != null) _verificarSePrecisaDeMais();
  }

  String _extrairHora(dynamic enviadaEm) {
    if (enviadaEm == null) return '';
    try {
      final dt = DateTime.parse(enviadaEm.toString()).toLocal();
      final h = dt.hour.toString().padLeft(2, '0');
      final m = dt.minute.toString().padLeft(2, '0');
      return '$h:$m';
    } catch (_) {
      return '';
    }
  }

  String _horaAgora() {
    final agora = TimeOfDay.now();
    return '${agora.hour.toString().padLeft(2, '0')}:${agora.minute.toString().padLeft(2, '0')}';
  }

  void _scrollParaBaixo() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        0, // lista invertida: 0 é a mensagem mais recente
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    });
  }

  void _mostrarAnimacaoXp(int xp) {
    if (!mounted) return;
    setState(() {
      _mostrarXp = true;
      _xpDaAnimacao = xp;
    });
    // Se outra animação começar antes desta acabar, este future é cancelado
    // e só o último esconde o "+10 XP".
    _xpController.forward(from: 0).whenComplete(() {
      if (mounted) setState(() => _mostrarXp = false);
    });
  }

  void _mostrarErro(String texto) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(texto),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      );
  }

  // ---------------------------------------------------------------------------
  // Reiniciar
  // ---------------------------------------------------------------------------

  Future<void> _reiniciarChat() async {
    if (_reiniciando || _digitando) return;
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(context.t.reiniciarConversa),
        content: Text(context.t.reiniciarConfirmacao),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(context.t.cancelar),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
            child: Text(context.t.reiniciar),
          ),
        ],
      ),
    );

    if (confirmar != true || !mounted) return;

    setState(() => _reiniciando = true);
    final sucesso = await ApiService.reiniciarChat(
      token: AuthProvider().token ?? '',
      nomePersona: widget.ringo.nome,
    );
    if (!mounted) return;

    setState(() {
      _reiniciando = false;
      if (sucesso) {
        _geracao++;
        EnviosPendentes.limparPersona(_chaveConversa);
        _mensagens.clear();
        _idsCarregados.clear();
        _digitando = false;
        _carregandoMais = false;
        _temMaisHistorico = false;
        _paginaHistorico = 1;
      }
    });

    if (!sucesso) _mostrarErro(context.t.erroReiniciar);
  }

  // ---------------------------------------------------------------------------
  // Envio
  // ---------------------------------------------------------------------------

  Future<void> _enviarMensagem() async {
    if (_ouvindo) {
      await _fala.stop();
      if (mounted) setState(() => _ouvindo = false);
    }
    final texto = _mensagemController.text.trim();
    if (texto.isEmpty || _digitando || _reiniciando) return;
    if (_emCena && (_sessaoCena == null || _cenaConcluida)) return;
    _mensagemController.clear();
    await _enviar(texto);
  }

  Future<void> _reenviar(Map<String, dynamic> msg) async {
    if (_digitando || _reiniciando) return;
    setState(() => _mensagens.remove(msg));
    await _enviar(msg['texto'] as String);
  }

  Future<void> _enviar(String texto) async {
    final token = AuthProvider().token;
    if (token == null || token.isEmpty) {
      _mostrarErro(context.t.erroSessaoExpirada);
      return;
    }

    SharedPreferences.getInstance().then((prefs) {
      prefs.setString('ultimo_ringo_acessado', widget.ringo.nome);
    });

    final hora = _horaAgora();
    final msgUsuario = _novaMensagemUsuario(texto, hora);
    final geracao = _geracao;

    setState(() {
      _mensagens.add(msgUsuario);
      _digitando = true;
    });
    SomService.tocar(Som.enviar);
    _scrollParaBaixo();

    // Fica guardado fora da tela: se a pessoa sair do chat antes da resposta,
    // ele é retomado quando ela voltar.
    final envio = EnviosPendentes.iniciar(
      persona: _chaveConversa,
      texto: texto,
      hora: hora,
      resultado: _emCena
          ? ApiService.enviarNaCena(
              token: token,
              sessaoId: _sessaoCena!,
              conteudo: texto,
            )
          : ApiService.enviarMensagem(
              token: token,
              conteudo: texto,
              persona: widget.ringo.nome,
            ),
    );
    await _acompanharEnvio(envio, msgUsuario, geracao);
  }

  Future<void> _acompanharEnvio(
    EnvioPendente envio,
    Map<String, dynamic> msgUsuario,
    int geracao,
  ) async {
    final resposta = await envio.resultado;

    // Saiu da tela: o envio continua guardado e é retomado ao voltar.
    if (!mounted) return;
    EnviosPendentes.remover(envio);
    // Reiniciou o chat enquanto esperava: descarta.
    if (geracao != _geracao) {
      setState(() => _digitando = false);
      return;
    }

    if (!resposta.sucesso) {
      // O backend já manda uma mensagem amigável (inclusive para 429).
      var mensagemErro = resposta.mensagem.trim();
      if (mensagemErro.isEmpty || mensagemErro == context.t.erroGenerico) {
        mensagemErro = context.t.erroRespostaRingo;
      }

      setState(() {
        _digitando = false;
        msgUsuario['falhou'] = true;
      });
      _mostrarErro(mensagemErro);
      return;
    }

    final msgRingo = _novaMensagemRingo(resposta.mensagem, _horaAgora());
    setState(() {
      _digitando = false;
      _mensagens.add(msgRingo);
    });
    _scrollParaBaixo();

    if (msgRingo['erro'] != true) {
      final partes = msgRingo['partes'] as Map;
      final temCorrecao = (partes['correction'] ?? '').toString().isNotEmpty;
      // Acertou a frase: o Ringo dá um pulinho de alegria.
      msgRingo['comemorar'] = !temCorrecao;
      setState(
        () =>
            _reagir(temCorrecao ? RingoEstado.corrigindo : RingoEstado.acertou),
      );
      SomService.tocar(temCorrecao ? Som.correcao : Som.resposta);

      // O que esta mensagem trouxe (servidor novo); sem isso, +10 XP.
      final dados = resposta.dados;
      final recompensas = Recompensas.deResposta(dados);
      final xpDaVez = recompensas?.xpGanho ?? 10;
      if (xpDaVez > 0) {
        SomService.tocar(Som.xp, atraso: const Duration(milliseconds: 380));
        _mostrarAnimacaoXp(xpDaVez);
      }
      if (recompensas != null) {
        final auth = AuthProvider();
        auth.atualizarXp(
          recompensas.nivel,
          recompensas.xpTotal,
          recompensas.xpDoNivel,
          recompensas.xpNecessario,
        );
        if (recompensas.sequencia > 0) {
          auth.atualizarStreak(recompensas.sequencia);
        }
      }
      // Bateu a meta de hoje: o lembrete de hoje não precisa mais tocar.
      if (recompensas == null || recompensas.metaDeHojeBatida) {
        LembreteService.marcarPraticaDeHoje(streak: AuthProvider().streak ?? 0);
      }

      if (_emCena && dados != null) {
        final passosAntes = _passosFeitos.length;
        setState(() {
          _passosFeitos = {
            ..._passosFeitos,
            ..._lerPassos(dados['passosFeitos']),
          };
          _dicaAberta = false;
          if (dados['concluida'] == true) {
            _cenaConcluida = true;
            _resultadoCena = dados;
          }
        });
        // Fechou a cena: fanfarra. Só avançou um passo: um toque curto.
        if (_cenaConcluida) {
          SomService.tocar(
            Som.missao,
            atraso: const Duration(milliseconds: 800),
          );
        } else if (_passosFeitos.length > passosAntes) {
          SomService.tocar(
            Som.passo,
            atraso: const Duration(milliseconds: 800),
          );
        }
      }
      unawaited(
        _comemorar(recompensas, abrirResumo: _emCena && _cenaConcluida),
      );
    }
  }

  /// Comemora missões, conquistas, nível e sequência (uma de cada vez) e,
  /// no fim de uma cena, abre o resumo. Espera um pouco para dar tempo de
  /// ler a resposta do Ringo.
  Future<void> _comemorar(Recompensas? r, {required bool abrirResumo}) async {
    final temFesta =
        r != null &&
        (r.missoes.isNotEmpty ||
            r.conquistas.isNotEmpty ||
            r.subiuDeNivel ||
            (r.metaConcluidaAgora && r.sequencia > 0));
    if (!temFesta && !abrirResumo) return;
    await Future.delayed(Duration(milliseconds: abrirResumo ? 1500 : 900));
    if (!mounted) return;
    if (temFesta) await celebrar(context, r);
    if (abrirResumo && mounted) await _abrirResumoCena();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // resizeToAvoidBottomInset true é o padrão — o Scaffold encolhe
      // automaticamente quando o teclado sobe, fazendo a Column se ajustar
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        titleSpacing: 0,
        backgroundColor: context.temaEscuro
            ? const Color(0xFF1B2533)
            : const Color(0xFFE8F1FF),
        title: Row(
          children: [
            RingoAnimado(
              persona: widget.ringo.nome,
              tamanho: 46,
              estado: _estadoRingo,
              reacao: _reacaoRingo,
              reacaoId: _reacaoId,
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    _emCena
                        ? context.t.tituloCena(widget.cena!.id)
                        : context.t.nomeRingo(widget.ringo.nome),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  if (_emCena)
                    Text(
                      context.t.nomeRingo(widget.ringo.nome),
                      style: TextStyle(
                        fontSize: 12,
                        color: context.corTextoSuave,
                      ),
                    )
                  else
                    Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: Color(0xFF4CAF50),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Text(
                          'online',
                          style: TextStyle(
                            fontSize: 12,
                            color: Color(0xFF4CAF50),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          if (!_emCena)
            _reiniciando
                ? const Padding(
                    padding: EdgeInsets.all(14),
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : IconButton(
                    onPressed: _digitando ? null : _reiniciarChat,
                    icon: const Icon(Icons.refresh_rounded),
                    tooltip: context.t.reiniciarConversa,
                  ),
        ],
      ),
      // body é uma Column simples — sem Stack, sem SafeArea
      // O resizeToAvoidBottomInset faz o trabalho de subir tudo com o teclado
      body: Column(
        children: [
          if (_emCena) _painelCena(),
          Expanded(
            child: Stack(
              children: [
                _listaMensagens(),
                if (_mostrarXp)
                  Positioned(
                    bottom: 16,
                    left: 0,
                    right: 0,
                    child: AnimatedBuilder(
                      animation: _xpController,
                      builder: (context, child) {
                        return Transform.translate(
                          offset: Offset(0, _xpOffset.value),
                          child: Opacity(
                            opacity: _xpOpacity.value,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(
                                  Icons.bolt_rounded,
                                  size: 18,
                                  color: Cores.azul,
                                ),
                                const SizedBox(width: 2),
                                Text(
                                  '+$_xpDaAnimacao XP',
                                  style: TextStyle(
                                    color: Cores.azul,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
          if (_emCena && _cenaConcluida)
            _barraCenaConcluida()
          else
            _campoMensagem(),
        ],
      ),
    );
  }

  Widget _listaMensagens() {
    if (_carregandoHistorico) {
      return const Center(child: CircularProgressIndicator(color: Cores.azul));
    }

    if (_emCena && _erroCena && _mensagens.isEmpty) return _erroAoAbrirCena();

    if (_mensagens.isEmpty && !_digitando) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // O próprio Ringo da conversa acenando.
              RingoAnimado(
                persona: widget.ringo.nome,
                tamanho: 150,
                reacao: RingoEstado.oi,
                reacaoId: 1,
              ),
              const SizedBox(height: 8),
              Text(
                context.t.chatVazio(
                  IdiomaService.saudacao(IdiomaService.aprendizado),
                  context.t.nomeRingo(widget.ringo.nome),
                ),
                textAlign: TextAlign.center,
                style: TextStyle(color: context.corTextoSuave, fontSize: 15),
              ),
            ],
          ),
        ),
      );
    }

    // Lista invertida: sempre abre (e fica) na mensagem mais recente, mesmo
    // com históricos longos ou com o teclado aberto. Índice 0 = mais recente.
    final extraDigitando = _digitando ? 1 : 0;
    return ListView.builder(
      controller: _scrollController,
      reverse: true,
      physics: const BouncingScrollPhysics(),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      itemCount: _mensagens.length + extraDigitando + (_carregandoMais ? 1 : 0),
      itemBuilder: (context, index) {
        if (_digitando && index == 0) return _bolhaDigitando();
        final i = index - extraDigitando;
        if (i >= _mensagens.length) {
          return const Padding(
            padding: EdgeInsets.all(12),
            child: Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Cores.azul,
                ),
              ),
            ),
          );
        }
        final msg = _mensagens[_mensagens.length - 1 - i];
        final isUsuario = msg['remetente'] == 'usuario';
        return _BolhaAnimada(
          key: ValueKey(msg['chave']),
          // Só as mensagens desta conversa entram animadas; o histórico
          // (que já tem id do servidor) aparece direto ao rolar.
          animar: msg['id'] == null,
          doUsuario: isUsuario,
          child: isUsuario ? _bolhaMensagem(msg) : _bolhaRingo(msg),
        );
      },
    );
  }

  /// Campo vazio: microfone (vermelho enquanto ouve). Com texto: enviar.
  Widget _botaoEnviarOuFalar() {
    final temTexto = _mensagemController.text.trim().isNotEmpty;
    final bloqueado = _digitando || _reiniciando;
    final modoFala = !temTexto || _ouvindo;
    final cor = _ouvindo ? Colors.redAccent : Cores.azul;

    return Tooltip(
      message: modoFala
          ? (_ouvindo ? context.t.pararDeOuvir : context.t.falar)
          : context.t.enviarMensagem,
      child: Semantics(
        button: true,
        enabled: !bloqueado,
        label: modoFala
            ? (_ouvindo ? context.t.pararDeOuvir : context.t.falar)
            : context.t.enviarMensagem,
        child: InkResponse(
          onTap: bloqueado
              ? null
              : (modoFala ? _alternarMicrofone : _enviarMensagem),
          radius: 24,
          // Área de toque de 48x48 (recomendação de acessibilidade).
          child: SizedBox(
            width: 48,
            height: 48,
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: bloqueado ? cor.withValues(alpha: 0.35) : cor,
                  shape: BoxShape.circle,
                  boxShadow: _ouvindo
                      ? [
                          BoxShadow(
                            color: Colors.redAccent.withValues(alpha: 0.45),
                            blurRadius: 12,
                            spreadRadius: 2,
                          ),
                        ]
                      : const [],
                ),
                child: Icon(
                  modoFala
                      ? (_ouvindo ? Icons.stop_rounded : Icons.mic_rounded)
                      : Icons.arrow_upward_rounded,
                  color: Colors.white,
                  size: 18,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _campoMensagem() {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        4,
        16,
        MediaQuery.of(context).padding.bottom + 12,
      ),
      child: Column(
        children: [
          const SizedBox(height: 6),
          Focus(
            onFocusChange: (_) => setState(() {}),
            child: Builder(
              builder: (context) {
                final focado = Focus.of(context).hasFocus;
                return Container(
                  decoration: BoxDecoration(
                    color: context.corSuperficie,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: focado ? Cores.azul : Colors.grey.shade300,
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.06),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _mensagemController,
                          focusNode: _focusNode,
                          minLines: 1,
                          maxLines: 4,
                          maxLength: 500,
                          keyboardType: TextInputType.text,
                          textInputAction: TextInputAction.send,
                          textCapitalization: TextCapitalization.sentences,
                          // Mantém o teclado aberto depois de enviar.
                          onEditingComplete: () {},
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            counterText: '',
                            hintText: _ouvindo
                                ? context.t.ouvindo
                                : context.t.digiteMensagem,
                            hintStyle: TextStyle(color: context.corTextoSuave),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            filled: false,
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                          ),
                          onSubmitted: (_) => _enviarMensagem(),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(right: 4),
                        child: _botaoEnviarOuFalar(),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          Text(
            context.t.avisoIa,
            style: TextStyle(fontSize: 10, color: context.corTextoSuave),
          ),
        ],
      ),
    );
  }

  Widget _bolhaRingo(Map<String, dynamic> msg) {
    final partes = Map<String, String>.from(
      msg['partes'] ??
          {
            'english': '',
            'portuguese': '',
            'tipEnglish': '',
            'tipPortuguese': '',
          },
    );
    final mostrarTraducao = msg['mostrarTraducao'] as bool;
    final mostrarDica = msg['mostrarDica'] as bool;
    final temTraducao = (partes['portuguese'] ?? '').isNotEmpty;
    final temDica =
        (partes['tipEnglish'] ?? '').isNotEmpty ||
        (partes['tipPortuguese'] ?? '').isNotEmpty;
    final erro = msg['erro'] == true;
    final correcao = partes['correction'] ?? '';
    final falando = _chaveFalando != null && _chaveFalando == msg['chave'];
    final hora = msg['hora'] ?? '';

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          _AvatarQuePula(
            pular: msg['comemorar'] == true,
            child: RingoAnimado(
              persona: widget.ringo.nome,
              tamanho: 36,
              animar: false,
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.of(context).size.width * 0.75,
                  ),
                  decoration: BoxDecoration(
                    color: erro ? context.corFundoErro : context.corBolha,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(16),
                      topRight: Radius.circular(16),
                      bottomRight: Radius.circular(16),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (erro)
                        SelectableText(
                          partes['english'] ?? '',
                          style: TextStyle(
                            color: context.corTexto,
                            fontSize: 15,
                          ),
                        )
                      else
                        TextoTraduzivel(
                          texto: partes['english'] ?? '',
                          estilo: TextStyle(
                            color: context.corTexto,
                            fontSize: 15,
                          ),
                          onPalavra: (palavra) =>
                              _traduzir(palavra, partes['english'] ?? ''),
                        ),
                      if (!erro &&
                          !_dicaTraducaoVista &&
                          identical(msg, _ultimaRespostaDoRingo()))
                        Padding(
                          padding: EdgeInsets.only(top: 6),
                          child: Text(
                            context.t.dicaTocarPalavra,
                            style: TextStyle(
                              fontSize: 12,
                              color: context.corTextoSuave,
                            ),
                          ),
                        ),
                      if (correcao.isNotEmpty) _caixaCorrecao(correcao),
                      if (!erro) ...[
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            _BotaoIcone(
                              icone: falando
                                  ? Icons.stop_rounded
                                  : Icons.volume_up_rounded,
                              label: falando
                                  ? context.t.parar
                                  : context.t.ouvir,
                              ativo: falando,
                              onTap: () =>
                                  _alternarVoz(msg, partes['english'] ?? ''),
                            ),
                            if (temTraducao)
                              _BotaoIcone(
                                imagem: BandeiraIdioma(
                                  codigo: IdiomaService.idiomaTraducao,
                                  altura: 12,
                                ),
                                label: mostrarTraducao
                                    ? context.t.ocultar
                                    : context.t.traducao,
                                ativo: mostrarTraducao,
                                onTap: () {
                                  setState(() {
                                    msg['mostrarTraducao'] = !mostrarTraducao;
                                  });
                                },
                              ),
                            if (temDica)
                              _BotaoIcone(
                                icone: Icons.lightbulb_outline_rounded,
                                label: mostrarDica
                                    ? context.t.ocultar
                                    : context.t.dica,
                                ativo: mostrarDica,
                                onTap: () {
                                  setState(() {
                                    msg['mostrarDica'] = !mostrarDica;
                                  });
                                },
                              ),
                            // Denunciar (discreto, mas com área de toque boa).
                            SizedBox(
                              height: 32,
                              child: IconButton(
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                  minWidth: 40,
                                  minHeight: 32,
                                ),
                                iconSize: 18,
                                tooltip: context.t.denunciar,
                                icon: Icon(
                                  Icons.outlined_flag_rounded,
                                  color: context.corTextoSuave,
                                ),
                                onPressed: () => _denunciar(msg),
                              ),
                            ),
                          ],
                        ),
                      ],
                      _SecaoExpandivel(
                        visivel: mostrarTraducao && temTraducao,
                        child: Container(
                          margin: const EdgeInsets.only(top: 8),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: context.corSuperficie,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: Cores.azul.withOpacity(0.2),
                            ),
                          ),
                          child: Text(
                            partes['portuguese'] ?? '',
                            style: TextStyle(
                              color: context.corTexto,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ),
                      _SecaoExpandivel(
                        visivel: mostrarDica && temDica,
                        child: Container(
                          margin: const EdgeInsets.only(top: 8),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: context.corSuperficie,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: Colors.amber.withOpacity(0.4),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if ((partes['tipEnglish'] ?? '').isNotEmpty)
                                Text(
                                  partes['tipEnglish'] ?? '',
                                  style: TextStyle(
                                    color: context.corTexto,
                                    fontSize: 14,
                                  ),
                                ),
                              if ((partes['tipPortuguese'] ?? '')
                                  .isNotEmpty) ...[
                                if ((partes['tipEnglish'] ?? '').isNotEmpty)
                                  const Divider(),
                                Text(
                                  partes['tipPortuguese'] ?? '',
                                  style: TextStyle(
                                    color: context.corTextoSuave,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (hora.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4, left: 4),
                    child: Text(
                      hora,
                      style: TextStyle(
                        fontSize: 11,
                        color: context.corTextoSuave,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Map<String, dynamic>? _ultimaRespostaDoRingo() {
    for (var i = _mensagens.length - 1; i >= 0; i--) {
      if (_mensagens[i]['remetente'] == 'ringo') return _mensagens[i];
    }
    return null;
  }

  /// Mostra a frase do usuário corrigida (quando a IA encontrou um erro).
  Widget _caixaCorrecao(String correcao) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: context.corFundoAviso,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.amber.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.edit_outlined, size: 14, color: context.corTextoSuave),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  context.t.formaCorretaSuaFrase,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: context.corTextoSuave,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          SelectableText(
            correcao,
            style: TextStyle(
              fontSize: 14,
              color: context.corTexto,
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ),
    );
  }

  Widget _bolhaMensagem(Map<String, dynamic> msg) {
    final texto = msg['texto'] as String? ?? '';
    final hora = msg['hora'] as String? ?? '';
    final falhou = msg['falhou'] == true;

    return Align(
      alignment: Alignment.centerRight,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.75,
              ),
              decoration: BoxDecoration(
                color: falhou ? Cores.azul.withValues(alpha: 0.5) : Cores.azul,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(16),
                  topRight: Radius.circular(16),
                  bottomLeft: Radius.circular(16),
                ),
              ),
              child: SelectableText(
                texto,
                style: const TextStyle(color: Colors.white, fontSize: 15),
              ),
            ),
            if (falhou)
              GestureDetector(
                onTap: (_digitando || _reiniciando)
                    ? null
                    : () => _reenviar(msg),
                behavior: HitTestBehavior.opaque,
                child: Padding(
                  padding: EdgeInsets.only(top: 4, right: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.error_outline,
                        color: Colors.redAccent,
                        size: 14,
                      ),
                      SizedBox(width: 4),
                      Text(
                        context.t.naoEnviada,
                        style: TextStyle(fontSize: 11, color: Colors.redAccent),
                      ),
                    ],
                  ),
                ),
              )
            else if (hora.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4, right: 4),
                child: Text(
                  hora,
                  style: TextStyle(fontSize: 11, color: context.corTextoSuave),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _bolhaDigitando() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          RingoAnimado(
            persona: widget.ringo.nome,
            tamanho: 36,
            estado: RingoEstado.pensando,
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: context.corBolha,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(16),
                topRight: Radius.circular(16),
                bottomRight: Radius.circular(16),
              ),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _PontoDigitando(delay: Duration(milliseconds: 0)),
                SizedBox(width: 4),
                _PontoDigitando(delay: Duration(milliseconds: 200)),
                SizedBox(width: 4),
                _PontoDigitando(delay: Duration(milliseconds: 400)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Bolha que entra com uma mola: cresce a partir do canto de quem falou,
/// sobe um pouco e aparece. Sem animação se [animar] for falso ou se o
/// celular pedir para reduzir movimento.
class _BolhaAnimada extends StatefulWidget {
  final Widget child;
  final bool animar;
  final bool doUsuario;
  const _BolhaAnimada({
    super.key,
    required this.child,
    this.animar = true,
    this.doUsuario = false,
  });

  @override
  State<_BolhaAnimada> createState() => _BolhaAnimadaState();
}

class _BolhaAnimadaState extends State<_BolhaAnimada>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final semAnimacao = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (!widget.animar || semAnimacao) {
      _controller.value = 1;
    } else if (_controller.status == AnimationStatus.dismissed) {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mola = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutBack,
    );
    final suave = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    return FadeTransition(
      opacity: suave,
      child: SlideTransition(
        position: Tween(
          begin: const Offset(0, 0.25),
          end: Offset.zero,
        ).animate(suave),
        child: ScaleTransition(
          scale: Tween(begin: 0.85, end: 1.0).animate(mola),
          alignment: widget.doUsuario
              ? Alignment.bottomRight
              : Alignment.bottomLeft,
          child: widget.child,
        ),
      ),
    );
  }
}

class _SecaoExpandivel extends StatelessWidget {
  final bool visivel;
  final Widget child;
  const _SecaoExpandivel({required this.visivel, required this.child});

  @override
  Widget build(BuildContext context) {
    return AnimatedCrossFade(
      firstChild: const SizedBox.shrink(),
      secondChild: child,
      crossFadeState: visivel
          ? CrossFadeState.showSecond
          : CrossFadeState.showFirst,
      duration: const Duration(milliseconds: 300),
      sizeCurve: Curves.easeInOut,
    );
  }
}

class _BotaoIcone extends StatelessWidget {
  final IconData? icone;
  final Widget? imagem; // usada no lugar do ícone (ex.: bandeira)
  final String label;
  final bool ativo;
  final VoidCallback onTap;

  const _BotaoIcone({
    this.icone,
    this.imagem,
    required this.label,
    required this.ativo,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ToqueComEscala(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: ativo ? Cores.azul.withOpacity(0.15) : context.corSuperficie,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: ativo ? Cores.azul : Colors.grey.withOpacity(0.3),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            imagem ??
                Icon(
                  icone,
                  size: 15,
                  color: ativo ? Cores.azul : context.corTextoSuave,
                ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: ativo ? Cores.azul : context.corTextoSuave,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Um dos três pontinhos do "digitando": pulam em onda, um depois do outro.
class _PontoDigitando extends StatefulWidget {
  final Duration delay;
  const _PontoDigitando({required this.delay});

  @override
  State<_PontoDigitando> createState() => _PontoDigitandoState();
}

class _PontoDigitandoState extends State<_PontoDigitando>
    with SingleTickerProviderStateMixin {
  static const _ciclo = Duration(milliseconds: 1100);
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _ciclo,
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final semAnimacao = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final fase = widget.delay.inMilliseconds / _ciclo.inMilliseconds;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        // Cada ponto pula na sua vez (primeira metade do ciclo) e descansa.
        final t = (_controller.value - fase) % 1.0;
        final pulo = semAnimacao || t > 0.5 ? 0.0 : math.sin(t * 2 * math.pi);
        return Transform.translate(
          offset: Offset(0, -5 * pulo),
          child: Opacity(opacity: 0.45 + 0.55 * pulo, child: child),
        );
      },
      child: const CircleAvatar(radius: 4, backgroundColor: Cores.azul),
    );
  }
}

/// Avatar do Ringo que dá um pulinho (com uma leve girada) quando a frase
/// da pessoa veio certa. Pula uma vez só, quando a bolha aparece.
class _AvatarQuePula extends StatefulWidget {
  final bool pular;
  final Widget child;
  const _AvatarQuePula({required this.pular, required this.child});

  @override
  State<_AvatarQuePula> createState() => _AvatarQuePulaState();
}

class _AvatarQuePulaState extends State<_AvatarQuePula>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final semAnimacao = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (widget.pular &&
        !semAnimacao &&
        _controller.status == AnimationStatus.dismissed) {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        // Dois pulinhos: um maior e um menor.
        final t = _controller.value;
        final pulo = t < 0.6
            ? math.sin(t / 0.6 * math.pi)
            : 0.4 * math.sin((t - 0.6) / 0.4 * math.pi);
        return Transform.translate(
          offset: Offset(0, -10 * pulo),
          child: Transform.rotate(angle: 0.12 * pulo, child: child),
        );
      },
      child: widget.child,
    );
  }
}
