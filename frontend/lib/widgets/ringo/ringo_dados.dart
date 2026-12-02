// GERADO por tool/gerar_ringos.py. Não edite à mão.
// Medidas em pixels das imagens originais (backend/wwwroot/personas/).
part of 'ringo_animado.dart';

const Map<String, RingoDados> _dadosRingos = {
  'BestFriend': RingoDados(
    centro: Offset(252.5, 253),
    olhos: [Offset(151.5, 187.5), Offset(346.5, 187.5)],
    pes: [Offset(150.5, 534.5), Offset(358.5, 534.5)],
    bocaReta: false,
    deslocamento: Offset(0, 0),
    acessorio: null,
    labios: null,
  ),
  'Garçom': RingoDados(
    centro: Offset(252.5, 253),
    olhos: [Offset(151.5, 187.5), Offset(346.5, 187.5)],
    pes: [Offset(130.5, 532.5), Offset(358.5, 532.5)],
    bocaReta: false,
    deslocamento: Offset(0, 0),
    acessorio: RingoCamada(
      'lib/assets/ringos/garcom_acessorio.png',
      169,
      376,
      265,
      96,
    ),
    labios: null,
  ),
  'Entrevistador': RingoDados(
    centro: Offset(252.5, 253),
    olhos: [Offset(151.5, 187.5), Offset(346.5, 187.5)],
    pes: [Offset(138.5, 532.5), Offset(366.5, 532.5)],
    bocaReta: true,
    deslocamento: Offset(0, 0),
    acessorio: RingoCamada(
      'lib/assets/ringos/entrevistador_acessorio.png',
      14,
      112,
      478,
      360,
    ),
    labios: null,
  ),
  'Boyfriend': RingoDados(
    centro: Offset(252.5, 253),
    olhos: [Offset(151.5, 187.5), Offset(346.5, 187.5)],
    pes: [Offset(150.5, 534.5), Offset(358.5, 534.5)],
    bocaReta: false,
    deslocamento: Offset(0, 0),
    acessorio: RingoCamada(
      'lib/assets/ringos/boyfriend_acessorio.png',
      61,
      281,
      388,
      193,
    ),
    labios: null,
  ),
  'Girlfriend': RingoDados(
    centro: Offset(258.5, 322.5),
    olhos: [Offset(157.5, 258), Offset(352.5, 258)],
    pes: [Offset(156.5, 604.5), Offset(364.5, 604.5)],
    bocaReta: false,
    deslocamento: Offset(6, 70),
    acessorio: RingoCamada(
      'lib/assets/ringos/girlfriend_acessorio.png',
      2,
      49,
      484,
      211,
    ),
    labios: RingoCamada(
      'lib/assets/ringos/girlfriend_labios.png',
      222,
      420,
      72,
      45,
    ),
  ),
};
