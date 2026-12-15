# Soulgate Aventura — PLANO da Vila de Arinar (versão "no morro").
# Só Python + numpy/scipy (sem Blender): define o relevo (morro, rio, montanhas), as ruas, os platôs das
# casas, os muros de arrimo e as escadas. Os outros scripts importam este:
#   vila_arinar.py   (Blender: casas, muros, escadas, ponte, moinho -> arinar.gltf + arinar.json)
#   mascara_arinar.py, mapa_arinar.py
# Rodando direto:  python3 -I ferramentas/aventura/arinar_plano.py [previa.png]
#   -> aventura/dados/arinar_altura.bin (alturas, float32, PASSO m), aventura/modelos/arinar/terreno.glb
#      e uma prévia vista de cima.
#
# Coordenadas do Godot: x para leste, z para o SUL (para baixo no mapa), y para cima. Metros.

import os, math, json, struct
import numpy as np
from scipy import ndimage
from scipy.interpolate import RBFInterpolator

RAIZ = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
ORIGEM = -150.0
TAM = 400.0
PASSO = 0.5
N = int(round(TAM / PASSO)) + 1
AGUA = -1.0           # nível do rio

# ------------------------------------------------------------------ relevo natural
# pontos de controle (x, z, altura): o morro da vila e os arredores
CONTROLE = [
    (12, -4, 37), (28, 18, 27), (38, 34, 22.5), (58, 62, 14.5), (74, 92, 8.5), (64, 122, 3.6), (96, 120, 2.6),
    (118, 48, 12), (92, 40, 17.5), (6, 62, 15), (-22, 40, 23), (-34, -4, 29), (8, -54, 33), (60, -4, 25),
    (104, 2, 15), (150, 18, 6), (2, 106, 7), (-42, 112, 5.5), (140, 128, 2.2), (186, 104, 5), (60, 196, 4),
    (120, 196, 7), (-4, 190, 6), (-84, 40, 15), (-92, 140, 6), (206, -10, 9), (206, 200, 9), (-100, -80, 22),
    (60, -100, 24), (200, -90, 14), (-110, 200, 10), (36, 80, 11), (90, 70, 11.5), (130, 90, 4), (30, 130, 3),
    (-60, 80, 9), (160, -40, 10), (24, 112, 9), (46, 118, 7),
]
# penhascos: (pontos da linha, quanto o lado alto sobe, largura da queda, um ponto do lado alto)
PENHASCOS = [
    ([(-34, 124), (-4, 120), (22, 117), (44, 121)], 6.5, 2.5, (10, 100)),
    ([(124, 66), (134, 82), (138, 100)], 5.5, 3.0, (110, 86)),
    ([(-8, 6), (-12, 30), (-6, 52)], 7.0, 3.0, (14, 30)),
]

RIO = [(262, 6), (214, 26), (176, 48), (160, 80), (146, 106), (122, 132), (90, 146), (56, 150), (22, 143),
       (-12, 150), (-56, 166), (-100, 168), (-160, 160)]
RIO_LARG = 13.0


def catmull(pts, passo=1.0):
    """Curva suave passando pelos pontos (x, z[, ...]); devolve lista de pontos a cada ~passo m."""
    pts = [tuple(p) for p in pts]
    if len(pts) < 3:
        out = []
        a, b = np.array(pts[0], float), np.array(pts[1], float)
        n = max(1, int(np.linalg.norm(b[:2] - a[:2]) / passo))
        for i in range(n + 1):
            out.append(tuple(a + (b - a) * i / n))
        return out
    P = [np.array(p, float) for p in pts]
    P = [P[0] * 2 - P[1]] + P + [P[-1] * 2 - P[-2]]
    out = []
    for i in range(1, len(P) - 2):
        p0, p1, p2, p3 = P[i - 1], P[i], P[i + 1], P[i + 2]
        n = max(1, int(np.linalg.norm(p2[:2] - p1[:2]) / passo))
        for k in range(n):
            t = k / n
            t2, t3 = t * t, t * t * t
            out.append(tuple(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 +
                                    (-p0 + 3 * p1 - 3 * p2 + p3) * t3)))
    out.append(tuple(P[-2]))
    return out


def grade():
    xs = ORIGEM + np.arange(N) * PASSO
    return np.meshgrid(xs, xs)          # X[iz, ix], Z[iz, ix]


def ruido(sem, celula, oit=4):
    """ruído fractal suave na grade (média ~0, amplitude ~1)"""
    r = np.random.RandomState(sem)
    tot = np.zeros((N, N))
    amp, soma = 1.0, 0.0
    for o in range(oit):
        c = max(4, int(TAM / celula) + 3)
        g = r.uniform(-1, 1, (c, c))
        z = ndimage.zoom(g, (N + 40) / c, order=3)[20:20 + N, 20:20 + N]
        tot += z * amp
        soma += amp
        amp *= 0.5
        celula /= 2.0
    return tot / soma


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def dist_polilinha(X, Z, pts):
    """distância de cada ponto da grade até a polilinha + parâmetro (metros ao longo dela)"""
    d = np.full(X.shape, 1e9)
    s = np.zeros(X.shape)
    acum = 0.0
    for (ax, az), (bx, bz) in zip(pts[:-1], pts[1:]):
        vx, vz = bx - ax, bz - az
        L2 = vx * vx + vz * vz
        if L2 < 1e-9:
            continue
        t = np.clip(((X - ax) * vx + (Z - az) * vz) / L2, 0, 1)
        dd = np.hypot(X - (ax + vx * t), Z - (az + vz * t))
        m = dd < d
        d[m] = dd[m]
        s[m] = acum + t[m] * math.sqrt(L2)
        acum += math.sqrt(L2)
    return d, s


