part of 'ringo_animado.dart';

double _clamp(double v, [double a = 0, double b = 1]) =>
    v < a ? a : (v > b ? b : v);
double _lerp(double a, double b, double t) => a + (b - a) * t;
double _suave(double t) {
  t = _clamp(t);
  return t * t * (3 - 2 * t);
}

double _saiu(double t) => 1 - math.pow(1 - _clamp(t), 3).toDouble();
double _entrou(double t) => math.pow(_clamp(t), 2).toDouble();
double _janela(double t, double a, double b) => _clamp((t - a) / (b - a));
double _pulso(double t, double a, double b) =>
    math.sin(math.pi * _janela(t, a, b));

/// A pose do Ringo num quadro. Tudo em pixels da imagem original.
class _Pose {
  double y = 0, sx = 1, sy = 1, tilt = 0;
  double cobre = 0, px = 0, py = 0, feliz = 0;
  double sorriso = 1, extra = 0, abre = 0, onda = 0, o = 0;
  double sobE = 0, sobD = 0, bochecha = 0;
  double maoE = 0, maoD = 0, maoAlta = 0, pesJuntos = 0, acena = 0;
  bool olhar = true;
}

/// Efeitos em volta do Ringo (estrelas, corações, balões, ondas e "z").
class _Efeitos {
  List<double> estrelas = const [];
  double? coracoes, baloes, ondas, zs;
}

/// Calcula a pose do Ringo a cada quadro: a coreografia de cada estado,
/// mais a "vida de fundo" (respirar, piscar, olhar em volta), sempre com
/// transições suaves.
class _MotorRingo {
  final math.Random _rnd;
  _MotorRingo(this._rnd) : _relogio = _rnd.nextDouble() * 10;

  final pose = _Pose();
  var efeitos = _Efeitos();
  double _relogio;
  double _tEstado = 0, _tReacao = 0;
  RingoEstado _estado = RingoEstado.parado;
  RingoEstado? _reacao;

  // Piscar e olhar em volta.
  late double _proxPiscada = _relogio + 0.6 + _rnd.nextDouble() * 2;
  double _piscadaIni = -1;
  bool _duplo = false;
  late double _proxOlhar = _relogio + 1 + _rnd.nextDouble() * 2;
  Offset _olharAlvo = Offset.zero;

  static const _duracaoReacao = {
    RingoEstado.oi: 2.9,
    RingoEstado.acertou: 1.95,
    RingoEstado.corrigindo: 3.1,
    RingoEstado.comemorando: 4.0,
  };

  RingoEstado get estadoEfetivo => _reacao ?? _estado;

  void trocarEstado(RingoEstado e) {
    if (e == _estado) return;
    _estado = e;
    _tEstado = 0;
  }

  void reagir(RingoEstado r) {
    _reacao = r;
    _tReacao = 0;
  }

  double get relogio => _relogio;

  void avancar(double dt, {required String persona}) {
    _relogio += dt;
    _tEstado += dt;
    if (_reacao != null) {
      _tReacao += dt;
      if (_tReacao >= (_duracaoReacao[_reacao] ?? 2.0)) _reacao = null;
    }
    _quadro(dt, persona, aleatorio: true);
  }

  /// Uma pose representativa, sem movimento ("reduzir movimento" ou
  /// [RingoAnimado.animar] falso).
  void posePronta({required String persona}) {
    const t = {
      RingoEstado.oi: 1.0,
      RingoEstado.acertou: 0.35,
      RingoEstado.comemorando: 0.3,
      RingoEstado.corrigindo: 0.8,
      RingoEstado.saudade: 2.0,
      RingoEstado.pensando: 2.0,
    };
    final e = estadoEfetivo;
    _tEstado = t[e] ?? 0;
    _tReacao = t[e] ?? 0;
    _piscadaIni = -1;
    _olharAlvo = Offset.zero;
    for (var i = 0; i < 40; i++) {
      _quadro(0.05, persona, aleatorio: false, respirar: false);
    }
  }

  double _cobrePiscada() {
    if (_piscadaIni < 0) return 0;
    final u = (_relogio - _piscadaIni) / 0.17;
    if (u >= 1) {
      if (_duplo) {
        _duplo = false;
        _piscadaIni = _relogio + 0.08;
      } else {
        _piscadaIni = -1;
      }
      return 0;
    }
    if (u < 0) return 0;
    return u < 0.45 ? _saiu(u / 0.45) : 1 - _suave((u - 0.45) / 0.55);
  }

