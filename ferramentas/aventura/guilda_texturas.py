# Soulgate Aventura — texturas próprias da Guilda (o kit não tem tapete nem papéis de missão).
# Uso: python3 -I ferramentas/aventura/guilda_texturas.py
# Saída: ferramentas/aventura/guilda_tex/tapete.png (512x1024) e papeis.png (1024x512, 8 papéis de 256 px)
# Ícones: game-icons.net (CC BY 3.0, créditos em aventura/interface/CREDITOS.txt), baixados em ~/dl/gi.
import os, re, subprocess, random, io, math
from PIL import Image, ImageDraw, ImageFont, ImageFilter, ImageChops

AQUI = os.path.dirname(os.path.abspath(__file__))
RAIZ = os.path.abspath(os.path.join(AQUI, "..", ".."))
SAIDA = os.path.join(AQUI, "guilda_tex")
ICONES = os.path.join(os.environ.get("SOULGATE_KITS", "/home/claude/dl"), "gi", "icons")
FONTES = os.path.join(RAIZ, "aventura", "interface", "fontes")
os.makedirs(SAIDA, exist_ok=True)
R = random.Random(5)


def ruido(w, h, escala, forca, semente):
    r = random.Random(semente)
    p = Image.new("L", (max(2, w // escala), max(2, h // escala)))
    p.putdata([r.randint(0, 255) for _ in range(p.width * p.height)])
    p = p.resize((w, h), Image.BICUBIC).filter(ImageFilter.GaussianBlur(escala * 0.3))
    return p.point(lambda v: int(128 + (v - 128) * forca))


def icone(caminho, lado, cor):
    svg = open(os.path.join(ICONES, caminho + ".svg")).read()
    svg = re.sub(r'<path d="M0 0h512v512H0z"\s*/>', "", svg)
    png = subprocess.run(["rsvg-convert", "-w", str(lado), "-h", str(lado)], input=svg.encode(),
                         capture_output=True, check=True).stdout
    a = Image.open(io.BytesIO(png)).convert("RGBA").split()[3]
    im = Image.new("RGBA", (lado, lado), cor)
    im.putalpha(a)
    return im


def fonte(nome, tam):
    return ImageFont.truetype(os.path.join(FONTES, nome), tam)


# ------------------------------------------------------------------ tapete
def tapete():
    W, H = 512, 1024
    azul = (30, 64, 104)
    verm = (122, 34, 30)
    ouro = (206, 164, 82)
    creme = (232, 214, 176)
    im = Image.new("RGB", (W, H), azul)
    d = ImageDraw.Draw(im)
    franja = 26
    # franja nas pontas
    for y0 in (0, H - franja):
        d.rectangle([0, y0, W, y0 + franja], fill=(214, 198, 160))
        for x in range(0, W, 6):
            d.line([x, y0, x + 2, y0 + franja], fill=(180, 162, 126), width=2)
    b0 = franja
    # borda vermelha com losangos dourados
    m = 18
    d.rectangle([m, b0 + 6, W - m, H - b0 - 6], fill=verm)
    largura = 54
    d.rectangle([m + largura, b0 + 6 + largura, W - m - largura, H - b0 - 6 - largura], fill=azul)
    d.rectangle([m + 6, b0 + 12, W - m - 6, H - b0 - 12], outline=ouro, width=4)
    d.rectangle([m + largura - 8, b0 + 6 + largura - 8, W - m - largura + 8, H - b0 - 6 - largura + 8], outline=ouro, width=4)
    passo = 44
    cx_l, cx_r = m + largura // 2 + 2, W - m - largura // 2 - 2
    for y in range(b0 + 40, H - b0 - 30, passo):
        for cx in (cx_l, cx_r):
            d.polygon([(cx, y - 14), (cx + 12, y), (cx, y + 14), (cx - 12, y)], fill=ouro)
            d.polygon([(cx, y - 6), (cx + 5, y), (cx, y + 6), (cx - 5, y)], fill=verm)
    for x in range(m + 60, W - m - 40, passo):
        for cy in (b0 + 6 + largura // 2, H - b0 - 6 - largura // 2):
            d.polygon([(x, cy - 14), (x + 12, cy), (x, cy + 14), (x - 12, cy)], fill=ouro)
            d.polygon([(x, cy - 6), (x + 5, cy), (x, cy + 6), (x - 5, cy)], fill=verm)
    # campo: treliça de losangos pequenos
    x0, y0, x1, y1 = m + largura + 6, b0 + largura + 12, W - m - largura - 6, H - b0 - largura - 12
    for y in range(y0 + 30, y1 - 10, 60):
        for x in range(x0 + 30, x1 - 10, 60):
            off = 30 if ((y - y0) // 60) % 2 else 0
            xx = x + off
            if xx > x1 - 20:
                continue
            d.polygon([(xx, y - 10), (xx + 8, y), (xx, y + 10), (xx - 8, y)], outline=(70, 110, 150), width=2)
    # medalhão no centro
    cx, cy = W // 2, H // 2
    for r, cor in ((170, ouro), (158, verm), (120, creme), (110, azul), (74, ouro), (64, verm), (30, creme)):
        d.polygon([(cx, cy - r * 1.25), (cx + r, cy), (cx, cy + r * 1.25), (cx - r, cy)], fill=cor)
    for k in range(8):
        a = k * math.pi / 4
        px, py = cx + math.cos(a) * 92, cy + math.sin(a) * 115
        d.ellipse([px - 8, py - 8, px + 8, py + 8], fill=ouro)
    # textura de tecido (tramas + manchas suaves)
    n = ruido(W, H, 24, 0.5, 1)
    tr = Image.new("L", (W, H), 128)
    dt = ImageDraw.Draw(tr)
    for y in range(0, H, 3):
        dt.line([0, y, W, y], fill=118)
    for x in range(0, W, 3):
        dt.line([x, 0, x, H], fill=136)
    mod = ImageChops.add(ImageChops.multiply(n, Image.new("L", (W, H), 200)), tr, scale=1.6, offset=-40)
    im = ImageChops.multiply(im, Image.merge("RGB", [mod.point(lambda v: min(255, int(v * 1.25)))] * 3))
    im = im.filter(ImageFilter.GaussianBlur(0.6))
    im.save(os.path.join(SAIDA, "tapete.png"))


# ------------------------------------------------------------------ papéis do quadro de missões
TINTA = (58, 38, 24)
PAPEIS = [
    ("PROCURA-SE", "lorc/wolf-head", "Lobo Cinzento", "50 ouro"),
    ("PROCURA-SE", "delapouite/orc-head", "Rei Orc Grumbak", "500 ouro"),
    ("AVISO", None, None, None),
    ("MAPA", "lorc/treasure-map", "Ruínas ao norte", None),
    ("AJUDA!", "delapouite/goblin-head", "Goblins na estrada", "30 ouro"),
    ("RECADO", None, None, None),
    ("PERIGO", "lorc/skull-crossed-bones", "Brejo das Almas", None),
    ("MISSÕES", None, None, None),
]


def papel(i, titulo, ic, nome, preco):
    L = 256
    if titulo == "MISSÕES":
        # placa de madeira escura com letras douradas (vai em cima do quadro)
        im = Image.new("RGB", (L, L), (88, 54, 30))
        n = ruido(L, L, 6, 0.9, 40 + i).resize((L * 4, L)).crop((0, 0, L, L))
        im = ImageChops.multiply(im, Image.merge("RGB", [n.point(lambda v: 150 + v // 3)] * 3))
        d = ImageDraw.Draw(im)
        for y in (64, 128, 192):
            d.line([0, y, L, y], fill=(52, 30, 16), width=3)
        f = fonte("Cinzel.ttf", 46)
        w = d.textlength("MISSÕES", font=f)
        d.text(((L - w) / 2 + 2, 100), "MISSÕES", font=f, fill=(30, 18, 8))
        d.text(((L - w) / 2, 96), "MISSÕES", font=f, fill=(232, 192, 110))
        return im
    base = (228, 209, 166) if i % 3 else (236, 222, 186)
    im = Image.new("RGB", (L, L), base)
    n = ruido(L, L, 20, 0.6, 10 + i)
    im = ImageChops.multiply(im, Image.merge("RGB", [n.point(lambda v: 200 + v // 5)] * 3))
    # bordas mais escuras (papel velho)
    v = Image.new("L", (L, L), 0)
    ImageDraw.Draw(v).rectangle([14, 14, L - 14, L - 14], fill=255)
    v = v.filter(ImageFilter.GaussianBlur(16))
    escuro = Image.new("RGB", (L, L), (150, 112, 66))
    im = Image.composite(im, escuro, v)
    d = ImageDraw.Draw(im)
    f_t = fonte("Cinzel.ttf", 34 if len(titulo) < 9 else 28)
    f_n = fonte("AlegreyaSans-ExtraBold.ttf", 24)
    w = d.textlength(titulo, font=f_t)
    d.text(((L - w) / 2, 20), titulo, font=f_t, fill=TINTA)
    y = 66
    if ic:
        icn = icone(ic, 110, TINTA + (255,))
        im.paste(icn, ((L - 110) // 2, y), icn)
        y += 118
    if nome:
        w = d.textlength(nome, font=f_n)
        d.text(((L - w) / 2, y), nome, font=f_n, fill=TINTA)
        y += 30
    if preco:
        f_p = fonte("Cinzel.ttf", 22)
        w = d.textlength(preco, font=f_p)
        d.text(((L - w) / 2, y), preco, font=f_p, fill=(120, 30, 24))
    if not ic:
        # linhas de "texto" escritas à mão
        r = random.Random(i)
        for k in range(7):
            yy = 74 + k * 22
            x = 28
            while x < L - 40:
                comp = r.randint(14, 46)
                d.line([x, yy + r.randint(-1, 1), min(L - 28, x + comp), yy + r.randint(-1, 1)], fill=TINTA, width=3)
                x += comp + r.randint(8, 14)
        # selo de cera
        cx, cy = L - 62, L - 56
        d.ellipse([cx - 26, cy - 26, cx + 26, cy + 26], fill=(150, 28, 26))
        d.ellipse([cx - 17, cy - 17, cx + 17, cy + 17], outline=(110, 18, 16), width=3)
    return im


def papeis():
    atlas = Image.new("RGB", (1024, 512), (0, 0, 0))
    for i, p in enumerate(PAPEIS):
        atlas.paste(papel(i, *p), ((i % 4) * 256, (i // 4) * 256))
    atlas.save(os.path.join(SAIDA, "papeis.png"))


tapete()
papeis()
print("ok", SAIDA)
