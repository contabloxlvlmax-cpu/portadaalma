# Soulgate Aventura — sons e MÚSICA do chefe Vorhal (síntese própria, nada copiado).
#   chefe_uivo     : uivo/rugido grave dentro do elmo (vozes desafinadas + rosnado)
#   chefe_vuuush   : o espadão cortando o ar (mais grave e longo que o do inimigo comum)
#   chefe_pancada  : espada batendo no chão (estrondo + pedras)
#   chefe_explosao : explosão de brasas (estouro grave + crepitar)
#   chefe_poder    : juntando poder (zumbido subindo + brasas)
#   chefe_brasa    : bola de brasas jogada (whoosh de fogo)
#   chefe_passo    : passo pesado de armadura
#   chefe_morte    : último uivo que vai sumindo
#   vento          : vento da arena (fica repetindo)
#   musica_chefe   : música da luta (ré menor, ~46 s, repete): ostinato de cordas, tambores, coro e metais
# Uso: python3 -I ferramentas/aventura/sons_chefe.py   (precisa de numpy, scipy e ffmpeg para o .ogg)
import numpy as np, wave, os, subprocess
from scipy.signal import lfilter, butter, sosfilt

RAIZ = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
PASTA = os.path.join(RAIZ, "aventura", "sons")
SR = 22050
rng = np.random.default_rng(17)


def salvar(nome, x, sr=SR, pico=0.85):
    x = np.asarray(x, dtype=np.float64)
    x = x / (np.abs(x).max() + 1e-9) * pico
    with wave.open(os.path.join(PASTA, nome + ".wav"), "w") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes((x * 32767).astype(np.int16).tobytes())


def tempo(seg, sr=SR):
    return np.arange(int(sr * seg)) / sr


def env(n, ataque, queda, sr=SR):
    t = np.arange(n) / sr
    return np.minimum(t / max(ataque, 1e-4), 1.0) * np.exp(-t / queda)


def passa(x, fc, tipo="low", ordem=2, sr=SR):
    sos = butter(ordem, np.clip(np.asarray(fc) / (sr / 2), 1e-4, 0.999), btype=tipo, output="sos")
    return sosfilt(sos, x)


def ruido(n):
    return rng.standard_normal(n)


def serra(f, t, fase=0.0):
    ph = np.cumsum(np.broadcast_to(f, t.shape) / SR) + fase
    return 2.0 * (ph % 1.0) - 1.0


def formante(x, freqs, larg=90.0):
    y = np.zeros_like(x)
    for f, g in freqs:
        y += passa(x, [max(f - larg, 40), f + larg], "band", 2) * g
    return y


# ---------------------------------------------------------------- efeitos
def uivo(seg=2.2, grave=1.0):
    t = tempo(seg)
    n = t.size
    # tom sobe e cai (como um uivo), com vibrato e rosnado
    f0 = (95 + 70 * np.sin(np.clip(t / seg, 0, 1) * np.pi) ** 1.5) * grave
    f0 = f0 * (1 + 0.025 * np.sin(2 * np.pi * 5.5 * t))
    voz = sum(serra(f0 * d, t, rng.random()) for d in (1.0, 1.006, 0.994, 2.003))
    voz = formante(voz, [(520, 1.0), (850, 0.8), (2400, 0.25)], 120)
    rosnado = passa(ruido(n), 700) * (0.6 + 0.4 * np.sin(2 * np.pi * 31 * t))
    e = np.minimum(t / 0.15, 1.0) * np.clip((seg - t) / 0.7, 0, 1)
    x = (voz * 0.8 + rosnado * 0.5) * e
    # um pouco de eco de metal (dentro do elmo)
    eco = np.zeros_like(x)
    d = int(0.018 * SR)
    eco[d:] = x[:-d] * 0.5
    return x + eco


def vuuush(seg=0.6):
    t = tempo(seg)
    n = t.size
    fc = 300 + 1600 * np.sin(np.clip(t / seg, 0, 1) * np.pi) ** 2
    x = np.zeros(n)
    bloco = 256
    r = ruido(n)
    for i in range(0, n, bloco):
        x[i:i + bloco] = passa(r[max(i - 512, 0):i + bloco], [fc[i] * 0.6, fc[i] * 1.4], "band", 1)[-min(bloco, n - i):]
    return x * np.sin(np.clip(t / seg, 0, 1) * np.pi) ** 1.5


def pancada(seg=1.3):
    t = tempo(seg)
    n = t.size
    boom = np.sin(2 * np.pi * (55 + 60 * np.exp(-t / 0.05)) * t) * env(n, 0.002, 0.35)
    estalo = passa(ruido(n), 2500) * env(n, 0.0005, 0.03)
    pedras = np.zeros(n)
    for k in range(18):
        i = int(rng.uniform(0.02, 0.7) * SR)
        m = min(int(0.05 * SR), n - i)
        pedras[i:i + m] += passa(ruido(m), [800, 3500], "band") * env(m, 0.0005, 0.012) * rng.uniform(0.2, 0.7)
    return boom * 1.4 + estalo * 0.8 + pedras


