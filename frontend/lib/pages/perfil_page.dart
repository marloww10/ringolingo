import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:ringolingo/widgets/aceite_termos.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:ringolingo/pages/main_page.dart';
import 'package:ringolingo/pages/correcoes_page.dart';
import 'package:ringolingo/pages/language_selection_page.dart';
import 'package:ringolingo/pages/quem_somos_page.dart';
import 'package:ringolingo/providers/auth_provider.dart';
import 'package:ringolingo/services/api_service.dart';
import 'package:ringolingo/services/sessao_service.dart';
import 'package:ringolingo/services/lembrete_service.dart';
import 'package:ringolingo/services/tema_service.dart';
import 'package:ringolingo/models/ringo_model.dart';
import 'package:ringolingo/widgets/foto_perfil.dart';
import 'package:ringolingo/theme/cores.dart';
import 'package:ringolingo/l10n/l10n.dart';
import 'package:ringolingo/pages/privacidade_page.dart';

class PerfilPage extends StatefulWidget {
  const PerfilPage({super.key});

  @override
  State<PerfilPage> createState() => _PerfilPageState();
}

class _PerfilPageState extends State<PerfilPage> {
  bool _lembreteAtivo = true;

  @override
  void initState() {
    super.initState();
    _atualizarXp();
    LembreteService.ativo().then((v) {
      if (mounted) setState(() => _lembreteAtivo = v);
    });
  }

  Future<void> _atualizarXp() async {
    final auth = AuthProvider();
    if (auth.token == null) return;
    final xpInfo = await ApiService.buscarXp(auth.token!);
    if (xpInfo != null && mounted) {
      auth.atualizarXp(
        xpInfo.nivel,
        xpInfo.xpTotal,
        xpInfo.xpDoNivel,
        xpInfo.xpNecessarioProximoNivel,
      );
      setState(() {});
    }
  }

