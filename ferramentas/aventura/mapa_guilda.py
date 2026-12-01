# Soulgate Aventura — desenha o MAPA da Guilda (minimapa e aba Mapa) a partir de aventura/dados/guilda.json
# (lista "desenho" que o guilda.py grava). Enquadramento: mundo de -4 a 36 m nos dois eixos (sala em 3..29 x 3..21).
# Uso: python3 -I ferramentas/aventura/mapa_guilda.py
import json, os, math, random
from PIL import Image, ImageDraw, ImageFilter

RAIZ = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
ORIGEM, TAM, PX = -4.0, 40.0, 1024
K = PX / TAM


def p(x, z):
    return ((x - ORIGEM) * K, (z - ORIGEM) * K)


def ret(d, x0, z0, x1, z1, **kw):
    a, b = p(x0, z0), p(x1, z1)
    d.rectangle([a[0], a[1], b[0], b[1]], **kw)


def main():
    info = json.load(open(os.path.join(RAIZ, "aventura", "dados", "guilda.json")))
    X0, Z0, X1, Z1, _ = info["sala"]
    base = Image.new("RGB", (PX, PX), (214, 196, 158))
    d = ImageDraw.Draw(base, "RGBA")
    # assoalho com tábuas
    ret(d, X0, Z0, X1, Z1, fill=(176, 122, 76))
    rnd = random.Random(2)
    z = Z0
    while z < Z1:
        ret(d, X0, z, X1, z + 0.02, fill=(140, 92, 54))
        x = X0 + rnd.uniform(0, 2)
        while x < X1:
            ret(d, x, z, x + 0.03, z + 0.5, fill=(150, 100, 60))
            x += rnd.uniform(1.5, 2.5)
        z += 0.5
    for item in info["desenho"]:
        t = item[0]
        if t == "tapete":
            ret(d, *item[1:], fill=(46, 82, 128, 255), outline=(150, 46, 40, 255), width=6)
            a, b = p(item[1], item[2]), p(item[3], item[4])
            cx, cy = (a[0] + b[0]) / 2, (a[1] + b[1]) / 2
            r = min(b[0] - a[0], b[1] - a[1]) * 0.28
            d.polygon([(cx, cy - r * 1.3), (cx + r, cy), (cx, cy + r * 1.3), (cx - r, cy)], fill=(206, 164, 82, 255))
    for item in info["desenho"]:
        t = item[0]
        if t == "mezanino":
            ret(d, *item[1:], fill=(120, 80, 50, 200), outline=(70, 44, 26, 255), width=4)
            a, b = p(item[1], item[2]), p(item[3], item[4])
            w, h = int(b[0] - a[0]), int(b[1] - a[1])
            hach = Image.new("RGBA", (w, h), (0, 0, 0, 0))
            dh = ImageDraw.Draw(hach)
            for k in range(-h, w, 22):
                dh.line([(k, 0), (k + h, h)], fill=(90, 58, 34, 160), width=3)
            base.paste(hach, (int(a[0]), int(a[1])), hach)
        elif t == "escada":
            ret(d, *item[1:], fill=(150, 104, 64, 255), outline=(70, 44, 26, 255), width=3)
            zz = item[2]
            while zz < item[4]:
                ret(d, item[1], zz, item[3], zz + 0.05, fill=(90, 58, 34, 255))
                zz += 0.32
        elif t in ("mesa", "balcao"):
            ret(d, *item[1:], fill=(120, 74, 42, 255), outline=(60, 34, 18, 255), width=3)
        elif t == "banco":
            ret(d, *item[1:], fill=(146, 96, 58, 255), outline=(70, 44, 26, 255), width=2)
        elif t == "moveis":
            ret(d, *item[1:], fill=(110, 80, 56, 255), outline=(60, 40, 26, 255), width=2)
        elif t == "lareira":
            ret(d, *item[1:], fill=(130, 124, 116, 255), outline=(60, 56, 52, 255), width=4)
            a, b = p(item[1], item[2]), p(item[3], item[4])
            cy = (a[1] + b[1]) / 2
            d.ellipse([a[0] + 18, cy - 22, a[0] + 50, cy + 22], fill=(240, 120, 40, 255))
        elif t == "quadro":
            ret(d, *item[1:], fill=(236, 222, 186, 255), outline=(80, 50, 30, 255), width=3)
        elif t == "palco":
            cx, cy = p(item[1], item[2])
            r = item[3] * K
            d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(146, 98, 60, 255), outline=(70, 44, 26, 255), width=4)
            d.ellipse([cx - r * 0.7, cy - r * 0.7, cx + r * 0.7, cy + r * 0.7], outline=(120, 170, 255, 255), width=4)
        elif t == "pilar":
            cx, cy = p(item[1], item[2])
            r = item[3] * K
            d.rectangle([cx - r, cy - r, cx + r, cy + r], fill=(90, 58, 34, 255))
    # paredes grossas e a porta
    e = 0.45
    for (a, b) in (((X0 - e, Z0 - e), (X1 + e, Z0)), ((X0 - e, Z1), (X1 + e, Z1 + e)),
                   ((X0 - e, Z0), (X0, Z1)), ((X1, Z0), (X1 + e, Z1))):
        ret(d, a[0], a[1], b[0], b[1], fill=(96, 88, 80, 255))
    for item in info["desenho"]:
        if item[0] == "porta":
            ret(d, *item[1:], fill=(176, 122, 76, 255))
    for j in info["janelas"]:
        x, z, nx = j[0], j[2], j[3]
        if nx == 0:
            ret(d, x - 0.6, z - 0.22, x + 0.6, z + 0.22, fill=(150, 200, 230, 255))
        else:
            ret(d, x - 0.22, z - 0.6, x + 0.22, z + 0.6, fill=(150, 200, 230, 255))
    papel = Image.new("RGB", (PX, PX), (236, 220, 180))
    base = Image.blend(base, papel, 0.1)
    vinheta = Image.new("L", (PX, PX), 0)
    ImageDraw.Draw(vinheta).ellipse([-PX * 0.2, -PX * 0.2, PX * 1.2, PX * 1.2], fill=255)
    vinheta = vinheta.filter(ImageFilter.GaussianBlur(PX * 0.08))
    base = Image.composite(base, Image.new("RGB", (PX, PX), (92, 76, 52)), vinheta)
    base.save(os.path.join(RAIZ, "aventura", "texturas", "guilda_mapa.jpg"), quality=90)
    print("ok")


main()
