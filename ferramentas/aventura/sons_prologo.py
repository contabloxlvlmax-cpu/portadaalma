# Soulgate Aventura — SONS DO PRÓLOGO (javali corrompido, diálogo, quadro de missões), síntese própria (nada copiado).
#   javali_grunhido_0..2  grunhidos de porco (pulsos graves com formantes)     javali_bufar     bufada forte (aviso da investida)
#   javali_guincho_0..1   guincho de dor                                         javali_investida arrancada (bufo + cascos)
#   javali_morte          guincho longo que cai                                  cristal_quebra   cristal de alma estilhaçando + sopro
#   sino                  sino da manhã (acordar)                                letra            "tique" das letras do diálogo
#   papel                 papel do quadro de missões                             carimbo          carimbo de "aceita"
#   item                  recebeu item (brilho subindo)                          missao           missão concluída (fanfarra curta)
# Uso: python3 -I ferramentas/aventura/sons_prologo.py   (numpy + scipy)  -> aventura/sons/*.wav
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from scipy.signal import lfilter
from sons_combate import t_, filtro, varrer, eco, salvar, rng, SR


def formantes(x, fs_ganhos):
    """filtro de formantes (voz de bicho): soma de passa-faixas"""
    y = np.zeros_like(x)
    for fc, larg, g in fs_ganhos:
        y += filtro(x, [fc - larg, fc + larg], "band") * g
    return y


def pulsos(t, f0, jitter=0.03):
    """trem de pulsos glotais (base da voz) com tremor"""
    fase = np.cumsum(f0 * (1 + jitter * rng.standard_normal(t.size).cumsum() / np.sqrt(t.size))) / SR
    return (np.sin(2 * np.pi * fase) > 0.85).astype(float) - 0.15


def grunhido(dur, f0, rouco=0.5):
    t = t_(dur)
    f = f0 * (1.0 + 0.25 * np.sin(np.pi * t / dur))
    src = pulsos(t, f) + rouco * rng.standard_normal(t.size) * 0.35
    v = formantes(src, ((420, 120, 1.0), (980, 200, 0.55), (2300, 400, 0.18)))
    env = np.clip(t / 0.03, 0, 1) * np.clip((dur - t) / 0.08, 0, 1)
    env *= 0.7 + 0.3 * np.sin(2 * np.pi * 9 * t) ** 2
    return v * env


def guincho(dur, f0, f1):
    t = t_(dur)
    f = f0 + (f1 - f0) * (t / dur) ** 0.7 + 60 * np.sin(2 * np.pi * 11 * t)
    fase = np.cumsum(f) / SR
    s = np.sin(2 * np.pi * fase) + 0.5 * np.sin(4 * np.pi * fase) + 0.3 * np.sin(6 * np.pi * fase)
    s += 0.25 * rng.standard_normal(t.size)
    s = formantes(s, ((1300, 300, 1.0), (2600, 500, 0.6), (4200, 700, 0.25)))
    env = np.clip(t / 0.02, 0, 1) * np.clip((dur - t) / (dur * 0.35), 0, 1)
    return s * env


def bufo(dur, forca=1.0):
    t = t_(dur)
    s = varrer(rng.standard_normal(t.size), 2600, 700, 0.8) * np.exp(-t / (dur * 0.35)) * np.clip(t / 0.01, 0, 1)
    ronco = grunhido(dur * 0.6, 70, 1.0)
    out = s * 1.2 * forca
    out[: ronco.size] += ronco * 0.6
    return out


def casco(n=6, dur=0.9):
    t = t_(dur)
    s = np.zeros_like(t)
    for k in range(n):
        p = int((0.08 + k * 0.12 + rng.uniform(-0.015, 0.015)) * SR)
        if p >= t.size - 2000:
            break
        bat = filtro(rng.standard_normal(1600), 900) * np.exp(-np.arange(1600) / SR / 0.012)
        s[p:p + 1600] += bat * (0.6 + 0.4 * rng.random())
    return s


