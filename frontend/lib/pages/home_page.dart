import 'package:flutter/material.dart';
import 'package:ringolingo/widgets/anel_progresso.dart';
import 'package:ringolingo/widgets/botao_ringo.dart';
import 'package:ringolingo/widgets/elo.dart';
import 'package:ringolingo/widgets/trilha_cenas.dart';
import 'package:ringolingo/pages/corrente_page.dart';
import 'package:ringolingo/utils/progresso.dart';
import 'package:ringolingo/models/sequencia_model.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:ringolingo/models/cena_model.dart';
import 'package:ringolingo/models/missao_model.dart';
import 'package:ringolingo/models/ringo_model.dart';
import 'package:ringolingo/pages/chat_page.dart';
import 'package:ringolingo/pages/level_up_page.dart';
import 'package:ringolingo/pages/main_page.dart';
import 'package:ringolingo/providers/auth_provider.dart';
import 'package:ringolingo/services/api_service.dart';
import 'package:ringolingo/theme/cores.dart';
import 'package:ringolingo/widgets/icones.dart';
import 'package:ringolingo/services/lembrete_service.dart';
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
  bool _mostrarXp = false;
  int _xpGanhadoRecente = 0;

  List<MissaoModel> _missoes = [];
  List<RingoModel> _ringos = [];

  /// Cenas (null enquanto carrega); [_erroCenas] se não deu para buscar.
  List<CenaModel>? _cenas;
  bool _erroCenas = false;

  /// A corrente (sequência de dias e meta diária). null enquanto carrega.
  SequenciaModel? _sequencia;

  @override
  void initState() {
    super.initState();
    _carregarTudo();
  }

  Future<void> _carregarTudo() async {
    setState(() {
      _carregando = true;
      _erroMissoes = false;
    });
    await Future.wait([
      _carregarDados(),
      _buscarPersonas(),
      _buscarMissoes(),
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
      }
    }
  }

  Future<void> _sincronizarIdiomas() async {
    final mudou = await IdiomaService.sincronizarComServidor();
    // O idioma praticado mudou: atualiza a bandeira do topo.
    if (mudou && mounted) setState(() {});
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
  }

  /// A trilha de cenas (ou o esqueleto enquanto carrega, ou o erro).
  Widget _secaoTrilha() {
    final cenas = _cenas;
    if (_erroCenas && cenas == null) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 24),
        child: _erroInline(
          mensagem: context.t.erroCenas,
          onTentar: () {
            setState(() => _erroCenas = false);
            _buscarCenas();
          },
        ),
      );
    }
    if (cenas == null) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 24),
        child: _shimmerBox(width: double.infinity, height: 180, radius: 16),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: TrilhaCenas(
        cenas: cenas,
        aoAbrir: _abrirCena,
        sequencia: _sequencia,
      ),
    );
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

    if (token == null) {
      setState(() => _carregando = false);
      return;
    }

    final resultados = await Future.wait([
      ApiService.buscarSequencia(token),
      ApiService.buscarXp(token),
    ]);

    final sequencia = resultados[0] as SequenciaModel?;
    final xpInfo = resultados[1] as XpInfo?;
    // Servidor antigo (sem a chama nova): usa a contagem antiga.
    final streak = sequencia?.atual ?? await ApiService.buscarStreak(token);
    // O usuário pode ter saído da tela (ou a sessão expirou) enquanto carregava.
    if (!mounted) return;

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
        if (sequencia != null) _sequencia = sequencia;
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

  RingoModel? _proximoRingoADesbloquear() {
    final bloqueados = _ringos
        .where((r) => r.nivelNecessario > _nivel)
        .toList();
    if (bloqueados.isEmpty) return null;
    bloqueados.sort((a, b) => a.nivelNecessario.compareTo(b.nivelNecessario));
    return bloqueados.first;
  }

  /// "Nv. 3 · Garçom em 120 XP" (ou o XP total, sem Ringo a liberar).
  String _subtituloNivel(RingoModel? proximo) {
    if (proximo == null) {
      return context.t.topoNivel('$_nivel', '$_xpTotal');
    }
    final faltam = xpAteNivel(
      nivelAtual: _nivel,
      xpDoNivel: _xpDoNivel,
      nivelAlvo: proximo.nivelNecessario,
    );
    return context.t.topoNivelFaltam(
      '$_nivel',
      context.t.nomeRingo(proximo.nome),
      '$faltam',
    );
  }

  /// Abre a tela da corrente; na volta, a meta pode ter mudado.
  Future<void> _abrirCorrente() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => CorrentePage(inicial: _sequencia)),
    );
    if (mounted) _carregarDados();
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
              padding: EdgeInsets.fromLTRB(
                20,
                MediaQuery.paddingOf(context).top + 16,
                20,
                110,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Topo(
                    nome: nomeFormatado,
                    streak: _streak,
                    carregando: _carregando,
                    progressoNivel: progresso,
                    subtitulo: _subtituloNivel(proximoRingo),
                    aoAbrirCorrente: _abrirCorrente,
                  ),
                  const SizedBox(height: 22),

                  // ── TRILHA DE CENAS (a cena do dia fica no anel da meta) ──
                  _secaoTrilha(),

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
    final xpFaltando = xpAteNivel(
      nivelAtual: _nivel,
      xpDoNivel: _xpDoNivel,
      nivelAlvo: ringo.nivelNecessario,
    );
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
        border: Border.all(color: borderColor, width: 2),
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

/// Topo da home, enxuto: saudação com o nível embaixo, o idioma praticado,
/// o elo da corrente (abre a tela da corrente) e a foto com o anel do nível.
class _Topo extends StatelessWidget {
  final String nome;
  final int streak;
  final bool carregando;
  final double progressoNivel;
  final String subtitulo;
  final VoidCallback aoAbrirCorrente;

  const _Topo({
    required this.nome,
    required this.streak,
    required this.carregando,
    required this.progressoNivel,
    required this.subtitulo,
    required this.aoAbrirCorrente,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final material = MaterialElo.para(streak);
    final linha = Row(
      children: [
        // Encolhe um pouco em vez de cortar o nome
        // ("Bonjour, Tester !" é mais longo que "Olá").
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              t.ola(nome),
              maxLines: 1,
              style: GoogleFonts.poppins(
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        // Idioma praticado: toque para trocar.
        Tooltip(
          message: t.trocarIdioma,
          child: ToqueComEscala(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const LanguageSelectionPage()),
            ),
            child: _Chip(
              borda: Cores.azul.withValues(alpha: 0.35),
              child: BandeiraIdioma(
                codigo: IdiomaService.aprendizado,
                altura: 16,
              ),
            ),
          ),
        ),
        const SizedBox(width: 6),
        // A corrente: o elo e os dias. Toque para ver a corrente.
        Semantics(
          button: true,
          label: t.semanticaAbrirCorrente('$streak'),
          excludeSemantics: true,
          child: ToqueComEscala(
            onTap: aoAbrirCorrente,
            child: _Chip(
              borda: streak > 0
                  ? material.cor.withValues(alpha: 0.55)
                  : Colors.grey.withValues(alpha: 0.35),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Elo(material: material, tamanho: 22),
                  const SizedBox(width: 3),
                  carregando
                      ? const SizedBox(
                          width: 12,
                          height: 12,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(
                          '$streak',
                          style: GoogleFonts.poppins(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                            height: 1.1,
                            color: streak > 0
                                ? material.cor
                                : context.corTextoSuave,
                          ),
                        ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        // Foto com o anel do nível: enche conforme o XP do nível.
        Semantics(
          button: true,
          label: t.semanticaFotoPerfil,
          excludeSemantics: true,
          child: ToqueComEscala(
            onTap: () => MainPage.irPara(MainPage.perfil),
            child: AnelProgresso(
              valor: progressoNivel,
              cor: Cores.azul,
              fundo: Cores.azul.withValues(alpha: 0.15),
              espessura: 3.5,
              folga: 2,
              child: FotoPerfil(url: AuthProvider().fotoUrl, raio: 19),
            ),
          ),
        ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        linha,
        AnimatedOpacity(
          opacity: carregando ? 0 : 1,
          duration: const Duration(milliseconds: 250),
          child: Text(
            subtitulo,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: context.corTextoSuave,
            ),
          ),
        ),
      ],
    );
  }
}

/// Pílula do topo (idioma e corrente), com contorno de anel.
class _Chip extends StatelessWidget {
  final Widget child;
  final Color borda;
  const _Chip({required this.child, required this.borda});

  @override
  Widget build(BuildContext context) => Container(
    height: 36,
    padding: const EdgeInsets.symmetric(horizontal: 9),
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: context.corSuperficie,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: borda, width: 2),
    ),
    child: child,
  );
}
