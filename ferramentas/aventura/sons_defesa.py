# Soulgate Aventura — SONS DA DEFESA (etapa 2 de game feel), síntese própria (nada copiado).
#   esquiva_perfeita   vuush rápido + brilho cristalino (desviou no último instante)
# Uso: python3 -I ferramentas/aventura/sons_defesa.py   (numpy + scipy)  -> aventura/sons/*.wav
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from sons_combate import t_, filtro, varrer, eco, salvar, rng, SR

if __name__ == "__main__":
    dur = 0.75
    t = t_(dur)
    vuush = varrer(rng.standard_normal(t.size), 3800, 500, 0.7) * np.exp(-t / 0.12) * (1 - np.exp(-t / 0.01))
    brilho = np.zeros_like(t)
    for f, a in ((1568, 1.0), (2350, 0.7), (3136, 0.45), (4700, 0.25)):
        brilho += a * np.sin(2 * np.pi * f * t * (1 + 0.004 * np.sin(2 * np.pi * 7 * t))) * np.exp(-t / 0.28)
    brilho *= np.clip((t - 0.03) / 0.02, 0, 1)
    s = vuush * 1.1 + brilho * 0.35
    salvar("esquiva_perfeita", eco(s, 0.8, 0.3), 0.8)
    print("ok")
