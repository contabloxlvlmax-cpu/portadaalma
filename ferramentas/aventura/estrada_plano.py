# Soulgate Aventura — PLANO da ESTRADA DO LESTE (primeira área do Ato 1, logo depois de Arinar).
# Só Python + numpy/scipy. Usa as mesmas ferramentas do arinar_plano.py (curvas, ruído, malha do chão).
# Ideia (imagem de referência do usuário, 15/12/2026): o herói atravessa uma ponte de pedra com musgo sobre um
# rio e segue uma estrada de terra que serpenteia entre colinas verdes rumo ao nascer do sol.
#   à esquerda (norte): fazenda abandonada, moinho de madeira e uma carroça quebrada;
#   à direita (sul): uma torre de vigia em ruínas com bandeira vermelha, uma fogueira com banco de tronco
#   e a carroça de um mercador com toldo listrado e lanternas.
#   lá longe (leste): a mata gigante de Aurelle, com um brilho rosa e verde no céu.
# Rodando direto:  python3 -I ferramentas/aventura/estrada_plano.py [previa.png]
# Normalmente quem chama é o estrada_vila.py (Blender), que também faz as construções e a máscara.
#
# Coordenadas do Godot: x para leste, z para o SUL, y para cima. Metros.

import os, sys, math, json
import numpy as np
from scipy import ndimage
from scipy.interpolate import RBFInterpolator

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import arinar_plano as AP
from arinar_plano import catmull, smooth, dist_polilinha

RAIZ = AP.RAIZ
ORIGEM, TAM, PASSO, N = AP.ORIGEM, AP.TAM, AP.PASSO, AP.N     # mesmo tamanho de mundo que Arinar
AGUA = -1.0
CENTRO = (40.0, 50.0)          # meio da área jogável (as montanhas fecham em volta)

# rio que vem do norte e desce para o sul (do lado de Arinar)
RIO = [(-36, -170), (-31, -90), (-25, -10), (-27, 50), (-32, 110), (-40, 180), (-44, 270)]
RIO_LARG = 12.0

# a estrada: (x, z[, altura fixa]). A ponte fica entre os pontos 2 e 3.
PONTE_Y = 2.3
ESTRADA = [(-140, 54), (-90, 52), (-62, 50.5), (-44, 50, PONTE_Y), (-10, 50, PONTE_Y), (6, 50), (24, 46), (44, 37),
           (66, 39), (88, 52), (112, 55), (136, 44), (158, 37), (180, 43), (200, 49), (236, 52)]
PONTE = (3, 4)                 # índices dos pontos da ESTRADA que são as pontas da ponte
LARG = 4.6

# platôs (x, z, raio, borda, altura extra): onde ficam as construções
PLATOS = {
    "fazenda": (16.0, 22.0, 11.0, 14.0, 0.0),
    "moinho": (38.0, 8.0, 6.0, 10.0, 0.4),
    "carroca": (4.0, 37.0, 3.5, 6.0, 0.0),
    "acampamento": (40.0, 70.0, 11.0, 13.0, 0.0),
    "torre": (78.0, 88.0, 9.0, 13.0, 0.0),
    "barreira": (150.0, 40.0, 7.0, 6.0, 0.0),
    "placa": (-2.0, 44.0, 2.5, 3.0, 0.0),
}

# relevo: pontos de controle (x, z, altura) — colinas que rolam dos dois lados da estrada
CONTROLE = [
    (-120, 52, 5.0), (-70, 50, 3.5), (-60, 0, 7), (-70, 110, 6), (-110, -40, 12), (-110, 140, 10),
    (0, 50, 3.6), (30, 46, 4.2), (60, 44, 5.0), (95, 52, 4.6), (130, 46, 5.4), (150, 40, 4.8), (175, 44, 4.0),
    # norte (esquerda): a fazenda num patamar baixo, o moinho um pouco acima, colinas atrás
    (16, 22, 6.2), (38, 8, 8.0), (-5, 10, 8), (70, 10, 10), (30, -35, 16), (95, -30, 18), (140, 0, 12),
    (180, -30, 16), (4, 37, 4.8), (110, 22, 9),
    # sul (direita): o acampamento num terraço baixo e o morro da torre
    (40, 70, 5.4), (20, 85, 7.0), (78, 88, 12.0), (100, 110, 13), (140, 100, 11), (50, 110, 10),
    (80, 140, 15), (160, 80, 9), (200, 90, 10), (0, 110, 8),
    # leste: colinas baixas fecham a vista depois da barreira
    (200, 45, 5.0), (235, 0, 10), (235, 100, 10), (246, 50, 9),
]


