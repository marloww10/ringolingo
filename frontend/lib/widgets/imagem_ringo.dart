import 'package:flutter/material.dart';
import 'package:ringolingo/services/api_service.dart';

/// Imagem de um Ringo vinda do servidor ("/personas/x.png").
///
/// Enquanto carrega, mostra um círculo suave no lugar (o card nunca fica
/// "vazio") e a imagem entra com um esmaecer. Se falhar, mostra um ícone.
/// Quando o servidor da nuvem está "acordando", a imagem pode levar alguns
/// segundos.
class ImagemRingo extends StatelessWidget {
  /// Caminho devolvido pelo servidor, ex.: "/personas/ringoGarçom.png".
  final String caminho;
  final double altura;

  const ImagemRingo({super.key, required this.caminho, required this.altura});

  @override
  Widget build(BuildContext context) {
    final marcador = SizedBox(
      height: altura,
      width: altura * 0.85,
      child: Center(
        child: Container(
          width: altura * 0.75,
          height: altura * 0.75,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.grey.withValues(alpha: 0.18),
          ),
        ),
      ),
    );

    return Image.network(
      '${ApiService.baseUrl}$caminho',
      height: altura,
      frameBuilder: (context, imagem, quadro, jaEstavaPronta) {
        if (jaEstavaPronta) return imagem;
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          child: quadro == null
              ? KeyedSubtree(key: const ValueKey('marcador'), child: marcador)
              : KeyedSubtree(key: const ValueKey('imagem'), child: imagem),
        );
      },
      errorBuilder: (context, erro, pilha) => SizedBox(
        height: altura,
        child: Icon(Icons.person, size: altura * 0.6, color: Colors.grey),
      ),
    );
  }
}
