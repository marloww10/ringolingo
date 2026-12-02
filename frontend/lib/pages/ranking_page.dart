import 'package:flutter/material.dart';
import 'package:ringolingo/widgets/botao_ringo.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:ringolingo/providers/auth_provider.dart';
import 'package:ringolingo/services/api_service.dart';
import 'package:ringolingo/theme/cores.dart';
import 'package:ringolingo/l10n/l10n.dart';

class RankingItemDto {
  final int posicao;
  final int usuarioId;
  final String nome;
  final String? fotoUrl;
  final int xpTotal;
  final int nivel;

  RankingItemDto({
    required this.posicao,
    required this.usuarioId,
    required this.nome,
    this.fotoUrl,
    required this.xpTotal,
    required this.nivel,
  });

  factory RankingItemDto.fromJson(Map<String, dynamic> json) {
    return RankingItemDto(
      posicao: json['posicao'] ?? 0,
      usuarioId: json['usuarioId'] ?? 0,
      nome: json['nome'] ?? '',
      fotoUrl: json['fotoUrl'],
      xpTotal: json['xpTotal'] ?? 0,
      nivel: json['nivel'] ?? 1,
    );
  }
}

class RankingDto {
  final List<RankingItemDto> top3;
  final RankingItemDto? usuarioAtual;

  /// Ranking completo (só no modo amigos).
  final List<RankingItemDto> lista;

  RankingDto({required this.top3, this.usuarioAtual, this.lista = const []});

  factory RankingDto.fromJson(Map<String, dynamic> json) {
    final listTop3 = (json['top3'] as List? ?? [])
        .map((e) => RankingItemDto.fromJson(e))
        .toList();

    return RankingDto(
      top3: listTop3,
      usuarioAtual: json['usuarioAtual'] != null
          ? RankingItemDto.fromJson(json['usuarioAtual'])
          : null,
      lista: (json['lista'] as List? ?? [])
          .map((e) => RankingItemDto.fromJson(e))
          .toList(),
    );
  }
}

class RankingPage extends StatefulWidget {
  const RankingPage({super.key});

  @override
  State<RankingPage> createState() => _RankingPageState();
}

class _RankingPageState extends State<RankingPage> {
  int _tabIndex = 0;
  // Valores enviados à API; o texto exibido vem das traduções.
  final List<String> _tabs = ['semanal', 'mensal', 'geral'];

  List<RankingItemDto> _outros = [];

  // Ranking entre amigos.
  bool _soAmigos = false;
  String? _meuCodigo;
  RankingDto? _dadosApi;
  bool _carregando = true;
  bool _erro = false;

  @override
  void initState() {
    super.initState();
    _carregarRankingReal();
  }

  // Ao trocar de aba rápido, a resposta da aba anterior pode chegar depois
  // e sobrescrever a certa. Cada requisição recebe um número; só a mais
  // recente é aplicada.
  int _requisicaoAtual = 0;

  Future<void> _carregarRankingReal() async {
    final requisicao = ++_requisicaoAtual;
    setState(() {
      _carregando = true;
      _erro = false;
    });

    final token = AuthProvider().token ?? '';
    final tipo = _tabs[_tabIndex].toLowerCase();
    final dados = await ApiService.buscarRanking(token, tipo, soAmigos: _soAmigos);
    if (!mounted || requisicao != _requisicaoAtual) return;

    RankingDto? ranking;
    try {
      ranking = dados == null ? null : RankingDto.fromJson(dados);
    } catch (e) {
      debugPrint('[ranking] resposta inesperada: $e');
    }

    if (ranking == null) {
      setState(() {
        _erro = true;
        _carregando = false;
      });
      return;
    }

    // No ranking geral o backend devolve só o top 3 e a sua posição; entre
    // amigos vem a lista completa (mostrada inteira abaixo do pódio).
    setState(() {
      _dadosApi = ranking;
      _outros = _soAmigos ? ranking!.lista : [];
      _carregando = false;
    });
  }