def relevo_natural(X, Z):
    c = np.array(CONTROLE, float)
    rbf = RBFInterpolator(c[:, :2], c[:, 2], kernel="thin_plate_spline", smoothing=2.0)
    # avalia numa grade grossa (4 m) e amplia
    g = 101
    xs = np.linspace(ORIGEM, ORIGEM + TAM, g)
    gx, gz = np.meshgrid(xs, xs)
    h = rbf(np.column_stack([gx.ravel(), gz.ravel()])).reshape(g, g)
    h = ndimage.zoom(h, N / g, order=3)[:N, :N]
    # irregularidade: pouca perto da vila, mais longe
    dv = np.hypot(X - 55, Z - 60)
    h += ruido(5, 60, 4) * (1.0 + 7.0 * smooth(55, 150, dv))
    h += ruido(9, 14, 2) * (0.5 + 1.0 * smooth(60, 140, dv))
    # montanhas na borda (fecham o mundo): distância "quadrada arredondada" com a borda torta
    ex, ez = np.abs(X - 50) / 200, np.abs(Z - 50) / 200
    dq = (ex ** 6 + ez ** 6) ** (1 / 6) * 200 + ruido(21, 70, 3) * 18
    crista = np.clip(1 - np.abs(ruido(17, 80, 3)) * 2.6, 0, 1) ** 1.3
    grande = np.clip(0.6 + ruido(31, 170, 2) * 2.2, 0.15, 1.3)
    h += smooth(112, 200, dq) ** 1.5 * (14 + grande * (crista * 58 + ruido(29, 45, 3) * 16))
    # penhascos (queda de rocha)
    for linha, queda, larg, alto in PENHASCOS:
        pts = [(p[0], p[1]) for p in catmull(linha, 1.0)]
        d = np.full(X.shape, 1e9)
        lado = np.zeros(X.shape)
        for (ax, az), (bx, bz) in zip(pts[:-1], pts[1:]):
            vx, vz = bx - ax, bz - az
            L2 = vx * vx + vz * vz
            t = np.clip(((X - ax) * vx + (Z - az) * vz) / L2, 0, 1)
            dd = np.hypot(X - (ax + vx * t), Z - (az + vz * t))
            m = dd < d
            d[m] = dd[m]
            cr = (vx * (Z - az) - vz * (X - ax))
            lado[m] = np.sign(cr[m])
        # some nas pontas (sem degrau solto)
        # lado alto = negativo
        ia, ja = int((alto[1] - ORIGEM) / PASSO), int((alto[0] - ORIGEM) / PASSO)
        sd = d * lado * (-np.sign(lado[ia, ja]) if lado[ia, ja] != 0 else 1)
        L_tot = sum(math.hypot(b2[0] - a2[0], b2[1] - a2[1]) for a2, b2 in zip(pts[:-1], pts[1:]))
        _, s_ao_longo = dist_polilinha(X, Z, pts)
        pontas = smooth(0, 14, s_ao_longo) * smooth(0, 14, L_tot - s_ao_longo) * (1 - smooth(18, 40, d))
        # o lado alto sobe (some devagar para dentro, em 45 m): degrau de rocha na linha
        h += queda * (1 - smooth(-larg / 2, larg / 2, sd)) * (1 - smooth(10, 45, -sd)) * pontas
    # vale do rio
    rio = catmull(RIO, 2.0)
    d, _ = dist_polilinha(X, Z, [(p[0], p[1]) for p in rio])
    meia = RIO_LARG / 2
    margem = AGUA + 1.6 + np.maximum(d - meia - 1.0, 0) * 0.32
    h = np.minimum(h, margem)
    fundo = AGUA - 2.4 * (1 - smooth(0, meia, d) ** 2)
    h = np.where(d < meia + 0.8, np.minimum(h, np.maximum(fundo, AGUA - 2.4) + smooth(meia - 1, meia + 0.8, d) * 2.0), h)
    return h


# ------------------------------------------------------------------ ruas
# (nome, tipo "pedra"/"terra", largura, pontos [(x, z) ou (x, z, altura fixa)], trechos de ponte (de_m, ate_m))
RUAS = [
    # estrada do sul: campo -> ponte velha -> portal -> subida em curva até a praça
    ("principal", "pedra", 6.0, [(58, 236), (58, 182), (58, 164, 2.6), (58, 158, 2.6), (58, 140, 2.6), (59, 133, 2.6),
                                 (63, 122), (72, 110), (80, 97), (79, 85), (71, 76), (64, 72, 14.5)]),
    # da praça até o largo da guilda, no alto
    ("alta", "escadaria", 5.0, [(48.7, 51.8, 14.5), (39.9, 42.3, 22.0)]),
    # oeste: praça -> casas de baixo -> bosque
    ("oeste", "terra", 5.0, [(44, 66, 14.5), (28, 72), (8, 76), (-24, 78), (-70, 70), (-128, 58)]),
    # leste: praça -> moinho -> ponte do leste -> montanhas
    ("leste", "terra", 5.0, [(72, 56, 14.5), (90, 50), (110, 50), (130, 60), (143, 72, 2.4), (148, 74, 2.4),
                             (172, 80, 2.4), (178, 82, 2.4), (200, 84), (244, 86)]),
    # beira-rio: da estrada do sul até o cais
    ("ribeira", "pedra", 4.5, [(63, 124), (82, 129), (102, 129), (120, 124)]),
    # trilha do mirante (alto do morro) e da floresta ao norte
    ("mirante", "terra", 3.5, [(28, 30, 22.0), (20, 16), (14, 2), (6, -26), (0, -70), (-6, -128)]),
    # vielas
    ("viela_so", "terra", 3.5, [(46, 74), (36, 86), (30, 100), (34, 112)]),
    ("viela_l", "terra", 3.5, [(80, 97), (96, 99), (106, 92)]),
]
PONTES = {"principal": ((58, 162), (58.6, 136)), "leste": ((144.5, 72.6), (176, 81.2))}


# ------------------------------------------------------------------ praça, largos e platôs
# círculos: (nome, x, z, raio, altura, tipo do chão)
CIRCULOS = [
    ("praca", 58.0, 62.0, 14.0, 14.5, "pedra"),
    ("largo", 34.0, 36.0, 8.5, 22.0, "pedra"),
    ("mirante", 12.0, -4.0, 9.0, None, "terra"),
]

