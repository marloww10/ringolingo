import 'package:flutter/material.dart';
import 'package:ringolingo/services/idioma_service.dart';

/// Bandeira de um idioma, usando as imagens do projeto (lib/assets/bandeira*.png).
class BandeiraIdioma extends StatelessWidget {
  final String codigo;
  final double altura;

  const BandeiraIdioma({super.key, required this.codigo, this.altura = 16});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(altura * 0.2),
      child: Image.asset(
        IdiomaService.imagemBandeira(codigo),
        height: altura,
        width: altura * 1.5,
        fit: BoxFit.cover,
      ),
    );
  }
}
