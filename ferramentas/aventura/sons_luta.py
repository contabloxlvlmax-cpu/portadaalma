# Soulgate Aventura — sons da luta com escudo (síntese simples, como sons_movimento.py).
#   aparar   : "tchiiing" metálico claro (aparada certa)
#   bloqueio : pancada surda de madeira com um pouco de metal (golpe no escudo)
#   acerto   : golpe acertando o corpo (baque)
#   estocada : contra-ataque (baque forte + metal)
#   guarda   : escudo quebrando a guarda (baque grave + chiado)
#   inimigo_golpe : o "vuuush" da espada do inimigo
#   foco     : clique suave ao focar no inimigo
# Uso: python3 -I ferramentas/aventura/sons_luta.py
import numpy as np, wave, os

RAIZ = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SR = 22050
rng = np.random.default_rng(9)


def salvar(nome, x):
    x = x / (np.abs(x).max() + 1e-9) * 0.85
    with wave.open(os.path.join(RAIZ, "aventura", "sons", nome + ".wav"), "w") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype(np.int16).tobytes())


def passa_baixa(x, a):
    y = np.zeros_like(x)
    v = 0.0
    for i, s in enumerate(x):
        v += a * (s - v)
        y[i] = v
    return y


def env(n, ataque, queda):
    t = np.arange(n) / SR
    return np.minimum(t / max(ataque, 1e-4), 1.0) * np.exp(-t / queda)


def metal(n, base, parciais, queda):
    """sino/lâmina: parciais desafinadas (inarmônicas) que somem em tempos diferentes"""
    t = np.arange(n) / SR
    x = np.zeros(n)
    for k, (mult, amp) in enumerate(parciais):
        f = base * mult
        x += amp * np.sin(2 * np.pi * f * t + rng.uniform(0, 6)) * np.exp(-t / (queda / (1 + k * 0.35)))
    return x


n = int(SR * 0.9)
choque = passa_baixa(rng.standard_normal(n), 0.6) * env(n, 0.0005, 0.01)
salvar("aparar", metal(n, 1180, [(1, 1.0), (2.41, 0.7), (3.93, 0.5), (5.4, 0.35), (6.8, 0.2)], 0.35) + choque * 2.5)

n = int(SR * 0.35)
t = np.arange(n) / SR
madeira = passa_baixa(rng.standard_normal(n), 0.09) * env(n, 0.001, 0.05)
grave = np.sin(2 * np.pi * 95 * t) * env(n, 0.001, 0.07)
salvar("bloqueio", madeira * 1.6 + grave + metal(n, 640, [(1, 0.4), (2.7, 0.25)], 0.08))

n = int(SR * 0.28)
t = np.arange(n) / SR
salvar("acerto", passa_baixa(rng.standard_normal(n), 0.2) * env(n, 0.001, 0.035) * 1.4
       + np.sin(2 * np.pi * 70 * t * (1 - t)) * env(n, 0.002, 0.06))

n = int(SR * 0.6)
t = np.arange(n) / SR
salvar("estocada", passa_baixa(rng.standard_normal(n), 0.25) * env(n, 0.001, 0.05) * 1.6
       + np.sin(2 * np.pi * 55 * t) * env(n, 0.002, 0.12) * 1.2 + metal(n, 900, [(1, 0.4), (2.3, 0.3), (4.1, 0.2)], 0.2))

n = int(SR * 0.7)
t = np.arange(n) / SR
salvar("guarda", np.sin(2 * np.pi * 60 * t) * env(n, 0.002, 0.15) * 1.3
       + passa_baixa(rng.standard_normal(n), 0.15) * env(n, 0.001, 0.12) + metal(n, 420, [(1, 0.5), (2.2, 0.3)], 0.25))

n = int(SR * 0.4)
t = np.arange(n) / SR
corte = rng.standard_normal(n)
vento = passa_baixa(corte, 0.05 + 0.25 * np.sin(np.pi * t / t[-1]) ** 2) if False else passa_baixa(corte, 0.18)
salvar("inimigo_golpe", vento * np.sin(np.pi * np.minimum(t / 0.3, 1.0)) ** 2)

n = int(SR * 0.12)
salvar("foco", metal(n, 1600, [(1, 0.6), (1.5, 0.4)], 0.03))
print("ok")
