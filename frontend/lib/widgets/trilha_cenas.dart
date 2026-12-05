import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:ringolingo/l10n/l10n.dart';
import 'package:ringolingo/models/cena_model.dart';
import 'package:ringolingo/models/sequencia_model.dart';
import 'package:ringolingo/theme/cores.dart';
import 'package:ringolingo/widgets/anel_progresso.dart';
import 'package:ringolingo/widgets/botao_ringo.dart';
import 'package:ringolingo/widgets/elo.dart';
import 'package:ringolingo/widgets/ringo/ringo_animado.dart';

/// Os temas da trilha, em ordem, com os Ringos de cada um.
const _temas = [
  ('amigos', ['BestFriend']),
  ('cafe', ['Garçom']),
  ('encontros', ['Boyfriend', 'Girlfriend']),
  ('trabalho', ['Entrevistador']),
];

String _nomeTema(BuildContext context, String tema) => switch (tema) {
  'amigos' => context.t.temaAmigos,
  'cafe' => context.t.temaCafe,
  'encontros' => context.t.temaEncontros,
  'trabalho' => context.t.temaTrabalho,
  _ => context.t.trilhaTitulo,
};

/// Uma parada da trilha: a cena e se ela já está liberada.
class ParadaTrilha {
  final CenaModel cena;

  /// Trancada até concluir a cena anterior do mesmo Ringo (a [anterior]).
  final CenaModel? anterior;

  const ParadaTrilha(this.cena, this.anterior);

  bool get bloqueadaPorNivel => cena.bloqueada;

  /// Cena já feita (ou começada) nunca fica trancada, mesmo que tenha sido
  /// feita antes de a trilha existir.
  bool get trancada =>
      anterior != null &&
      anterior!.vezesConcluida == 0 &&
      cena.vezesConcluida == 0 &&
      !cena.emAndamento;
  bool get liberada => !bloqueadaPorNivel && !trancada;
}

/// Um tema da trilha e as suas paradas, em ordem.
class UnidadeTrilha {
  final String tema;
  final List<ParadaTrilha> paradas;
  const UnidadeTrilha(this.tema, this.paradas);

  int get feitas => paradas.where((p) => p.cena.vezesConcluida > 0).length;
}

/// Organiza as cenas em temas. Dentro de cada Ringo, as fáceis vêm antes, e
/// cada cena só libera depois de concluir a anterior do mesmo Ringo.
List<UnidadeTrilha> montarTrilha(List<CenaModel> cenas) {
  final unidades = <UnidadeTrilha>[];
  final usadas = <String>{};
  List<ParadaTrilha> paradas(List<CenaModel> doRingo) {
    final ordenadas = [...doRingo]
      ..sort(
        (a, b) => (a.dificuldade == 'facil' ? 0 : 1).compareTo(
          b.dificuldade == 'facil' ? 0 : 1,
        ),
      );
    return [
      for (var i = 0; i < ordenadas.length; i++)
        ParadaTrilha(ordenadas[i], i == 0 ? null : ordenadas[i - 1]),
    ];
  }

  for (final (tema, ringos) in _temas) {
    final lista = <ParadaTrilha>[];
    for (final ringo in ringos) {
      final doRingo = cenas.where((c) => c.nomePersona == ringo).toList();
      usadas.addAll(doRingo.map((c) => c.chave));
      lista.addAll(paradas(doRingo));
    }
    if (lista.isNotEmpty) unidades.add(UnidadeTrilha(tema, lista));
  }
  // Ringos novos que ainda não têm tema: cada um vira um tema com o próprio nome.
  final resto = cenas.where((c) => !usadas.contains(c.chave)).toList();
  for (final nome in resto.map((c) => c.nomePersona).toSet()) {
    unidades.add(
      UnidadeTrilha(
        nome,
        paradas(resto.where((c) => c.nomePersona == nome).toList()),
      ),
    );
  }
  return unidades;
}

