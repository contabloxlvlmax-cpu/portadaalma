# Soulgate Aventura — MÚSICA e sons da ABERTURA NARRADA (síntese própria, nada copiado).
#   musica_abertura.ogg : trilha de ~125 s no tempo da abertura (aventura/abertura.gd):
#       0-22 vazio (drone + brilho + sinos) · 22-46 os Antigos (coro e cordas, ré maior)
#       46-59 Morvanth (ré menor, pulso) · 60-72 a racha / Guerra do Véu (tambores, cluster)
#       72-80 lamento · 82-102 canção de ninar (caixinha de música) · 102-107 mistério
#       108-125 título (acorde grande)
#   abertura_selo.wav    : Antigo virando Selo (sino de cristal)
#   abertura_racha.wav   : os Selos rachando (estalos + ronco)
#   abertura_estouro.wav : clarão (estrondo + vento)
#   abertura_voa.wav     : Selo voando para longe (whoosh)
#   abertura_titulo.wav  : batida do título SOULGATE
# Uso: python3 -I ferramentas/aventura/sons_abertura.py   (numpy, scipy e ffmpeg)
import numpy as np, wave, os, subprocess
from scipy.signal import butter, sosfilt, fftconvolve

RAIZ = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
PASTA = os.path.join(RAIZ, "aventura", "sons")
SR = 32000
rng = np.random.default_rng(29)
NOTAS = {"C": 0, "C#": 1, "Db": 1, "D": 2, "D#": 3, "Eb": 3, "E": 4, "F": 5, "F#": 6, "Gb": 6, "G": 7,
         "G#": 8, "Ab": 8, "A": 9, "A#": 10, "Bb": 10, "B": 11}


def hz(n):
    nome, oit = n[:-1], int(n[-1])
    return 440.0 * 2 ** ((NOTAS[nome] + 12 * (oit + 1) - 69) / 12)


def tempo(seg):
    return np.arange(int(SR * seg)) / SR


def passa(x, fc, tipo="low", ordem=2):
    sos = butter(ordem, np.clip(np.asarray(fc) / (SR / 2), 1e-4, 0.999), btype=tipo, output="sos")
    return sosfilt(sos, x)


def serra(f, t, fase=0.0):
    ph = np.cumsum(np.broadcast_to(f, t.shape) / SR) + fase
    return 2.0 * (ph % 1.0) - 1.0


def env_ar(n, ataque, solta):
    t = np.arange(n) / SR
    d = n / SR
    return np.clip(t / max(ataque, 1e-4), 0, 1) * np.clip((d - t) / max(solta, 1e-4), 0, 1)


def formante(x, freqs, larg=110.0):
    y = np.zeros_like(x)
    for f, g in freqs:
        y += passa(x, [max(f - larg, 40), f + larg], "band", 2) * g
    return y


def reverb(x, seg=2.8, mix=0.32):
    n = int(seg * SR)
    t = np.arange(n) / SR
    ir = rng.standard_normal(n) * np.exp(-t / (seg / 5.5))
    ir = passa(ir, 5000)
    ir /= np.sqrt((ir ** 2).sum())
    molhado = fftconvolve(x, ir)[: x.size]
    return x * (1 - mix) + molhado * mix * 1.6


TOTAL = 126.0
mix = np.zeros(int(TOTAL * SR) + SR)


def por(som, inicio, ganho=1.0):
    i = int(inicio * SR)
    m = min(som.size, mix.size - i)
    if m > 0:
        mix[i:i + m] += som[:m] * ganho


def pad(notas, ini, dur, ganho, brilho=1800, ataque=1.5, solta=1.5):
    t = tempo(dur)
    s = np.zeros(t.size)
    for nt in notas:
        f = hz(nt)
        for d in (1.0, 1.004, 0.996):
            s += serra(f * d, t, rng.random())
    s = passa(s, brilho) * env_ar(t.size, ataque, solta)
    por(s / len(notas), ini, ganho)


def coro(notas, ini, dur, ganho, vogal=((700, 1.0), (1150, 0.6), (2600, 0.15)), ataque=1.2, solta=1.4):
    t = tempo(dur)
    s = np.zeros(t.size)
    for nt in notas:
        f = hz(nt)
        vib = 1 + 0.005 * np.sin(2 * np.pi * 5.0 * t + rng.random() * 6)
        for d in (1.0, 1.006, 0.994, 1.012):
            s += serra(f * d * vib, t, rng.random())
    s = formante(s, vogal) * env_ar(t.size, ataque, solta)
    por(s / len(notas), ini, ganho)