  void _quadro(
    double dt,
    String persona, {
    required bool aleatorio,
    bool respirar = true,
  }) {
    final estado = estadoEfetivo;
    final t = _reacao != null ? _tReacao : _tEstado;
    final a = _alvo(estado, t, persona, respirar);

    if (aleatorio) {
      if (a.olhar && _relogio > _proxOlhar) {
        const opcoes = [
          Offset.zero,
          Offset.zero,
          Offset(9, 0),
          Offset(-9, 0),
          Offset(5, -5),
          Offset(-6, 4),
          Offset(3, 6),
        ];
        _olharAlvo = opcoes[_rnd.nextInt(opcoes.length)];
        _proxOlhar = _relogio + 1.4 + _rnd.nextDouble() * 2.4;
      }
      if (_relogio > _proxPiscada &&
          _piscadaIni < 0 &&
          estado != RingoEstado.saudade) {
        _piscadaIni = _relogio;
        _duplo = _rnd.nextDouble() < 0.2;
        _proxPiscada = _relogio + 2.2 + _rnd.nextDouble() * 3.3;
      }
    }
    if (!a.olhar) _olharAlvo = Offset.zero;
    if (a.olhar) {
      a.px = _olharAlvo.dx;
      a.py = _olharAlvo.dy;
    }

    final rapido = 1 - math.exp(-dt * 26);
    final medio = 1 - math.exp(-dt * 12);
    final lento = 1 - math.exp(-dt * 7);
    final p = pose;
    p.y = _lerp(p.y, a.y, rapido);
    p.sx = _lerp(p.sx, a.sx, rapido);
    p.sy = _lerp(p.sy, a.sy, rapido);
    p.tilt = _lerp(p.tilt, a.tilt, medio);
    p.px = _lerp(p.px, a.px, medio);
    p.py = _lerp(p.py, a.py, medio);
    p.sobE = _lerp(p.sobE, a.sobE, medio);
    p.sobD = _lerp(p.sobD, a.sobD, medio);
    p.maoE = _lerp(p.maoE, a.maoE, medio);
    p.maoD = _lerp(p.maoD, a.maoD, medio);
    p.maoAlta = _lerp(p.maoAlta, a.maoAlta, medio);
    p.pesJuntos = _lerp(p.pesJuntos, a.pesJuntos, medio);
    p.feliz = _lerp(p.feliz, a.feliz, rapido);
    p.abre = _lerp(p.abre, a.abre, rapido);
    p.onda = _lerp(p.onda, a.onda, rapido);
    p.o = _lerp(p.o, a.o, rapido);
    p.sorriso = _lerp(p.sorriso, a.sorriso, rapido);
    p.extra = _lerp(p.extra, a.extra, rapido);
    p.cobre = _lerp(p.cobre, a.cobre, lento);
    p.bochecha = _lerp(p.bochecha, a.bochecha, lento);
    p.acena = a.acena;
    _cobreAtual = math.max(p.cobre, aleatorio ? _cobrePiscada() : 0);
  }

  double _cobreAtual = 0;

  /// Quanto as pálpebras cobrem os olhos agora (estado + piscada).
  double get cobre => _cobreAtual;