/// A cena sugerida para hoje: a primeira liberada que nunca foi feita; senão,
/// a primeira liberada que ainda não foi feita hoje e não tem 3 estrelas.
CenaModel? cenaDoDia(List<UnidadeTrilha> trilha) {
  final liberadas = [
    for (final u in trilha)
      for (final p in u.paradas)
        if (p.liberada) p.cena,
  ];
  return liberadas.where((c) => c.emAndamento).firstOrNull ??
      liberadas.where((c) => c.vezesConcluida == 0).firstOrNull ??
      liberadas.where((c) => !c.concluidaHoje && c.estrelas < 3).firstOrNull ??
      liberadas.where((c) => !c.concluidaHoje).firstOrNull;
}

/// A trilha de cenas do início: a cena do dia em destaque e os temas, cada um
/// com as cenas em ordem (concluídas, liberadas e trancadas).
class TrilhaCenas extends StatelessWidget {
  final List<CenaModel> cenas;
  final ValueChanged<CenaModel> aoAbrir;

  /// A corrente de hoje: o anel em volta do Ringo da cena do dia enche com
  /// os pontos da meta diária. Sem ela, o anel não aparece.
  final SequenciaModel? sequencia;

  const TrilhaCenas({
    super.key,
    required this.cenas,
    required this.aoAbrir,
    this.sequencia,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final trilha = montarTrilha(cenas);
    final doDia = cenaDoDia(trilha);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          t.trilhaTitulo,
          style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.w500),
        ),
        Text(
          t.trilhaDescricao,
          style: TextStyle(fontSize: 13, color: context.corTextoSuave),
        ),
        const SizedBox(height: 12),
        if (doDia != null)
          _CenaDoDia(cena: doDia, aoAbrir: aoAbrir, sequencia: sequencia)
        else
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: context.corBolha,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(t.trilhaTudoFeito, textAlign: TextAlign.center),
          ),
        const SizedBox(height: 18),
        for (final unidade in trilha) ...[
          _Unidade(unidade: unidade, destaque: doDia, aoAbrir: aoAbrir),
          const SizedBox(height: 14),
        ],
      ],
    );
  }
}

class _CenaDoDia extends StatelessWidget {
  final CenaModel cena;
  final ValueChanged<CenaModel> aoAbrir;
  final SequenciaModel? sequencia;
  const _CenaDoDia({required this.cena, required this.aoAbrir, this.sequencia});

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      decoration: BoxDecoration(
        color: Cores.azul.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Cores.azul, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AnelDaMeta(
                sequencia: sequencia,
                child: RingoAnimado(persona: cena.nomePersona, tamanho: 76),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t.cenaDoDia.toUpperCase(),
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: Cores.azulEscuro,
                      ),
                    ),
                    Text(
                      t.tituloCena(cena.id),
                      style: GoogleFonts.poppins(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: context.corTextoForte,
                      ),
                    ),
                    Text(
                      '${t.nomeRingo(cena.nomePersona)} · '
                      '${t.dificuldadeEPassos(t.dificuldade(cena.dificuldade), '${cena.passos}')}',
                      style: TextStyle(
                        fontSize: 12,
                        color: context.corTextoSuave,
                      ),
                    ),
                    if (cena.estrelas > 0) ...[
                      const SizedBox(height: 2),
                      _Estrelas(estrelas: cena.estrelas, tamanho: 16),
                    ],
                    if (sequencia != null) ...[
                      const SizedBox(height: 4),
                      _LinhaDaMeta(sequencia: sequencia!),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          BotaoRingo(
            onTap: () => aoAbrir(cena),
            altura: 52,
            child: Text(
              cena.emAndamento
                  ? t.continuar
                  : '${t.comecarCena} · +${cena.xp} XP',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Unidade extends StatelessWidget {
  final UnidadeTrilha unidade;
  final CenaModel? destaque;
  final ValueChanged<CenaModel> aoAbrir;

  const _Unidade({
    required this.unidade,
    required this.destaque,
    required this.aoAbrir,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final primeira = unidade.paradas.first.cena;
    final bloqueada = unidade.paradas.every((p) => p.bloqueadaPorNivel);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      decoration: BoxDecoration(
        color: context.corSuperficie,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Opacity(
                opacity: bloqueada ? 0.45 : 1,
                child: RingoAnimado(
                  persona: primeira.nomePersona,
                  tamanho: 40,
                  animar: false,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _nomeTema(context, unidade.tema),
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: context.corTextoForte,
                  ),
                ),
              ),
              if (bloqueada)
                _Selo(
                  icone: Icons.lock_rounded,
                  texto: t.nivelCurto('${primeira.nivelNecessario}'),
                  cor: Colors.grey,
                )
              else
                _Selo(
                  icone: Icons.flag_rounded,
                  texto: t.trilhaProgresso(
                    '${unidade.feitas}',
                    '${unidade.paradas.length}',
                  ),
                  cor: unidade.feitas == unidade.paradas.length
                      ? const Color(0xFF2E9E5B)
                      : Cores.azul,
                ),
            ],
          ),
          const SizedBox(height: 8),
          // Tema ainda bloqueado por nível: só o cabeçalho, para a trilha
          // não ficar comprida demais.
          if (bloqueada)
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 8),
              child: Text(
                unidade.paradas
                    .map((p) => t.tituloCena(p.cena.id))
                    .toSet()
                    .join(' · '),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: context.corTextoSuave),
              ),
            )
          else
            for (var i = 0; i < unidade.paradas.length; i++)
              _Parada(
                parada: unidade.paradas[i],
                ultima: i == unidade.paradas.length - 1,
                destaque: destaque?.chave == unidade.paradas[i].cena.chave,
                aoAbrir: aoAbrir,
              ),
        ],
      ),
    );
  }
}