def drone(nota, ini, dur, ganho):
    t = tempo(dur)
    f = hz(nota)
    s = np.sin(2 * np.pi * f * t) + 0.5 * passa(serra(f, t) + serra(f * 1.003, t, 0.4), 300)
    s *= env_ar(t.size, 3.0, 3.0) * (0.85 + 0.15 * np.sin(2 * np.pi * 0.11 * t))
    por(s, ini, ganho)


def brilho(notas, ini, dur, ganho):
    t = tempo(dur)
    s = np.zeros(t.size)
    for k, nt in enumerate(notas):
        s += np.sin(2 * np.pi * hz(nt) * t) * (0.6 + 0.4 * np.sin(2 * np.pi * (0.23 + k * 0.07) * t + k))
    por(s * env_ar(t.size, 3.0, 3.0) / len(notas), ini, ganho)


def sino(nota, ini, ganho, dur=4.0):
    t = tempo(dur)
    f = hz(nota)
    s = np.zeros(t.size)
    for r, g, q in ((1.0, 1.0, 1.6), (2.76, 0.45, 0.9), (5.4, 0.25, 0.5), (8.93, 0.12, 0.3)):
        s += np.sin(2 * np.pi * f * r * t) * g * np.exp(-t / q)
    s *= np.clip(t / 0.003, 0, 1)
    por(s, ini, ganho)


def caixinha(nota, ini, ganho):
    t = tempo(2.4)
    f = hz(nota)
    s = (np.sin(2 * np.pi * f * t) + 0.35 * np.sin(2 * np.pi * f * 2 * t) * np.exp(-t / 0.3)
         + 0.15 * np.sin(2 * np.pi * f * 4.02 * t) * np.exp(-t / 0.12))
    s *= np.exp(-t / 0.9) * np.clip(t / 0.002, 0, 1)
    por(s, ini, ganho)


def tambor(ini, ganho, grave=55.0):
    t = tempo(1.0)
    boom = np.sin(2 * np.pi * (grave + 45 * np.exp(-t / 0.035)) * t) * np.exp(-t / 0.28)
    pele = passa(rng.standard_normal(t.size), [120, 900], "band") * np.exp(-t / 0.05)
    por((boom + pele * 0.45) * np.clip(t / 0.001, 0, 1), ini, ganho)


