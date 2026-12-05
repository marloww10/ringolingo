import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:ringolingo/models/sequencia_model.dart';
import 'package:ringolingo/models/cena_model.dart';
import 'package:ringolingo/models/conquista_model.dart';
import 'package:ringolingo/models/missao_model.dart';
import 'package:ringolingo/models/ringo_model.dart';
import 'package:ringolingo/providers/auth_provider.dart';
import 'package:ringolingo/services/sessao_service.dart';
import 'package:ringolingo/l10n/l10n.dart';

class ApiService {
  /// Endereço do backend. Para testar com o backend local:
  ///   flutter run --dart-define=API_URL=http://10.0.2.2:5269
  /// (10.0.2.2 é o "localhost" do computador visto de dentro do emulador)
  static const String baseUrl = String.fromEnvironment(
    'API_URL',
    defaultValue: 'https://ringolingo.onrender.com',
  );

  /// Imagens do backend vêm como caminho ("/personas/x.png"); links
  /// completos (https://...) passam direto.
  static String urlImagem(String caminho) =>
      caminho.startsWith('/') ? '$baseUrl$caminho' : caminho;

  /// Se o backend responder 401 (token expirado, ou usuário que não existe
  /// mais — ex.: banco recriado), encerra a sessão e volta para o login.
  /// Antes o app ficava "logado" com dados quebrados para sempre.
  static void verificarSessao(http.Response response) {
    if (response.statusCode == 401 && AuthProvider().estaLogado) {
      SessaoService.sair(aviso: Textos.atual.erroSessaoExpirada);
    }
  }

