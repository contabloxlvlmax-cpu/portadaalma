# Soulgate Aventura — grade de "onde dá para andar" na Vila de Arinar (1 m por casa da grade).
# Usada pelo guia da missão (aventura/guia.gd): o herói anda sozinho até o objetivo pelas ruas.
# Saída: aventura/dados/arinar_nav.bin  (uint8, 401 x 401, linha = z, coluna = x)
#   0 = não passa (parede, muro alto, água funda, casa, cerca...)
#   1 = rua / praça / escada (caminho preferido)
#   5 = grama (passa, mas prefere a rua)
#  10 = morro íngreme (passa, mas evita)
# Uso: chamado no fim do vila_arinar.py (main(PL, info, colisoes)); sozinho: python3 -I nav_arinar.py
import os, sys, json, math
import numpy as np

RAIZ = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
DADOS = os.path.join(RAIZ, "aventura", "dados")


def _dist_seg(X, Z, ax, az, bx, bz):
    """distância de cada ponto da grade ao segmento AB e o t (0..1) do ponto mais perto"""
    dx, dz = bx - ax, bz - az
    l2 = dx * dx + dz * dz
    if l2 < 1e-9:
        t = np.zeros_like(X)
    else:
        t = np.clip(((X - ax) * dx + (Z - az) * dz) / l2, 0.0, 1.0)
    px, pz = ax + t * dx, az + t * dz
    return np.hypot(X - px, Z - pz), t