class _Parada extends StatelessWidget {
  final ParadaTrilha parada;
  final bool ultima;
  final bool destaque;
  final ValueChanged<CenaModel> aoAbrir;

  const _Parada({
    required this.parada,
    required this.ultima,
    required this.destaque,
    required this.aoAbrir,
  });

  void _tocar(BuildContext context) {
    if (parada.trancada && !parada.bloqueadaPorNivel) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              context.t.trilhaConcluaAnterior(
                context.t.tituloCena(parada.anterior!.id),
              ),
            ),
          ),
        );
      return;
    }
    // Bloqueada por nível: a tela do início explica qual nível falta.
    aoAbrir(parada.cena);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final cena = parada.cena;
    final feita = cena.vezesConcluida > 0;
    final liberada = parada.liberada;

    final Color cor;
    final IconData icone;
    if (!liberada) {
      cor = Colors.grey.shade400;
      icone = Icons.lock_rounded;
    } else if (cena.emAndamento) {
      cor = const Color(0xFFE07B00);
      icone = Icons.play_arrow_rounded;
    } else if (feita) {
      cor = Cores.azul;
      icone = Icons.check_rounded;
    } else {
      cor = Cores.azul;
      icone = Icons.play_arrow_rounded;
    }

    final String detalhe;
    if (parada.bloqueadaPorNivel) {
      detalhe = t.nivelCurto('${cena.nivelNecessario}');
    } else if (cena.emAndamento) {
      detalhe = t.cenaEmAndamento;
    } else if (cena.concluidaHoje) {
      detalhe = t.cenaFeitaHoje;
    } else {
      detalhe = '+${cena.xp} XP';
    }

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // A linha da trilha e a "parada" (bolinha).
          SizedBox(
            width: 44,
            child: Column(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: feita && liberada ? cor : context.corSuperficie,
                    border: Border.all(color: cor, width: 3),
                  ),
                  child: Icon(
                    icone,
                    size: 22,
                    color: feita && liberada ? Colors.white : cor,
                  ),
                ),
                if (!ultima)
                  Expanded(
                    child: Container(
                      width: 4,
                      margin: const EdgeInsets.symmetric(vertical: 2),
                      decoration: BoxDecoration(
                        color: feita
                            ? Cores.azul.withValues(alpha: 0.5)
                            : Colors.grey.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Semantics(
                button: true,
                child: ToqueComEscala(
                  onTap: () => _tocar(context),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                    decoration: BoxDecoration(
                      color: destaque
                          ? Cores.azul.withValues(alpha: 0.08)
                          : context.corBolha,
                      borderRadius: BorderRadius.circular(12),
                      border: destaque
                          ? Border.all(color: Cores.azul, width: 1.5)
                          : null,
                    ),
                    child: Opacity(
                      opacity: liberada ? 1 : 0.55,
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  t.tituloCena(cena.id),
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: context.corTextoForte,
                                  ),
                                ),
                                Text(
                                  '${t.nomeRingo(cena.nomePersona)} · '
                                  '${t.dificuldade(cena.dificuldade)}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: context.corTextoSuave,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              if (feita) _Estrelas(estrelas: cena.estrelas),
                              Text(
                                detalhe,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: cena.concluidaHoje
                                      ? const Color(0xFF2E9E5B)
                                      : (liberada ? Cores.azul : Colors.grey),
                                ),
                              ),
                            ],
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
}

class _Estrelas extends StatelessWidget {
  final int estrelas;
  final double tamanho;
  const _Estrelas({required this.estrelas, this.tamanho = 15});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: context.t.estrelasCena('$estrelas'),
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 3; i++)
            Icon(
              i < estrelas ? Icons.star_rounded : Icons.star_outline_rounded,
              size: tamanho,
              color: i < estrelas
                  ? const Color(0xFFF2A900)
                  : Colors.grey.withValues(alpha: 0.5),
            ),
        ],
      ),
    );
  }
}

