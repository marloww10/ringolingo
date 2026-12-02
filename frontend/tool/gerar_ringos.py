#!/usr/bin/env python3
"""Gera as camadas e as medidas dos Ringos animados.

O Ringo básico (corpo, anel, olhos, pupilas, boca e pés) é desenhado por
código no app (lib/widgets/ringo/ringo_animado.dart), com as medidas exatas
das imagens originais em backend/wwwroot/personas/. Tudo o que sobra na
imagem (gravata, óculos, rosa, cabelo, lábios...) vira uma camada PNG com os
pixels originais, em lib/assets/ringos/. As medidas vão para
lib/widgets/ringo/ringo_dados.dart.

Se um desenho original mudar, ajuste as medidas abaixo e rode:
    python3 tool/gerar_ringos.py
Precisa do Pillow (pip install pillow).
"""
import math
import os

from PIL import Image

RAIZ = os.path.abspath(os.path.join(os.path.dirname(__file__), '..'))
ORIGINAIS = os.path.join(RAIZ, '..', 'backend', 'wwwroot', 'personas')
SAIDA = os.path.join(RAIZ, 'lib', 'assets', 'ringos')
DART = os.path.join(RAIZ, 'lib', 'widgets', 'ringo', 'ringo_dados.dart')

# Cores do Ringo básico (iguais às das imagens originais).
FILL = (0x4d, 0xa3, 0xff)
RING = (0x58, 0x98, 0xff)
FEET = (0x3b, 0x4c, 0xc5)
WHITE = (255, 255, 255)
BLACK = (0, 0, 0)
BASE = [FILL, RING, FEET, WHITE, BLACK]

# Raios: olho, pé, corpo (com o anel) e miolo do corpo.
RE, RF, RO, RI = 50, 62, 253, 225

# Medidas de cada Ringo, em pixels da imagem original.
RINGOS = [
    dict(n='BestFriend', f='ringoBestFriend.png', c=(252.5, 253),
         eyes=[(151.5, 187.5), (346.5, 187.5)], feet=[(150.5, 534.5), (358.5, 534.5)],
         boca='sorriso', dx=0, dy=0),
    dict(n='Garçom', f='ringoGarçom.png', c=(252.5, 253),
         eyes=[(151.5, 187.5), (346.5, 187.5)], feet=[(130.5, 532.5), (358.5, 532.5)],
         boca='sorriso', dx=0, dy=0),
    dict(n='Entrevistador', f='ringoEntrevistador.png', c=(252.5, 253),
         eyes=[(151.5, 187.5), (346.5, 187.5)], feet=[(138.5, 532.5), (366.5, 532.5)],
         boca='reta', dx=0, dy=0),
    dict(n='Boyfriend', f='ringoBoyfriend.png', c=(252.5, 253),
         eyes=[(151.5, 187.5), (346.5, 187.5)], feet=[(150.5, 534.5), (358.5, 534.5)],
         boca='sorriso', dx=0, dy=0),
    dict(n='Girlfriend', f='ringoGirlfriend.png', c=(258.5, 322.5),
         eyes=[(157.5, 258), (352.5, 258)], feet=[(156.5, 604.5), (364.5, 604.5)],
         boca='sorriso', dx=6, dy=70),
]


def dist_segmento(p, a, b):
    ab = [b[i] - a[i] for i in range(3)]
    ap = [p[i] - a[i] for i in range(3)]
    tamanho = sum(v * v for v in ab) or 1
    t = max(0, min(1, sum(ap[i] * ab[i] for i in range(3)) / tamanho))
    return math.sqrt(sum((ap[i] - t * ab[i]) ** 2 for i in range(3)))


def longe_da_base(rgb):
    """Cor que não é nenhuma cor do Ringo básico, nem mistura de duas delas."""
    return min(dist_segmento(rgb, a, b)
               for i, a in enumerate(BASE) for b in BASE[i:]) > 55


