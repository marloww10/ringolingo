import 'package:ringolingo/services/api_service.dart';

/// Uma mensagem enviada que ainda pode estar esperando a resposta do Ringo.
class EnvioPendente {
  final String persona;
  final String texto;
  final String hora;
  final Future<ApiResponse> resultado;

  /// Preenchido quando a resposta chega (com sucesso ou erro).
  ApiResponse? resposta;

  EnvioPendente({
    required this.persona,
    required this.texto,
    required this.hora,
    required this.resultado,
  });

  bool get concluido => resposta != null;
}

/// Guarda o envio em andamento de cada Ringo fora da tela do chat.
///
/// O backend só salva a mensagem junto com a resposta da IA (para não
/// duplicar quando dá erro). Antes, se a pessoa saísse do chat enquanto o
/// Ringo "digitava", a mensagem sumia ao voltar: ela ainda não estava no
/// histórico. Agora a tela, ao abrir, retoma o envio daqui.
class EnviosPendentes {
  EnviosPendentes._();

  static final Map<String, EnvioPendente> _porPersona = {};

  static EnvioPendente iniciar({
    required String persona,
    required String texto,
    required String hora,
    required Future<ApiResponse> resultado,
  }) {
    final envio = EnvioPendente(
      persona: persona,
      texto: texto,
      hora: hora,
      resultado: resultado,
    );
    _porPersona[persona] = envio;
    resultado.then((r) => envio.resposta = r);
    return envio;
  }

  static EnvioPendente? de(String persona) => _porPersona[persona];

  /// Remove o envio (só se ainda for o mesmo — outro pode ter começado).
  static void remover(EnvioPendente envio) {
    if (identical(_porPersona[envio.persona], envio)) {
      _porPersona.remove(envio.persona);
    }
  }

  static void limparPersona(String persona) => _porPersona.remove(persona);

  /// Ao sair da conta, nada de outra pessoa deve aparecer.
  static void limparTudo() => _porPersona.clear();
}
