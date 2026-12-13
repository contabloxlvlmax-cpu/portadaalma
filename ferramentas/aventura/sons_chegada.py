# Soulgate Aventura — "chegada": fanfarra curta para a primeira vez que o Thalion sai da Guilda e vê a Vila de Arinar.
# Sopros quentes (ré maior: Ré -> Sol -> Lá -> Ré alto), cordas por baixo, sininhos subindo e um eco de salão.
# Uso: python3 -I ferramentas/aventura/sons_chegada.py
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from sons_combate import t_, filtro, eco, salvar, SR

def hz(n):  # n = semitons a partir do Lá 440
    return 440.0 * 2 ** (n / 12.0)

def sopro(f, dur, ataque=0.08, sol=0.9):
    t = t_(dur)
    vib = 1 + 0.004 * np.sin(2 * np.pi * 5.2 * t) * np.clip((t - 0.25) / 0.3, 0, 1)
    fase = 2 * np.pi * f * np.cumsum(vib) / SR
    s = sum(np.sin(fase * k) / k ** 1.25 for k in range(1, 9))           # serra suave (metal)
    env = np.clip(t / ataque, 0, 1) * (sol + (1 - sol) * np.exp(-t / 0.25)) * np.clip((dur - t) / 0.35, 0, 1)
    return filtro(s * env, 2600, "low")

def corda(f, dur):
    t = t_(dur)
    s = sum(np.sin(2 * np.pi * f * (1 + d) * t) for d in (-0.003, 0.0, 0.0035)) / 3
    s += 0.35 * np.sin(4 * np.pi * f * t)
    return s * np.clip(t / 0.4, 0, 1) * np.clip((dur - t) / 0.6, 0, 1)

def sino(f, dur=1.6):
    t = t_(dur)
    s = np.sin(2 * np.pi * f * t) + 0.5 * np.sin(2 * np.pi * f * 2.76 * t) * np.exp(-t / 0.3) + 0.25 * np.sin(2 * np.pi * f * 5.4 * t) * np.exp(-t / 0.15)
    return s * np.exp(-t / 0.7) * np.clip(t / 0.002, 0, 1)

def junta(partes, dur):
    out = np.zeros(int(dur * SR))
    for ini, x, g in partes:
        a = int(ini * SR)
        b = min(out.size, a + x.size)
        out[a:b] += x[: b - a] * g
    return out

if __name__ == "__main__":
    D = -7          # Ré (abaixo do Lá 440)
    acordes = [      # (início, duração, notas em semitons a partir do Ré)
        (0.00, 0.75, [0, 4, 7]),       # Ré
        (0.70, 0.55, [5, 9, 12]),      # Sol
        (1.20, 0.55, [7, 11, 14]),     # Lá
        (1.70, 2.40, [12, 16, 19]),    # Ré alto (segura)
    ]
    partes = []
    for ini, dur, notas in acordes:
        for k, n in enumerate(notas):
            partes.append((ini, sopro(hz(D + n - 12), dur + 0.1), 0.32 if k == 0 else 0.22))
        partes.append((ini, corda(hz(D + notas[0] - 24), dur + 0.4), 0.25))
    # melodia por cima (trompa): Ré - Fá# - Lá ... Ré
    for ini, n, dur in [(0.0, 12, 0.7), (0.7, 16, 0.5), (1.2, 19, 0.5), (1.7, 24, 2.2)]:
        partes.append((ini, sopro(hz(D + n - 12), dur, 0.05, 0.85), 0.3))
    # sininhos subindo no acorde final
    for i, n in enumerate([24, 28, 31, 36, 40]):
        partes.append((1.75 + i * 0.09, sino(hz(D + n)), 0.12))
    # tímpano suave no começo e no final
    for ini in (0.0, 1.7):
        t = t_(0.8)
        timp = np.sin(2 * np.pi * 73 * t * (1 + 0.15 * np.exp(-t / 0.05))) * np.exp(-t / 0.35)
        partes.append((ini, timp, 0.5))
    x = junta(partes, 4.4)
    x = eco(eco(x, 0.21, 0.22), 0.37, 0.15)
    salvar("chegada", x, 0.85)
    print("ok")
