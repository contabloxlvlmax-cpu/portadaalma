# Soulgate Aventura — gera sons curtos de movimento (passos, pulo, pouso, rolar) por síntese simples.
# Uso: python3 -I ferramentas/aventura/sons_movimento.py
import numpy as np, wave, os
RAIZ = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SR = 22050
rng = np.random.default_rng(5)

def salvar(nome, x):
    x = x / (np.abs(x).max() + 1e-9) * 0.8
    with wave.open(os.path.join(RAIZ, "aventura", "sons", nome + ".wav"), "w") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype(np.int16).tobytes())

def passa_baixa(x, a):
    y = np.zeros_like(x); v = 0.0
    for i, s in enumerate(x):
        v += a * (s - v); y[i] = v
    return y

def env(n, ataque, queda):
    t = np.arange(n) / SR
    return np.minimum(t / ataque, 1.0) * np.exp(-t / queda)

for i in range(4):
    n = int(SR * 0.12)
    ruido = rng.standard_normal(n)
    salvar("passo_terra_%d" % i, passa_baixa(ruido, 0.08 + 0.02 * i) * env(n, 0.004, 0.03))
    n2 = int(SR * 0.09)
    r2 = rng.standard_normal(n2)
    clique = passa_baixa(r2, 0.35) * env(n2, 0.001, 0.012)
    tom = np.sin(2 * np.pi * (180 + 30 * i) * np.arange(n2) / SR) * env(n2, 0.001, 0.02) * 0.4
    salvar("passo_pedra_%d" % i, clique + tom)
n = int(SR * 0.35)
salvar("pulo", passa_baixa(rng.standard_normal(n), 0.12) * env(n, 0.03, 0.08))
n = int(SR * 0.3)
t = np.arange(n) / SR
salvar("pouso", passa_baixa(rng.standard_normal(n), 0.05) * env(n, 0.003, 0.05) + np.sin(2 * np.pi * 70 * t) * env(n, 0.002, 0.06) * 0.8)
n = int(SR * 0.5)
salvar("rolar", passa_baixa(rng.standard_normal(n), 0.1) * env(n, 0.05, 0.15) * (1 + 0.5 * np.sin(2 * np.pi * 9 * np.arange(n) / SR)))
print("ok")