def musica():
    # 0-22: o vazio
    drone("D2", 0.0, 24.0, 0.22)
    drone("A1", 2.0, 22.0, 0.14)
    brilho(["D6", "A6", "E7"], 1.0, 22.0, 0.05)
    for k, (tt, nt) in enumerate(((3.0, "A5"), (6.2, "D6"), (9.1, "E6"), (12.4, "F6"), (15.0, "A5"), (18.3, "D6"), (20.6, "C6"))):
        sino(nt, tt, 0.06)
    pad(["D3", "A3", "E4", "F4"], 9.0, 14.5, 0.09, 1200, 4.0, 2.5)
    # 22-46: os três Antigos (ré maior, coro)
    prog = [(["D3", "F#3", "A3", "D4"], "D2"), (["B2", "D3", "F#3", "B3"], "B1"),
            (["G2", "B2", "D3", "G3"], "G1"), (["A2", "C#3", "E3", "A3"], "A1")]
    t0 = 22.0
    dur = 3.6
    for k in range(7):
        notas, baixo = prog[k % 4]
        pad(notas, t0 + k * dur, dur + 0.8, 0.2 + 0.02 * k, 1600 + 150 * k, 0.8, 0.9)
        coro([n[:-1] + str(int(n[-1]) + 1) for n in notas[1:]], t0 + k * dur, dur + 0.8, 0.12 + 0.015 * k, ataque=0.9, solta=1.0)
        drone(baixo, t0 + k * dur, dur + 0.6, 0.18)
    melodia = [("F#5", 22.0), ("A5", 23.8), ("D6", 25.6), ("C#6", 29.2), ("B5", 31.0), ("A5", 32.8), ("D6", 36.4), ("E6", 38.2), ("F#6", 40.0)]
    for nt, tt in melodia:
        sino(nt, tt, 0.05, 3.0)
    # 46-59.5: Morvanth (ré menor, pulso que cresce)
    prog_m = [(["D3", "F3", "A3"], "D2"), (["Bb2", "D3", "F3"], "Bb1"), (["G2", "Bb2", "D3"], "G1"), (["A2", "C#3", "E3"], "A1")]
    batida = 60.0 / 76.0
    t0 = 45.6
    for k in range(4):
        notas, baixo = prog_m[k]
        d = 3.5
        pad(notas, t0 + k * d, d + 0.5, 0.13, 1100, 0.6, 0.5)
        drone(baixo, t0 + k * d, d + 0.4, 0.22)
    tt = 46.0
    k = 0
    while tt < 59.3:
        forca = 0.25 + 0.75 * (tt - 46.0) / 13.0
        t = tempo(batida / 2 * 0.9)
        f = hz(["D3", "D3", "F3", "D3"][k % 4])
        s = passa(serra(f, t) + serra(f * 1.005, t, 0.3), 900) * env_ar(t.size, 0.005, 0.1)
        por(s, tt, 0.06 * forca)
        if k % 4 == 0:
            tambor(tt, 0.12 * forca, 48.0)
        tt += batida / 2
        k += 1
    coro(["D4", "F4", "A4"], 52.0, 7.5, 0.07, ((500, 1.0), (900, 0.5), (2400, 0.1)), 2.0, 0.6)
    # subida antes da racha (59.3-60.5)
    t = tempo(1.2)
    sobe = (passa(rng.standard_normal(t.size), 600) * (1 - t / 1.2) + passa(rng.standard_normal(t.size), 4000) * (t / 1.2)) * (t / 1.2) ** 2
    por(sobe, 59.3, 0.25)
    # 60.5-72: a racha e a Guerra do Véu
    batida = 60.0 / 100.0
    tt = 60.5
    k = 0
    while tt < 71.5:
        b = k % 8
        if b in (0, 3, 4, 6):
            tambor(tt, 0.32 if b == 0 else 0.2, 52.0)
        if b in (2, 5, 7):
            tambor(tt, 0.1, 90.0)
        tt += batida / 2
        k += 1
    for k, (notas, baixo) in enumerate([(["D3", "Eb3", "A3"], "D2"), (["Bb2", "Eb3", "Gb3"], "Bb1"),
                                        (["C3", "Eb3", "G3"], "C2"), (["A2", "C#3", "E3", "Bb3"], "A1")]):
        d = 2.8
        pad(notas, 60.5 + k * d, d + 0.4, 0.2, 2400, 0.05, 0.4)
        coro([n[:-1] + str(int(n[-1]) + 1) for n in notas], 60.5 + k * d, d + 0.4, 0.1, ((600, 1.0), (1000, 0.5), (2500, 0.2)), 0.2, 0.4)
        drone(baixo, 60.5 + k * d, d + 0.4, 0.3)
    # 72-80.5: lamento
    for k, (notas, baixo) in enumerate([(["D4", "F4", "A4"], "D2"), (["D4", "F4", "Bb4"], "Bb1"), (["C4", "F4", "A4"], "F2"), (["C#4", "E4", "A4"], "A1")]):
        d = 2.1
        g = 1.0 - k * 0.18
        coro(notas, 72.0 + k * d, d + 0.6, 0.22 * g, ((500, 1.0), (850, 0.5), (2400, 0.1)), 0.6, 0.8)
        drone(baixo, 72.0 + k * d, d + 0.6, 0.28 * g)
    # 82-102: canção de ninar (caixinha de música, 3/4)
    b = 60.0 / 72.0
    frase = [("F#5", 1), ("E5", 1), ("D5", 1), ("A4", 3), ("B4", 1), ("C#5", 1), ("D5", 1), ("E5", 3),
             ("F#5", 1), ("G5", 1), ("F#5", 1), ("E5", 1), ("D5", 1), ("B4", 1), ("A4", 1), ("B4", 1), ("C#5", 1), ("D5", 3)]
    acordes = [["D4", "F#4", "A4"], ["A3", "C#4", "E4"], ["G3", "B3", "D4"], ["A3", "C#4", "E4"],
               ["D4", "F#4", "A4"], ["G3", "B3", "D4"], ["A3", "C#4", "E4"], ["D4", "F#4", "A4"]]
    tt = 82.0
    for vez in range(2):
        for nt, d in frase:
            caixinha(nt, tt, 0.16 if vez == 0 else 0.13)
            tt += b * d
    for k in range(8):
        pad(acordes[k], 82.0 + k * 3 * b * 1.0, 3 * b + 0.6, 0.06, 900, 0.5, 0.6)
        caixinha(acordes[k][0][:-1] + "3", 82.0 + k * 3 * b, 0.07)
    for k in range(8):
        pad(acordes[k], 82.0 + (8 + k) * 3 * b, 3 * b + 0.6, 0.06, 900, 0.5, 0.6)
    # 102-107: o mistério (o portão nunca esquece)
    pad(["Bb2", "D3", "F3", "A3"], 101.8, 2.7, 0.12, 1400, 1.0, 0.5)
    coro(["D5", "F5", "A5"], 101.8, 5.2, 0.07, ((450, 1.0), (800, 0.5), (2300, 0.1)), 1.5, 1.2)
    pad(["A2", "C#3", "E3", "G3"], 104.4, 2.6, 0.12, 1400, 0.4, 1.0)
    drone("D2", 101.8, 5.2, 0.15)
    sino("A5", 102.6, 0.07)
    # 108-125: título
    pad(["D2", "A2", "D3", "F#3", "A3", "D4"], 107.9, 16.0, 0.22, 2600, 0.05, 6.0)
    coro(["D4", "F#4", "A4", "D5"], 107.9, 15.5, 0.14, ataque=0.3, solta=6.0)
    drone("D1", 107.9, 16.0, 0.3)
    brilho(["D6", "F#6", "A6"], 109.0, 15.0, 0.05)


