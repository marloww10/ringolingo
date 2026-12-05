import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:ringolingo/l10n/l10n.dart';
import 'package:ringolingo/models/sequencia_model.dart';
import 'package:ringolingo/providers/auth_provider.dart';
import 'package:ringolingo/services/api_service.dart';
import 'package:ringolingo/theme/cores.dart';
import 'package:ringolingo/widgets/card_corrente.dart';
import 'package:ringolingo/widgets/elo.dart';
import 'package:ringolingo/widgets/resumo_semana.dart';

/// Tela da corrente (aberta pelo elo no topo da home): os dias seguidos, a
/// meta do dia, os marcos (bronze, prata, ouro e cristal) e o resumo da semana.
class CorrentePage extends StatefulWidget {
  /// A corrente que a home já tinha, para não abrir a tela vazia.
  final SequenciaModel? inicial;

  const CorrentePage({super.key, this.inicial});

  @override
  State<CorrentePage> createState() => _CorrentePageState();
}

class _CorrentePageState extends State<CorrentePage> {
  late SequenciaModel? _sequencia = widget.inicial;
  Map<String, dynamic>? _resumo;
  bool _erro = false;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    final token = AuthProvider().token;
    if (token == null) return;
    final resultados = await Future.wait([
      ApiService.buscarSequencia(token),
      ApiService.buscarResumo(token),
    ]);
    if (!mounted) return;
    final sequencia = resultados[0] as SequenciaModel?;
    setState(() {
      _sequencia = sequencia ?? _sequencia;
      _erro = _sequencia == null;
      _resumo = resultados[1] as Map<String, dynamic>?;
    });
  }

  Future<void> _mudarMeta() async {
    final atual = _sequencia?.meta ?? SequenciaModel.metaNormal;
    final meta = await escolherMetaDiaria(context, atual);
    final token = AuthProvider().token;
    if (meta == null || meta == atual || token == null || !mounted) return;
    final nova = await ApiService.definirMetaDiaria(token, meta);
    if (!mounted) return;
    if (nova == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.t.erroMeta),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }
    setState(() => _sequencia = nova);
    AuthProvider().atualizarStreak(nova.atual);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final s = _sequencia;
    return Scaffold(
      appBar: AppBar(title: Text(t.correnteTitulo)),
      body: RefreshIndicator(
        onRefresh: _carregar,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            if (s != null)
              CardCorrente(sequencia: s, aoMudarMeta: _mudarMeta)
            else if (_erro)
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
            else
              const Padding(
                padding: EdgeInsets.all(40),
                child: Center(child: CircularProgressIndicator()),
              ),
            const SizedBox(height: 28),
            Text(
              t.correnteMarcos,
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              t.correnteMarcosDescricao,
              style: TextStyle(fontSize: 13, color: context.corTextoSuave),
            ),
            const SizedBox(height: 12),
            _Marcos(recorde: s?.recorde ?? 0, atual: s?.atual ?? 0),
            if (_resumo != null) ...[
              const SizedBox(height: 28),
              CartaoResumoSemana(resumo: _resumo!),
            ],
          ],
        ),
      ),
    );
  }
}

/// Os quatro marcos da corrente. Um marco fica "conquistado" quando o
/// recorde já passou por ele, mesmo que a corrente tenha quebrado depois.
class _Marcos extends StatelessWidget {
  final int recorde;
  final int atual;
  const _Marcos({required this.recorde, required this.atual});

  static const marcos = [
    (7, MaterialElo.bronze),
    (30, MaterialElo.prata),
    (100, MaterialElo.ouro),
    (365, MaterialElo.cristal),
  ];

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final nomes = {
      MaterialElo.bronze: t.marcoBronze,
      MaterialElo.prata: t.marcoPrata,
      MaterialElo.ouro: t.marcoOuro,
      MaterialElo.cristal: t.marcoCristal,
    };
    return Row(
      children: [
        for (final (dias, material) in marcos)
          Expanded(
            child: Builder(
              builder: (context) {
                final feito = recorde >= dias || atual >= dias;
                final falta = dias - atual;
                return Semantics(
                  label: '${nomes[material]}, ${t.marcoDias('$dias')}',
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: feito
                          ? material.cor.withValues(alpha: 0.10)
                          : context.corSuperficie,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: feito
                            ? material.cor
                            : Colors.grey.withValues(alpha: 0.3),
                        width: 2,
                      ),
                    ),
                    child: Column(
                      children: [
                        Opacity(
                          opacity: feito ? 1 : 0.35,
                          child: Elo(material: material, tamanho: 40),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          nomes[material]!,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: feito ? material.cor : context.corTextoSuave,
                          ),
                        ),
                        Text(
                          feito
                              ? t.marcoDias('$dias')
                              : t.marcoFaltam('$falta'),
                          style: TextStyle(
                            fontSize: 11,
                            color: context.corTextoSuave,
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
    );
  }
}