def explosao(seg=2.4):
    t = tempo(seg)
    n = t.size
    estouro = passa(ruido(n), 400) * env(n, 0.004, 0.5) * 2.0
    grave = np.sin(2 * np.pi * (38 + 50 * np.exp(-t / 0.12)) * t) * env(n, 0.003, 0.7) * 1.5
    crepita = np.zeros(n)
    for k in range(120):
        i = int(rng.uniform(0.05, seg - 0.1) * SR)
        m = min(int(0.006 * SR), n - i)
        crepita[i:i + m] += ruido(m) * rng.uniform(0.1, 0.6) * np.exp(-i / SR / 0.8)
    return estouro + grave + passa(crepita, 1500, "high")


def poder(seg=3.3):
    t = tempo(seg)
    n = t.size
    f = 70 * 2 ** (t / seg * 1.6)
    zumbido = sum(serra(f * d, t) for d in (1, 1.5, 2.01)) * (t / seg) ** 1.2
    zumbido = passa(zumbido, 900)
    fogo = passa(ruido(n), [300, 2200], "band") * (0.3 + 0.7 * t / seg)
    return zumbido * 0.7 + fogo * 0.5


def brasa(seg=0.7):
    t = tempo(seg)
    n = t.size
    x = passa(ruido(n), [200, 1800], "band") * np.sin(np.clip(t / seg, 0, 1) * np.pi)
    crep = passa(ruido(n), 3000, "high") * (rng.random(n) > 0.985) * 3.0
    return x + crep * env(n, 0.01, 0.3)


def passo(seg=0.45):
    t = tempo(seg)
    n = t.size
    baque = np.sin(2 * np.pi * (70 + 40 * np.exp(-t / 0.02)) * t) * env(n, 0.001, 0.08)
    metal = sum(np.sin(2 * np.pi * f * t + rng.random() * 6) * a for f, a in ((610, 0.3), (1460, 0.2), (2350, 0.12))) * env(n, 0.001, 0.06)
    cascalho = passa(ruido(n), [500, 3000], "band") * env(n, 0.001, 0.04)
    return baque * 1.3 + metal + cascalho * 0.6


def vento(seg=12.0):
    t = tempo(seg)
    n = t.size
    r = ruido(n)
    mod = 0.55 + 0.45 * np.sin(2 * np.pi * t / seg * 3 + 1.0) * np.sin(2 * np.pi * t / seg * 2)
    x = passa(r, [250, 900], "band", 1) * mod
    # emenda suave (repete sem estalo)
    f = int(0.5 * SR)
    x[:f] *= np.linspace(0, 1, f)
    x[-f:] *= np.linspace(1, 0, f)
    x[:f] += x[-f:][::-1] * 0  # (o fim já foi suavizado)
    return x


# ---------------------------------------------------------------- música
NOTA = {"C": 0, "C#": 1, "Db": 1, "D": 2, "D#": 3, "Eb": 3, "E": 4, "F": 5, "F#": 6, "Gb": 6, "G": 7,
        "G#": 8, "Ab": 8, "A": 9, "A#": 10, "Bb": 10, "B": 11}


def hz(n):
    nome, oit = n[:-1], int(n[-1])
    return 440.0 * 2 ** ((NOTA[nome] + 12 * (oit + 1) - 69) / 12)