def salvar(nome, x, pico=0.85):
    x = np.asarray(x, dtype=np.float64)
    x = x / (np.abs(x).max() + 1e-9) * pico
    with wave.open(os.path.join(PASTA, nome + ".wav"), "w") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype(np.int16).tobytes())


def sfx():
    # selo: sino de cristal com brilho
    t = tempo(3.0)
    s = np.zeros(t.size)
    for r, g, q in ((1.0, 1.0, 1.2), (2.0, 0.5, 0.9), (3.01, 0.35, 0.6), (4.2, 0.25, 0.4), (6.8, 0.15, 0.25)):
        s += np.sin(2 * np.pi * 880 * r * t) * g * np.exp(-t / q)
    s += passa(rng.standard_normal(t.size), 6000, "high") * np.exp(-t / 0.4) * 0.15
    salvar("abertura_selo", reverb(s * np.clip(t / 0.002, 0, 1), 2.5, 0.4), 0.7)
    # racha: estalos + ronco
    t = tempo(3.2)
    s = np.sin(2 * np.pi * (38 + 10 * np.sin(t * 3)) * t) * np.exp(-t / 1.4) * 0.8
    s += passa(rng.standard_normal(t.size), 200) * np.exp(-t / 1.2) * 1.5
    for k in range(26):
        tt = rng.uniform(0, 2.2) ** 1.3
        n = int(0.05 * SR)
        e = passa(rng.standard_normal(n), [1500, 7000], "band") * np.exp(-np.arange(n) / SR / 0.008)
        i = int(tt * SR)
        s[i:i + n] += e * rng.uniform(0.4, 1.2)
    salvar("abertura_racha", reverb(s, 2.0, 0.3))
    # estouro: estrondo + vento
    t = tempo(3.5)
    s = np.sin(2 * np.pi * (30 + 60 * np.exp(-t / 0.08)) * t) * np.exp(-t / 0.9)
    s += passa(rng.standard_normal(t.size), 900) * np.exp(-t / 0.7) * 0.9
    s += passa(rng.standard_normal(t.size), [300, 3000], "band") * np.exp(-t / 1.5) * 0.3
    salvar("abertura_estouro", reverb(s * np.clip(t / 0.004, 0, 1), 2.6, 0.35))
    # voa: whoosh que passa
    t = tempo(1.8)
    fc = 300 + 2500 * np.sin(np.pi * t / 1.8) ** 2
    s = np.zeros(t.size)
    ruido = rng.standard_normal(t.size)
    for k in range(0, t.size, 1600):
        bloco = slice(k, min(k + 1600, t.size))
        s[bloco] = passa(ruido, [max(fc[k] * 0.6, 80), fc[k] * 1.5], "band")[bloco]
    s *= np.sin(np.pi * t / 1.8) ** 2
    s += np.sin(2 * np.pi * (600 + 500 * t) * t) * np.sin(np.pi * t / 1.8) ** 3 * 0.08
    salvar("abertura_voa", reverb(s, 1.5, 0.3), 0.6)
    # título: batida grave + brilho metálico
    t = tempo(5.0)
    s = np.sin(2 * np.pi * (34 + 40 * np.exp(-t / 0.06)) * t) * np.exp(-t / 1.6)
    s += passa(rng.standard_normal(t.size), 600) * np.exp(-t / 0.4) * 0.6
    for r, g in ((1.0, 0.25), (2.63, 0.12), (4.1, 0.07)):
        s += np.sin(2 * np.pi * 146.8 * r * t) * g * np.exp(-t / 2.0)
    salvar("abertura_titulo", reverb(s * np.clip(t / 0.003, 0, 1), 3.0, 0.4))


if __name__ == "__main__":
    musica()
    m = reverb(mix, 3.2, 0.3)
    m = m / (np.abs(m).max() + 1e-9) * 0.9
    wav = "/tmp/musica_abertura.wav"
    with wave.open(wav, "w") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((m[: int(TOTAL * SR)] * 32767).astype(np.int16).tobytes())
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", "4",
                    os.path.join(PASTA, "musica_abertura.ogg")], check=True)
    sfx()
    print("ok")
