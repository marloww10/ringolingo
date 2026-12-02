import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AuthProvider {
  static final AuthProvider _instance = AuthProvider._internal();
  factory AuthProvider() => _instance;
  AuthProvider._internal();

  /// O token de login fica no cofre do sistema (Keystore no Android,
  /// Keychain no iOS), criptografado, e não no SharedPreferences em texto puro.
  static const _cofre = FlutterSecureStorage();
  static const _chaveToken = 'token';

  static Future<void> _guardarToken(String? token) async {
    try {
      if (token == null) {
        await _cofre.delete(key: _chaveToken);
      } else {
        await _cofre.write(key: _chaveToken, value: token);
      }
    } catch (e) {
      // Plataforma sem cofre (ex.: Linux sem libsecret): o login vale só
      // enquanto o app está aberto.
      debugPrint('[auth] cofre indisponível: $e');
    }
  }

  static Future<String?> _lerToken() async {
    try {
      return await _cofre.read(key: _chaveToken);
    } catch (e) {
      debugPrint('[auth] cofre indisponível: $e');
      return null;
    }
  }

  String? _token;
  String? _nomeUsuario;
  int? _id;
  int? _nivel;
  int? _xpTotal;
  int? _xpDoNivel;
  int? _xpNecessarioProximoNivel;
  int? _streak;
  String? _fotoUrl;

  String? get token => _token;
  String? get nomeUsuario => _nomeUsuario;
  int? get id => _id;
  int? get nivel => _nivel;
  int? get xpTotal => _xpTotal;
  int? get xpDoNivel => _xpDoNivel;
  int? get xpNecessarioProximoNivel => _xpNecessarioProximoNivel;
  int? get streak => _streak;
  String? get fotoUrl => _fotoUrl;
  bool get estaLogado => _token != null;

  /// true = falta aceitar a versão atual dos Termos/Política (LGPD).
  bool _termosPendentes = false;
  bool get termosPendentes => _termosPendentes;

  Future<void> salvarSessao({
    required String token,
    required String nome,
    required int id,
    required int nivel,
    required int xpTotal,
    required int xpDoNivel,
    bool termosPendentes = false,
  }) async {
    _termosPendentes = termosPendentes;
    _token = token;
    _nomeUsuario = nome;
    _id = id;
    _nivel = nivel;
    _xpTotal = xpTotal;
    _xpDoNivel = xpDoNivel;
    await _persistir();
  }

  void atualizarXp(
    int nivel,
    int xpTotal,
    int xpDoNivel,
    int xpNecessarioProximoNivel,
  ) {
    _nivel = nivel;
    _xpTotal = xpTotal;
    _xpDoNivel = xpDoNivel;
    _xpNecessarioProximoNivel = xpNecessarioProximoNivel;
    _persistir();
  }

  void atualizarStreak(int streak) {
    _streak = streak;
    _persistir();
  }

  void atualizarFoto(String url) {
    _fotoUrl = url;
    _persistir();
  }

  void atualizarNome(String nome) {
    _nomeUsuario = nome;
    _persistir();
  }

  void marcarTermosAceitos() {
    _termosPendentes = false;
    _persistir();
  }

  void encerrarSessao() {
    _token = null;
    _nomeUsuario = null;
    _id = null;
    _nivel = null;
    _xpTotal = null;
    _xpDoNivel = null;
    _xpNecessarioProximoNivel = null;
    _streak = null;
    _termosPendentes = false;
    _limparPersistencia();
    _fotoUrl = null;
  }

  Future<void> _persistir() async {
    final prefs = await SharedPreferences.getInstance();
    if (_token != null) await _guardarToken(_token);
    if (_nomeUsuario != null) prefs.setString('nome', _nomeUsuario!);
    if (_id != null) prefs.setInt('id', _id!);
    if (_nivel != null) prefs.setInt('nivel', _nivel!);
    if (_xpTotal != null) prefs.setInt('xpTotal', _xpTotal!);
    if (_xpDoNivel != null) prefs.setInt('xpDoNivel', _xpDoNivel!);
    if (_xpNecessarioProximoNivel != null) {
      prefs.setInt('xpNecessario', _xpNecessarioProximoNivel!);
    }
    if (_streak != null) prefs.setInt('streak', _streak!);
    if (_fotoUrl != null) prefs.setString('fotoUrl', _fotoUrl!);
    prefs.setBool('termosPendentes', _termosPendentes);
  }

  Future<void> carregarSessao() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      _token = await _lerToken();
      // Versões antigas guardavam o token em texto puro: move para o cofre.
      final antigo = prefs.getString('token');
      if (antigo != null) {
        _token ??= antigo;
        await _guardarToken(_token);
        await prefs.remove('token');
      }
      _nomeUsuario = prefs.getString('nome');
      _nivel = prefs.getInt('nivel');
      _xpTotal = prefs.getInt('xpTotal');
      _xpDoNivel = prefs.getInt('xpDoNivel');
      _xpNecessarioProximoNivel = prefs.getInt('xpNecessario');
      _streak = prefs.getInt('streak');
      _fotoUrl = prefs.getString('fotoUrl');
      _termosPendentes = prefs.getBool('termosPendentes') ?? false;

      final idRaw = prefs.get('id');
      if (idRaw is int) {
        _id = idRaw;
      } else if (idRaw is String) {
        _id = int.tryParse(idRaw);
      } else {
        _id = null;
      }
    } catch (e) {
      await _limparPersistencia();
    }
  }

  Future<void> _limparPersistencia() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    await _guardarToken(null);
  }
}
