# Soulgate Aventura — SONS DE GAME FEEL (etapas 4, 5 e 7), síntese própria.
#   passo_madeira_0..3  passo em assoalho (oco, com estalo)        derrapar   frear correndo (arrasto de terra)
#   coracao             batimento (vida baixa)                      nivel      subiu de nível (acorde subindo + brilho)
# Uso: python3 -I ferramentas/aventura/sons_gamefeel.py
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from sons_combate import t_, filtro, varrer, eco, salvar, rng, SR


def nota(f, dur, dec=0.5, brilho=0.4):
    t = t_(dur)
    s = np.sin(2 * np.pi * f * t) + brilho * np.sin(4 * np.pi * f * t) + 0.2 * np.sin(6 * np.pi * f * t)
    return s * np.exp(-t / dec) * np.clip(t / 0.005, 0, 1)


def junta(partes, dur):
    out = np.zeros(int(dur * SR))
    for ini, x, g in partes:
        a = int(ini * SR)
        b = min(out.size, a + x.size)
        out[a:b] += x[: b - a] * g
    return out


if __name__ == "__main__":
    for i in range(4):
        t = t_(0.22)
        f0 = rng.uniform(150, 210)
        oco = sum(np.sin(2 * np.pi * f0 * k * t) * np.exp(-t / (0.06 / k)) / k for k in (1, 2.3, 3.7))
        estalo = filtro(rng.standard_normal(t.size), [1200, 4000], "band") * np.exp(-t / 0.012)
        rangido = np.sin(2 * np.pi * rng.uniform(500, 800) * t + 3 * np.sin(2 * np.pi * 30 * t)) * np.exp(-t / 0.05) * 0.15
        salvar("passo_madeira_%d" % i, oco * 0.9 + estalo * 0.6 + rangido, 0.7)
    t = t_(0.45)
    d = filtro(rng.standard_normal(t.size), [300, 2500], "band") * np.exp(-t / 0.18) * np.clip(t / 0.02, 0, 1)
    d += filtro(rng.standard_normal(t.size), 4000, "high") * np.exp(-t / 0.08) * 0.25
    salvar("derrapar", d, 0.6)
    t = t_(0.9)
    b = np.zeros_like(t)
    for ini, g in ((0.0, 1.0), (0.24, 0.7)):
        tt = np.clip(t - ini, 0, None)
        b += np.sin(2 * np.pi * 52 * tt) * np.exp(-tt / 0.07) * (t >= ini) * g
    salvar("coracao", filtro(b, 180), 0.85)
    nv = junta([(0.0, nota(392, 1.2, 0.6), 0.6), (0.1, nota(494, 1.2, 0.6), 0.6), (0.2, nota(587, 1.2, 0.6), 0.6),
                (0.32, nota(784, 2.0, 1.0, 0.5), 0.9), (0.32, nota(988, 2.0, 1.0, 0.3), 0.5), (0.32, nota(1175, 2.0, 1.0, 0.3), 0.4)], 2.6)
    t = t_(2.6)
    nv += varrer(rng.standard_normal(t.size), 1500, 7000, 0.5) * np.sin(np.pi * np.clip(t / 1.4, 0, 1)) ** 2 * 0.25
    salvar("nivel", eco(nv, 1.0, 0.3), 0.8)
    print("ok")
