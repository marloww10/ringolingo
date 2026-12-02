import 'dart:io';

import 'package:flutter/material.dart';
import 'package:ringolingo/services/api_service.dart';
import 'package:ringolingo/theme/cores.dart';

/// Foto de perfil redonda.
///
/// Aceita um link (https://...), a imagem de um Ringo servida pelo backend
/// ("/personas/x.png") ou um arquivo do aparelho (fotos antigas). Se a imagem
/// não carregar (link quebrado, sem internet), mostra o Ringo padrão em vez de
/// encher o log de erros "HTTP request failed".
class FotoPerfil extends StatelessWidget {
  final String? url;
  final double raio;

  const FotoPerfil({super.key, required this.url, required this.raio});

  static const _padrao = 'lib/assets/ringoEntrevistador.png';

  ImageProvider? _imagem() {
    final u = url?.trim() ?? '';
    if (u.isEmpty) return null;
    if (u.startsWith('http://') || u.startsWith('https://')) {
      return NetworkImage(u);
    }
    if (u.startsWith('/')) {
      // Caminho de um arquivo do aparelho ou imagem do backend (/personas/...).
      final arquivo = File(u);
      if (!u.startsWith('/personas/') && arquivo.existsSync()) {
        return FileImage(arquivo);
      }
      return NetworkImage(ApiService.urlImagem(u));
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final tamanho = raio * 2;
    Widget padrao() => Image.asset(
      _padrao,
      width: tamanho,
      height: tamanho,
      fit: BoxFit.cover,
    );

    final imagem = _imagem();
    return CircleAvatar(
      radius: raio,
      backgroundColor: context.corBolha,
      child: ClipOval(
        child: imagem == null
            ? padrao()
            : Image(
                image: imagem,
                width: tamanho,
                height: tamanho,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => padrao(),
              ),
      ),
    );
  }
}