def separar(r):
    im = Image.open(os.path.join(ORIGINAIS, r['f'])).convert('RGBA')
    W, H = im.size
    px = im.load()
    cx, cy = r['c']
    dx, dy = r['dx'], r['dy']
    if r['boca'] == 'sorriso':
        boca = (181 + dx - 6, 316 + dy - 6, 329 + dx + 6, 380 + dy + 18)
    else:
        boca = (174 - 4, 348 - 4, 339 + 4, 359 + 4)

    def esperado(x, y):
        """Cor do Ringo básico neste pixel e a distância até a borda mais perto."""
        bordas = []
        cor = None
        d = math.hypot(x - cx, y - cy)
        bordas += [abs(d - RO), abs(d - RI)]
        if d < RO:
            cor = RING
        if d < RI:
            cor = FILL
        # Os pés ficam por cima do corpo.
        for fx, fy in r['feet']:
            d = math.hypot(x - fx, y - fy)
            bordas.append(abs(d - RF))
            if d < RF:
                cor = FEET
        for ex, ey in r['eyes']:
            if math.hypot(x - ex, y - ey) < RE + 3:
                return 'olho', 0
        if boca[0] <= x <= boca[2] and boca[1] <= y <= boca[3]:
            return 'boca', 0
        return cor, min(bordas)

    acessorio = [[0] * W for _ in range(H)]
    labios = [[0] * W for _ in range(H)]
    for y in range(H):
        for x in range(W):
            p = px[x, y]
            if p[3] < 8:
                continue
            cor, borda = esperado(x, y)
            rgb = p[:3]
            if cor == 'olho':
                if longe_da_base(rgb):  # ex.: cabelo por cima do olho
                    acessorio[y][x] = 1
                continue
            if cor == 'boca':
                # Na boca, tudo o que não é o traço preto é dos lábios.
                if longe_da_base(rgb) or (rgb[0] > 100 and rgb[0] > rgb[2] + 30):
                    labios[y][x] = 1
                continue
            if borda < 2.5:  # borda suavizada do desenho básico
                continue
            if cor is None:
                acessorio[y][x] = 1 if p[3] > 40 else 0
            elif sum(abs(rgb[i] - cor[i]) for i in range(3)) > 40 or p[3] < 200:
                acessorio[y][x] = 1

    def dilatar(m):
        """Inclui a borda suavizada em volta do acessório."""
        out = [linha[:] for linha in m]
        for y in range(1, H - 1):
            for x in range(1, W - 1):
                if m[y][x] or not any(m[y + a][x + b] for a in (-1, 0, 1) for b in (-1, 0, 1)):
                    continue
                p = px[x, y]
                if p[3] < 8:
                    continue
                cor, _ = esperado(x, y)
                if cor in ('olho', 'boca'):
                    continue
                if cor is None or sum(abs(p[i] - cor[i]) for i in range(3)) > 12:
                    out[y][x] = 1
        return out

    acessorio = dilatar(dilatar(acessorio))
    camadas = {}
    for nome, m in (('acessorio', acessorio), ('labios', labios)):
        pts = [(x, y) for y in range(H) for x in range(W) if m[y][x]]
        if len(pts) < 30:
            continue
        x0 = min(p[0] for p in pts); x1 = max(p[0] for p in pts)
        y0 = min(p[1] for p in pts); y1 = max(p[1] for p in pts)
        out = Image.new('RGBA', (x1 - x0 + 1, y1 - y0 + 1), (0, 0, 0, 0))
        po = out.load()
        for x, y in pts:
            po[x - x0, y - y0] = px[x, y]
        arq = f"{arquivo(r['n'])}_{nome}.png"
        out.save(os.path.join(SAIDA, arq), optimize=True)
        camadas[nome] = dict(arq=arq, x=x0, y=y0, w=x1 - x0 + 1, h=y1 - y0 + 1, n=len(pts))
    return camadas


def arquivo(nome):
    return nome.lower().replace('ç', 'c')


def camada_dart(c):
    if not c:
        return 'null'
    return f"RingoCamada('lib/assets/ringos/{c['arq']}', {c['x']}, {c['y']}, {c['w']}, {c['h']})"


def main():
    os.makedirs(SAIDA, exist_ok=True)
    linhas = [
        '// GERADO por tool/gerar_ringos.py. Não edite à mão.',
        '// Medidas em pixels das imagens originais (backend/wwwroot/personas/).',
        "part of 'ringo_animado.dart';",
        '',
        'const Map<String, RingoDados> _dadosRingos = {',
    ]
    for r in RINGOS:
        camadas = separar(r)
        print(r['n'], {k: (v['arq'], v['n']) for k, v in camadas.items()})
        (cx, cy) = r['c']
        (e1, e2) = r['eyes']
        (f1, f2) = r['feet']
        linhas += [
            f"  '{r['n']}': RingoDados(",
            f'    centro: Offset({cx}, {cy}),',
            f'    olhos: [Offset({e1[0]}, {e1[1]}), Offset({e2[0]}, {e2[1]})],',
            f'    pes: [Offset({f1[0]}, {f1[1]}), Offset({f2[0]}, {f2[1]})],',
            f"    bocaReta: {'true' if r['boca'] == 'reta' else 'false'},",
            f"    deslocamento: Offset({r['dx']}, {r['dy']}),",
            f"    acessorio: {camada_dart(camadas.get('acessorio'))},",
            f"    labios: {camada_dart(camadas.get('labios'))},",
            '  ),',
        ]
    linhas.append('};')
    with open(DART, 'w', encoding='utf-8') as f:
        f.write('\n'.join(linhas) + '\n')
    print('lib/widgets/ringo/ringo_dados.dart gerado')


if __name__ == '__main__':
    main()