def sino(dur=3.0, f=520.0):
    t = t_(dur)
    s = np.zeros_like(t)
    for r, a, dec in ((0.5, 0.5, 2.6), (1.0, 1.0, 2.0), (1.19, 0.45, 1.4), (1.5, 0.35, 1.2), (2.0, 0.3, 0.9), (2.74, 0.2, 0.5)):
        s += a * np.sin(2 * np.pi * f * r * t) * np.exp(-t / dec)
    s *= np.clip(t / 0.004, 0, 1)
    return eco(s, 1.2, 0.3)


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
    for i, (d, f0) in enumerate(((0.32, 95), (0.45, 80), (0.26, 110))):
        g = grunhido(d, f0)
        if i == 1:
            g = np.concatenate([g, np.zeros(int(0.05 * SR)), grunhido(0.22, 90)])
        salvar("javali_grunhido_%d" % i, eco(g, 0.3, 0.12), 0.8)
    b = junta([(0.0, bufo(0.45), 1.0), (0.55, bufo(0.35, 0.8), 0.8), (0.95, grunhido(0.3, 75, 0.9), 0.7)], 1.4)
    salvar("javali_bufar", eco(b, 0.3, 0.12), 0.85)
    salvar("javali_guincho_0", eco(guincho(0.35, 900, 1500), 0.3, 0.15), 0.8)
    salvar("javali_guincho_1", eco(guincho(0.28, 1100, 1300), 0.3, 0.15), 0.8)
    inv = junta([(0.0, bufo(0.4, 1.3), 1.0), (0.05, guincho(0.3, 700, 1100), 0.5), (0.15, casco(7, 1.0), 0.9)], 1.2)
    salvar("javali_investida", eco(inv, 0.3, 0.12), 0.9)
    salvar("javali_morte", eco(junta([(0.0, guincho(0.9, 1400, 500), 1.0), (0.85, grunhido(0.4, 60, 1.0), 0.5)], 1.4), 0.5, 0.2), 0.85)
    # cristal de alma quebrando: estalo vítreo + cacos agudos + sopro subindo
    t = t_(1.6)
    estalo = filtro(rng.standard_normal(t.size), 2500, "high") * np.exp(-t / 0.03)
    cacos = np.zeros_like(t)
    for k in range(14):
        f = rng.uniform(2800, 6500)
        ini = rng.uniform(0.0, 0.35)
        cacos += np.sin(2 * np.pi * f * (t - ini)) * np.exp(-np.clip(t - ini, 0, None) / rng.uniform(0.05, 0.18)) * (t > ini) * rng.uniform(0.2, 0.5)
    sopro = varrer(rng.standard_normal(t.size), 300, 2400, 0.7) * np.sin(np.pi * np.clip((t - 0.1) / 1.4, 0, 1)) ** 2 * 0.6
    brilho = nota(1318, 1.6, 0.6, 0.2) * 0.25 + nota(1976, 1.6, 0.5, 0.1) * 0.15
    salvar("cristal_quebra", eco(estalo * 0.8 + cacos + sopro + brilho, 0.9, 0.3), 0.85)
    salvar("sino", sino(), 0.75)
    # letra do diálogo: tique suave e curto
    t = t_(0.035)
    salvar("letra", np.sin(2 * np.pi * 1450 * t) * np.exp(-t / 0.008) + filtro(rng.standard_normal(t.size), 3000, "high") * np.exp(-t / 0.004) * 0.3, 0.35)
    # papel: farfalhar
    t = t_(0.45)
    p = filtro(rng.standard_normal(t.size), [1800, 7000], "band") * (np.abs(np.sin(2 * np.pi * 13 * t)) ** 3) * np.sin(np.pi * t / 0.45)
    salvar("papel", p, 0.6)
    # carimbo: pancada de madeira + papel
    t = t_(0.5)
    c = filtro(rng.standard_normal(t.size), 600) * np.exp(-t / 0.03) * 2 + np.sin(2 * np.pi * 140 * t) * np.exp(-t / 0.06)
    salvar("carimbo", eco(c, 0.4, 0.15), 0.85)
    # item recebido: arpejo brilhante subindo
    it = junta([(0.0, nota(784, 0.9, 0.5), 0.7), (0.09, nota(988, 0.9, 0.5), 0.7), (0.18, nota(1175, 0.9, 0.5), 0.7),
                (0.27, nota(1568, 1.2, 0.7), 0.9)], 1.6)
    salvar("item", eco(it, 0.8, 0.3), 0.75)
    # missão concluída: fanfarra curta (dó-mi-sol-dó, com acorde final)
    fa = junta([(0.0, nota(523, 0.5, 0.25, 0.6), 0.6), (0.14, nota(659, 0.5, 0.25, 0.6), 0.6), (0.28, nota(784, 0.5, 0.25, 0.6), 0.6),
                (0.45, nota(1047, 1.6, 0.9, 0.5), 0.8), (0.45, nota(659, 1.6, 0.9, 0.4), 0.45), (0.45, nota(784, 1.6, 0.9, 0.4), 0.45)], 2.3)
    salvar("missao", eco(fa, 0.9, 0.3), 0.8)
    print("ok")
