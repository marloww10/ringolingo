#!/usr/bin/env python3
"""Gera os sons do app em lib/assets/sons/ (sintetizados aqui, sem
direitos de terceiros). Para mudar um som, ajuste a receita e rode:
    python3 tool/gerar_sons.py
Precisa do ffmpeg para converter para .mp3 (menor e toca em Android, iOS e web);
sem ele, fica .wav.
"""
import math, os, shutil, struct, subprocess, wave

TAXA = 44100
PASTA = os.path.join(os.path.dirname(__file__), '..', 'lib', 'assets', 'sons')

# Notas (Hz)
C5, E5, G5, A5 = 523.25, 659.25, 783.99, 880.00
C6, D6, E6, G6, A6 = 1046.5, 1174.7, 1318.5, 1568.0, 1760.0
C7 = 2093.0


def nota(freq, dur, vol=0.5, decai=8.0, ataque=0.004, brilho=0.35, deslize=0.0):
    """Uma nota "de sininho": seno + harmônicos, ataque curto e queda suave."""
    n = int(TAXA * dur)
    out = []
    fase = 0.0
    for i in range(n):
        t = i / TAXA
        f = freq * (1 + deslize * t / dur)
        fase += 2 * math.pi * f / TAXA
        env = min(1.0, t / ataque) * math.exp(-decai * t)
        s = (math.sin(fase) + brilho * math.sin(2 * fase) * math.exp(-decai * t)
             + 0.12 * math.sin(3 * fase) * math.exp(-2 * decai * t))
        out.append(vol * env * s / (1 + brilho + 0.12))
    return out


def silencio(dur):
    return [0.0] * int(TAXA * dur)


def mixar(*faixas):
    """Soma faixas (lista de (inicio_seg, amostras))."""
    fim = max(int(TAXA * ini) + len(a) for ini, a in faixas)
    out = [0.0] * fim
    for ini, a in faixas:
        k = int(TAXA * ini)
        for i, v in enumerate(a):
            out[k + i] += v
    return out


def arpejo(notas, passo, dur, vol, decai):
    return mixar(*[(i * passo, nota(f, dur, vol, decai)) for i, f in enumerate(notas)])


RECEITAS = {
    # Toque de botão: um "tic" curtinho e baixo.
    'toque': lambda: nota(G6, 0.035, vol=0.18, decai=90, brilho=0.1),
    # Enviar mensagem: um "pop" que sobe.
    'enviar': lambda: nota(A5, 0.11, vol=0.45, decai=30, deslize=0.6, brilho=0.2),
    # Resposta do Ringo: dois toques suaves.
    'resposta': lambda: mixar((0, nota(E6, 0.18, 0.32, 16)), (0.085, nota(A6, 0.22, 0.30, 14))),
    # Correção: um toque neutro e gentil (nada de "erro").
    'correcao': lambda: mixar((0, nota(G5, 0.25, 0.30, 11)), (0.1, nota(C6, 0.25, 0.26, 11))),
    # Ganhou XP: brilho rápido.
    'xp': lambda: arpejo([C6, E6, G6, C7], 0.045, 0.16, 0.26, 20),
    # Passo da cena concluído.
    'passo': lambda: arpejo([G5, D6], 0.07, 0.22, 0.32, 13),
    # Missão concluída (e fim de cena).
    'missao': lambda: arpejo([C5, E5, G5, C6, E6], 0.075, 0.45, 0.30, 7),
    # Conquista: arpejo e acorde que fica soando.
    'conquista': lambda: mixar(
        (0, arpejo([G5, C6, E6, G6], 0.08, 0.3, 0.28, 9)),
        (0.36, mixar((0, nota(C6, 0.9, 0.22, 3.2)), (0, nota(E6, 0.9, 0.18, 3.2)), (0, nota(G6, 0.9, 0.16, 3.2)))),
    ),
    # Subiu de nível: subida longa e acorde final.
    'nivel': lambda: mixar(
        (0, arpejo([C5, E5, G5, C6, E6, G6], 0.07, 0.3, 0.26, 9)),
        (0.45, mixar((0, nota(C6, 1.1, 0.22, 2.6)), (0, nota(E6, 1.1, 0.19, 2.6)),
                     (0, nota(G6, 1.1, 0.17, 2.6)), (0, nota(C7, 1.1, 0.12, 2.6)))),
    ),
}


def salvar_wav(caminho, amostras):
    pico = max(1e-9, max(abs(v) for v in amostras))
    ganho = min(1.0, 0.9 / pico)  # nunca distorce
    # 15 ms de saída suave para não estalar no fim.
    fade = int(TAXA * 0.015)
    with wave.open(caminho, 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(TAXA)
        quadros = bytearray()
        for i, v in enumerate(amostras):
            f = min(1.0, (len(amostras) - i) / fade)
            quadros += struct.pack('<h', int(max(-1, min(1, v * ganho * f)) * 32767))
        w.writeframes(bytes(quadros))


def main():
    os.makedirs(PASTA, exist_ok=True)
    tem_ffmpeg = shutil.which('ffmpeg') is not None
    for nome, receita in RECEITAS.items():
        wav = os.path.join(PASTA, nome + '.wav')
        salvar_wav(wav, receita())
        if tem_ffmpeg:
            mp3 = os.path.join(PASTA, nome + '.mp3')
            subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', wav,
                            '-c:a', 'libmp3lame', '-q:a', '4', mp3], check=True)
            os.remove(wav)
    print(f'{len(RECEITAS)} sons gerados em lib/assets/sons/')


if __name__ == '__main__':
    main()