  void _trocarEscopo(bool amigos) {
    if (_soAmigos == amigos) return;
    setState(() => _soAmigos = amigos);
    _carregarRankingReal();
  }

  Future<void> _adicionarAmigo() async {
    final token = AuthProvider().token;
    if (token == null) return;
    _meuCodigo ??= (await ApiService.buscarAmigos(token))?['codigo']?.toString();
    if (!mounted) return;

    final t = context.t;
    final controller = TextEditingController();
    String? erro;
    var enviando = false;

    final adicionou = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setStateDialog) => AlertDialog(
          title: Text(t.adicionarAmigo),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_meuCodigo != null) ...[
                Text(t.seuCodigo, style: const TextStyle(fontWeight: FontWeight.w600)),
                Row(
                  children: [
                    Expanded(
                      child: SelectableText(
                        _meuCodigo!,
                        style: GoogleFonts.poppins(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Cores.azul,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: t.copiar,
                      icon: const Icon(Icons.copy_rounded),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: _meuCodigo!));
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(t.codigoCopiado)),
                        );
                      },
                    ),
                  ],
                ),
                Text(
                  t.seuCodigoDescricao,
                  style: TextStyle(fontSize: 12, color: dialogContext.corTextoSuave),
                ),
                const SizedBox(height: 16),
              ],
              TextField(
                controller: controller,
                textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(labelText: t.codigoDoAmigo, errorText: erro),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(t.cancelar),
            ),
            FilledButton(
              onPressed: enviando
                  ? null
                  : () async {
                      setStateDialog(() => enviando = true);
                      final falha = await ApiService.adicionarAmigo(
                        token,
                        controller.text.trim(),
                      );
                      if (!dialogContext.mounted) return;
                      if (falha == null) {
                        Navigator.pop(dialogContext, true);
                      } else {
                        setStateDialog(() {
                          erro = falha;
                          enviando = false;
                        });
                      }
                    },
              child: Text(t.adicionar),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    if (adicionou == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t.amigoAdicionado)));
      _carregarRankingReal();
    }
  }

  Future<void> _removerAmigo(RankingItemDto amigo) async {
    final token = AuthProvider().token;
    if (token == null) return;
    final t = context.t;
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(t.removerAmigo),
        content: Text(t.removerAmigoTexto(amigo.nome)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(t.cancelar),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
            child: Text(t.remover),
          ),
        ],
      ),
    );
    if (confirmar != true) return;
    await ApiService.removerAmigo(token, amigo.usuarioId);
    if (mounted) _carregarRankingReal();
  }

  Widget _chipEscopo(String texto, IconData icone, bool amigos) {
    final selecionado = _soAmigos == amigos;
    return Semantics(
      button: true,
      selected: selecionado,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => _trocarEscopo(amigos),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: selecionado ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withValues(alpha: 0.6)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icone, size: 16, color: selecionado ? Cores.azul : Colors.white),
              const SizedBox(width: 6),
              Text(
                texto,
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: selecionado ? Cores.azul : Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ranking = _dadosApi;
    final top3 = ranking?.top3 ?? [];
    final usuarioAtual = ranking?.usuarioAtual;

    final podiumOrder = <RankingItemDto?>[];
    if (top3.length >= 2) podiumOrder.add(top3[1]);
    if (top3.isNotEmpty) podiumOrder.add(top3[0]);
    if (top3.length >= 3) podiumOrder.add(top3[2]);

    return Scaffold(
      backgroundColor: context.corFundo,
      body: _carregando
          ? const Center(
              child: CircularProgressIndicator(color: Cores.azul),
            )
          : _erro
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    context.t.erroRanking,
                    style: TextStyle(color: Colors.grey),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _carregarRankingReal,
                    child: Text(context.t.tentarNovamente),
                  ),
                ],
              ),
            )
          : CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Container(
                    decoration: const BoxDecoration(
                      color: Cores.azul,
                      borderRadius: BorderRadius.only(
                        bottomLeft: Radius.circular(32),
                        bottomRight: Radius.circular(32),
                      ),
                    ),
                    padding: EdgeInsets.only(
                      top: MediaQuery.of(context).padding.top + 12,
                      left: 20,
                      right: 20,
                      bottom: 24,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.emoji_events_rounded,
                              color: Colors.white,
                              size: 26,
                            ),
                            const SizedBox(width: 10),
                            Text(
                              context.t.abaRanking,
                              style: GoogleFonts.poppins(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          context.t.rankingSubtitulo,
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            color: Colors.white.withOpacity(0.8),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: List.generate(_tabs.length, (i) {
                              final selected = i == _tabIndex;
                              return Expanded(
                                child: ToqueComEscala(
                                  onTap: () {
                                    if (_tabIndex != i) {
                                      setState(() => _tabIndex = i);
                                      _carregarRankingReal();
                                    }
                                  },
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 200),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: selected
                                          ? Colors.white
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(9),
                                    ),
                                    child: Text(
                                      [
                                        context.t.rankingSemanal,
                                        context.t.rankingMensal,
                                        context.t.rankingGeral,
                                      ][i],
                                      textAlign: TextAlign.center,
                                      style: GoogleFonts.poppins(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: selected
                                            ? Cores.azul
                                            : Colors.white.withOpacity(0.75),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            _chipEscopo(
                              context.t.rankingTodos,
                              Icons.public_rounded,
                              false,
                            ),
                            const SizedBox(width: 8),
                            _chipEscopo(
                              context.t.rankingAmigos,
                              Icons.group_rounded,
                              true,
                            ),
                            const Spacer(),
                            if (_soAmigos)
                              IconButton(
                                tooltip: context.t.adicionarAmigo,
                                onPressed: _adicionarAmigo,
                                icon: const Icon(
                                  Icons.person_add_alt_1_rounded,
                                  color: Colors.white,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                // Sem amigos ainda: convite para adicionar.
                if (_soAmigos && (ranking?.lista.length ?? 0) <= 1)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: context.corBolha,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          children: [
                            Text(context.t.semAmigos, textAlign: TextAlign.center),
                            const SizedBox(height: 10),
                            FilledButton.icon(
                              onPressed: _adicionarAmigo,
                              icon: const Icon(Icons.person_add_alt_1_rounded),
                              label: Text(context.t.adicionarAmigo),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: podiumOrder.asMap().entries.map((entry) {
                        final item = entry.value;
                        if (item == null) return const SizedBox.shrink();

                        final isFirst = item.posicao == 1;
                        final isSecond = item.posicao == 2;

                        final avatarSize = isFirst ? 68.0 : 54.0;
                        final standHeight = isFirst
                            ? 70.0
                            : isSecond
                            ? 54.0
                            : 42.0;
                        final standColor = isFirst
                            ? Cores.azul
                            : isSecond
                            ? const Color(0xFF7CB9FF)
                            : const Color(0xFFA8D4FF);
                        final medalColor = isFirst
                            ? const Color(0xFFFFD700)
                            : isSecond
                            ? const Color(0xFFC0C8D0)
                            : const Color(0xFFCD7F32);
                        final medalTextColor = isFirst
                            ? const Color(0xFF7A5A00)
                            : isSecond
                            ? const Color(0xFF445566)
                            : const Color(0xFF5C3510);

                        return Expanded(
                          child: Column(
                            children: [
                              if (isFirst)
                                const Icon(Icons.workspace_premium_rounded, size: 22, color: Color(0xFFE6A700))
                              else
                                const SizedBox(height: 22),

                              const SizedBox(height: 4),

                              Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  _buildAvatar(item.nome, avatarSize),
                                  Positioned(
                                    bottom: -4,
                                    right: -4,
                                    child: Container(
                                      width: 22,
                                      height: 22,
                                      decoration: BoxDecoration(
                                        color: medalColor,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: Colors.white,
                                          width: 2,
                                        ),
                                      ),
                                      child: Center(
                                        child: Text(
                                          '${item.posicao}',
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                            color: medalTextColor,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),

                              const SizedBox(height: 8),

                              Text(
                                item.nome.split(' ').first,
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: context.corTextoForte,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),

                              Text(
                                '${_formatXp(item.xpTotal)} XP',
                                style: GoogleFonts.poppins(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: Cores.azul,
                                ),
                              ),

                              const SizedBox(height: 6),

                              Container(
                                height: standHeight,
                                decoration: BoxDecoration(
                                  color: standColor,
                                  borderRadius: const BorderRadius.only(
                                    topLeft: Radius.circular(10),
                                    topRight: Radius.circular(10),
                                  ),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  '${item.posicao}',
                                  style: const TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),

                if (_outros.isNotEmpty) ...[
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                    sliver: SliverToBoxAdapter(
                      child: Text(
                        _soAmigos
                            ? context.t.rankingAmigos.toUpperCase()
                            : context.t.classificacaoGeral,
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey.shade500,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate((context, index) {
                        final item = _outros[index];
                        final ehUsuarioLogado =
                            item.usuarioId == AuthProvider().id;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          // Entre amigos: segurar no card remove o amigo.
                          child: GestureDetector(
                            onLongPress: _soAmigos && !ehUsuarioLogado
                                ? () => _removerAmigo(item)
                                : null,
                            child: _buildRankCard(item, isMe: ehUsuarioLogado),
                          ),
                        );
                      }, childCount: _outros.length),
                    ),
                  ),
                ],

                if (usuarioAtual != null &&
                    usuarioAtual.posicao > _outros.length + 3)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 4,
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: context.corFundo,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '• • •',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            color: Colors.grey.shade400,
                            letterSpacing: 4,
                          ),
                        ),
                      ),
                    ),
                  ),

                if (usuarioAtual != null && !_soAmigos)
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                    sliver: SliverToBoxAdapter(
                      child: _buildRankCard(usuarioAtual, isMe: true),
                    ),
                  ),

                const SliverToBoxAdapter(child: SizedBox(height: 32)),
              ],
            ),
    );
  }

  Widget _buildAvatar(String nome, double size) {
    final initials = _getInitials(nome);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Cores.azul, Color(0xFF2980E8)],
        ),
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 3),
      ),
      alignment: Alignment.center,
      child: Text(
        initials,
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
          fontSize: size * 0.28,
        ),
      ),
    );
  }

  Widget _buildRankCard(RankingItemDto item, {required bool isMe}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: isMe ? context.corBolha : context.corSuperficie,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isMe ? Cores.azul : const Color(0xFFE8F0FE),
          width: 1.5,
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 28,
            child: Text(
              '${item.posicao}',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: Cores.azul,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Container(
            width: 42,
            height: 42,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Cores.azul, Color(0xFF2980E8)],
              ),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              _getInitials(item.nome),
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 14,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        item.nome,
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: context.corTextoForte,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (isMe) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Cores.azul,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          context.t.voceTag,
                          style: GoogleFonts.poppins(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                Text(
                  context.t.nivelN('${item.nivel}'),
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: Colors.grey.shade500,
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                _formatXp(item.xpTotal),
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Cores.azul,
                ),
              ),
              Text(
                'XP',
                style: GoogleFonts.poppins(
                  fontSize: 11,
                  color: Colors.grey.shade400,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _getInitials(String nome) {
    final partes = nome.trim().split(' ');
    if (partes.length >= 2 && partes[0].isNotEmpty && partes[1].isNotEmpty) {
      return '${partes[0][0]}${partes[1][0]}'.toUpperCase();
    }
    return nome.substring(0, nome.length >= 2 ? 2 : 1).toUpperCase();
  }

  String _formatXp(int xp) {
    if (xp >= 1000) {
      final k = xp / 1000;
      return k == k.truncateToDouble()
          ? '${k.toInt()}k'
          : '${k.toStringAsFixed(1)}k';
    }
    return xp.toString();
  }
}