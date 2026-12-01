# Soulgate Aventura — texturas do chão feitas aqui (sem baixar nada), todas emendáveis (repetem sem costura):
#   aventura/texturas/chao_grama.png      grama pintada (folhinhas) — o jogo tinge por cima
#   aventura/texturas/chao_lajota.png     calçada de lajotas irregulares (como na vila do vídeo de referência)
#   aventura/texturas/chao_lajota_n.png   relevo das lajotas (normal map)
# Uso: python3 -I ferramentas/aventura/texturas_chao.py
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

RAIZ = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SAIDA = os.path.join(RAIZ, "aventura", "texturas")
R = np.random.default_rng(5)


def ruido_emendavel(n, escalas=(4, 8, 16, 32), pesos=(1, 0.5, 0.25, 0.125)):
    """ruído suave que emenda nas bordas (soma de grades aleatórias periódicas, interpoladas)"""
    tot = np.zeros((n, n))
    for e, w in zip(escalas, pesos):
        g = R.random((e, e))
        gi = np.tile(g, (2, 2))
        im = Image.fromarray((gi * 255).astype(np.uint8)).resize((n * 2, n * 2), Image.BICUBIC)
        a = np.asarray(im).astype(float) / 255
        q = n // e // 2
        tot += w * a[q:q + n, q:q + n]
    tot -= tot.min()
    return tot / tot.max()


def grama(n=512):
    base = ruido_emendavel(n, (3, 6, 12, 24))
    cor0 = np.array([0.30, 0.50, 0.18])
    cor1 = np.array([0.46, 0.64, 0.24])
    img = cor0 + (cor1 - cor0) * base[..., None]
    im = Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8)).convert("RGBA")
    # folhinhas: traços finos em várias cores (desenhados 3x3 para emendar nas bordas)
    camada = Image.new("RGBA", (n * 3, n * 3), (0, 0, 0, 0))
    d = ImageDraw.Draw(camada)
    paleta = [(58, 104, 34), (74, 124, 40), (96, 146, 50), (122, 168, 60), (150, 186, 74), (44, 86, 30), (168, 178, 82)]
    for _ in range(9000):
        x, y = R.random() * n, R.random() * n
        ang = R.normal(-np.pi / 2, 0.55)
        L = R.uniform(5, 15)
        w = R.uniform(1.2, 2.6)
        c = paleta[R.integers(len(paleta))]
        a = int(R.uniform(150, 235))
        x2, y2 = x + np.cos(ang) * L, y + np.sin(ang) * L
        px, py = -np.sin(ang) * w, np.cos(ang) * w
        for ox in (0, n, 2 * n):
            for oy in (0, n, 2 * n):
                d.polygon([(x + ox - px, y + oy - py), (x + ox + px, y + oy + py), (x2 + ox, y2 + oy)], fill=c + (a,))
    camada = camada.crop((n, n, 2 * n, 2 * n))
    im = Image.alpha_composite(im, camada)
    # florzinhas raras
    camada2 = Image.new("RGBA", (n * 3, n * 3), (0, 0, 0, 0))
    d2 = ImageDraw.Draw(camada2)
    for _ in range(26):
        x, y = R.random() * n, R.random() * n
        c = [(235, 236, 220), (240, 214, 90), (200, 120, 200)][R.integers(3)]
        for ox in (0, n, 2 * n):
            for oy in (0, n, 2 * n):
                d2.ellipse((x + ox - 1.6, y + oy - 1.6, x + ox + 1.6, y + oy + 1.6), fill=c + (230,))
    im = Image.alpha_composite(im, camada2.crop((n, n, 2 * n, 2 * n)))
    im.convert("RGB").save(os.path.join(SAIDA, "chao_grama.png"), optimize=True)


