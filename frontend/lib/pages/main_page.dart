import 'package:flutter/material.dart';
import 'package:ringolingo/services/vibracao.dart';
import 'package:flutter/services.dart';
import 'package:ringolingo/pages/conquista_page.dart';
import 'package:ringolingo/pages/home_page.dart';
import 'package:ringolingo/pages/perfil_page.dart';
import 'package:ringolingo/pages/ranking_page.dart';
import 'package:ringolingo/l10n/l10n.dart';
import 'package:ringolingo/theme/cores.dart';

/// Tela principal depois do login: barra de navegação com 4 abas.
/// O chat abre por cima (tela cheia), fora da barra.
class MainPage extends StatefulWidget {
  const MainPage({super.key});

  static const inicio = 0;
  static const ranking = 1;
  static const conquistas = 2;
  static const perfil = 3;

  /// Aba atual. Qualquer tela pode trocar, ex.: `MainPage.irPara(MainPage.ranking)`.
  static final aba = ValueNotifier<int>(inicio);

  static void irPara(int indice) => aba.value = indice;

  @override
  State<MainPage> createState() => _MainPageState();
}

class _MainPageState extends State<MainPage> {
  // Ranking, Conquistas e Perfil são recriados ao entrar na aba, para
  // mostrar dados atualizados (XP e conquistas mudam depois de conversar).
  final _versoes = [0, 0, 0, 0];
  int _abaAnterior = MainPage.aba.value;

  @override
  void initState() {
    super.initState();
    MainPage.aba.addListener(_aoTrocarAba);
  }

  @override
  void dispose() {
    MainPage.aba.removeListener(_aoTrocarAba);
    super.dispose();
  }

  void _aoTrocarAba() {
    final nova = MainPage.aba.value;
    if (nova == _abaAnterior) return;
    setState(() {
      if (nova != MainPage.inicio) _versoes[nova]++;
      _abaAnterior = nova;
    });
  }

  Future<void> _confirmarSaida() async {
    final sair = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.t.sairDoApp),
        content: Text(context.t.desejaSairDoApp),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(context.t.nao),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
            child: Text(
              context.t.simSair,
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
    if (sair == true) SystemNavigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final aba = MainPage.aba.value;
    return PopScope(
      canPop: false,
      // Voltar: primeiro para o Início; no Início, pergunta se quer sair.
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (aba != MainPage.inicio) {
          MainPage.irPara(MainPage.inicio);
        } else {
          _confirmarSaida();
        }
      },
      child: Scaffold(
        body: IndexedStack(
          index: aba,
          children: [
            // Sem `const`: recria ao voltar para o Início, então a foto e o
            // XP do cabeçalho refletem o que mudou nas outras abas.
            HomePage(),
            KeyedSubtree(
              key: ValueKey('ranking${_versoes[1]}'),
              child: const RankingPage(),
            ),
            KeyedSubtree(
              key: ValueKey('conquistas${_versoes[2]}'),
              child: ConquistasPage(),
            ),
            KeyedSubtree(
              key: ValueKey('perfil${_versoes[3]}'),
              child: const PerfilPage(),
            ),
          ],
        ),
        bottomNavigationBar: _BarraNavegacao(
          selecionada: aba,
          aoTocar: MainPage.irPara,
          itens: [
            _ItemBarra(
              Icons.home_outlined,
              Icons.home_rounded,
              context.t.abaInicio,
            ),
            _ItemBarra(
              Icons.leaderboard_outlined,
              Icons.leaderboard_rounded,
              context.t.abaRanking,
            ),
            _ItemBarra(
              Icons.emoji_events_outlined,
              Icons.emoji_events_rounded,
              context.t.abaConquistas,
            ),
            _ItemBarra(
              Icons.person_outline_rounded,
              Icons.person_rounded,
              context.t.abaPerfil,
            ),
          ],
        ),
      ),
    );
  }
}

class _ItemBarra {
  final IconData icone;
  final IconData iconeSelecionado;
  final String rotulo;

  const _ItemBarra(this.icone, this.iconeSelecionado, this.rotulo);
}

/// Barra de navegação flutuante, com a aba atual destacada numa "pílula" azul.
class _BarraNavegacao extends StatelessWidget {
  final int selecionada;
  final ValueChanged<int> aoTocar;
  final List<_ItemBarra> itens;

  const _BarraNavegacao({
    required this.selecionada,
    required this.aoTocar,
    required this.itens,
  });

  @override
  Widget build(BuildContext context) {
    final escuro = context.temaEscuro;
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(14, 0, 14, 10),
      child: Container(
        height: 70,
        decoration: BoxDecoration(
          color: context.corSuperficie,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(
            color: escuro
                ? Colors.white.withValues(alpha: 0.08)
                : Cores.azul.withValues(alpha: 0.10),
          ),
          boxShadow: [
            BoxShadow(
              color: escuro
                  ? Colors.black.withValues(alpha: 0.35)
                  : Cores.azul.withValues(alpha: 0.16),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          children: [
            for (var i = 0; i < itens.length; i++)
              Expanded(
                child: _BotaoBarra(
                  item: itens[i],
                  selecionado: i == selecionada,
                  aoTocar: () {
                    if (i != selecionada) Vibracao.selecao();
                    aoTocar(i);
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _BotaoBarra extends StatelessWidget {
  final _ItemBarra item;
  final bool selecionado;
  final VoidCallback aoTocar;

  const _BotaoBarra({
    required this.item,
    required this.selecionado,
    required this.aoTocar,
  });

  @override
  Widget build(BuildContext context) {
    const duracao = Duration(milliseconds: 260);
    final corInativa = context.corTextoSuave;

    return Semantics(
      button: true,
      selected: selecionado,
      label: item.rotulo,
      child: InkResponse(
        onTap: aoTocar,
        radius: 36,
        highlightShape: BoxShape.rectangle,
        borderRadius: BorderRadius.circular(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: duracao,
              curve: Curves.easeOutCubic,
              padding: EdgeInsets.symmetric(
                horizontal: selecionado ? 18 : 10,
                vertical: 5,
              ),
              decoration: BoxDecoration(
                color: selecionado ? Cores.azul : Colors.transparent,
                borderRadius: BorderRadius.circular(16),
                boxShadow: selecionado
                    ? [
                        BoxShadow(
                          color: Cores.azul.withValues(alpha: 0.35),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ]
                    : const [],
              ),
              child: AnimatedSwitcher(
                duration: duracao,
                transitionBuilder: (filho, animacao) =>
                    ScaleTransition(scale: animacao, child: filho),
                child: Icon(
                  selecionado ? item.iconeSelecionado : item.icone,
                  key: ValueKey(selecionado),
                  size: 24,
                  color: selecionado ? Colors.white : corInativa,
                ),
              ),
            ),
            const SizedBox(height: 4),
            AnimatedDefaultTextStyle(
              duration: duracao,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: selecionado ? FontWeight.w700 : FontWeight.w500,
                color: selecionado ? Cores.azul : corInativa,
              ),
              child: Text(
                item.rotulo,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