  /// A pose-alvo de cada estado no tempo [t].
  _Pose _alvo(RingoEstado estado, double t, String persona, bool respirar) {
    final a = _Pose();
    final fx = _Efeitos();
    final T = _relogio;
    if (respirar) {
      final per = estado == RingoEstado.saudade ? 5.0 : 3.6;
      final amp = estado == RingoEstado.saudade ? 0.02 : 0.011;
      final r = math.sin(2 * math.pi * T / per);
      a.sy = 1 + amp * r;
      a.sx = 1 - amp * 0.6 * r;
    }
    final romantico = persona == 'Boyfriend' || persona == 'Girlfriend';
    switch (estado) {
      case RingoEstado.parado:
        break;
      case RingoEstado.oi:
        final u = t % 3.6;
        final mao =
            _suave(_janela(u, 0, 0.35)) * (1 - _suave(_janela(u, 2.3, 2.7)));
        // O Boyfriend acena com a outra mão: a direita segura a rosa.
        if (persona == 'Boyfriend') {
          a.maoE = mao;
        } else {
          a.maoD = mao;
        }
        a.acena = math.sin(2 * math.pi * 2.4 * math.max(0, u - 0.3)) * mao;
        a.feliz =
            _suave(_janela(u, 0.15, 0.4)) * (1 - _suave(_janela(u, 2.4, 2.8)));
        a.abre = 0.4 * a.feliz;
        a.extra = 0.35 * a.feliz;
        a.bochecha = 0.7 * a.feliz;
        a.tilt = (persona == 'Boyfriend' ? -3 : 3) * mao;
        a.y = -16 * _pulso(u, 0, 0.32);
        a.olhar = false;
      case RingoEstado.falando:
        final silaba =
            0.5 +
            0.5 *
                math.sin(2 * math.pi * 3.3 * T) *
                math.sin(2 * math.pi * 1.27 * T + 1.1);
        final pausa = math.sin(2 * math.pi * 0.42 * T) > -0.55 ? 1.0 : 0.15;
        a.abre = _clamp(0.12 + 0.7 * silaba) * pausa;
        a.y = -5 * a.abre;
        a.tilt = 2.2 * math.sin(2 * math.pi * 0.33 * T);
        a.sobE = a.sobD = 0.35 * math.max(0, math.sin(2 * math.pi * 0.5 * T));
        a.extra = 0.15;
      case RingoEstado.ouvindo:
        a.tilt = 9 + 1.6 * math.sin(2 * math.pi * 0.45 * T);
        a.px = 9;
        a.py = -6;
        a.olhar = false;
        a.y = 3 * math.max(0, math.sin(2 * math.pi * 0.9 * T));
        a.sorriso = 0.75;
        a.sobE = a.sobD = 0.25;
        fx.ondas = T;
      case RingoEstado.pensando:
        a.tilt = -5 + 1.5 * math.sin(2 * math.pi * 0.3 * T);
        a.px = -11 + 2 * math.sin(2 * math.pi * 0.2 * T);
        a.py = -13;
        a.olhar = false;
        a.sobE = 1;
        a.sobD = 0.45;
        // Com os lábios da Girlfriend, um sorrisinho em vez do "o".
        if (persona == 'Girlfriend') {
          a.sorriso = 0.35;
        } else {
          a.o = 0.6;
          a.sorriso = 0.4;
        }
        fx.baloes = t;
      case RingoEstado.acertou:
        final u = t % 2.4;
        if (u < 0.16) {
          final e = _saiu(u / 0.16);
          a.sy *= 1 - 0.12 * e;
          a.sx *= 1 + 0.09 * e;
        } else if (u < 0.5) {
          final e = _janela(u, 0.16, 0.5);
          a.y = -150 * _saiu(e);
          a.sy = 1.10 - 0.10 * e;
          a.sx = 0.94 + 0.06 * e;
          a.pesJuntos = 1;
        } else if (u < 0.82) {
          final e = _janela(u, 0.5, 0.82);
          a.y = -150 * (1 - _entrou(e));
          a.sy = 1 + 0.05 * e;
          a.sx = 1 - 0.03 * e;
          a.pesJuntos = 1;
        } else if (u < 0.98) {
          final e = _janela(u, 0.82, 0.98);
          a.sy = 1 - 0.14 * math.sin(math.pi * e);
          a.sx = 1 + 0.10 * math.sin(math.pi * e);
        } else if (u < 1.5) {
          final e = _janela(u, 0.98, 1.5);
          a.sy = 1 + 0.045 * math.sin(2 * math.pi * 1.5 * e) * math.exp(-4 * e);
          a.sx = 2 - a.sy;
        }
        a.feliz =
            _suave(_janela(u, 0.04, 0.14)) *
            (1 - _suave(_janela(u, 1.7, 1.95)));
        a.abre = 0.55 * a.feliz;
        a.extra = 0.5 * a.feliz;
        a.bochecha = a.feliz;
        a.olhar = false;
        if (romantico) {
          fx.coracoes = u;
        } else {
          fx.estrelas = [u - 0.45];
        }
      case RingoEstado.corrigindo:
        final u = t % 3.4;
        a.tilt =
            7 *
            _suave(_janela(u, 0, 0.35)) *
            (1 - _suave(_janela(u, 1.7, 2.1)));
        final hmm = 1 - _suave(_janela(u, 1.6, 1.9));
        a.onda = hmm;
        a.sorriso = 1 - hmm;
        a.extra = 0.3 * (1 - hmm);
        a.sobE = hmm;
        a.sobD = 0.25 * hmm;
        if (u < 1.3) {
          a.px = 6;
          a.py = 9;
        }
        a.olhar = false;
        a.y = 7 * _pulso(u, 1.15, 1.4) + 6 * _pulso(u, 1.45, 1.7);
        a.bochecha = 0.4 * (1 - hmm);
      case RingoEstado.comemorando:
        final u = t % 2.0, h = u % 1;
        a.y = -95 * math.sin(math.pi * _clamp(h / 0.6));
        if (h > 0.6 && h < 0.78) {
          final e = _janela(h, 0.6, 0.78);
          a.sy = 1 - 0.12 * math.sin(math.pi * e);
          a.sx = 1 + 0.09 * math.sin(math.pi * e);
        }
        a.tilt = (u < 1 ? 9 : -9) * math.sin(math.pi * _clamp(h / 0.6));
        a.maoE = a.maoD = 1;
        a.maoAlta = 1;
        a.acena = math.sin(2 * math.pi * 5 * T);
        a.feliz = 1;
        a.abre = 0.7;
        a.extra = 0.6;
        a.bochecha = 1;
        a.olhar = false;
        fx.estrelas = [u, u - 1];
      case RingoEstado.saudade:
        final u = t % 5;
        final cai = _suave(_janela(u, 0, 3));
        final acorda =
            _suave(_janela(u, 3, 3.15)) * (1 - _suave(_janela(u, 3.6, 4.6)));
        a.cobre = _clamp(0.5 + 0.35 * cai - 0.45 * acorda);
        a.tilt = -6 * cai * (1 - acorda);
        a.y = 6 * cai * (1 - acorda);
        a.py = 7;
        a.olhar = false;
        a.sorriso = 0.35;
        fx.zs = T;
    }
    efeitos = fx;
    return a;
  }
}