def musica():
    bpm = 84.0
    batida = 60.0 / bpm
    compasso = batida * 4
    n_comp = 16
    total = compasso * n_comp
    N = int(total * SR)
    mix = np.zeros(N + SR)
    # harmonia (2 compassos cada): Dm Bb Gm A | Dm Bb Gm A  (segunda metade com coro e metais)
    acordes = [("D", ["D3", "F3", "A3"], "D2"), ("Bb", ["Bb2", "D3", "F3"], "Bb1"),
               ("G", ["G2", "Bb2", "D3"], "G1"), ("A", ["A2", "C#3", "E3"], "A1")]

    def por(som, inicio):
        i = int(inicio * SR)
        m = min(som.size, mix.size - i)
        mix[i:i + m] += som[:m]

    # cordas em ostinato (colcheias) — serra filtrada, ataque curto
    for c in range(n_comp):
        nome, notas, baixo = acordes[(c // 2) % 4]
        padrao = [notas[0], notas[0], notas[1], notas[0], notas[2], notas[0], notas[1], notas[2]]
        for k, nt in enumerate(padrao):
            d = batida / 2
            t = tempo(d * 0.95)
            f = hz(nt)
            s = serra(f, t) + serra(f * 1.004, t, 0.3) + 0.5 * serra(f * 2.0, t, 0.6)
            s = passa(s, 1400 + 600 * (c >= 8)) * env(t.size, 0.006, 0.12)
            acento = 1.0 if k in (0, 4) else 0.7
            por(s * 0.16 * acento, c * compasso + k * d)
        # baixo / drone
        t = tempo(compasso)
        f = hz(baixo)
        drone = (serra(f, t) + serra(f * 1.003, t, 0.5) + 0.6 * np.sin(2 * np.pi * f * 0.5 * t))
        drone = passa(drone, 220) * np.minimum(t / 0.3, 1.0) * np.clip((compasso - t) / 0.15, 0, 1)
        por(drone * 0.32, c * compasso)
    # tambores (taiko): 1, "e" do 2, 3 e 4 (mais forte no começo dos compassos pares)
    for c in range(n_comp):
        for k, (b, forca) in enumerate(((0.0, 1.0), (1.5, 0.55), (2.0, 0.8), (3.0, 0.6), (3.5, 0.45))):
            t = tempo(0.7)
            boom = np.sin(2 * np.pi * (58 + 50 * np.exp(-t / 0.03)) * t) * env(t.size, 0.001, 0.22)
            pele = passa(ruido(t.size), [150, 900], "band") * env(t.size, 0.001, 0.05)
            f2 = forca * (1.25 if (c % 2 == 0 and k == 0) else 1.0)
            por((boom + pele * 0.5) * 0.55 * f2, c * compasso + b * batida)
        if c % 4 == 3:   # rufo no fim da frase
            for r in range(6):
                t = tempo(0.25)
                s = passa(ruido(t.size), [180, 1200], "band") * env(t.size, 0.001, 0.05)
                por(s * 0.35 * (0.5 + r / 8), c * compasso + 3 * batida + r * batida / 6)
    # coro "ah" (segunda metade) — notas longas do acorde
    for c in range(8, n_comp, 2):
        nome, notas, baixo = acordes[(c // 2) % 4]
        t = tempo(compasso * 2)
        voz = np.zeros(t.size)
        for nt in notas:
            f = hz(nt) * 2
            vib = 1 + 0.006 * np.sin(2 * np.pi * 5.0 * t + rng.random() * 6)
            for d in (1.0, 1.005, 0.995):
                voz += serra(f * d * vib, t, rng.random())
        voz = formante(voz, [(700, 1.0), (1150, 0.6), (2600, 0.15)], 110)
        e = np.minimum(t / 0.6, 1.0) * np.clip((t.size / SR - t) / 0.5, 0, 1)
        por(voz * e * 0.09, c * compasso)
    # metais (golpes no começo de cada acorde, segunda metade)
    for c in range(8, n_comp, 2):
        nome, notas, baixo = acordes[(c // 2) % 4]
        for b, dur in ((0.0, 1.2), (2.5, 0.4), (3.0, 0.9)):
            t = tempo(dur * batida)
            s = np.zeros(t.size)
            for nt in (notas[0], notas[2]):
                f = hz(nt)
                s += serra(f, t) + serra(f * 1.006, t, 0.4)
            brilho = 600 + 2200 * env(t.size, 0.03, 0.25)
            s2 = np.zeros_like(s)
            bloco = 512
            for i in range(0, t.size, bloco):
                s2[i:i + bloco] = passa(s[max(i - 1024, 0):i + bloco], brilho[i], "low", 2)[-min(bloco, t.size - i):]
            por(s2 * env(t.size, 0.02, 0.5) * 0.12, c * compasso + b * batida)
    x = mix[:N]
    # emenda: o rabo das notas do fim entra no começo (repetição sem buraco)
    rabo = mix[N:N + SR]
    x[:rabo.size] += rabo
    # reverb simples (alguns ecos)
    rev = np.zeros_like(x)
    for atraso, g in ((0.031, 0.35), (0.047, 0.3), (0.071, 0.25), (0.113, 0.2), (0.17, 0.14)):
        d = int(atraso * SR)
        rev[d:] += x[:-d] * g
    x = x + passa(rev, 3000) * 0.8
    x = np.tanh(x / (np.abs(x).max() + 1e-9) * 1.4)
    return x


def main():
    os.makedirs(PASTA, exist_ok=True)
    salvar("chefe_uivo", uivo())
    salvar("chefe_vuuush", vuuush())
    salvar("chefe_pancada", pancada())
    salvar("chefe_explosao", explosao())
    salvar("chefe_poder", poder())
    salvar("chefe_brasa", brasa())
    salvar("chefe_passo", passo())
    salvar("chefe_morte", uivo(3.4, 0.8) * np.exp(-tempo(3.4) / 1.6))
    salvar("vento", vento(), pico=0.6)
    m = musica()
    tmp = os.path.join(PASTA, "_musica_chefe.wav")
    salvar("_musica_chefe", m, pico=0.9)
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-c:a", "libvorbis", "-q:a", "4",
                    os.path.join(PASTA, "musica_chefe.ogg")], check=True)
    os.remove(tmp)
    print("ok")


main()