  Future<void> _salvarFoto(String url, BuildContext dialogContext) async {
    final auth = AuthProvider();
    final token = auth.token;
    if (url.isEmpty || token == null) return;

    final erro = await ApiService.atualizarFoto(token, url);
    if (erro == null) {
      auth.atualizarFoto(url);
      if (mounted) setState(() {});
    }
    if (dialogContext.mounted) Navigator.pop(dialogContext);
    if (erro != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(erro), backgroundColor: Colors.redAccent),
      );
    }
  }

  /// Foto de perfil: um dos Ringos. (Link de imagem qualquer não é mais
  /// aceito: aparecia para outras pessoas no ranking.)
  void _editarFoto(BuildContext context) {
    final nivel = AuthProvider().nivel ?? 1;
    // Busca uma vez por abertura da janela.
    final personas = ApiService.buscarPersonas();

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.t.alterarFoto),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.t.escolhaRingo,
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 10),
              FutureBuilder<List<RingoModel>?>(
                future: personas,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Padding(
                      padding: EdgeInsets.all(12),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  final ringos = snapshot.data ?? [];
                  if (ringos.isEmpty) {
                    return Text(
                      context.t.erroCarregarRingos,
                      style: TextStyle(color: context.corTextoSuave),
                    );
                  }
                  return Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (final ringo in ringos)
                        _opcaoRingo(ringo, nivel, dialogContext),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(context.t.cancelar),
          ),
        ],
      ),
    );
  }

  /// Um Ringo para escolher como foto. Os ainda bloqueados (nível) aparecem
  /// com cadeado — vira um objetivo a mais para subir de nível.
  Widget _opcaoRingo(RingoModel ringo, int nivel, BuildContext dialogContext) {
    final desbloqueado = nivel >= ringo.nivelNecessario;
    final selecionado = AuthProvider().fotoUrl == ringo.imagemUrl;
    return GestureDetector(
      onTap: desbloqueado
          ? () => _salvarFoto(ringo.imagemUrl, dialogContext)
          : () => ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  context.t.ringoLiberaNivel(
                    context.t.nomeRingo(ringo.nome),
                    '${ringo.nivelNecessario}',
                  ),
                ),
              ),
            ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            alignment: Alignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selecionado ? Cores.azul : Colors.transparent,
                    width: 3,
                  ),
                ),
                child: Opacity(
                  opacity: desbloqueado ? 1 : 0.35,
                  child: FotoPerfil(url: ringo.imagemUrl, raio: 28),
                ),
              ),
              if (!desbloqueado)
                Icon(Icons.lock, color: context.corTextoSuave, size: 22),
            ],
          ),
          const SizedBox(height: 4),
          SizedBox(
            width: 70,
            child: Text(
              context.t.nomeRingo(ringo.nome),
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = AuthProvider();

    final nivel = auth.nivel ?? 1;
    final xpDoNivel = auth.xpDoNivel ?? 0;
    final xpTotal = auth.xpTotal ?? 0;
    final xpNecessario = auth.xpNecessarioProximoNivel ?? 500;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Cores.azul,
        foregroundColor: Colors.white,
        title: Text(context.t.abaPerfil, style: TextStyle(color: Colors.white)),
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                color: Cores.azul,
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(50),
                  bottomRight: Radius.circular(50),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 30,
                  horizontal: 20,
                ),
                child: Column(
                  children: [
                    GestureDetector(
                      onTap: () {
                        _editarFoto(context);
                      },
                      child: FotoPerfil(url: auth.fotoUrl, raio: 60),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      auth.nomeUsuario.toString(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 30,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 50),
                      child: Row(
                        children: [
                          Text(
                            context.t.nivelCurto('$nivel'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: LinearProgressIndicator(
                              value: xpNecessario > 0
                                  ? (xpDoNivel / xpNecessario).clamp(0.0, 1.0)
                                  : 0.0,
                              backgroundColor: Colors.white38,
                              color: Colors.white,
                              minHeight: 10,
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            "$xpDoNivel/$xpNecessario",
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _itemCard(
                    icon: Icons.star_rounded,
                    label: context.t.xpTotal,
                    valor: "$xpTotal XP",
                    iconColor: Cores.azul,
                    bgColor: context.corBolha,
                  ),
                  const SizedBox(height: 10),

                  // Minhas correções
                  GestureDetector(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const CorrecoesPage()),
                    ),
                    child: _itemCard(
                      icon: Icons.spellcheck_rounded,
                      label: context.t.minhasCorrecoes,
                      iconColor: const Color(0xFF2E9E5B),
                      bgColor: const Color(0xFFEAF7EE),
                      trailing: Icon(
                        Icons.chevron_right_rounded,
                        color: Colors.grey.shade400,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Conquistas
                  GestureDetector(
                    onTap: () async {
                      MainPage.irPara(MainPage.conquistas);
                    },
                    child: _itemCard(
                      icon: Icons.emoji_events_rounded,
                      label: context.t.abaConquistas,
                      iconColor: const Color(0xFFFFAA00),
                      bgColor: const Color(0xFFFFF8E7),
                      trailing: Icon(
                        Icons.chevron_right_rounded,
                        color: Colors.grey.shade400,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Ranking
                  GestureDetector(
                    onTap: () => MainPage.irPara(MainPage.ranking),
                    child: _itemCard(
                      icon: Icons.leaderboard_rounded,
                      label: context.t.abaRanking,
                      iconColor: Cores.azul,
                      bgColor: context.corBolha,
                      trailing: Icon(
                        Icons.chevron_right_rounded,
                        color: Colors.grey.shade400,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Lembrete diário
                  _itemCard(
                    icon: Icons.notifications_active_rounded,
                    label: context.t.lembreteDiario,
                    iconColor: const Color(0xFFFF7A00),
                    bgColor: const Color(0xFFFFF1E5),
                    trailing: Switch(
                      value: _lembreteAtivo,
                      activeThumbColor: Cores.azul,
                      onChanged: (valor) {
                        setState(() => _lembreteAtivo = valor);
                        LembreteService.definirAtivo(
                          valor,
                          streak: AuthProvider().streak ?? 0,
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Tema (claro / escuro / igual ao celular)
                  ValueListenableBuilder<ThemeMode>(
                    valueListenable: TemaService.modo,
                    builder: (context, modo, _) => _itemCard(
                      icon: Icons.dark_mode_rounded,
                      label: context.t.tema,
                      iconColor: const Color(0xFF5C6BC0),
                      bgColor: context.corBolha,
                      trailing: DropdownButton<ThemeMode>(
                        value: modo,
                        underline: const SizedBox.shrink(),
                        borderRadius: BorderRadius.circular(12),
                        items: [
                          for (final m in [
                            ThemeMode.system,
                            ThemeMode.light,
                            ThemeMode.dark,
                          ])
                            DropdownMenuItem(
                              value: m,
                              child: Text(TemaService.nome(context.t, m)),
                            ),
                        ],
                        onChanged: (m) {
                          if (m != null) TemaService.definir(m);
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Idiomas
                  GestureDetector(
                    onTap: () async {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const LanguageSelectionPage(),
                        ),
                      );
                    },
                    child: _itemCard(
                      icon: Icons.language_rounded,
                      label: context.t.idiomasTitulo,
                      valor: context.t.aprendendoIdioma(
                        context.t.idiomaPraticado,
                      ),
                      iconColor: const Color(0xFF34C759),
                      bgColor: const Color(0xFFEAF7EE),
                      trailing: Icon(
                        Icons.chevron_right_rounded,
                        color: Colors.grey.shade400,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Quem somos
                  GestureDetector(
                    onTap: () async {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const QuemSomosPage(),
                        ),
                      );
                    },
                    child: _itemCard(
                      icon: Icons.info_outline_rounded,
                      label: context.t.quemSomos,
                      iconColor: const Color(0xFF7B61FF),
                      bgColor: const Color(0xFFF3EEFF),
                      trailing: Icon(
                        Icons.chevron_right_rounded,
                        color: Colors.grey.shade400,
                      ),
                    ),
                  ),

                  const SizedBox(height: 10),
                  // Política de privacidade (Google Play / LGPD)
                  GestureDetector(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const PrivacidadePage(),
                      ),
                    ),
                    child: _itemCard(
                      icon: Icons.privacy_tip_outlined,
                      label: context.t.politicaPrivacidade,
                      iconColor: Colors.blueGrey,
                      bgColor: context.corBolha,
                      trailing: Icon(
                        Icons.chevron_right_rounded,
                        color: Colors.grey.shade400,
                      ),
                    ),
                  ),
                  // Termos de uso e direitos da LGPD (corrigir e baixar os dados)
                  const SizedBox(height: 10),
                  GestureDetector(
                    onTap: () => abrirPaginaLegal('termos.html'),
                    child: _itemCard(
                      icon: Icons.description_outlined,
                      label: context.t.termosDeUso,
                      iconColor: Colors.blueGrey,
                      bgColor: context.corBolha,
                      trailing: Icon(
                        Icons.chevron_right_rounded,
                        color: Colors.grey.shade400,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  GestureDetector(
                    onTap: _editarNome,
                    child: _itemCard(
                      icon: Icons.edit_outlined,
                      label: context.t.editarNome,
                      iconColor: Colors.blueGrey,
                      bgColor: context.corBolha,
                      trailing: Icon(
                        Icons.chevron_right_rounded,
                        color: Colors.grey.shade400,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  GestureDetector(
                    onTap: _baixarMeusDados,
                    child: _itemCard(
                      icon: Icons.download_outlined,
                      label: context.t.baixarMeusDados,
                      iconColor: Colors.blueGrey,
                      bgColor: context.corBolha,
                      trailing: Icon(
                        Icons.chevron_right_rounded,
                        color: Colors.grey.shade400,
                      ),
                    ),
                  ),
                  const SizedBox(height: 30),

                  // Botão Sair
                  SizedBox(
                    width: double.infinity,
                    height: 60,
                    child: Material(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () {
                          showDialog(
                            context: context,
                            builder: (BuildContext dialogContext) {
                              return AlertDialog(
                                title: Text(context.t.sairDoAplicativo),
                                content: Text(context.t.certezaSairConta),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(15),
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () {
                                      Navigator.pop(dialogContext);
                                    },
                                    child: Text(
                                      context.t.naoContinuar,
                                      style: TextStyle(
                                        color: context.corTextoForte,
                                      ),
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: () async {
                                      Navigator.pop(dialogContext);
                                      // Desloga também do Google/Supabase.
                                      await SessaoService.sair();
                                    },
                                    child: Text(
                                      context.t.simQueroSair,
                                      style: TextStyle(
                                        color: Colors.redAccent,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            },
                          );
                        },
                        child: Ink(
                          decoration: BoxDecoration(
                            color: const Color.fromARGB(15, 255, 255, 255),
                            borderRadius: BorderRadius.circular(12),
                            border: const Border(
                              bottom: BorderSide(
                                width: 6,
                                color: Colors.redAccent,
                              ),
                              left: BorderSide(
                                width: 2,
                                color: Colors.redAccent,
                              ),
                              right: BorderSide(
                                width: 2,
                                color: Colors.redAccent,
                              ),
                              top: BorderSide(
                                width: 2,
                                color: Colors.redAccent,
                              ),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                context.t.sair,
                                style: GoogleFonts.poppins(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: TextButton.icon(
                      onPressed: _excluirConta,
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.redAccent,
                        minimumSize: const Size(48, 48),
                      ),
                      icon: const Icon(Icons.delete_forever_rounded),
                      label: Text(context.t.excluirConta),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Exclusão definitiva: pede para digitar uma palavra, para não ser sem querer.
  Future<void> _excluirConta() async {
    final t = context.t;
    final controller = TextEditingController();
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setStateDialog) {
          final ok =
              controller.text.trim().toUpperCase() == t.palavraConfirmacao;
          return AlertDialog(
            title: Text(t.excluirConta),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t.excluirContaTexto),
                const SizedBox(height: 16),
                Text(t.excluirContaDigite(t.palavraConfirmacao)),
                TextField(
                  controller: controller,
                  autofocus: true,
                  textCapitalization: TextCapitalization.characters,
                  onChanged: (_) => setStateDialog(() {}),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: Text(t.cancelar),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.redAccent,
                ),
                onPressed: ok ? () => Navigator.pop(dialogContext, true) : null,
                child: Text(t.excluirDefinitivamente),
              ),
            ],
          );
        },
      ),
    );
    controller.dispose();
    if (confirmado != true || !mounted) return;

    final token = AuthProvider().token;
    final excluida = token != null && await ApiService.excluirConta(token);
    if (!mounted) return;
    if (excluida) {
      await SessaoService.sair(aviso: t.contaExcluida, avisoDeErro: false);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(t.erroExcluirConta),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  /// LGPD: corrigir o nome da conta.
  Future<void> _editarNome() async {
    final t = context.t;
    final controle = TextEditingController(
      text: AuthProvider().nomeUsuario ?? '',
    );
    final nome = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(t.editarNome),
        content: TextField(
          controller: controle,
          autofocus: true,
          maxLength: 40,
          decoration: InputDecoration(labelText: t.seuNome),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(t.cancelar),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, controle.text.trim()),
            child: Text(t.salvar),
          ),
        ],
      ),
    );
    controle.dispose();
    final token = AuthProvider().token;
    if (nome == null || nome.isEmpty || token == null || !mounted) return;

    final erro = await ApiService.atualizarNome(token, nome);
    if (!mounted) return;
    if (erro == null) {
      AuthProvider().atualizarNome(nome);
      if (mounted) setState(() {});
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(erro ?? t.nomeAtualizado),
        backgroundColor: erro == null ? null : Colors.redAccent,
      ),
    );
  }

  /// LGPD: portabilidade. Baixa tudo o que o servidor guarda sobre a conta
  /// (um arquivo JSON) e abre o "compartilhar" do celular para salvar/enviar.
  Future<void> _baixarMeusDados() async {
    final t = context.t;
    final token = AuthProvider().token;
    if (token == null) return;
    final json = await ApiService.baixarMeusDados(token);
    if (!mounted) return;
    if (json == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(t.erroBaixarDados),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }
    const nomeArquivo = 'meus-dados-ringolingo.json';
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(
            Uint8List.fromList(utf8.encode(json)),
            mimeType: 'application/json',
            name: nomeArquivo,
          ),
        ],
        fileNameOverrides: [nomeArquivo],
      ),
    );
  }

  Widget _itemCard({
    required IconData icon,
    required String label,
    String? valor,
    required Color iconColor,
    required Color bgColor,
    Widget? trailing,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: context.corSuperficie,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE8F0FE), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: iconColor, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: context.corTextoForte,
                  ),
                ),
                if (valor != null)
                  Text(
                    valor,
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: Colors.grey.shade500,
                    ),
                  ),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}
