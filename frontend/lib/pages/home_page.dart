import 'dart:math';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:ringolingo/models/cena_model.dart';
import 'package:ringolingo/models/missao_model.dart';
import 'package:ringolingo/models/ringo_model.dart';
import 'package:ringolingo/pages/chat_page.dart';
import 'package:ringolingo/pages/level_up_page.dart';
import 'package:ringolingo/pages/main_page.dart';
import 'package:ringolingo/providers/auth_provider.dart';
import 'package:ringolingo/services/analytics_service.dart';
import 'package:ringolingo/services/api_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ringolingo/theme/cores.dart';
import 'package:ringolingo/widgets/icones.dart';
import 'package:ringolingo/services/lembrete_service.dart';
import 'package:ringolingo/utils/parser_resposta_ringo.dart';
import 'package:ringolingo/widgets/foto_perfil.dart';
import 'package:ringolingo/l10n/l10n.dart';
import 'package:ringolingo/services/idioma_service.dart';
import 'package:ringolingo/pages/language_selection_page.dart';
import 'package:ringolingo/widgets/bandeira_idioma.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _streak = 0;
  int _nivel = 1;
  int _xpDoNivel = 0;
  int _xpNecessario = 200;
  int _xpTotal = 0;
  bool _carregando = true;
  bool _erroMissoes = false;
  bool _erroRingos = false;
  String? _mensagemFixada;
  int _ultimoXpVerificado = -1;
  bool _mostrarXp = false;
  int _xpGanhadoRecente = 0;
  String? _ultimoRingoNome;

  List<MissaoModel> _missoes = [];
  List<RingoModel> _ringos = [];

  /// Cenas (null enquanto carrega); [_erroCenas] se não deu para buscar.
  List<CenaModel>? _cenas;
  bool _erroCenas = false;

  /// Resumo dos últimos 7 dias (null enquanto carrega ou se der erro).
  Map<String, dynamic>? _resumo;

  /// Prévia da última mensagem de cada conversa (nome do Ringo -> texto).
  Map<String, String> _previas = {};

  @override
  void initState() {
    super.initState();
    _carregarTudo();
  }

  Future<void> _carregarTudo() async {
    setState(() {
      _carregando = true;
      _erroMissoes = false;
      _erroRingos = false;
    });
    await Future.wait([
      _carregarDados(),
      _buscarPersonas(),
      _buscarMissoes(),
      _buscarUltimoRingo(),
      _buscarPrevias(),
      _buscarResumo(),
      _buscarCenas(),
      _sincronizarIdiomas(),
    ]);
  }

  Future<void> _buscarPersonas() async {
    final personas = await ApiService.buscarPersonas();
    if (mounted) {
      if (personas != null) {
        personas.sort((a, b) => a.nivelNecessario.compareTo(b.nivelNecessario));

        setState(() => _ringos = personas);
      } else {
        AnalyticsService.erroCarregarPersonas();
        setState(() => _erroRingos = true);
      }
    }
  }

  Future<void> _sincronizarIdiomas() async {
    final mudou = await IdiomaService.sincronizarComServidor();
    // O idioma praticado mudou: as prévias são de outra conversa.
    if (mudou && mounted) {
      setState(() {});
      _buscarPrevias();
    }
  }

  Future<void> _buscarCenas() async {
    final token = AuthProvider().token;
    if (token == null) return;
    final cenas = await ApiService.buscarCenas(token);
    if (!mounted) return;
    setState(() {
      _erroCenas = cenas == null;
      if (cenas != null) _cenas = cenas;
    });
  }

  /// Abre a cena (perguntando se continua, quando ficou no meio).
  Future<void> _abrirCena(CenaModel cena) async {
    final ringo = _ringos.where((r) => r.nome == cena.nomePersona).firstOrNull;
    if (ringo == null) return;
    if (cena.bloqueada) {
      _mostrarDialogBloqueado(ringo);
      return;
    }

    var recomecar = false;
    if (cena.emAndamento) {
      final t = context.t;
      final escolha = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Text(t.continuarCenaTitulo),
          content: Text(t.continuarCenaTexto),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(t.recomecar),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              style: FilledButton.styleFrom(backgroundColor: Cores.azul),
              child: Text(t.continuar),
            ),
          ],
        ),
      );
      if (escolha == null || !mounted) return;
      recomecar = escolha;
    }

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            ChatPage(ringo: ringo, cena: cena, recomecar: recomecar),
      ),
    );
    _carregarDados();
    _buscarMissoes();
    _buscarCenas();
    _buscarResumo();
  }

  Widget _secaoCenas() {
    final t = context.t;
    final cenas = _cenas;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          t.cenasTitulo,
          style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.w500),
        ),
        Text(
          t.cenasDescricao,
          style: TextStyle(fontSize: 13, color: context.corTextoSuave),
        ),
        const SizedBox(height: 10),
        if (_erroCenas && cenas == null)
          _erroInline(
            mensagem: t.erroCenas,
            onTentar: () {
              setState(() => _erroCenas = false);
              _buscarCenas();
            },
          )
        else
          SizedBox(
            height: 150,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.only(bottom: 6),
              itemCount: cenas?.length ?? 3,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, i) => cenas == null
                  ? _shimmerBox(width: 210, height: 140, radius: 12)
                  : _cartaoCena(cenas[i]),
            ),
          ),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _cartaoCena(CenaModel cena) {
    final t = context.t;
    final ringo = _ringos.where((r) => r.nome == cena.nomePersona).firstOrNull;
    final cor = cena.bloqueada ? Colors.grey.shade400 : Cores.azul;

    // Canto direito: o estado da cena para a pessoa.
    final Widget estado;
    if (cena.bloqueada) {
      estado = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.lock_rounded, size: 14, color: Colors.grey),
          const SizedBox(width: 3),
          Text(
            t.nivelCurto('${cena.nivelNecessario}'),
            style: const TextStyle(fontSize: 12, color: Colors.grey),
          ),
        ],
      );
    } else if (cena.emAndamento) {
      estado = Text(
        t.cenaEmAndamento,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: Color(0xFFE07B00),
        ),
      );
    } else if (cena.concluidaHoje) {
      estado = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.check_circle_rounded, size: 15, color: Colors.green),
          const SizedBox(width: 3),
          Text(
            t.cenaFeitaHoje,
            style: const TextStyle(fontSize: 12, color: Colors.green),
          ),
        ],
      );
    } else {
      estado = Text(
        '+${cena.xp} XP',
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: Cores.azul,
        ),
      );
    }

    return Semantics(
      button: true,
      child: GestureDetector(
        onTap: () => _abrirCena(cena),
        child: Container(
          width: 210,
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
          decoration: BoxDecoration(
            color: context.corSuperficie,
            borderRadius: BorderRadius.circular(12),
            border: Border(
              bottom: BorderSide(color: cor, width: 6),
              left: BorderSide(color: cor, width: 2),
              right: BorderSide(color: cor, width: 2),
              top: BorderSide(color: cor, width: 2),
            ),
          ),
          child: Opacity(
            opacity: cena.bloqueada ? 0.55 : 1,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 13,
                      backgroundColor: Cores.azul.withValues(alpha: 0.12),
                      backgroundImage: ringo == null
                          ? null
                          : NetworkImage(
                              '${ApiService.baseUrl}${ringo.imagemUrl}',
                            ),
                      onBackgroundImageError: ringo == null ? null : (_, _) {},
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        t.nomeRingo(cena.nomePersona),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: context.corTextoSuave,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: Text(
                    t.tituloCena(cena.id),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      height: 1.25,
                    ),
                  ),
                ),
                Row(
                  children: [
                    Text(
                      t.dificuldadeEPassos(
                        t.dificuldade(cena.dificuldade),
                        '${cena.passos}',
                      ),
                      style: TextStyle(
                        fontSize: 12,
                        color: context.corTextoSuave,
                      ),
                    ),
                    const Spacer(),
                    estado,
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _buscarResumo() async {
    final token = AuthProvider().token;
    if (token == null) return;
    final resumo = await ApiService.buscarResumo(token);
    if (mounted && resumo != null) setState(() => _resumo = resumo);
  }

  Future<void> _buscarPrevias() async {
    final token = AuthProvider().token;
    if (token == null) return;
    final ultimas = await ApiService.buscarUltimasMensagens(token);
    if (!mounted) return;
    setState(() {
      _previas = {
        for (final entrada in ultimas.entries)
          entrada.key: _textoDaPrevia(entrada.value),
      };
    });
  }

  String _textoDaPrevia(Map<String, dynamic> ultima) {
    final conteudo = (ultima['conteudo'] ?? '').toString();
    final doRingo = ultima['ehIa'] == true;
    final texto = doRingo
        ? ParserRespostaRingo.parsear(conteudo)['english'] ?? ''
        : conteudo;
    final limpo = texto.replaceAll(RegExp(r'\s+'), ' ').trim();
    return doRingo ? limpo : context.t.previaVoce(limpo);
  }

  Future<void> _buscarUltimoRingo() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _ultimoRingoNome = prefs.getString('ultimo_ringo_acessado');
    });
  }

  Future<void> _buscarMissoes() async {
    final token = AuthProvider().token;
    if (token == null) return;
    final missoes = await ApiService.buscarMissoes(token);
    if (mounted) {
      if (missoes != null) {
        setState(() => _missoes = missoes);
      } else {
        setState(() => _erroMissoes = true);
      }
    }
  }

  Future<void> _carregarDados() async {
    final auth = AuthProvider();
    final token = auth.token;
    final nivelAnterior = auth.nivel ?? 1;
    final streakAnterior = auth.streak ?? 0;

    if (token == null) {
      setState(() => _carregando = false);
      return;
    }

    final resultados = await Future.wait([
      ApiService.buscarStreak(token),
      ApiService.buscarXp(token),
    ]);

    final streak = resultados[0] as int;
    final xpInfo = resultados[1] as XpInfo?;
    // O usuário pode ter saído da tela (ou a sessão expirou) enquanto carregava.
    if (!mounted) return;

    const streaksMarcantes = [3, 7, 14, 30];
    if (streaksMarcantes.contains(streak) && streak != streakAnterior) {
      AnalyticsService.streakAtingido(streak);
    }
    if (xpInfo != null) {
      final xpAnterior = auth.xpTotal ?? 0;

      // Dispara o balão se o XP subiu (e não é a primeira carga do app)
      if (xpInfo.xpTotal > xpAnterior && xpAnterior > 0) {
        setState(() {
          _xpGanhadoRecente = xpInfo.xpTotal - xpAnterior;
          _mostrarXp = true;
        });
        Future.delayed(const Duration(seconds: 2), () {
          if (mounted) setState(() => _mostrarXp = false);
        });
      }

      // Lógica de Level Up
      if (xpInfo.nivel > nivelAnterior) {
        AnalyticsService.nivelSubiu(xpInfo.nivel);
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => LevelUpPage(novoNivel: xpInfo.nivel),
          ),
        );
      }

      auth.atualizarXp(
        xpInfo.nivel,
        xpInfo.xpTotal,
        xpInfo.xpDoNivel,
        xpInfo.xpNecessarioProximoNivel,
      );
      auth.atualizarStreak(streak);
      LembreteService.reagendar(streak: streak);
    }

    if (mounted) {
      setState(() {
        _streak = streak;
        _nivel = xpInfo?.nivel ?? auth.nivel ?? 1;
        _xpDoNivel = xpInfo?.xpDoNivel ?? auth.xpDoNivel ?? 0;
        _xpTotal = xpInfo?.xpTotal ?? auth.xpTotal ?? 0;
        _xpNecessario =
            xpInfo?.xpNecessarioProximoNivel ??
            auth.xpNecessarioProximoNivel ??
            500;
        _carregando = false;
      });
    }
  }

  Widget _cartaoResumo() {
    final t = context.t;
    final r = _resumo!;
    int n(String chave) => r[chave] is int ? r[chave] as int : 0;
    final numeros = [
      ('${n('mensagens')}', t.resumoMensagens),
      ('${n('xp')}', t.resumoXp),
      ('${n('diasAtivos')}/7', t.resumoDias),
      ('${n('palavrasConsultadas')}', t.resumoPalavras),
      ('${n('correcoes')}', t.resumoCorrecoes),
    ];
    final erro = r['erroMaisComum'];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.corSuperficie,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Cores.azul.withValues(alpha: 0.25),
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.insights_rounded, color: Cores.azul, size: 22),
              const SizedBox(width: 8),
              Text(
                t.resumoTitulo,
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final (valor, rotulo) in numeros)
                MergeSemantics(
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 88),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: context.corBolha,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      children: [
                        Text(
                          valor,
                          style: GoogleFonts.poppins(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Cores.azul,
                          ),
                        ),
                        Text(
                          rotulo,
                          style: TextStyle(
                            fontSize: 12,
                            color: context.corTextoSuave,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          if (erro is String || n('correcoes') > 0) ...[
            const SizedBox(height: 12),
            Text(
              erro is String
                  ? t.resumoErroComum(
                      t.tipoDeErro(erro),
                      '${n('erroMaisComumVezes')}',
                    )
                  : t.resumoSemErros,
              style: TextStyle(fontSize: 13.5, color: context.corTexto),
            ),
          ],
        ],
      ),
    );
  }

  String _obterSaudacaoProgresso() {
    if (_mensagemFixada == null || _ultimoXpVerificado != _xpTotal) {
      _mensagemFixada = _gerarNovaSaudacao();
      _ultimoXpVerificado = _xpTotal; // Salva o XP atual para não trocar mais
    }
    return _mensagemFixada!;
  }

  String _gerarNovaSaudacao() {
    final random = Random();
    final progresso = _xpNecessario > 0 ? (_xpDoNivel / _xpNecessario) : 0.0;

    if (_streak >= 30) {
      final lendarias = [
        context.t.saudDiasInvicto('$_streak'),
        context.t.saudVoando(context.t.idiomaPraticado),
        context.t.saudLenda,
        context.t.saudDiasFoco('$_streak'),
        context.t.saudOfensivaBrutal,
      ];
      return lendarias[random.nextInt(lendarias.length)];
    }

    if (_streak >= 14) {
      final fortes = [
        context.t.saudDiasRitmo('$_streak'),
        context.t.saudHabito,
        context.t.saudOrgulho,
        context.t.saudDiasSeguidos('$_streak'),
        context.t.saudFirme,
      ];
      return fortes[random.nextInt(fortes.length)];
    }

    if (_streak >= 3) {
      final iniciais = [
        context.t.saudBeloRitmo,
        context.t.saudMotor,
        context.t.saudBoaOfensiva,
        context.t.saudMantenha,
        context.t.saudDiasMandou('$_streak'),
      ];
      return iniciais[random.nextInt(iniciais.length)];
    }

    if (progresso >= 0.8) {
      final quaseLa = [
        context.t.saudQuaseNivel('${_nivel + 1}'),
        context.t.saudNivelChegando,
        context.t.saudFaltaPouco,
        context.t.saudBarraCheia,
        context.t.saudSprint,
      ];
      return quaseLa[random.nextInt(quaseLa.length)];
    }

    if (_xpDoNivel == 0 && _xpTotal == 0) {
      final novato = [context.t.saudBemVindo, context.t.saudVamosComecar];
      return novato[random.nextInt(novato.length)];
    } else if (_xpDoNivel == 0) {
      final preguica = [
        context.t.saudBora,
        context.t.saudSaudade,
        context.t.saudCincoMinutos,
        context.t.saudFluencia,
        context.t.saudPratiqueAgora,
      ];
      return preguica[random.nextInt(preguica.length)];
    }

    final gerais = [
      context.t.saudBeloProgresso,
      context.t.saudContinueAssim,
      context.t.saudRingoOrgulhoso,
      context.t.saudMandandoBem,
      context.t.saudVocabulario,
      context.t.saudYouGotThis,
    ];
    return gerais[random.nextInt(gerais.length)];
  }

  RingoModel? _proximoRingoADesbloquear() {
    final bloqueados = _ringos
        .where((r) => r.nivelNecessario > _nivel)
        .toList();
    if (bloqueados.isEmpty) return null;
    bloqueados.sort((a, b) => a.nivelNecessario.compareTo(b.nivelNecessario));
    return bloqueados.first;
  }

  int _xpParaProximoRingo(RingoModel ringo) {
    int xpTotal = 0;
    for (int n = _nivel; n < ringo.nivelNecessario; n++) {
      xpTotal += _xpNecessarioPorNivel(n);
    }
    return (xpTotal - _xpDoNivel).clamp(0, 999999);
  }

  int _xpNecessarioPorNivel(int nivel) {
    const tabela = {
      1: 200,
      2: 300,
      3: 450,
      4: 550,
      5: 700,
      6: 900,
      7: 1200,
      8: 1600,
      9: 2100,
      10: 2800,
      11: 3700,
      12: 5000,
      13: 6800,
      14: 9000,
      15: 12000,
      16: 16000,
      17: 21000,
      18: 28000,
      19: 37000,
      20: 50000,
    };
    return tabela[nivel] ?? 50000;
  }

  @override
  Widget build(BuildContext context) {
    final nomeCompleto = AuthProvider().nomeUsuario ?? context.t.usuario;

    // Lógica para pegar a primeira palavra e formatar (Ex: "MARLON FRANCO" vira "Marlon")
    final primeiroNome = nomeCompleto.split(' ').first;
    final nomeFormatado = primeiroNome.isNotEmpty
        ? primeiroNome[0].toUpperCase() +
              primeiroNome.substring(1).toLowerCase()
        : context.t.usuario;
    final progresso = _xpNecessario > 0
        ? (_xpDoNivel / _xpNecessario).clamp(0.0, 1.0)
        : 0.0;
    final proximoRingo = _proximoRingoADesbloquear();

    // O botão voltar (ir ao Início / sair do app) fica na MainPage.
    return Scaffold(
      body: Stack(
        children: [
          SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 30),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        // Encolhe um pouco em vez de cortar o nome
                        // ("Bonjour, Tester !" é mais longo que "Olá").
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            context.t.ola(nomeFormatado),
                            style: GoogleFonts.poppins(
                              fontSize: 25,
                              fontWeight: FontWeight.bold,
                            ),
                            maxLines: 1,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Row(
                        children: [
                          // Idioma praticado: toque para trocar.
                          Tooltip(
                            message: context.t.trocarIdioma,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(20),
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const LanguageSelectionPage(),
                                ),
                              ),
                              child: Container(
                                padding: const EdgeInsets.fromLTRB(6, 5, 2, 5),
                                decoration: BoxDecoration(
                                  color: context.corBolha,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: Cores.azul.withValues(alpha: 0.35),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    BandeiraIdioma(
                                      codigo: IdiomaService.aprendizado,
                                      altura: 16,
                                    ),
                                    const Icon(
                                      Icons.expand_more_rounded,
                                      size: 18,
                                      color: Cores.azul,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          Semantics(
                            label: context.t.semanticaSequencia('$_streak'),
                            excludeSemantics: true,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 2,
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.local_fire_department_rounded,
                                    size: 22,
                                    color: Icones.corSequencia,
                                  ),
                                  const SizedBox(width: 4),
                                  _carregando
                                      ? const SizedBox(
                                          width: 14,
                                          height: 14,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Color(0xFFFF6B00),
                                          ),
                                        )
                                      : Text(
                                          '$_streak',
                                          style: GoogleFonts.poppins(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 20,
                                          ),
                                        ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Semantics(
                            button: true,
                            label: context.t.semanticaFotoPerfil,
                            excludeSemantics: true,
                            child: InkWell(
                              onTap: () {
                                AnalyticsService.homePerfilAberto();
                                MainPage.irPara(MainPage.perfil);
                              },
                              child: FotoPerfil(
                                url: AuthProvider().fotoUrl,
                                raio: 22,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: context.corBolha,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  context.t.seuProgresso,
                                  style: TextStyle(
                                    color: Colors.grey,
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  _carregando
                                      ? context.t.carregando
                                      : _obterSaudacaoProgresso(),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              context.t.nivelCurto('$_nivel'),
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 32,
                                color: Cores.azul,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: LinearProgressIndicator(
                            value: progresso,
                            minHeight: 8,
                            backgroundColor: const Color(0xFFD0E4FF),
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              Cores.azul,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '$_xpDoNivel / $_xpNecessario XP',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey[600],
                          ),
                        ),
                        if (!_carregando && proximoRingo != null) ...[
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: context.corSuperficie,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.lock_open_rounded,
                                  size: 15,
                                  color: Cores.azul,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  context.t.faltamXpPara(
                                    '${_xpParaProximoRingo(proximoRingo)}',
                                    context.t.nomeRingo(proximoRingo.nome),
                                  ),
                                  style: GoogleFonts.poppins(
                                    fontSize: 12,
                                    color: Cores.azul,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 15),

                  if (_ultimoRingoNome != null && _ringos.isNotEmpty)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 12),
                        Builder(
                          builder: (context) {
                            final ringoRetomada = _ringos.firstWhere(
                              (r) => r.nome == _ultimoRingoNome,
                              orElse: () => _ringos.first,
                            );

                            return GestureDetector(
                              onTap: () {
                                AnalyticsService.homeRingoAberto(
                                  ringoRetomada.nome,
                                );
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        ChatPage(ringo: ringoRetomada),
                                  ),
                                ).then((_) {
                                  _carregarDados();
                                  _buscarMissoes();
                                  _buscarUltimoRingo();
                                  _buscarPrevias();
                                  _buscarResumo();
                                });
                              },
                              child: Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: context.corBolha,
                                  borderRadius: BorderRadius.circular(12),
                                  border: const Border(
                                    bottom: BorderSide(
                                      color: Cores.azul,
                                      width: 6,
                                    ),
                                    left: BorderSide(
                                      color: Cores.azul,
                                      width: 2,
                                    ),
                                    right: BorderSide(
                                      color: Cores.azul,
                                      width: 2,
                                    ),
                                    top: BorderSide(
                                      color: Cores.azul,
                                      width: 2,
                                    ),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Image.network(
                                      '${ApiService.baseUrl}${ringoRetomada.imagemUrl}',
                                      height: 50,
                                      errorBuilder:
                                          (context, error, stackTrace) =>
                                              const Icon(
                                                Icons.person,
                                                size: 50,
                                                color: Colors.grey,
                                              ),
                                    ),
                                    const SizedBox(width: 16),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            context.t.continuarConversaCom,
                                            style: TextStyle(
                                              fontSize: 13,
                                              color: context.corTextoSuave,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          Text(
                                            context.t.nomeRingo(
                                              ringoRetomada.nome,
                                            ),
                                            style: TextStyle(
                                              fontSize: 18,
                                              fontWeight: FontWeight.bold,
                                              color: context.corTexto,
                                            ),
                                          ),
                                          if (_previas[ringoRetomada.nome] !=
                                              null)
                                            Text(
                                              _previas[ringoRetomada.nome]!,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 13,
                                                color: context.corTextoSuave,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    const Icon(
                                      Icons.arrow_forward_ios_rounded,
                                      color: Cores.azul,
                                      size: 20,
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                        const SizedBox(
                          height: 24,
                        ), // Espaço antes de começar os Ringos em Destaque
                      ],
                    ),
                  Text(
                    context.t.ringoEmDestaque,
                    style: GoogleFonts.poppins(
                      fontSize: 20,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 5),
                  SizedBox(
                    height: 200,
                    width: double.infinity,
                    child: _erroRingos
                        ? Center(
                            child: TextButton.icon(
                              onPressed: () {
                                setState(() => _erroRingos = false);
                                _buscarPersonas();
                              },
                              icon: const Icon(
                                Icons.refresh_rounded,
                                color: Cores.azul,
                              ),
                              label: Text(
                                context.t.tentarNovamente,
                                style: GoogleFonts.poppins(
                                  color: Cores.azul,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          )
                        : SizedBox(
                            height:
                                210, // altura fixa: a lista horizontal não pode crescer
                            child: ListView.builder(
                              padding: const EdgeInsets.only(bottom: 20),
                              scrollDirection: Axis.horizontal,
                              itemCount: _ringos.isEmpty ? 3 : _ringos.length,
                              physics: const BouncingScrollPhysics(),
                              itemBuilder: (context, index) {
                                if (_ringos.isEmpty) {
                                  return _skeletonRingo();
                                }
                                final ringo = _ringos[index];
                                final desbloqueado =
                                    _nivel >= ringo.nivelNecessario;

                                return Semantics(
                                  button: true,
                                  label: context.t.semanticaConversarCom(
                                    context.t.nomeRingo(ringo.nome),
                                  ),
                                  child: GestureDetector(
                                    onTap: desbloqueado
                                        ? () {
                                            AnalyticsService.homeRingoAberto(
                                              ringo.nome,
                                            );
                                            Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder: (_) =>
                                                    ChatPage(ringo: ringo),
                                              ),
                                            ).then((_) {
                                              _carregarDados();
                                              _buscarMissoes();
                                              _buscarUltimoRingo();
                                              _buscarPrevias();
                                              _buscarResumo();
                                            });
                                          }
                                        : () {
                                            AnalyticsService.homeRingoBloqueadoClick(
                                              ringo.nome,
                                            );
                                            _mostrarDialogBloqueado(ringo);
                                          },
                                    child: Container(
                                      margin: const EdgeInsets.only(right: 10),
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border(
                                          bottom: BorderSide(
                                            color: desbloqueado
                                                ? Cores.azul
                                                : Colors.grey.shade400,
                                            width: 6,
                                          ),
                                          left: BorderSide(
                                            color: desbloqueado
                                                ? Cores.azul
                                                : Colors.grey.shade400,
                                            width: 2,
                                          ),
                                          right: BorderSide(
                                            color: desbloqueado
                                                ? Cores.azul
                                                : Colors.grey.shade400,
                                            width: 2,
                                          ),
                                          top: BorderSide(
                                            color: desbloqueado
                                                ? Cores.azul
                                                : Colors.grey.shade400,
                                            width: 2,
                                          ),
                                        ),
                                      ),
                                      padding: const EdgeInsets.only(top: 20),
                                      width: 150,
                                      child: Column(
                                        children: [
                                          Opacity(
                                            opacity: desbloqueado ? 1.0 : 0.4,
                                            child: Image.network(
                                              '${ApiService.baseUrl}${ringo.imagemUrl}',
                                              height: 100,
                                              errorBuilder:
                                                  (
                                                    context,
                                                    error,
                                                    stackTrace,
                                                  ) => const Icon(
                                                    Icons.person,
                                                    size: 60,
                                                    color: Colors.grey,
                                                  ),
                                            ),
                                          ),
                                          const SizedBox(height: 5),
                                          Text(
                                            context.t.nomeRingo(ringo.nome),
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                            ),
                                            textAlign: TextAlign.center,
                                          ),
                                          Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                            ),
                                            child: Text(
                                              !desbloqueado
                                                  ? context.t.nivelCurto(
                                                      '${ringo.nivelNecessario}',
                                                    )
                                                  : _previas[ringo.nome] ??
                                                        context.t.disponivel,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              textAlign: TextAlign.center,
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: !desbloqueado
                                                    ? Colors.grey
                                                    : _previas[ringo.nome] !=
                                                          null
                                                    ? context.corTextoSuave
                                                    : Cores.azul,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                  ),

                  // ── CENAS ──
                  _secaoCenas(),

                  // ── RESUMO DA SEMANA ──
                  if (_resumo != null) ...[
                    _cartaoResumo(),
                    const SizedBox(height: 24),
                  ],

                  // ── MISSÕES ──
                  Text(
                    context.t.missoesDisponiveis,
                    style: GoogleFonts.poppins(
                      fontSize: 20,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (_erroMissoes)
                    _erroInline(
                      mensagem: context.t.erroMissoes,
                      onTentar: () {
                        setState(() => _erroMissoes = false);
                        _buscarMissoes();
                      },
                    )
                  else if (_missoes.isEmpty)
                    Column(children: List.generate(3, (_) => _skeletonMissao()))
                  else
                    ..._missoes.map((missao) => _cartaoMissao(missao)),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
          if (_mostrarXp)
            Positioned(
              bottom: 100,
              left: 0,
              right: 0,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 500),
                builder: (context, value, child) => Opacity(
                  opacity: value,
                  child: Transform.translate(
                    offset: Offset(0, -20 * value),
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Cores.azul,
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [
                            BoxShadow(color: Colors.black26, blurRadius: 10),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.bolt_rounded,
                              size: 18,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              "+$_xpGanhadoRecente XP",
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _erroInline({
    required String mensagem,
    required VoidCallback onTentar,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: Center(
        child: Column(
          children: [
            Text(
              mensagem,
              style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            TextButton.icon(
              onPressed: onTentar,
              icon: const Icon(Icons.refresh_rounded, color: Cores.azul),
              label: Text(
                context.t.tentarNovamente,
                style: GoogleFonts.poppins(
                  color: Cores.azul,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _skeletonRingo() {
    return Container(
      margin: const EdgeInsets.only(right: 10),
      width: 150,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200, width: 2),
      ),
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        children: [
          _shimmerBox(width: 100, height: 100, radius: 8),
          const SizedBox(height: 8),
          _shimmerBox(width: 80, height: 12, radius: 6),
          const SizedBox(height: 6),
          _shimmerBox(width: 60, height: 10, radius: 6),
        ],
      ),
    );
  }

  Widget _shimmerBox({
    required double width,
    required double height,
    required double radius,
  }) {
    return _ShimmerBox(width: width, height: height, radius: radius);
  }

  Widget _skeletonMissao() {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.corSuperficie,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade100, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _shimmerBox(width: 36, height: 36, radius: 8),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _shimmerBox(width: 120, height: 12, radius: 6),
                    const SizedBox(height: 6),
                    _shimmerBox(width: 180, height: 10, radius: 6),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _shimmerBox(width: 60, height: 24, radius: 12),
            ],
          ),
          const SizedBox(height: 12),
          _shimmerBox(width: double.infinity, height: 8, radius: 10),
          const SizedBox(height: 6),
          _shimmerBox(width: 60, height: 10, radius: 6),
        ],
      ),
    );
  }

  void _mostrarDialogBloqueado(RingoModel ringo) {
    final xpFaltando = _xpParaProximoRingo(ringo);
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        icon: const Icon(Icons.lock_rounded, color: Cores.azul),
        title: Text(context.t.ringoBloqueado),
        content: Text(
          context.t.ringoBloqueadoTexto(
            '$xpFaltando',
            context.t.nomeRingo(ringo.nome),
            '${ringo.nivelNecessario}',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.t.ok),
          ),
        ],
      ),
    );
  }

  Widget _cartaoMissao(MissaoModel missao) {
    final borderColor = missao.concluida ? Colors.green : Cores.azul;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: missao.concluida
            ? context.corFundoSucesso
            : context.corSuperficie,
        borderRadius: BorderRadius.circular(12),
        border: Border(
          bottom: BorderSide(color: borderColor, width: 6),
          left: BorderSide(color: borderColor, width: 2),
          right: BorderSide(color: borderColor, width: 2),
          top: BorderSide(color: borderColor, width: 2),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              BlocoIcone(
                Icones.missao(missao.titulo),
                cor: missao.concluida ? Colors.green : Cores.azul,
                tamanho: 40,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.t.nomeMissao(missao.titulo),
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    Text(
                      context.t.descricaoMissao(
                        missao.titulo,
                        missao.descricao,
                      ),
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: Colors.grey,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              missao.concluida
                  ? Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.green,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        context.t.feito,
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    )
                  : Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Cores.azul.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '+${missao.xpRecompensa} XP',
                        style: const TextStyle(
                          color: Cores.azul,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: missao.progresso == 0 ? 0.02 : missao.progresso,
              minHeight: 8,
              backgroundColor: const Color(0xFFEEEEEE),
              valueColor: AlwaysStoppedAnimation<Color>(
                missao.concluida ? Colors.green : Cores.azul,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            missao.concluida
                ? context.t.missaoConcluida
                : '${missao.progressoAtual}/${missao.meta}',
            style: GoogleFonts.poppins(
              fontSize: 11,
              color: missao.concluida ? Colors.green : Colors.grey,
              fontWeight: missao.concluida
                  ? FontWeight.bold
                  : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }
}

class _ShimmerBox extends StatefulWidget {
  final double width;
  final double height;
  final double radius;

  const _ShimmerBox({
    required this.width,
    required this.height,
    required this.radius,
  });

  @override
  State<_ShimmerBox> createState() => _ShimmerBoxState();
}

class _ShimmerBoxState extends State<_ShimmerBox>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
    _animation = Tween<double>(
      begin: 0.3,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return Opacity(
          opacity: _animation.value,
          child: Container(
            width: widget.width,
            height: widget.height,
            decoration: BoxDecoration(
              color: Colors.grey.shade200,
              borderRadius: BorderRadius.circular(widget.radius),
            ),
          ),
        );
      },
    );
  }
}