# construções: (id, tipo, x, z, largura W, comprimento D, giro, andares)  — a porta fica no +z local
# giro: 0 = porta para o sul (+z), 90 = leste (+x), 180 = norte, 270 = oeste
CASAS = [
    ("guilda", "guilda", 31.0, 20.5, 8, 14, 0, 3),
    ("emporio", "emporio", 75.0, 43.0, 8, 12, None, 2),
    ("ferraria", "ferraria", 41.0, 81.0, 8, 10, None, 2),
    ("padaria", "casa", 77.0, 70.0, 6, 8, None, 2),
    ("casa_praca_o", "casa", 38.0, 56.0, 6, 8, None, 3),
    ("casa_praca_n", "casa", 58.0, 39.5, 6, 10, None, 3),
    ("casa_alta_1", "casa", 48.0, 29.0, 6, 8, None, 2),
    ("casa_alta_2", "casa", 17.0, 36.0, 6, 8, None, 2),
    ("casa_oeste_1", "casa", 25.0, 61.0, 6, 8, None, 2),
    ("casa_oeste_2", "casa", 10.0, 88.0, 8, 8, None, 2),
    ("casa_so_1", "casa", 24.0, 94.0, 6, 8, None, 2),
    ("casa_so_2", "casa", 43.0, 106.0, 6, 8, None, 2),
    ("casa_sul_1", "grande", 91.0, 86.0, 8, 12, None, 3),
    ("casa_sul_2", "casa", 64.0, 97.0, 6, 8, None, 2),
    ("casa_sul_3", "casa", 85.0, 114.0, 6, 8, None, 2),
    ("casa_rib_1", "casa", 76.0, 138.0, 6, 8, None, 2),
    ("casa_rib_2", "casa", 95.0, 139.0, 6, 8, None, 2),
    ("casa_rib_3", "casa", 112.0, 114.0, 6, 8, None, 2),
    ("casa_leste", "casa", 99.0, 61.0, 6, 8, None, 2),
    ("casa_norte", "grande", 88.0, 37.0, 8, 10, None, 2),
    ("moinho", "moinho", 120.0, 40.0, 4, 4, 0, 3),
]


def frente(giro):
    g = math.radians(giro)
    return (math.sin(g), math.cos(g))


