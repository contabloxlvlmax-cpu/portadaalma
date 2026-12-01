# Soulgate Aventura — desenha o MAPA de Arinar (minimapa e mapa grande) em estilo pintado:
# relevo sombreado, rio, ruas, praça, casas (telhado), muros, pontes e matas.
# Mesmo enquadramento da máscara (o mundo inteiro do plano). Rodar depois do vila_arinar.py.
# Uso: python3 -I ferramentas/aventura/mapa_arinar.py
import json, os, math, random, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
import arinar_plano as AP

RAIZ = AP.RAIZ
ORIGEM, TAM, PX = AP.ORIGEM, AP.TAM, 2048
K = PX / TAM


def p(x, z):
    return ((x - ORIGEM) * K, (z - ORIGEM) * K)


def main(plano=None):
    pl = plano or AP.Plano()
    info = json.load(open(os.path.join(RAIZ, "aventura", "dados", "arinar.json")))
    masc = Image.open(os.path.join(RAIZ, "aventura", "texturas", "arinar_mascara.png")).convert("RGB").resize((PX, PX))
    h = pl.h
    # relevo sombreado
    gz, gx = np.gradient(h, AP.PASSO)
    luz = np.array([-0.55, 0.6, -0.58])
    luz /= np.linalg.norm(luz)
    nrm = np.dstack([-gx, np.ones_like(h), -gz])
    nrm /= np.linalg.norm(nrm, axis=2, keepdims=True)
    sh = np.clip(nrm @ luz, 0, 1)
    alt = np.clip(h / 40.0, 0, 1)[..., None]
    grama = np.array([0.47, 0.6, 0.33]) * (1 - alt) + np.array([0.58, 0.6, 0.38]) * alt
    cor = np.broadcast_to(grama, h.shape + (3,)).copy()
    incl = np.hypot(gx, gz)
    rocha = np.clip((incl - 0.55) / 0.4, 0, 1)[..., None]
    cor = cor * (1 - rocha) + np.array([0.56, 0.54, 0.56]) * rocha
    neve = np.clip((h - 60) / 8, 0, 1)[..., None] * (1 - rocha * 0.7)
    cor = cor * (1 - neve) + np.array([0.94, 0.95, 0.97]) * neve
    areia = np.clip((AP.AGUA + 2.0 - h) / 1.2, 0, 1)[..., None]
    cor = cor * (1 - areia) + np.array([0.76, 0.7, 0.54]) * areia
    agua = (h < AP.AGUA + 0.1)[..., None]
    cor = np.where(agua, np.array([0.33, 0.6, 0.74]), cor)
    cor = cor * (0.55 + 0.6 * sh[..., None])
    img = Image.fromarray((np.clip(cor, 0, 1) * 255).astype(np.uint8)).resize((PX, PX), Image.BICUBIC)
    # o rio inteiro (a fita de água do jogo)
    d = ImageDraw.Draw(img, "RGBA")
    rio = [p(x, z) for x, z in AP.catmull(AP.RIO, 2.0)]
    d.line(rio, fill=(84, 150, 188, 255), width=int(AP.RIO_LARG * K), joint="curve")
    d.line(rio, fill=(120, 182, 210, 150), width=int(AP.RIO_LARG * K * 0.45), joint="curve")
    # terra e calçada (da máscara)
    r, g, b = masc.split()
    terra = Image.new("RGB", (PX, PX), (198, 168, 118))
    img = Image.composite(terra, img, g.point(lambda v: 255 if v > 110 else 0).filter(ImageFilter.GaussianBlur(1.2)))
    pedra = Image.new("RGB", (PX, PX), (188, 180, 170))
    img = Image.composite(pedra, img, r.point(lambda v: 255 if v > 110 else 0).filter(ImageFilter.GaussianBlur(1.2)))
    d = ImageDraw.Draw(img, "RGBA")
    # matas (bolinhas verde-escuras) onde o jogo põe bosque
    rnd = random.Random(3)
    from scipy.ndimage import zoom
    for _ in range(2600):
        x, z = rnd.uniform(ORIGEM + 15, ORIGEM + TAM - 15), rnd.uniform(ORIGEM + 15, ORIGEM + TAM - 15)
        if math.hypot(x - 62, z - 78) < 64:
            continue
        hh = pl.altura(x, z)
        if hh > 62 or hh < AP.AGUA + 1.0:
            continue
        mx, my = int((x - ORIGEM) * K), int((z - ORIGEM) * K)
        if g.getpixel((mx, my)) > 50 or r.getpixel((mx, my)) > 50:
            continue
        if math.sin(x * 0.07) * math.cos(z * 0.06) + rnd.uniform(-0.6, 0.6) < -0.1:
            continue
        cx, cy = p(x, z)
        rr = rnd.uniform(4, 8)
        escuro = hh > 24
        d.ellipse([cx - rr + 2, cy - rr + 3, cx + rr + 2, cy + rr + 3], fill=(36, 54, 28, 100))
        d.ellipse([cx - rr, cy - rr, cx + rr, cy + rr], fill=((48, 86, 52, 255) if escuro else (62 + rnd.randint(-8, 8), 104 + rnd.randint(-10, 10), 52, 255)))
        d.ellipse([cx - rr * 0.5, cy - rr * 0.6, cx + rr * 0.2, cy - rr * 0.05], fill=(98, 140, 70, 190))
    # muros de arrimo
    for m in pl.muros:
        d.line([p(m["x0"], m["z0"]), p(m["x1"], m["z1"])], fill=(120, 112, 104, 255), width=3)
    # pontes
    for pt in info.get("pontes", []):
        mx, mz, y, L, W, gi = pt
        t = math.radians(gi)
        pts = []
        for ax, az in ((-L / 2, -W / 2), (L / 2, -W / 2), (L / 2, W / 2), (-L / 2, W / 2)):
            pts.append(p(mx + ax * math.cos(t) + az * math.sin(t), mz - ax * math.sin(t) + az * math.cos(t)))
        d.polygon(pts, fill=(150, 140, 128, 255), outline=(80, 70, 60, 255))
    # construções: sombra + telhado + contorno
    cores = [(168, 82, 58), (120, 140, 176), (150, 92, 72), (176, 98, 66), (130, 152, 110)]
    for i, c in enumerate(info["casas"]):
        x, z, W, D, gi = c[0], c[1], c[2], c[3], c[4]
        t = math.radians(gi)
        pts = []
        for ax, az in ((-W / 2, -D / 2), (W / 2, -D / 2), (W / 2, D / 2), (-W / 2, D / 2)):
            pts.append(p(x + ax * math.cos(t) + az * math.sin(t), z - ax * math.sin(t) + az * math.cos(t)))
        d.polygon([(a + 5, b2 + 6) for a, b2 in pts], fill=(30, 26, 22, 90))
        d.polygon(pts, fill=cores[i % len(cores)] + (255,), outline=(60, 34, 24, 255))
        # cumeeira
        a = p(x + (D / 2) * math.sin(t), z + (D / 2) * math.cos(t))
        b2 = p(x - (D / 2) * math.sin(t), z - (D / 2) * math.cos(t))
        d.line([a, b2], fill=(90, 46, 32, 255), width=2)
    for tr in info["torres"]:
        cx, cy = p(tr[0], tr[1])
        s = 2.2 * K
        d.rectangle([cx - s, cy - s, cx + s, cy + s], fill=(150, 140, 128, 255), outline=(70, 60, 52, 255), width=2)
        d.ellipse([cx - s * 0.55, cy - s * 0.55, cx + s * 0.55, cy + s * 0.55], fill=(168, 82, 58, 255))
    fx, fz = info["fonte"][0], info["fonte"][1]
    cx, cy = p(fx, fz)
    d.ellipse([cx - 3.4 * K, cy - 3.4 * K, cx + 3.4 * K, cy + 3.4 * K], fill=(150, 146, 140, 255), outline=(80, 76, 70, 255), width=2)
    d.ellipse([cx - 2.8 * K, cy - 2.8 * K, cx + 2.8 * K, cy + 2.8 * K], fill=(84, 168, 196, 255))
    # leve papel envelhecido por cima
    papel = Image.new("RGB", (PX, PX), (236, 220, 180))
    img = Image.blend(img, papel, 0.12)
    vinheta = Image.new("L", (PX, PX), 0)
    ImageDraw.Draw(vinheta).ellipse([-PX * 0.2, -PX * 0.2, PX * 1.2, PX * 1.2], fill=255)
    vinheta = vinheta.filter(ImageFilter.GaussianBlur(PX * 0.08))
    escuro = Image.new("RGB", (PX, PX), (92, 76, 52))
    img = Image.composite(img, escuro, vinheta)
    img.save(os.path.join(RAIZ, "aventura", "texturas", "arinar_mapa.jpg"), quality=88)
    print("mapa ok")


if __name__ == "__main__":
    main()