def lajota(n=1024, k=58):
    """Voronoi num toro (emenda): cada célula é uma pedra; rejunte escuro entre elas; bordas arredondadas."""
    pts = R.random((k, 2)) * n
    # relaxa um pouco (pedras de tamanho parecido)
    for _ in range(3):
        yy, xx = np.mgrid[0:n:4, 0:n:4].astype(float)
        best = np.full(xx.shape, 1e12)
        idx = np.zeros(xx.shape, int)
        for i, (px, py) in enumerate(pts):
            dx = np.abs(xx - px); dx = np.minimum(dx, n - dx)
            dy = np.abs(yy - py); dy = np.minimum(dy, n - dy)
            dd = dx * dx + dy * dy
            m = dd < best
            best[m] = dd[m]; idx[m] = i
        novos = []
        for i in range(k):
            m = idx == i
            if m.sum() == 0:
                novos.append(pts[i]); continue
            # média circular (toro)
            ang_x = xx[m] / n * 2 * np.pi; ang_y = yy[m] / n * 2 * np.pi
            cx = (np.arctan2(np.sin(ang_x).mean(), np.cos(ang_x).mean()) / (2 * np.pi) * n) % n
            cy = (np.arctan2(np.sin(ang_y).mean(), np.cos(ang_y).mean()) / (2 * np.pi) * n) % n
            novos.append((cx, cy))
        pts = np.array(novos)
    yy, xx = np.mgrid[0:n, 0:n].astype(float)
    d1 = np.full((n, n), 1e12); d2 = np.full((n, n), 1e12)
    idx = np.zeros((n, n), int)
    for i, (px, py) in enumerate(pts):
        dx = np.abs(xx - px); dx = np.minimum(dx, n - dx)
        dy = np.abs(yy - py); dy = np.minimum(dy, n - dy)
        dd = np.sqrt(dx * dx + dy * dy)
        m1 = dd < d1
        d2 = np.where(m1, d1, np.minimum(d2, dd))
        idx = np.where(m1, i, idx)
        d1 = np.where(m1, dd, d1)
    borda = (d2 - d1) * 0.5                       # distância até a borda da pedra (px)
    wob = ruido_emendavel(n, (8, 16, 32, 64))
    borda = borda + (wob - 0.5) * 6.0
    rejunte = 3.2
    alt = np.clip((borda - rejunte) / 9.0, 0, 1)  # 0 no rejunte, sobe até 1 no meio da pedra
    alt = np.sqrt(alt)
    # cor de cada pedra: cinza-lilás/quente variando (como as lajotas do vídeo)
    tons = np.array([[0.62, 0.58, 0.62], [0.58, 0.55, 0.6], [0.66, 0.6, 0.56], [0.55, 0.53, 0.57], [0.7, 0.65, 0.6], [0.6, 0.6, 0.64]])
    cor_p = tons[R.integers(len(tons), size=k)] * R.uniform(0.88, 1.08, size=(k, 1))
    cor = cor_p[idx]
    det = ruido_emendavel(n, (16, 32, 64, 128), (0.5, 0.3, 0.2, 0.15))
    cor = cor * (0.86 + 0.24 * det[..., None])
    cor = cor * (0.9 + 0.1 * alt[..., None])
    rej = np.array([0.3, 0.29, 0.3])
    t = np.clip((borda - rejunte + 1.0) / 2.0, 0, 1)[..., None]
    img = rej * (1 - t) + cor * t
    Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8)).save(os.path.join(SAIDA, "chao_lajota.png"), optimize=True)
    # relevo: gradiente da altura (emenda com np.roll)
    h = alt * 1.0 + det * 0.08
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5
    forca = 6.0
    nx, ny, nz = -gx * forca, gy * forca, np.ones_like(h)
    l = np.sqrt(nx * nx + ny * ny + nz * nz)
    nm = np.stack([nx / l, ny / l, nz / l], -1) * 0.5 + 0.5
    Image.fromarray((nm * 255).astype(np.uint8)).resize((512, 512), Image.LANCZOS).save(
        os.path.join(SAIDA, "chao_lajota_n.png"), optimize=True)


if __name__ == "__main__":
    os.makedirs(SAIDA, exist_ok=True)
    grama()
    lajota()
    print("ok")