def relevo():
    X, Z = AP.grade()
    c = np.array(CONTROLE, float)
    rbf = RBFInterpolator(c[:, :2], c[:, 2], kernel="thin_plate_spline", smoothing=3.0)
    g = 101
    xs = np.linspace(ORIGEM, ORIGEM + TAM, g)
    gx, gz = np.meshgrid(xs, xs)
    h = rbf(np.column_stack([gx.ravel(), gz.ravel()])).reshape(g, g)
    h = ndimage.zoom(h, N / g, order=3)[:N, :N]
    # ondulação suave (colinas "de desenho": nada pontudo)
    dv = np.hypot(X - CENTRO[0], Z - CENTRO[1])
    h += AP.ruido(41, 70, 3) * (2.2 + 4.0 * smooth(80, 170, dv))
    h += AP.ruido(43, 18, 2) * 0.45
    # montanhas na borda (iguais às de Arinar), bem mais baixas a leste: lá a vista abre para a mata gigante
    ex, ez = np.abs(X - CENTRO[0]) / 200, np.abs(Z - CENTRO[1]) / 200
    dq = (ex ** 6 + ez ** 6) ** (1 / 6) * 200 + AP.ruido(51, 70, 3) * 16
    crista = np.clip(1 - np.abs(AP.ruido(53, 80, 3)) * 2.6, 0, 1) ** 1.3
    grande = np.clip(0.6 + AP.ruido(57, 170, 2) * 2.2, 0.15, 1.3)
    ang = np.arctan2(Z - CENTRO[1], X - CENTRO[0])
    leste = np.exp(-(ang / 0.55) ** 2)          # 1 bem a leste, some até ~45°
    fator = 1.0 - 0.82 * leste
    h += smooth(118, 200, dq) ** 1.5 * (12 + grande * (crista * 50 + AP.ruido(59, 45, 3) * 14)) * fator
    return X, Z, h


def aplainar(X, Z, h):
    for nome, (cx, cz, r, borda, extra) in PLATOS.items():
        ia, ja = int((cz - ORIGEM) / PASSO), int((cx - ORIGEM) / PASSO)
        alvo = float(np.mean(h[ia - 4:ia + 5, ja - 4:ja + 5])) + extra
        d = np.hypot(X - cx, Z - cz)
        w = 1 - smooth(r, r + borda, d)
        h[:] = h * (1 - w) + alvo * w
        PLATOS[nome] = (cx, cz, r, borda, extra, alvo)


def rio(X, Z, h):
    pts = [(p[0], p[1]) for p in catmull(RIO, 2.0)]
    d, _ = dist_polilinha(X, Z, pts)
    meia = RIO_LARG / 2
    margem = AGUA + 1.5 + np.maximum(d - meia - 1.0, 0) * 0.3
    h[:] = np.minimum(h, margem)
    fundo = AGUA - 2.2 * (1 - smooth(0, meia, d) ** 2)
    h[:] = np.where(d < meia + 0.8, np.minimum(h, np.maximum(fundo, AGUA - 2.2) + smooth(meia - 1, meia + 0.8, d) * 2.0), h)
    return d


def estrada(X, Z, h, d_rio):
    """achata a faixa da estrada (altura suavizada ao longo dela) e marca as rodas (sulcos) no meio."""
    pts = catmull([p[:2] for p in ESTRADA], 1.0)
    pts = [(p[0], p[1]) for p in pts]
    # alturas ao longo: amostra o relevo e suaviza; nas pontas da ponte fica a altura do tabuleiro
    hs = []
    for x, z in pts:
        i, j = int(round((z - ORIGEM) / PASSO)), int(round((x - ORIGEM) / PASSO))
        i, j = min(max(i, 0), N - 1), min(max(j, 0), N - 1)
        hs.append(h[i, j])
    hs = ndimage.gaussian_filter1d(np.array(hs), 7.0, mode="nearest")
    xa, xb = ESTRADA[PONTE[0]][0], ESTRADA[PONTE[1]][0]
    for k, (x, z) in enumerate(pts):
        # rampa de 16 m dos dois lados da ponte até a altura do tabuleiro
        if xa - 16 <= x <= xb + 16:
            dist = 0.0 if xa <= x <= xb else min(abs(x - xa), abs(x - xb))
            t = smooth(0, 16, dist)
            hs[k] = PONTE_Y * (1 - t) + hs[k] * t
    d, s = dist_polilinha(X, Z, pts)
    acum = np.concatenate([[0], np.cumsum([math.hypot(b[0] - a[0], b[1] - a[1]) for a, b in zip(pts[:-1], pts[1:])])])
    alvo = np.interp(s, acum, hs)
    meia = LARG / 2
    w = 1 - smooth(meia, meia + 7.0, d)
    w = np.where(d_rio < RIO_LARG / 2 + 2.0, 0.0, w)          # embaixo da ponte o rio continua
    h[:] = h * (1 - w) + alvo * w
    # sulcos das rodas (0,07 m) e o meio levemente mais alto
    sulco = np.exp(-((np.abs(d) - 0.75) / 0.22) ** 2) * 0.07
    h[:] -= np.where(d < meia, sulco, 0.0)
    return pts, [float(v) for v in hs], d


