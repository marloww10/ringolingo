import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:ringolingo/l10n/l10n.dart';
import 'package:ringolingo/models/ringo_model.dart';
import 'package:ringolingo/pages/chat_page.dart';
import 'package:ringolingo/providers/auth_provider.dart';
import 'package:ringolingo/services/api_service.dart';
import 'package:ringolingo/theme/cores.dart';
import 'package:ringolingo/utils/parser_resposta_ringo.dart';
import 'package:ringolingo/utils/progresso.dart';
import 'package:ringolingo/widgets/botao_ringo.dart';
import 'package:ringolingo/widgets/ringo/ringo_animado.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Aba "Conversa": conversa livre com os Ringos, sobre qualquer assunto.
/// No topo, a última conversa; embaixo, todos os Ringos (os bloqueados
/// mostram o nível que falta).
class ConversaPage extends StatefulWidget {
  const ConversaPage({super.key});

  @override
  State<ConversaPage> createState() => _ConversaPageState();
}

class _ConversaPageState extends State<ConversaPage> {
  List<RingoModel>? _ringos;
  bool _erro = false;
  Map<String, String> _previas = {};
  String? _ultimoRingo;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    final token = AuthProvider().token;
    final resultados = await Future.wait([
      ApiService.buscarPersonas(),
      if (token != null) ApiService.buscarUltimasMensagens(token),
      SharedPreferences.getInstance(),
    ]);
    if (!mounted) return;
    final personas = resultados[0] as List<RingoModel>?;
    final prefs = resultados.last as SharedPreferences;
    setState(() {
      _erro = personas == null;
      _ringos = personas
        ?..sort((a, b) => a.nivelNecessario.compareTo(b.nivelNecessario));
      if (token != null) {
        final ultimas = resultados[1] as Map<String, Map<String, dynamic>>;
        _previas = {
          for (final e in ultimas.entries) e.key: _textoDaPrevia(e.value),
        };
      }
      _ultimoRingo = prefs.getString('ultimo_ringo_acessado');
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

  bool _desbloqueado(RingoModel r) =>
      (AuthProvider().nivel ?? 1) >= r.nivelNecessario;

  Future<void> _abrir(RingoModel ringo) async {
    if (!_desbloqueado(ringo)) {
      _mostrarBloqueado(ringo);
      return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ChatPage(ringo: ringo)),
    );
    _carregar();
  }

  void _mostrarBloqueado(RingoModel ringo) {
    final auth = AuthProvider();
    final faltam = xpAteNivel(
      nivelAtual: auth.nivel ?? 1,
      xpDoNivel: auth.xpDoNivel ?? 0,
      nivelAlvo: ringo.nivelNecessario,
    );
    showDialog(
      context: context,
      builder: (contexto) => AlertDialog(
        icon: const Icon(Icons.lock_rounded, color: Cores.azul),
        title: Text(context.t.ringoBloqueado),
        content: Text(
          context.t.ringoBloqueadoTexto(
            '$faltam',
            context.t.nomeRingo(ringo.nome),
            '${ringo.nivelNecessario}',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(contexto),
            child: Text(context.t.ok),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final ringos = _ringos;
    final ultimo = ringos?.where((r) => r.nome == _ultimoRingo).firstOrNull;
    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _carregar,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 110),
            children: [
              Text(
                t.conversaLivre,
                style: GoogleFonts.poppins(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                t.conversaLivreDescricao,
                style: TextStyle(fontSize: 14, color: context.corTextoSuave),
              ),
              const SizedBox(height: 18),
              if (_erro && ringos == null)
                Center(
                  child: TextButton.icon(
                    onPressed: () {
                      setState(() => _erro = false);
                      _carregar();
                    },
                    icon: const Icon(Icons.refresh_rounded),
                    label: Text(t.tentarNovamente),
                  ),
                )
              else if (ringos == null)
                const Padding(
                  padding: EdgeInsets.all(40),
                  child: Center(child: CircularProgressIndicator()),
                )
              else ...[
                if (ultimo != null && _desbloqueado(ultimo)) ...[
                  _Continuar(
                    ringo: ultimo,
                    previa: _previas[ultimo.nome],
                    aoTocar: () => _abrir(ultimo),
                  ),
                  const SizedBox(height: 18),
                ],
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 0.82,
                  children: [
                    for (final r in ringos)
                      _CartaoRingo(
                        ringo: r,
                        desbloqueado: _desbloqueado(r),
                        previa: _previas[r.nome],
                        aoTocar: () => _abrir(r),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A última conversa, em destaque, com o Ringo acenando.
class _Continuar extends StatelessWidget {
  final RingoModel ringo;
  final String? previa;
  final VoidCallback aoTocar;
  const _Continuar({required this.ringo, this.previa, required this.aoTocar});

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return ToqueComEscala(
      onTap: aoTocar,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Cores.azul.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Cores.azul, width: 2),
        ),
        child: Row(
          children: [
            RingoAnimado(persona: ringo.nome, tamanho: 64),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t.continuarConversaCom,
                    style: TextStyle(
                      fontSize: 12,
                      color: context.corTextoSuave,
                    ),
                  ),
                  Text(
                    t.nomeRingo(ringo.nome),
                    style: GoogleFonts.poppins(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (previa != null)
                    Text(
                      previa!,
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
            const Icon(Icons.chevron_right_rounded, color: Cores.azul),
          ],
        ),
      ),
    );
  }
}

class _CartaoRingo extends StatelessWidget {
  final RingoModel ringo;
  final bool desbloqueado;
  final String? previa;
  final VoidCallback aoTocar;
  const _CartaoRingo({
    required this.ringo,
    required this.desbloqueado,
    this.previa,
    required this.aoTocar,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final cor = desbloqueado ? Cores.azul : Colors.grey.shade400;
    return Semantics(
      button: true,
      label: t.semanticaConversarCom(t.nomeRingo(ringo.nome)),
      excludeSemantics: true,
      child: ToqueComEscala(
        onTap: aoTocar,
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 14, 10, 10),
          decoration: BoxDecoration(
            color: context.corSuperficie,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: cor, width: 2),
          ),
          child: Column(
            children: [
              Expanded(
                child: Opacity(
                  opacity: desbloqueado ? 1 : 0.4,
                  child: RingoAnimado(
                    persona: ringo.nome,
                    tamanho: 96,
                    animar: desbloqueado,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                t.nomeRingo(ringo.nome),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              Text(
                desbloqueado
                    ? (previa ?? t.disponivel)
                    : t.nivelCurto('${ringo.nivelNecessario}'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  color: desbloqueado ? context.corTextoSuave : Colors.grey,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