def main(PL=None, info=None, colisoes=None):
    plano = json.load(open(os.path.join(DADOS, "arinar_plano.json")))
    if info is None:
        info = json.load(open(os.path.join(DADOS, "arinar.json")))
    if colisoes is None:
        colisoes = info["colisoes"]
    org = float(plano["origem"])
    agua = float(plano["agua"])
    H = np.fromfile(os.path.join(DADOS, "arinar_colisao.bin"), dtype=np.float32)
    n = int(round(math.sqrt(H.size)))
    H = H.reshape(n, n)                      # [z, x]
    xs = org + np.arange(n, dtype=np.float64)
    X, Z = np.meshgrid(xs, xs)               # X[z, x]

    # altura do lugar onde se pisa (na ponte: o tabuleiro, não o fundo do rio)
    piso = H.astype(np.float64).copy()
    rua = np.zeros((n, n), bool)
    melhor = np.full((n, n), 1e9)
    LARG = 1.4
    for nome, pts in plano["ruas"].items():
        for a, b in zip(pts[:-1], pts[1:]):
            x0, x1 = min(a[0], b[0]) - 3, max(a[0], b[0]) + 3
            z0, z1 = min(a[1], b[1]) - 3, max(a[1], b[1]) + 3
            i0, i1 = max(0, int(x0 - org)), min(n, int(x1 - org) + 2)
            j0, j1 = max(0, int(z0 - org)), min(n, int(z1 - org) + 2)
            if i0 >= i1 or j0 >= j1:
                continue
            sx, sz = X[j0:j1, i0:i1], Z[j0:j1, i0:i1]
            d, t = _dist_seg(sx, sz, a[0], a[1], b[0], b[1])
            y = a[2] + (b[2] - a[2]) * t
            perto = d < LARG
            sub_m = melhor[j0:j1, i0:i1]
            troca = perto & (d < sub_m)
            sub_m[troca] = d[troca]
            piso[j0:j1, i0:i1][troca] = y[troca]
            rua[j0:j1, i0:i1] |= perto
    # pontes: pisa no tabuleiro (a rua do plano segue o fundo do vale)
    for (mx, mz, y, L, W, gr) in info.get("pontes", []):
        a = math.radians(gr)
        ca, sa = math.cos(a), math.sin(a)
        dx, dz = X - mx, Z - mz
        lx = dx * ca - dz * sa
        lz = dx * sa + dz * ca
        dentro = (np.abs(lx) <= L / 2 + 0.5) & (np.abs(lz) <= W / 2)
        piso[dentro] = y
        rua |= dentro & (np.abs(lz) <= W / 2 - 1.0)
    # escadinhas das portas (da rua até a porta)
    for p in info["portas"]:
        if "acesso" not in p:
            continue
        ax, az = p["acesso"]
        bx, bz = p["x"] - p["nx"] * 0.3, p["z"] - p["nz"] * 0.3
        d, t = _dist_seg(X, Z, ax, az, bx, bz)
        perto = d < 0.75
        ya = float(H[int(round(az - org)), int(round(ax - org))])
        y = ya + (float(p["y"]) - ya) * t
        piso[perto] = y[perto]
        rua |= perto
    # praças de pedra
    for c in PL.circs if PL is not None else []:
        if c["tipo"] == "pedra":
            dentro = np.hypot(X - c["x"], Z - c["z"]) < c["r"] - 0.6
            rua |= dentro
            piso[dentro] = c["h"]

    # inclinação: maior degrau para os 4 vizinhos
    d = np.zeros((n, n))
    d[:, :-1] = np.maximum(d[:, :-1], np.abs(H[:, 1:] - H[:, :-1]))
    d[:, 1:] = np.maximum(d[:, 1:], np.abs(H[:, 1:] - H[:, :-1]))
    d[:-1, :] = np.maximum(d[:-1, :], np.abs(H[1:, :] - H[:-1, :]))
    d[1:, :] = np.maximum(d[1:, :], np.abs(H[1:, :] - H[:-1, :]))

    g = np.full((n, n), 5, np.uint8)
    g[d > 0.5] = 10
    g[d > 0.8] = 0                     # degrau/muro: não passa
    g[H < agua + 0.35] = 0             # rio
    g[rua] = 1                         # rua (inclusive ponte e escada) passa sempre
    # caixas de colisão que ficam na altura do corpo (paredes, cercas, barracas, postes...)
    FOLGA = 0.45
    for c in colisoes:
        cx, cy, cz, sx, sy, sz, gr = [float(v) for v in c]
        ymin, ymax = cy - sy / 2, cy + sy / 2
        a = math.radians(gr)
        ca, sa = math.cos(a), math.sin(a)
        hx, hz = sx / 2 + FOLGA, sz / 2 + FOLGA
        r = math.hypot(hx, hz)
        i0, i1 = max(0, int(cx - r - org)), min(n, int(cx + r - org) + 2)
        j0, j1 = max(0, int(cz - r - org)), min(n, int(cz + r - org) + 2)
        if i0 >= i1 or j0 >= j1:
            continue
        dx, dz = X[j0:j1, i0:i1] - cx, Z[j0:j1, i0:i1] - cz
        # giro do Godot (anti-horário visto de cima): x local = (dx cos + ... )
        lx = dx * ca - dz * sa
        lz = dx * sa + dz * ca
        dentro = (np.abs(lx) <= hx) & (np.abs(lz) <= hz)
        p = piso[j0:j1, i0:i1]
        bate = dentro & (ymax > p + 0.35) & (ymin < p + 1.7)
        g[j0:j1, i0:i1][bate] = 0
    g.tofile(os.path.join(DADOS, "arinar_nav.bin"))
    piso.astype(np.float32).tofile(os.path.join(DADOS, "arinar_piso.bin"))
    print("NAV", n, "x", n, "rua", int((g == 1).sum()), "bloqueado", int((g == 0).sum()))
    try:
        from PIL import Image
        cores = np.zeros((11, 3), np.uint8); cores[0] = (40, 20, 20); cores[1] = (235, 210, 150); cores[5] = (90, 160, 70); cores[10] = (60, 90, 50)
        Image.fromarray(cores[g]).resize((n * 2, n * 2), Image.NEAREST).save("/tmp/arinar_nav.png")
    except Exception as e:
        print("previa", e)
    return g


if __name__ == "__main__":
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import arinar_plano as AP
    main(AP.Plano())