class Plano:
    def __init__(self):
        X, Z, h = relevo()
        aplainar(X, Z, h)
        d_rio = rio(X, Z, h)
        self.estrada, self.estrada_h, self.d_estrada = estrada(X, Z, h, d_rio)
        self.h = h
        self.X, self.Z = X, Z

    def altura(self, x, z):
        fx, fz = (x - ORIGEM) / PASSO, (z - ORIGEM) / PASSO
        i0, j0 = int(math.floor(fz)), int(math.floor(fx))
        i0, j0 = min(max(i0, 0), N - 2), min(max(j0, 0), N - 2)
        tz, tx = fz - i0, fx - j0
        a = self.h[i0, j0] * (1 - tx) + self.h[i0, j0 + 1] * tx
        b = self.h[i0 + 1, j0] * (1 - tx) + self.h[i0 + 1, j0 + 1] * tx
        return float(a * (1 - tz) + b * tz)

    def salvar(self):
        pasta = os.path.join(RAIZ, "aventura", "dados")
        self.h.astype(np.float32).tofile(os.path.join(pasta, "estrada_altura.bin"))
        self.h[::2, ::2].astype(np.float32).tofile(os.path.join(pasta, "estrada_colisao.bin"))
        AP.salvar_terreno_bin(self.h, os.path.join(pasta, "estrada_terreno.bin"), (40, 50))


INICIO = (-58.0, 50.5, 90.0)        # do lado de Arinar, antes da ponte, olhando para o leste (nascer do sol)
JAVALIS = [(102, 68), (110, 60), (124, 64), (92, 22), (118, 20), (130, 84), (106, 98)]
MARCAS = [("Ponte de Pedra", -27, 50), ("Fazenda abandonada", 16, 22), ("Moinho velho", 38, 8),
          ("Acampamento", 40, 70), ("Torre em ruínas", 78, 88), ("Vau das Garças", 156, 40), ("Para Arinar", -120, 53)]


def salvar_json(p):
    rio_pts = [(round(x, 2), round(z, 2)) for x, z in catmull(RIO, 3.0)]
    dados = {
        "origem": ORIGEM, "tam": TAM, "passo": PASSO, "n": N, "agua": AGUA, "rio": rio_pts, "rio_larg": RIO_LARG,
        "moradores": {}, "barracas": [], "inimigos": [],
        "javalis": [[x, z, round(p.altura(x, z), 2)] for x, z in JAVALIS],
        "inicio": [INICIO[0], INICIO[1], round(p.altura(INICIO[0], INICIO[1]), 3), INICIO[2]],
        "marcas": [[n, x, z] for n, x, z in MARCAS],
        "praca": [40.0, 70.0, round(p.altura(40, 70), 2)],
        "ruas": {"estrada": [[round(x, 2), round(z, 2), round(y, 2)] for (x, z), y in list(zip(p.estrada, p.estrada_h))[::4]]},
        "platos": {k: [v[0], v[1], v[2], round(v[5], 3)] for k, v in PLATOS.items()},
        "ponte": [ESTRADA[PONTE[0]][0], ESTRADA[PONTE[1]][0], 50.0, PONTE_Y],
    }
    json.dump(dados, open(os.path.join(RAIZ, "aventura", "dados", "estrada_plano.json"), "w"), ensure_ascii=False)


def previa(p, caminho):
    from PIL import Image
    h = p.h
    gz, gx = np.gradient(h, PASSO)
    luz = np.clip(0.6 + (-gx * 0.6 - gz * 0.5) * 0.9, 0, 1)
    cor = np.zeros(h.shape + (3,))
    cor[..., 0], cor[..., 1], cor[..., 2] = 0.35 + h * 0.012, 0.55 + h * 0.006, 0.25
    cor = np.where((h < AGUA + 0.05)[..., None], np.array([0.2, 0.4, 0.7]), cor)
    cor = np.where((p.d_estrada < LARG / 2)[..., None], np.array([0.6, 0.45, 0.3]), cor)
    img = (np.clip(cor * luz[..., None], 0, 1) * 255).astype(np.uint8)
    Image.fromarray(img).save(caminho)


if __name__ == "__main__":
    pl = Plano()
    pl.salvar()
    salvar_json(pl)
    print("alturas: min %.1f max %.1f; estrada %.1f..%.1f" % (pl.h.min(), pl.h.max(), min(pl.estrada_h), max(pl.estrada_h)))
    if len(sys.argv) > 1:
        previa(pl, sys.argv[1])
