/// XP de cada nível (o mesmo do servidor, XpService.XpPorNivel).
int xpNecessarioPorNivel(int nivel) {
  const tabela = {
    1: 200,
    2: 300,
    3: 450,
    4: 550,
    5: 700,
    6: 900,
    7: 1200,
    8: 1600,
    9: 2100,
    10: 2800,
    11: 3700,
    12: 5000,
    13: 6800,
    14: 9000,
    15: 12000,
    16: 16000,
    17: 21000,
    18: 28000,
    19: 37000,
    20: 50000,
  };
  return tabela[nivel] ?? 50000;
}

/// Quanto XP falta, do ponto atual, para chegar ao [nivelAlvo].
int xpAteNivel({
  required int nivelAtual,
  required int xpDoNivel,
  required int nivelAlvo,
}) {
  var total = 0;
  for (var n = nivelAtual; n < nivelAlvo; n++) {
    total += xpNecessarioPorNivel(n);
  }
  return (total - xpDoNivel).clamp(0, 999999);
}