# ------------------------------------------------------------------ cálculo
class Plano:
    def __init__(self):
        self.X, self.Z = grade()
        self.h = relevo_natural(self.X, self.Z)
        self.nat = self.h.copy()
        self.ruas = []          # dicts com pontos densos [(x,z,y)], largura, tipo, ponte
        self.platos = []        # [(nome, tipo, cx, cz, meia_x, meia_z, giro, altura)] retângulos girados
        self.circs = []
        self.muros = []
        self.escadas = []
        self._ruas()
        self._circulos()
        self._casas()
        self._escadas()
        self._muros()
        self._sob_pontes()

    def _sob_pontes(self):
        """chão embaixo do tabuleiro das pontes: abaixa (senão a grama/terra aparece em cima da ponte)"""
        for r in self.ruas:
            if not r["ponte"]:
                continue
            a, b = r["ponte"]
            A, B = r["pts"][a], r["pts"][b]
            y = (A[2] + B[2]) / 2
            tx, tz = B[0] - A[0], B[1] - A[1]
            L0 = math.hypot(tx, tz)
            tx, tz = tx / L0, tz / L0
            ext = 2.5
            meia = (r["larg"] + 1.0) / 2 + 0.4
            dx, dz = self.X - (A[0] + B[0]) / 2, self.Z - (A[1] + B[1]) / 2
            ao_longo = dx * tx + dz * tz
            lado = -dx * tz + dz * tx
            dentro = (np.abs(ao_longo) <= L0 / 2 + ext - 0.15) & (np.abs(lado) <= meia)
            limite = y - 0.45
            self.h = np.where(dentro & (self.h > limite), limite, self.h)

    # altura com interpolação bilinear
    def altura(self, x, z, h=None):
        h = self.h if h is None else h
        fx = (x - ORIGEM) / PASSO
        fz = (z - ORIGEM) / PASSO
        ix = int(min(max(math.floor(fx), 0), N - 2))
        iz = int(min(max(math.floor(fz), 0), N - 2))
        tx, tz = min(max(fx - ix, 0), 1), min(max(fz - iz, 0), 1)
        a = h[iz, ix] * (1 - tx) + h[iz, ix + 1] * tx
        b = h[iz + 1, ix] * (1 - tx) + h[iz + 1, ix + 1] * tx
        return float(a * (1 - tz) + b * tz)

    def _janela(self, x0, z0, x1, z1):
        i0 = max(0, int((min(x0, x1) - ORIGEM) / PASSO) - 1)
        i1 = min(N, int((max(x0, x1) - ORIGEM) / PASSO) + 2)
        k0 = max(0, int((min(z0, z1) - ORIGEM) / PASSO) - 1)
        k1 = min(N, int((max(z0, z1) - ORIGEM) / PASSO) + 2)
        return slice(k0, k1), slice(i0, i1)

    def _ruas(self):
        for nome, tipo, larg, pts in RUAS:
            dens = catmull([(p[0], p[1]) for p in pts], 1.0)
            # altura: relevo natural suavizado ao longo da rua, com os pontos fixos respeitados
            L = [0.0]
            for a, b in zip(dens[:-1], dens[1:]):
                L.append(L[-1] + math.hypot(b[0] - a[0], b[1] - a[1]))
            L = np.array(L)
            nat = np.array([self.altura(p[0], p[1], self.nat) for p in dens])
            hs = ndimage.gaussian_filter1d(nat, 7.0, mode="nearest")
            fixos = []
            for p in pts:
                if len(p) > 2:
                    k = int(np.argmin([math.hypot(q[0] - p[0], q[1] - p[1]) for q in dens]))
                    fixos.append((L[k], p[2]))
            if fixos:
                fixos.sort()
                # corrige a curva para passar pelos fixos (diferença interpolada) e fica plana nas pontas
                fl = np.array([f[0] for f in fixos])
                fv = np.array([f[1] for f in fixos]) - np.interp(fl, L, hs)
                hs = hs + np.interp(L, fl, fv)
            hs = ndimage.gaussian_filter1d(hs, 2.0, mode="nearest")
            if tipo == "escadaria":
                hs = np.interp(L, [L[0], L[-1]], [fixos[0][1], fixos[-1][1]])
            for f in fixos:
                if tipo == "escadaria":
                    break
                k = int(np.argmin(np.abs(L - f[0])))
                hs[max(0, k - 3):k + 4] = f[1]
            ponte = None
            if nome in PONTES:
                a, b = PONTES[nome]
                ka = int(np.argmin([math.hypot(q[0] - a[0], q[1] - a[1]) for q in dens]))
                kb = int(np.argmin([math.hypot(q[0] - b[0], q[1] - b[1]) for q in dens]))
                ponte = (min(ka, kb), max(ka, kb))
            self.ruas.append({"nome": nome, "tipo": tipo, "larg": larg,
                              "pts": [(dens[i][0], dens[i][1], float(hs[i])) for i in range(len(dens))],
                              "ponte": ponte})
        # aplica no chão: menos importante primeiro
        ordem = sorted(self.ruas, key=lambda r: r["larg"])
        for r in ordem:
            pts = r["pts"]
            meia = r["larg"] / 2
            F = 0.25 if r["tipo"] == "escadaria" else 3.5
            pesos = np.zeros(self.h.shape)
            alvo = np.zeros(self.h.shape)
            dmin = np.full(self.h.shape, 1e9)
            for i, (a, b) in enumerate(zip(pts[:-1], pts[1:])):
                if r["ponte"] and r["ponte"][0] <= i < r["ponte"][1]:
                    continue
                sl = self._janela(a[0] - meia - F, a[1] - meia - F, b[0] + meia + F, b[1] + meia + F)
                sl = self._janela(min(a[0], b[0]) - meia - F, min(a[1], b[1]) - meia - F,
                                  max(a[0], b[0]) + meia + F, max(a[1], b[1]) + meia + F)
                X, Z = self.X[sl], self.Z[sl]
                vx, vz = b[0] - a[0], b[1] - a[1]
                L2 = vx * vx + vz * vz
                t = np.clip(((X - a[0]) * vx + (Z - a[1]) * vz) / L2, 0, 1)
                dd = np.hypot(X - (a[0] + vx * t), Z - (a[1] + vz * t))
                m = dd < dmin[sl]
                dmin[sl] = np.where(m, dd, dmin[sl])
                alvo[sl] = np.where(m, a[2] + (b[2] - a[2]) * t, alvo[sl])
            w = 1 - smooth(meia, meia + F, dmin)
            if r["tipo"] == "escadaria":
                A, B = pts[0], pts[-1]
                Lr = math.hypot(B[0] - A[0], B[1] - A[1])
                al = ((self.X - A[0]) * (B[0] - A[0]) + (self.Z - A[1]) * (B[1] - A[1])) / Lr
                alvo = alvo - 0.6 * np.clip(np.minimum(al, Lr - al) / 0.8, 0, 1)
            self.h = self.h * (1 - w) + alvo * w
            r["dist"] = None

    def _circulos(self):
        for nome, cx, cz, raio, h, tipo in CIRCULOS:
            if h is None:
                h = round(self.altura(cx, cz, self.nat) * 2) / 2
            d = np.hypot(self.X - cx, self.Z - cz)
            if tipo == "terra":
                w = 1 - smooth(raio, raio + 6, d)
                self.h = self.h * (1 - w) + h * w
            else:
                self.h = np.where(d <= raio, h, self.h)
            self.circs.append({"nome": nome, "x": cx, "z": cz, "r": raio, "h": h, "tipo": tipo})

    def _casas(self):
        self.casas = []
        for cid, tipo, x, z, W, D, giro, andares in CASAS:
            if giro is None:
                # porta virada para o ponto de rua mais perto
                melhor = None
                for r in self.ruas:
                    for (rx, rz, _) in r["pts"]:
                        d = math.hypot(rx - x, rz - z)
                        if melhor is None or d < melhor[0]:
                            melhor = (d, rx, rz)
                for c in self.circs:
                    if c["tipo"] == "pedra":
                        d = math.hypot(c["x"] - x, c["z"] - z) - c["r"]
                        if d < melhor[0]:
                            melhor = (d, c["x"], c["z"])
                giro = math.degrees(math.atan2(melhor[1] - x, melhor[2] - z))
                giro = round(giro / 5.0) * 5.0 % 360
            fx, fz = frente(giro)
            # altura: chão na frente da porta (rua) — ou o natural no meio
            px, pz = x + fx * (D / 2 + 2.5), z + fz * (D / 2 + 2.5)
            h = round(self.altura(px, pz) * 4) / 4
            margem_frente, margem = 3.0, 1.6
            # retângulo do platô em coordenadas locais (x local = largura, z local = comprimento, +z = porta)
            mx = W / 2 + margem
            z0, z1 = -D / 2 - margem, D / 2 + margem_frente
            cxl, czl = 0.0, (z0 + z1) / 2
            g = math.radians(giro)
            ccx = x + cxl * math.cos(g) + czl * math.sin(g)
            ccz = z - cxl * math.sin(g) + czl * math.cos(g)
            self._plato(cid, ccx, ccz, mx, (z1 - z0) / 2, giro, h)
            self.casas.append({"id": cid, "tipo": tipo, "x": x, "z": z, "W": W, "D": D, "giro": giro,
                               "andares": andares, "y": h})

    def _plato(self, nome, cx, cz, mx, mz, giro, h):
        g = math.radians(giro)
        c, s = math.cos(g), math.sin(g)
        R = mx + mz + 1
        sl = self._janela(cx - R, cz - R, cx + R, cz + R)
        X, Z = self.X[sl] - cx, self.Z[sl] - cz
        # local: x = c*X - s*Z ; z = s*X + c*Z  (inverso de rot)
        lx = X * c - Z * s
        lz = X * s + Z * c
        m = (np.abs(lx) <= mx) & (np.abs(lz) <= mz)
        self.h[sl] = np.where(m, h, self.h[sl])
        self.platos.append((nome, cx, cz, mx, mz, giro, h))

    # ------------------------------------------------------------ escadas
    def _escadas(self):
        """Casa cujo platô ficou mais alto/baixo que o chão na frente da porta ganha escada reta (32°)
        saindo da beira do platô, na direção da porta."""
        for c in self.casas:
            fx, fz = frente(c["giro"])
            prof = c["D"] / 2 + 3.0
            # a porta fica no trecho do meio da parede da frente (casa de 8 m: 1 m para o lado)
            lx = -c["W"] / 2 + 1 + (c["W"] // 2 // 2) * 2
            g = math.radians(c["giro"])
            ex = c["x"] + lx * math.cos(g) + prof * math.sin(g)
            ez = c["z"] - lx * math.sin(g) + prof * math.cos(g)
            L = 1.2
            for _ in range(14):
                fim = self.altura(ex + fx * (L + 0.5), ez + fz * (L + 0.5))
                L = min(10.0, max(1.2, abs(fim - c["y"]) * 1.6))
            fim = self.altura(ex + fx * (L + 0.5), ez + fz * (L + 0.5))
            dh = fim - c["y"]
            c["acesso"] = [round(ex + fx * (L + 2.0), 2), round(ez + fz * (L + 2.0), 2)]
            if abs(dh) < 0.42:
                continue
            meia = 1.3
            sl = self._janela(ex - L - 3, ez - L - 3, ex + L + 3, ez + L + 3)
            X, Z = self.X[sl] - ex, self.Z[sl] - ez
            ao_longo = X * fx + Z * fz
            lado = X * fz - Z * fx
            m = (ao_longo >= -0.3) & (ao_longo <= L + 0.25) & (np.abs(lado) <= meia)
            lin = c["y"] + dh * np.clip(ao_longo / L, 0, 1)
            lin = lin - 0.6 * np.clip(np.minimum(ao_longo, L - ao_longo) / 0.8, 0, 1)
            self.h[sl] = np.where(m, lin, self.h[sl])
            self.escadas.append({"casa": c["id"], "tipo": "escada", "x0": ex, "z0": ez, "fx": fx, "fz": fz, "L": L, "meia": meia,
                                 "y0": c["y"], "y1": c["y"] + dh})

    def _corta_escada(self, x0, z0, x1, z1, folga=0.35):
        """o trecho de muro (x0,z0)-(x1,z1) encosta em alguma escada/escadaria? (Liang-Barsky no retângulo)"""
        rets = []
        for r in self.ruas:
            if r["tipo"] == "escadaria":
                A, B = r["pts"][0], r["pts"][-1]
                L = math.hypot(B[0] - A[0], B[1] - A[1])
                rets.append((A[0], A[1], (B[0] - A[0]) / L, (B[1] - A[1]) / L, L, r["larg"] / 2))
        for e in self.escadas:
            rets.append((e["x0"], e["z0"], e["fx"], e["fz"], e["L"], e["meia"]))
        for ox, oz, fx, fz, L, meia in rets:
            def loc(x, z):
                X, Z = x - ox, z - oz
                return X * fx + Z * fz, X * fz - Z * fx
            a0, l0 = loc(x0, z0)
            a1, l1 = loc(x1, z1)
            t0, t1 = 0.0, 1.0
            ok = True
            for p_, q_ in ((-(a1 - a0), a0 - (-0.7 - folga)), (a1 - a0, (L + 0.7 + folga) - a0),
                           (-(l1 - l0), l0 - (-meia - folga)), (l1 - l0, (meia + folga) - l0)):
                if abs(p_) < 1e-9:
                    if q_ < 0:
                        ok = False
                        break
                    continue
                t = q_ / p_
                if p_ < 0:
                    t0 = max(t0, t)
                else:
                    t1 = min(t1, t)
                if t0 > t1:
                    ok = False
                    break
            if ok:
                return True
        return False

    def _na_escada(self, x, z, folga=0.3):
        for r in self.ruas:
            if r["tipo"] != "escadaria":
                continue
            A, B = r["pts"][0], r["pts"][-1]
            tx, tz = B[0] - A[0], B[1] - A[1]
            L = math.hypot(tx, tz)
            al = ((x - A[0]) * tx + (z - A[1]) * tz) / L
            la = abs((x - A[0]) * tz - (z - A[1]) * tx) / L
            if -0.6 - folga <= al <= L + 0.6 + folga and la <= r["larg"] / 2 + folga:
                return True
        for e in self.escadas:
            X, Z = x - e["x0"], z - e["z0"]
            al = X * e["fx"] + Z * e["fz"]
            la = X * e["fz"] - Z * e["fx"]
            if -folga - 0.2 <= al <= e["L"] + folga and abs(la) <= e["meia"] + folga:
                return True
        return False

    # ------------------------------------------------------------ muros de arrimo
    def _muros(self):
        bordas = []      # segmentos (ax, az, bx, bz, dono, cx, cz)
        for nome, cx, cz, mx, mz, giro, h in self.platos:
            g = math.radians(giro)
            def w(lx, lz):
                return (cx + lx * math.cos(g) + lz * math.sin(g), cz - lx * math.sin(g) + lz * math.cos(g))
            cs = [w(-mx, -mz), w(mx, -mz), w(mx, mz), w(-mx, mz)]
            for k in range(4):
                bordas.append(cs[k] + cs[(k + 1) % 4] + (nome, cx, cz))
        for c in self.circs:
            if c["tipo"] != "pedra":
                continue
            n = max(8, int(2 * math.pi * c["r"] / 2.0))
            for k in range(n):
                a0, a1 = 2 * math.pi * k / n, 2 * math.pi * (k + 1) / n
                bordas.append((c["x"] + c["r"] * math.cos(a0), c["z"] + c["r"] * math.sin(a0),
                               c["x"] + c["r"] * math.cos(a1), c["z"] + c["r"] * math.sin(a1), c["nome"], c["x"], c["z"]))
        # lados das escadarias (ruas de degraus)
        for r in self.ruas:
            if r["tipo"] != "escadaria":
                continue
            A, B = r["pts"][0], r["pts"][-1]
            tx, tz = B[0] - A[0], B[1] - A[1]
            l = math.hypot(tx, tz)
            wx, wz = -tz / l * r["larg"] / 2, tx / l * r["larg"] / 2
            for sg in (-1, 1):
                bordas.append((A[0] + wx * sg, A[1] + wz * sg, B[0] + wx * sg, B[1] + wz * sg, "escada",
                               (A[0] + B[0]) / 2, (A[1] + B[1]) / 2))
        # lados das escadas
        for e in self.escadas:
            for sg in (-1, 1):
                ox, oz = e["fz"] * e["meia"] * sg, -e["fx"] * e["meia"] * sg
                bordas.append((e["x0"] + ox, e["z0"] + oz, e["x0"] + ox + e["fx"] * e["L"], e["z0"] + oz + e["fz"] * e["L"],
                               "escada", e["x0"] + e["fx"] * e["L"] / 2, e["z0"] + e["fz"] * e["L"] / 2))
        pecas = []
        for ax, az, bx, bz, dono, dcx, dcz in bordas:
            L = math.hypot(bx - ax, bz - az)
            n = max(1, int(round(L / 2.0)))
            for k in range(n):
                x0, z0 = ax + (bx - ax) * k / n, az + (bz - az) * k / n
                x1, z1 = ax + (bx - ax) * (k + 1) / n, az + (bz - az) * (k + 1) / n
                mxp, mzp = (x0 + x1) / 2, (z0 + z1) / 2
                if dono != "escada" and self._corta_escada(x0, z0, x1, z1):
                    continue
                tx, tz = (x1 - x0), (z1 - z0)
                l = math.hypot(tx, tz)
                nx, nz = tz / l, -tx / l
                hs_a, hs_b = [], []
                for f in (0.1, 0.5, 0.9):
                    px, pz = x0 + tx * f, z0 + tz * f
                    hs_a.append(self.altura(px + nx * 0.7, pz + nz * 0.7))
                    hs_b.append(self.altura(px - nx * 0.7, pz - nz * 0.7))
                da = sum(hs_a) / 3 - sum(hs_b) / 3
                if abs(da) < 0.45:
                    continue
                if da > 0:      # lado +n é o alto: o muro olha para -n
                    nx, nz = -nx, -nz
                    alto, baixo = max(hs_a), min(hs_b)
                else:
                    alto, baixo = max(hs_b), min(hs_a)
                # quem fica no alto: o próprio platô (dono) ou o terreno de fora (platô cortado no morro)
                dono_alto = dono if ((dcx - mxp) * nx + (dcz - mzp) * nz) < 0 else None
                pecas.append({"x0": x0, "z0": z0, "x1": x1, "z1": z1, "nx": nx, "nz": nz,
                              "topo": alto, "base": baixo - 0.4, "alto": dono_alto, "baixo": baixo})
        # tira repetidos (bordas de platôs encostados)
        vistos = set()
        self.muros = []
        for p in pecas:
            k = (round((p["x0"] + p["x1"]) / 2, 0), round((p["z0"] + p["z1"]) / 2, 0))
            if k in vistos:
                continue
            vistos.add(k)
            self.muros.append(p)
        # o chão na frente de cada muro fica no nível de baixo (o degrau some atrás do muro)
        for p in self.muros:
            x0, z0, x1, z1, nx, nz = p["x0"], p["z0"], p["x1"], p["z1"], p["nx"], p["nz"]
            sl = self._janela(min(x0, x1) - 1.5, min(z0, z1) - 1.5, max(x0, x1) + 1.5, max(z0, z1) + 1.5)
            X, Z = self.X[sl], self.Z[sl]
            tx, tz = x1 - x0, z1 - z0
            L = math.hypot(tx, tz)
            t = ((X - x0) * tx + (Z - z0) * tz) / (L * L)
            s = (X - x0) * nx + (Z - z0) * nz
            fundo = -0.2 if p["alto"] == "escada" else -0.55
            m = (t >= -0.05) & (t <= 1.05) & (s >= fundo) & (s <= 0.75)
            baixo = self.altura((x0 + x1) / 2 + nx * 1.1, (z0 + z1) / 2 + nz * 1.1)
            self.h[sl] = np.where(m, np.minimum(self.h[sl], baixo), self.h[sl])
            p["base"] = min(p["base"], baixo - 0.4)

    # ------------------------------------------------------------ saídas
    def salvar_alturas(self):
        pasta = os.path.join(RAIZ, "aventura", "dados")
        self.h.astype(np.float32).tofile(os.path.join(pasta, "arinar_altura.bin"))
        # colisão: 1 m por ponto
        self.h[::2, ::2].astype(np.float32).tofile(os.path.join(pasta, "arinar_colisao.bin"))

    def salvar_terreno(self):
        salvar_terreno_bin(self.h, os.path.join(RAIZ, "aventura", "dados", "arinar_terreno.bin"), (60, 75))


def salvar_terreno_bin(h, caminho, centro):
        """Malha do chão em pedaços de 4 m, cada um com a resolução que precisa (plano = 2 triângulos,
        degrau de muro = 0,5 m), agrupados em blocos de 48 m (um nó por bloco). Usado também pela Estrada do Leste."""
        from scipy.ndimage import map_coordinates
        C = 8
        nc = (N - 1) // C
        gz, gx = np.gradient(h, PASSO)
        nrm = np.dstack([-gx, np.ones_like(h), -gz])
        nrm /= np.linalg.norm(nrm, axis=2, keepdims=True)
        passos = np.zeros((nc, nc), int)
        for ci in range(nc):
            for cj in range(nc):
                b = h[ci * C:ci * C + C + 1, cj * C:cj * C + C + 1]
                cx = ORIGEM + (cj + 0.5) * C * PASSO
                cz = ORIGEM + (ci + 0.5) * C * PASSO
                dv = math.hypot(cx - centro[0], cz - centro[1])
                tol = 0.13 if dv < 85 else (0.3 if dv < 120 else (0.8 if dv < 160 else 1.6))
                # montanhas lá longe: no mínimo 1-2 m por quadrado (ninguém chega perto)
                esc = 1 if dv < 165 else (2 if dv < 205 else 4)
                for s_ in (8, 4, 2):
                    if s_ < esc:
                        break
                    sub = b[::s_, ::s_]
                    k = np.arange(C + 1) / s_
                    I, J = np.meshgrid(k, k, indexing="ij")
                    rec = map_coordinates(sub, [I, J], order=1)
                    if np.abs(rec - b).max() < tol:
                        esc = s_
                        break
                passos[ci, cj] = esc
        G = 12
        ng = (nc + G - 1) // G
        blocos = []
        for gi in range(ng):
            for gj in range(ng):
                P, NR, IX = [], [], []
                for ci in range(gi * G, min(nc, gi * G + G)):
                    for cj in range(gj * G, min(nc, gj * G + G)):
                        s_ = passos[ci, cj]
                        m = C // s_ + 1
                        base = len(P)
                        for a in range(m):
                            for b2 in range(m):
                                iz, ix = ci * C + a * s_, cj * C + b2 * s_
                                P.append((ORIGEM + ix * PASSO, h[iz, ix], ORIGEM + iz * PASSO))
                                NR.append(tuple(nrm[iz, ix]))
                        for a in range(m - 1):
                            for b2 in range(m - 1):
                                v0 = base + a * m + b2
                                v1, v2, v3 = v0 + 1, v0 + m, v0 + m + 1
                                IX += [v0, v1, v2, v1, v3, v2]
                        # saia (tira para baixo) nos lados onde o vizinho tem outra resolução: tapa frestas
                        lados = []
                        if ci > 0 and passos[ci - 1, cj] != s_: lados.append([base + b2 for b2 in range(m)])
                        if ci < nc - 1 and passos[ci + 1, cj] != s_: lados.append([base + (m - 1) * m + b2 for b2 in range(m)][::-1])
                        if cj > 0 and passos[ci, cj - 1] != s_: lados.append([base + a * m for a in range(m)][::-1])
                        if cj < nc - 1 and passos[ci, cj + 1] != s_: lados.append([base + a * m + m - 1 for a in range(m)])
                        for lado in lados:
                            b0 = len(P)
                            for v in lado:
                                x, y, z = P[v]
                                P.append((x, y - 0.8, z))
                                NR.append(NR[v])
                            for k in range(len(lado) - 1):
                                a0, a1 = lado[k], lado[k + 1]
                                c0, c1 = b0 + k, b0 + k + 1
                                IX += [a0, c0, a1, a1, c0, c1, a0, a1, c0, a1, c1, c0]
                if P:
                    blocos.append((np.array(P, np.float32), np.array(NR, np.float32), np.array(IX, np.int32)))
        # gravado no formato "Variant" do Godot (bytes_to_var): Array de [PackedVector3Array posições,
        # PackedVector3Array normais, PackedInt32Array índices] — o jogo carrega sem laço nenhum
        def arr_v3(a):
            return struct.pack("<II", 36, len(a)) + a.astype("<f4").tobytes()
        def arr_i32(a):
            return struct.pack("<II", 30, len(a)) + a.astype("<i4").tobytes()
        corpo = struct.pack("<II", 28, len(blocos))
        for P, NR, IX in blocos:
            corpo += struct.pack("<II", 28, 3) + arr_v3(P) + arr_v3(NR) + arr_i32(IX)
        with open(caminho, "wb") as f:
            f.write(corpo)
        tri = sum(len(b[2]) for b in blocos) // 3
        print("terreno: %d blocos, %d triângulos, passos %s" % (len(blocos), tri,
              {int(k): int(v) for k, v in zip(*np.unique(passos, return_counts=True))}))


# moradores: nome -> (x, z, olhando para x, z)   (as falas e missões continuam em data/moradores.json)
MORADORES = {
    "Guarda Roderic": (37.5, 30.0, 34.0, 40.0),
    "Mestre Edgar": (28.5, 33.0, 36.0, 38.0),
    "Clone Orlan": (63.5, 66.0, 58.0, 62.0),
    "Anita": (47.5, 63.5, 58.0, 62.0),
    "Doutor Cardo": (70.0, 60.0, 58.0, 62.0),
    "Dona Carlota": (69.0, 50.5, 58.0, 62.0),
    "Anselmo, o Padeiro": (73.0, 67.5, 58.0, 62.0),
    "Dalva, a Feirante": None, "Ilma, a Tecelã": None, "Bóris, o Queijeiro": None,   # nas barracas
    "Vó Zefa": (27.5, 66.5, 30.0, 72.0),
    "Tonho, o Lavrador": (114.0, 50.0, 120.0, 40.0),
    "Nina": (99.0, 129.0, 105.0, 140.0),
}
# barracas da feira em volta da fonte: (ângulo em graus no mapa, 0 = leste, 90 = sul), quem vende
BARRACAS = [(215, "Dalva, a Feirante"), (325, "Ilma, a Tecelã"), (145, "Bóris, o Queijeiro"), (35, None)]
INIMIGOS = [(50.0, 178.0), (66.0, 183.0), (58.0, 195.0)]
PORTAL = (1.0, -74.0)               # portal do Salão do Uivo (na trilha do norte)
INICIO = (58.0, 72.5, 180.0)       # x, z, rumo em graus (180 = olhando para o norte)
MARCAS = [("Guilda", 31, 20), ("Praça", 58, 62), ("Empório", 75, 43), ("Ferraria", 41, 81), ("Moinho", 120, 40),
          ("Ponte Velha", 58, 148), ("Ribeira", 100, 132), ("Mirante", 12, -4), ("Campo de treino", 58, 186),
          ("Salão do Uivo", 1, -74)]


def salvar_json(p):
    praca = [c for c in p.circs if c["nome"] == "praca"][0]
    mor = {}
    for nome, v in MORADORES.items():
        if v is None:
            continue
        mor[nome] = [v[0], v[1], round(p.altura(v[0], v[1]), 3), v[2], v[3]]
    barracas = []
    for ang, quem in BARRACAS:
        a = math.radians(ang)
        bx, bz = praca["x"] + 8.6 * math.cos(a), praca["z"] + 8.6 * math.sin(a)
        barracas.append([round(bx, 2), round(bz, 2), praca["h"], ang])
        if quem:
            mx, mz = praca["x"] + 10.0 * math.cos(a), praca["z"] + 10.0 * math.sin(a)
            mor[quem] = [round(mx, 2), round(mz, 2), praca["h"], praca["x"], praca["z"]]
    rio = [(round(x, 2), round(z, 2)) for x, z in catmull(RIO, 3.0)]
    dados = {
        "origem": ORIGEM, "tam": TAM, "passo": PASSO, "n": N, "agua": AGUA, "rio": rio, "rio_larg": RIO_LARG,
        "moradores": mor, "barracas": barracas,
        "inimigos": [[x, z, round(p.altura(x, z), 2)] for x, z in INIMIGOS],
        "inicio": [INICIO[0], INICIO[1], round(p.altura(INICIO[0], INICIO[1]), 3), INICIO[2]],
        "marcas": [[n, x, z] for n, x, z in MARCAS],
        "praca": [praca["x"], praca["z"], praca["h"]],
        "ruas": {r["nome"]: [[round(x, 2), round(z, 2), round(y, 2)] for x, z, y in r["pts"][::4] + [r["pts"][-1]]] for r in p.ruas},
    }
    json.dump(dados, open(os.path.join(RAIZ, "aventura", "dados", "arinar_plano.json"), "w"), ensure_ascii=False)


def previa(p, caminho):
    from PIL import Image, ImageDraw
    h = p.h
    gz, gx = np.gradient(h, PASSO)
    luz = np.array([-0.6, 0.55, -0.6])
    nrm = np.dstack([-gx, np.ones_like(h), -gz])
    nrm /= np.linalg.norm(nrm, axis=2, keepdims=True)
    sh = np.clip(nrm @ (luz / np.linalg.norm(luz)), 0, 1)
    base = np.dstack([0.35 + 0.25 * np.clip(h / 30, 0, 1), 0.55 + 0.1 * np.clip(h / 30, 0, 1), np.full_like(h, 0.3)]) * (0.35 + 0.75 * sh[..., None])
    ingreme = np.hypot(gx, gz) > 1.0
    base[ingreme] = base[ingreme] * 0.5 + np.array([0.45, 0.42, 0.4]) * 0.5
    agua = h < AGUA
    base[agua] = [0.25, 0.5, 0.75]
    img = Image.fromarray((np.clip(base, 0, 1) * 255).astype(np.uint8))
    img = img.resize((1600, 1600), Image.BILINEAR)
    K = 1600 / TAM
    d = ImageDraw.Draw(img, "RGBA")
    def q(x, z):
        return ((x - ORIGEM) * K, (z - ORIGEM) * K)
    # curvas de nível a cada 2 m
    for r in p.ruas:
        cor = (200, 190, 175, 200) if r["tipo"] == "pedra" else (190, 150, 100, 200)
        d.line([q(x, z) for x, z, _ in r["pts"]], fill=cor, width=max(1, int(r["larg"] * K)))
        if r["ponte"]:
            a, b = r["ponte"]
            d.line([q(x, z) for x, z, _ in r["pts"][a:b + 1]], fill=(120, 80, 50, 255), width=int(r["larg"] * K))
    for c in p.circs:
        x, y = q(c["x"], c["z"])
        rr = c["r"] * K
        d.ellipse([x - rr, y - rr, x + rr, y + rr], outline=(255, 255, 255, 200), width=2)
    for c in p.casas:
        g = math.radians(c["giro"])
        pts = []
        for lx, lz in ((-c["W"] / 2, -c["D"] / 2), (c["W"] / 2, -c["D"] / 2), (c["W"] / 2, c["D"] / 2), (-c["W"] / 2, c["D"] / 2)):
            pts.append(q(c["x"] + lx * math.cos(g) + lz * math.sin(g), c["z"] - lx * math.sin(g) + lz * math.cos(g)))
        d.polygon(pts, fill=(170, 70, 50, 255), outline=(40, 20, 10, 255))
        fx, fz = frente(c["giro"])
        d.line([q(c["x"], c["z"]), q(c["x"] + fx * c["D"] / 2, c["z"] + fz * c["D"] / 2)], fill=(255, 230, 120, 255), width=3)
        d.text(q(c["x"] - 3, c["z"] - 2), "%s %.1f" % (c["id"][:10], c["y"]), fill=(255, 255, 255, 255))
    for m in p.muros:
        d.line([q(m["x0"], m["z0"]), q(m["x1"], m["z1"])], fill=(255, 40, 40, 255), width=3)
    for e in p.escadas:
        d.line([q(e["x0"], e["z0"]), q(e["x0"] + e["fx"] * e["L"], e["z0"] + e["fz"] * e["L"])], fill=(60, 200, 255, 255), width=int(2.4 * K))
    for r in p.ruas:
        for i in range(0, len(r["pts"]), 20):
            x, z, y = r["pts"][i]
            d.text(q(x + 2, z), "%.1f" % y, fill=(255, 255, 0, 255))
    img.save(caminho)


if __name__ == "__main__":
    import sys, time
    t = time.time()
    p = Plano()
    print("plano em %.1f s; muros %d; altura min %.1f max %.1f" % (time.time() - t, len(p.muros), p.h.min(), p.h.max()))
    if len(sys.argv) > 1:
        previa(p, sys.argv[1])
    p.salvar_alturas()
    p.salvar_terreno()
    salvar_json(p)
    print("escadas", len(p.escadas))