class _Selo extends StatelessWidget {
  final IconData icone;
  final String texto;
  final Color cor;
  const _Selo({required this.icone, required this.texto, required this.cor});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: cor.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icone, size: 13, color: cor),
        const SizedBox(width: 4),
        Text(
          texto,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: cor,
          ),
        ),
      ],
    ),
  );
}

/// A meta de hoje em uma linha: quantos pontos faltam, ou o elo garantido.
class _LinhaDaMeta extends StatelessWidget {
  final SequenciaModel sequencia;
  const _LinhaDaMeta({required this.sequencia});

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final s = sequencia;
    final feita = s.feitaHoje || s.pontosHoje >= s.meta;
    final cor = feita
        ? MaterialElo.para(s.atual).cor
        : (s.emRisco ? Colors.deepOrange : Cores.azulEscuro);
    return Row(
      children: [
        Elo(
          material: feita ? MaterialElo.para(s.atual) : MaterialElo.apagado,
          tamanho: 18,
        ),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            feita
                ? t.metaGarantida
                : t.metaFaltamPontos('${s.meta - s.pontosHoje}'),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: cor,
            ),
          ),
        ),
      ],
    );
  }
}

/// Anel em volta do Ringo que enche com os pontos da meta diária.
/// Cheio, ganha a cor do elo da corrente.
class AnelDaMeta extends StatelessWidget {
  final SequenciaModel? sequencia;
  final Widget child;
  final double espessura;

  const AnelDaMeta({
    super.key,
    required this.sequencia,
    required this.child,
    this.espessura = 6,
  });

  @override
  Widget build(BuildContext context) {
    final s = sequencia;
    if (s == null) return child;
    final feita = s.feitaHoje || s.pontosHoje >= s.meta;
    final cor = feita ? MaterialElo.para(s.atual).cor : Cores.azul;
    return Semantics(
      label: context.t.correnteMetaDoDia('${s.pontosHoje}', '${s.meta}'),
      child: AnelProgresso(
        valor: feita ? 1 : s.progressoHoje,
        cor: cor,
        fundo: Cores.azul.withValues(alpha: 0.18),
        espessura: espessura,
        child: child,
      ),
    );
  }
}
