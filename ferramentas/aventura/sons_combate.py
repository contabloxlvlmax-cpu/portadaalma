# Soulgate Aventura — SONS DO COMBATE (etapa 1 de game feel), síntese própria (nada copiado).
#   corte_0..2      espada cortando o ar (golpes 1 e 2)          corte_pesado   golpe final do combo (mais grave e longo)
#   carne_0..2      espada acertando o inimigo                    final_impacto  impacto do golpe final (pancada + estalo + brilho)
#   apanhou_0..2    o herói levando um golpe (abafado, diferente do acerto no inimigo)
#   metal_0..2      escudo bloqueando (metálico)                  vazio          golpe que não acertou nada (assobio curto)
# Uso: python3 -I ferramentas/aventura/sons_combate.py   (numpy + scipy)  -> aventura/sons/*.wav
import numpy as np, wave, os
from scipy.signal import butter, sosfilt, fftconvolve

RAIZ = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
PASTA = os.path.join(RAIZ, "aventura", "sons")
SR = 32000
rng = np.random.default_rng(73)


def t_(seg):
    return np.arange(int(SR * seg)) / SR


def filtro(x, fc, tipo="low", ordem=2):
    sos = butter(ordem, np.clip(np.asarray(fc) / (SR / 2), 1e-4, 0.999), btype=tipo, output="sos")
    return sosfilt(sos, x)


def varrer(x, f0, f1, larg=0.6, blocos=48):
    # passa-faixa que anda de f0 até f1 (o "vuush")
    y = np.zeros_like(x)
    n = x.size
    for k in range(blocos):
        a, b = k * n // blocos, (k + 1) * n // blocos
        fc = f0 * (f1 / f0) ** (k / max(blocos - 1, 1))
        seg = filtro(x[max(0, a - 400):b], [fc * (1 - larg * 0.5), fc * (1 + larg)], "band")
        y[a:b] = seg[-(b - a):]
    return y


def eco(x, seg=0.5, mix=0.18):
    n = int(seg * SR)
    ir = rng.standard_normal(n) * np.exp(-np.arange(n) / SR / (seg / 5))
    ir = filtro(ir, 4500)
    ir /= np.sqrt((ir ** 2).sum())
    return x * (1 - mix) + fftconvolve(x, ir)[: x.size] * mix * 1.5


def salvar(nome, x, pico=0.9):
    x = np.asarray(x, dtype=np.float64)
    x = x / (np.abs(x).max() + 1e-9) * pico
    x[-64:] *= np.linspace(1, 0, 64)
    with wave.open(os.path.join(PASTA, nome + ".wav"), "w") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype(np.int16).tobytes())


def corte(dur, f0, f1, grave=0.0):
    t = t_(dur)
    env = np.sin(np.pi * np.clip(t / dur, 0, 1)) ** 1.6
    env *= np.clip((dur - t) / 0.03, 0, 1)
    s = varrer(rng.standard_normal(t.size), f0, f1) * env
    if grave > 0:
        s += np.sin(2 * np.pi * (70 + 40 * t / dur) * t) * env ** 2 * grave
    return s


def pancada(f0, f1, queda, dur):
    t = t_(dur)
    f = f1 + (f0 - f1) * np.exp(-t / 0.03)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / queda)


def estalo(dur, fc, queda):
    t = t_(dur)
    return filtro(rng.standard_normal(t.size), fc, "band") * np.exp(-t / queda)


def juntar(*partes):
    n = max(p.size for p in partes)
    s = np.zeros(n)
    for p in partes:
        s[: p.size] += p
    return s


def metal(base):
    t = t_(0.55)
    s = np.zeros(t.size)
    for r, g, q in ((1.0, 1.0, 0.22), (2.41, 0.6, 0.14), (3.93, 0.45, 0.1), (5.6, 0.3, 0.06), (7.2, 0.2, 0.04)):
        s += np.sin(2 * np.pi * base * r * t + rng.random() * 6) * g * np.exp(-t / q)
    s += estalo(0.55, [1800, 7000], 0.012) * 1.2
    s += pancada(220, 120, 0.05, 0.55) * 0.5
    return s


if __name__ == "__main__":
    for i, (f0, f1) in enumerate(((500, 2600), (700, 3200), (450, 2200))):
        salvar("corte_%d" % i, eco(corte(0.26, f0, f1)), 0.7)
    salvar("corte_pesado", eco(corte(0.38, 260, 1800, grave=0.6)), 0.8)
    for i, (f, q) in enumerate(((95, 0.09), (110, 0.08), (85, 0.1))):
        s = juntar(pancada(f * 2.2, f, q, 0.3), estalo(0.3, [700, 3200], 0.025) * 1.4, estalo(0.3, [3500, 8000], 0.006) * 0.6)
        salvar("carne_%d" % i, eco(s, 0.35, 0.12), 0.9)
    s = juntar(pancada(160, 42, 0.28, 1.0) * 1.3, estalo(1.0, [500, 2600], 0.05) * 1.6, estalo(1.0, [3000, 9000], 0.01) * 0.6,
               metal(520)[:int(SR * 0.55)] * 0.25)
    salvar("final_impacto", eco(s, 0.9, 0.25), 0.95)
    for i, (f, q) in enumerate(((150, 0.12), (130, 0.14), (170, 0.11))):
        s = juntar(pancada(f * 1.6, f * 0.5, q, 0.35) * 1.2, filtro(estalo(0.35, [200, 1400], 0.05), 1200) * 1.5)
        salvar("apanhou_%d" % i, eco(s, 0.3, 0.1), 0.9)
    for i, b in enumerate((610, 660, 570)):
        salvar("metal_%d" % i, eco(metal(b), 0.5, 0.2), 0.85)
    salvar("vazio", eco(corte(0.16, 2200, 4200) * 0.8), 0.45)
    print("ok")