  static Future<List<RingoModel>?> buscarPersonas() async {
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/Personas'))
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        return data.map((e) => RingoModel.fromJson(e)).toList();
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  static Future<List<ConquistaModel>?> buscarConquistas(String token) async {
    try {
      final response = await http
          .get(
            Uri.parse('$baseUrl/Conquista'),
            headers: {'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(seconds: 10));
      verificarSessao(response);

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        return data.map((e) => ConquistaModel.fromJson(e)).toList();
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  /// Busca uma página do histórico (mais recentes primeiro, como o backend
  /// devolve). Retorna null em caso de erro.
  static Future<List<Map<String, dynamic>>?> buscarHistorico(
    String nomePersona, {
    String? token,
    int page = 1,
    int pageSize = 30,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/Chat/Historico').replace(
        queryParameters: {
          'NomePersona': nomePersona,
          'page': '$page',
          'pageSize': '$pageSize',
        },
      );
      final response = await http
          .get(
            uri,
            headers: {if (token != null) 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(seconds: 15));
      verificarSessao(response);
      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        return data.cast<Map<String, dynamic>>();
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  static Future<List<MissaoModel>?> buscarMissoes(String token) async {
    try {
      final response = await http
          .get(
            Uri.parse('$baseUrl/Miss%C3%B5es'),
            headers: {'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(seconds: 10));
      verificarSessao(response);

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        return data.map((e) => MissaoModel.fromJson(e)).toList();
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  /// Salva a URL da foto de perfil. Devolve null se deu certo, ou a
  /// mensagem de erro para mostrar ao usuário.
  static Future<String?> atualizarFoto(String token, String fotoUrl) async {
    try {
      final response = await http
          .put(
            Uri.parse('$baseUrl/Usuario/Foto'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({'fotoUrl': fotoUrl}),
          )
          .timeout(const Duration(seconds: 15));
      verificarSessao(response);
      if (response.statusCode == 200) return null;
      if (response.statusCode == 400) return Textos.atual.fotoInvalida;
      return Textos.atual.erroSalvarFoto('${response.statusCode}');
    } catch (e) {
      return Textos.atual.semConexao;
    }
  }

  static Future<ApiResponse> cadastrarUsuario({
    required String nome,
    required String email,
    required String senha,
    required bool aceitouTermos,
    required bool tem13AnosOuMais,
  }) async {
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/Controller/CadastroUsuario'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'nome': nome,
              'email': email,
              'senha': senha,
              'confirmarSenha': senha,
              'aceitouTermos': aceitouTermos,
              'tem13AnosOuMais': tem13AnosOuMais,
            }),
          )
          .timeout(const Duration(seconds: 10));

      final body = jsonDecode(response.body);
      final sucesso = body['status'] == true;
      final t = Textos.atual;
      final mensagem = body['mensagem']?.toString() ?? '';
      return ApiResponse(
        sucesso: sucesso,
        mensagem: sucesso
            ? ''
            : response.statusCode == 429
            ? t.muitasTentativas
            : mensagem == 'Nome/email já existentes'
            ? t.cadastroJaExiste
            : mensagem.startsWith('A senha')
            ? t.senhaFraca
            : mensagem.startsWith('O nome')
            ? t.nomeTamanho
            : mensagem.startsWith('E-mail')
            ? t.emailInvalido
            : mensagem.startsWith('É preciso aceitar')
            ? t.precisaAceitarTermos
            : mensagem.contains('13 anos')
            ? t.menorDe13
            : t.erroGenerico,
        dados: body['dados'],
      );
    } catch (e) {
      return ApiResponse(sucesso: false, mensagem: Textos.atual.semConexao);
    }
  }

  static Future<ApiResponse> loginUsuario({
    required String email,
    required String senha,
  }) async {
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/Controller/LoginUsuario'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'email': email, 'senha': senha}),
          )
          .timeout(const Duration(seconds: 10));

      final body = jsonDecode(response.body);
      final dados = body['dados'];
      final sucesso = body['status'] == true;
      return ApiResponse(
        sucesso: sucesso,
        mensagem: sucesso
            ? ''
            : response.statusCode == 429
            ? Textos.atual.muitasTentativas
            : body['mensagem'] == 'Credencias inválidadas'
            ? Textos.atual.loginInvalido
            : Textos.atual.erroGenerico,
        dados: dados,
      );
    } catch (e) {
      return ApiResponse(sucesso: false, mensagem: Textos.atual.semConexao);
    }
  }

  static Future<ApiResponse> enviarMensagem({
    required String token,
    required String conteudo,
    required String persona,
  }) => _postComIa('/Chat/EnviarMensagem', token, {
    'conteudo': conteudo,
    'nomePersona': persona,
  });

  /// Começa uma cena (o Ringo manda a primeira fala) ou continua a que está
  /// em andamento. `dados`: sessaoId, passosFeitos, concluida, mensagens.
  static Future<ApiResponse> iniciarCena({
    required String token,
    required String persona,
    required String cenaId,
    bool recomecar = false,
  }) => _postComIa('/Chat/Cenas/Iniciar', token, {
    'nomePersona': persona,
    'cenaId': cenaId,
    'recomecar': recomecar,
  }, sucesso: (dados) => dados?['sessaoId'] is int);

  /// Mensagem dentro da cena. Além da resposta, `dados` traz passosFeitos,
  /// concluida, xpGanho, xpJaGanhoHoje e (no fim) o resumo.
  static Future<ApiResponse> enviarNaCena({
    required String token,
    required int sessaoId,
    required String conteudo,
  }) => _postComIa('/Chat/Cenas/Enviar', token, {
    'sessaoId': sessaoId,
    'conteudo': conteudo,
  });

  /// POST que depende da IA: espera até 60 s e traduz os erros para o
  /// idioma do app. Por padrão, sucesso = veio "respostaIa".
  static Future<ApiResponse> _postComIa(
    String caminho,
    String token,
    Map<String, Object?> corpo, {
    bool Function(Map<String, dynamic>? dados)? sucesso,
  }) async {
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl$caminho'),
            headers: _cabecalhos(token),
            body: jsonEncode(corpo),
          )
          .timeout(const Duration(seconds: 60));
      verificarSessao(response);

      final body = _json(response);
      final Map<String, dynamic>? dados = body is Map
          ? Map<String, dynamic>.from(body)
          : null;
      final sucessoHttp =
          response.statusCode >= 200 && response.statusCode < 300;
      final respostaIa = dados?['respostaIa']?.toString().trim() ?? '';

      final deuCerto = sucesso != null ? sucesso(dados) : respostaIa.isNotEmpty;
      if (sucessoHttp && deuCerto) {
        return ApiResponse(sucesso: true, mensagem: respostaIa, dados: dados);
      }

      // Mensagem no idioma do app (o servidor responde em português).
      final t = Textos.atual;
      final mensagemErro = switch (response.statusCode) {
        401 => t.erroSessaoExpirada,
        403 => t.ringoBloqueado,
        409 => t.cenaJaTerminou,
        429 => t.limiteMensagens,
        400 => t.mensagemInvalida,
        503 => t.ringoIndisponivel,
        _ => t.erroComCodigo('${response.statusCode}'),
      };

      return ApiResponse(
        sucesso: false,
        mensagem: mensagemErro,
        dados: {...?dados, 'statusCode': response.statusCode},
      );
    } catch (e) {
      return ApiResponse(
        sucesso: false,
        mensagem: e.toString().contains('TimeoutException')
            ? Textos.atual.servidorDemorou
            : Textos.atual.semConexao,
      );
    }
  }

  static Future<int> buscarStreak(String token) async {
    try {
      final response = await http
          .get(
            Uri.parse('$baseUrl/Usuario/Streak'),
            headers: {'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(seconds: 10));
      verificarSessao(response);

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        return body['streak'] ?? 0;
      }
      return 0;
    } catch (e) {
      return 0;
    }
  }

  /// A corrente (dias seguidos, recorde, meta do dia e a última semana).
  /// null = erro (ou servidor antigo, sem a rota).
  static Future<SequenciaModel?> buscarSequencia(String token) async {
    try {
      final r = await http
          .get(Uri.parse('$baseUrl/Usuario/Sequencia'), headers: _cabecalhos(token))
          .timeout(const Duration(seconds: 15));
      verificarSessao(r);
      if (r.statusCode != 200) return null;
      final json = _json(r);
      return json is Map ? SequenciaModel.fromJson(Map<String, dynamic>.from(json)) : null;
    } catch (_) {
      return null;
    }
  }

  /// Muda a meta diária (3, 5 ou 10 pontos). Devolve a corrente atualizada, ou null.
  static Future<SequenciaModel?> definirMetaDiaria(String token, int meta) async {
    try {
      final r = await http
          .put(
            Uri.parse('$baseUrl/Usuario/MetaDiaria'),
            headers: _cabecalhos(token),
            body: jsonEncode({'meta': meta}),
          )
          .timeout(const Duration(seconds: 15));
      verificarSessao(r);
      if (r.statusCode != 200) return null;
      final json = _json(r);
      return json is Map ? SequenciaModel.fromJson(Map<String, dynamic>.from(json)) : null;
    } catch (_) {
      return null;
    }
  }

  static Future<XpInfo?> buscarXp(String token) async {
    try {
      final response = await http
          .get(
            Uri.parse('$baseUrl/Usuario/XP'),
            headers: {'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(seconds: 10));
      verificarSessao(response);

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        return XpInfo(
          nivel: body['nivel'] ?? 1,
          xpTotal: body['xpTotal'] ?? 0,
          xpDoNivel: body['xpDoNivel'] ?? 0,
          xpNecessarioProximoNivel: body['xpNecessarioProximoNivel'] ?? 500,
        );
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  /// Última mensagem de cada conversa: { nomePersona: {conteudo, ehIa} }.
  static Future<Map<String, Map<String, dynamic>>> buscarUltimasMensagens(
    String token,
  ) async {
    try {
      final response = await http
          .get(
            Uri.parse('$baseUrl/Chat/Ultimas'),
            headers: {'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(seconds: 15));
      verificarSessao(response);
      if (response.statusCode != 200) return {};
      final lista = jsonDecode(response.body);
      if (lista is! List) return {};
      return {
        for (final item in lista.whereType<Map<String, dynamic>>())
          if (item['nomePersona'] is String)
            item['nomePersona'] as String: item,
      };
    } catch (e) {
      return {};
    }
  }

  /// Frases que o Ringo corrigiu (mais recentes primeiro). null = erro.
  static Future<List<Map<String, dynamic>>?> buscarCorrecoes(
    String token, {
    int page = 1,
    int pageSize = 30,
  }) async {
    try {
      final uri = Uri.parse(
        '$baseUrl/Chat/Correcoes',
      ).replace(queryParameters: {'page': '$page', 'pageSize': '$pageSize'});
      final response = await http
          .get(uri, headers: {'Authorization': 'Bearer $token'})
          .timeout(const Duration(seconds: 15));
      verificarSessao(response);
      if (response.statusCode != 200) return null;
      final lista = jsonDecode(response.body);
      return lista is List
          ? lista.whereType<Map<String, dynamic>>().toList()
          : null;
    } catch (e) {
      return null;
    }
  }

  /// Tradução de uma palavra como usada na frase. null = erro.
  static Future<({String traducao, String explicacao})?> traduzirPalavra(
    String token,
    String palavra,
    String frase,
  ) async {
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/Chat/Traduzir'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({'palavra': palavra, 'frase': frase}),
          )
          .timeout(const Duration(seconds: 20));
      verificarSessao(response);
      if (response.statusCode != 200) return null;
      final body = jsonDecode(response.body);
      if (body is! Map || body['traducao'] is! String) return null;
      return (
        traducao: body['traducao'] as String,
        explicacao: (body['explicacao'] ?? '').toString(),
      );
    } catch (e) {
      return null;
    }
  }

  static Map<String, String> _cabecalhos(String token) => {
    'Content-Type': 'application/json',
    'Authorization': 'Bearer $token',
  };

  static dynamic _json(http.Response r) {
    try {
      return jsonDecode(r.body);
    } catch (_) {
      return null;
    }
  }

  /// Todas as cenas, com o estado de cada uma (feita hoje, em andamento, bloqueada).
  static Future<List<CenaModel>?> buscarCenas(String token) async {
    try {
      final r = await http
          .get(Uri.parse('$baseUrl/Chat/Cenas'), headers: _cabecalhos(token))
          .timeout(const Duration(seconds: 15));
      verificarSessao(r);
      final corpo = _json(r);
      return r.statusCode == 200 && corpo is List
          ? corpo
                .whereType<Map<String, dynamic>>()
                .map(CenaModel.fromJson)
                .toList()
          : null;
    } catch (_) {
      return null;
    }
  }

  /// Denuncia uma resposta do Ringo. true = enviada.
  static Future<bool> denunciar(
    String token, {
    required String persona,
    required String conteudo,
    required String motivo,
  }) async {
    try {
      final r = await http
          .post(
            Uri.parse('$baseUrl/Chat/Denunciar'),
            headers: _cabecalhos(token),
            body: jsonEncode({
              'nomePersona': persona,
              'conteudo': conteudo,
              'motivo': motivo,
            }),
          )
          .timeout(const Duration(seconds: 15));
      verificarSessao(r);
      return r.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// Apaga a conta e todos os dados. true = apagada.
  static Future<bool> excluirConta(String token) async {
    try {
      final r = await http
          .delete(Uri.parse('$baseUrl/Usuario'), headers: _cabecalhos(token))
          .timeout(const Duration(seconds: 20));
      return r.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  // ------------------------------------------------------------------
  // LGPD
  // ------------------------------------------------------------------

  /// Registra o aceite da versão atual dos Termos/Política. true = registrado.
  static Future<bool> aceitarTermos(String token) async {
    try {
      final r = await http
          .post(
            Uri.parse('$baseUrl/Usuario/AceitarTermos'),
            headers: _cabecalhos(token),
            body: jsonEncode({'tem13AnosOuMais': true}),
          )
          .timeout(const Duration(seconds: 20));
      verificarSessao(r);
      return r.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// Corrige o nome. Devolve null se deu certo, ou a mensagem de erro.
  static Future<String?> atualizarNome(String token, String nome) async {
    final t = Textos.atual;
    try {
      final r = await http
          .put(
            Uri.parse('$baseUrl/Usuario/Nome'),
            headers: _cabecalhos(token),
            body: jsonEncode({'nome': nome}),
          )
          .timeout(const Duration(seconds: 15));
      verificarSessao(r);
      if (r.statusCode == 200) return null;
      final mensagem = (_json(r) is Map ? _json(r)['mensagem'] : null)?.toString() ?? '';
      return mensagem.contains('em uso')
          ? t.nomeEmUso
          : mensagem.startsWith('O nome')
          ? t.nomeTamanho
          : t.erroGenerico;
    } catch (_) {
      return t.semConexao;
    }
  }

  /// Tudo o que o servidor guarda sobre a pessoa, em JSON (texto). null = erro.
  static Future<String?> baixarMeusDados(String token) async {
    try {
      final r = await http
          .get(Uri.parse('$baseUrl/Usuario/MeusDados'), headers: _cabecalhos(token))
          .timeout(const Duration(seconds: 30));
      verificarSessao(r);
      return r.statusCode == 200 ? utf8.decode(r.bodyBytes) : null;
    } catch (_) {
      return null;
    }
  }

  /// Resumo dos últimos 7 dias. null = erro.
  static Future<Map<String, dynamic>?> buscarResumo(String token) async {
    try {
      final r = await http
          .get(
            Uri.parse('$baseUrl/Usuario/Resumo'),
            headers: _cabecalhos(token),
          )
          .timeout(const Duration(seconds: 15));
      verificarSessao(r);
      final corpo = _json(r);
      return r.statusCode == 200 && corpo is Map<String, dynamic>
          ? corpo
          : null;
    } catch (_) {
      return null;
    }
  }

  /// Meu código de amigo e meus amigos: {codigo, amigos: [...]}. null = erro.
  static Future<Map<String, dynamic>?> buscarAmigos(String token) async {
    try {
      final r = await http
          .get(
            Uri.parse('$baseUrl/Usuario/Amigos'),
            headers: _cabecalhos(token),
          )
          .timeout(const Duration(seconds: 15));
      verificarSessao(r);
      final corpo = _json(r);
      return r.statusCode == 200 && corpo is Map<String, dynamic>
          ? corpo
          : null;
    } catch (_) {
      return null;
    }
  }

  /// Adiciona um amigo pelo código. Devolve null se deu certo, ou o erro.
  static Future<String?> adicionarAmigo(String token, String codigo) async {
    try {
      final r = await http
          .post(
            Uri.parse('$baseUrl/Usuario/Amigos'),
            headers: _cabecalhos(token),
            body: jsonEncode({'codigo': codigo}),
          )
          .timeout(const Duration(seconds: 15));
      verificarSessao(r);
      if (r.statusCode == 200) return null;
      return r.statusCode == 400
          ? Textos.atual.codigoInvalido
          : Textos.atual.erroGenerico;
    } catch (_) {
      return Textos.atual.semConexao;
    }
  }

  static Future<bool> removerAmigo(String token, int amigoId) async {
    try {
      final r = await http
          .delete(
            Uri.parse('$baseUrl/Usuario/Amigos/$amigoId'),
            headers: _cabecalhos(token),
          )
          .timeout(const Duration(seconds: 15));
      verificarSessao(r);
      return r.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// Idiomas salvos na conta: {aprendizado, nativo}. null = erro.
  static Future<Map<String, dynamic>?> buscarIdiomas(String token) async {
    try {
      final r = await http
          .get(
            Uri.parse('$baseUrl/Usuario/Idiomas'),
            headers: _cabecalhos(token),
          )
          .timeout(const Duration(seconds: 15));
      verificarSessao(r);
      final corpo = _json(r);
      return r.statusCode == 200 && corpo is Map<String, dynamic>
          ? corpo
          : null;
    } catch (_) {
      return null;
    }
  }

  /// Salva o idioma praticado e o idioma do app na conta.
  static Future<bool> atualizarIdiomas(
    String token, {
    required String aprendizado,
    required String nativo,
  }) async {
    try {
      final response = await http
          .put(
            Uri.parse('$baseUrl/Usuario/Idiomas'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({'aprendizado': aprendizado, 'nativo': nativo}),
          )
          .timeout(const Duration(seconds: 15));
      verificarSessao(response);
      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }

  /// Ranking 'geral', 'semanal' ou 'mensal'. Devolve o objeto 'dados' do
  /// backend ({top3, usuarioAtual}) ou null se der erro.
  static Future<Map<String, dynamic>?> buscarRanking(
    String token,
    String tipo, {
    bool soAmigos = false,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/Usuario/Ranking').replace(
        queryParameters: {'tipo': tipo, if (soAmigos) 'escopo': 'amigos'},
      );
      final response = await http
          .get(uri, headers: {'Authorization': 'Bearer $token'})
          .timeout(const Duration(seconds: 15));
      verificarSessao(response);
      if (response.statusCode != 200) return null;

      final body = jsonDecode(response.body);
      final dados = body is Map ? body['dados'] : null;
      return dados is Map<String, dynamic> ? dados : null;
    } catch (e) {
      return null;
    }
  }

  static Future<bool> reiniciarChat({
    required String token,
    required String nomePersona,
  }) async {
    try {
      final uri = Uri.parse(
        '$baseUrl/Chat/ReiniciarChat?nomePersona=${Uri.encodeComponent(nomePersona)}',
      );
      final response = await http
          .delete(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(const Duration(seconds: 10));
      verificarSessao(response);
      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }
}

class ApiResponse {
  final bool sucesso;
  final String mensagem;
  final dynamic dados;

  ApiResponse({required this.sucesso, required this.mensagem, this.dados});
}

class XpInfo {
  final int nivel;
  final int xpTotal;
  final int xpDoNivel;
  final int xpNecessarioProximoNivel;

  XpInfo({
    required this.nivel,
    required this.xpTotal,
    required this.xpDoNivel,
    required this.xpNecessarioProximoNivel,
  });
}
