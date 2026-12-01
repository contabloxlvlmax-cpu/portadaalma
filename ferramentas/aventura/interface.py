# Soulgate Aventura — desenha as peças da interface (botões, joystick, painéis, ícones) em PNG.
# Estilo: discos escuros translúcidos com aro marfim-dourado fino e enfeites pequenos (inspirado no
# Zelda Breath of the Wild e no Oceanhorn 2), ícones brancos limpos.
# Ícones: game-icons.net (CC BY 3.0 — Lorc, Delapouite e outros; créditos em aventura/interface/CREDITOS.txt).
# Uso: python3 -I ferramentas/aventura/interface.py   (precisa do repositório game-icons em /home/claude/dl/gi/icons)

import os, re, math, subprocess, io
from PIL import Image, ImageDraw, ImageFilter, ImageChops

RAIZ = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SAIDA = os.path.join(RAIZ, "aventura", "interface")
ICONES = os.environ.get("GAME_ICONS", "/home/claude/dl/gi/icons")
SS = 4  # desenha 4x maior e reduz (bordas lisas)

MARFIM = (246, 236, 210)
OURO = (226, 196, 132)
OURO_ESC = (160, 124, 70)
FUNDO = (16, 14, 22)

# nome do arquivo -> ícone do game-icons
LISTA_ICONES = {
    "atacar": "lorc/broadsword",
    "pular": "lorc/wingfoot",
    "rolar": "felbrigg/dodge",
    "camera": "delapouite/eye-target",
    "menu": "delapouite/hamburger-menu",
    "heroi": "lorc/body-swapping",
    "sol": "lorc/sun",
    "lua": "lorc/moon",
    "falar": "delapouite/chat-bubble",
    "defender": "sbed/shield",
    "mapa": "lorc/treasure-map",
    "mochila": "delapouite/backpack",
    "voltar": "delapouite/exit-door",
    "continuar": "delapouite/plain-arrow",
    "pista": "delapouite/jump-across",
    "ouro": "delapouite/two-coins",
    "pocao": "delapouite/health-potion",
    "bestiario": "lorc/wolf-head",
    "cavalo": "delapouite/horse-head",
    "som": "delapouite/speaker",
    "som_off": "delapouite/speaker-off",
    "salvar": "delapouite/save",
    "opcoes": "lorc/cog",
    "equipamento": "lorc/visored-helm",
    "missao": "lorc/scroll-unfurled",
    "personagens": "delapouite/person",
    "atq": "lorc/broadsword",
    "def": "lorc/checked-shield",
    "vida": "lorc/glass-heart",
    "mana": "sbed/water-drop",
    "nivel": "skoll/rank-3",
    "lupa": "lorc/magnifying-glass",
    "fechar": "sbed/cancel",
    "trofeu": "lorc/trophy",
    "cadeado": "lorc/padlock",
    "aparar": "lorc/shield-reflect",
    "foco": "lorc/on-target",
    "escudo": "lorc/edged-shield",
    "controle": "delapouite/gamepad",
    "pc": "skoll/pc",
    "teclado": "delapouite/keyboard",
    "bluetooth": "lorc/aerial-signal",
}


def icone(nome, caminho, lado=160):
    svg = open(os.path.join(ICONES, caminho + ".svg")).read()
    # tira o quadrado preto de fundo e pinta o desenho de branco
    svg = re.sub(r'<path d="M0 0h512v512H0z"\s*/>', "", svg)
    svg = svg.replace('fill="#000"', 'fill="#fff"').replace('fill="#000000"', 'fill="#fff"')
    png = subprocess.run(["rsvg-convert", "-w", str(lado), "-h", str(lado)], input=svg.encode(),
                         capture_output=True).stdout
    im = Image.open(io.BytesIO(png)).convert("RGBA")
    # tudo branco (o jogo tinge), mantendo a transparência
    r, g, b, a = im.split()
    branco = Image.new("RGBA", im.size, (255, 255, 255, 0))
    branco.putalpha(a)
    # sombra suave embaixo do ícone (lê melhor em cima da grama clara)
    tam = (lado + 24, lado + 24)
    out = Image.new("RGBA", tam, (0, 0, 0, 0))
    sombra = Image.new("RGBA", tam, (0, 0, 0, 0))
    sombra.paste((0, 0, 0, 255), (12, 15), a)
    sombra = sombra.filter(ImageFilter.GaussianBlur(5))
    sa = sombra.split()[3].point(lambda v: int(v * 0.55))
    sombra.putalpha(sa)
    out.alpha_composite(sombra)
    out.alpha_composite(branco, (12, 12))
    if nome == "continuar":
        out = out.rotate(90)   # a seta do game-icons aponta para baixo
    out.save(os.path.join(SAIDA, "icone_%s.png" % nome))


def disco(nome, lado, enfeites=True, aro=0.035, grosso=False):
    """Disco escuro translúcido com degradê, aro marfim-dourado e um aro fino por dentro."""
    L = lado * SS
    c = L / 2
    im = Image.new("RGBA", (L, L), (0, 0, 0, 0))
    # sombra externa
    sh = Image.new("RGBA", (L, L), (0, 0, 0, 0))
    ImageDraw.Draw(sh).ellipse([L * 0.06, L * 0.08, L * 0.94, L * 0.96], fill=(0, 0, 0, 110))
    sh = sh.filter(ImageFilter.GaussianBlur(L * 0.03))
    im.alpha_composite(sh)
    r_ext = L * 0.44
    # miolo com degradê radial (mais claro em cima, como luz)
    miolo = Image.new("RGBA", (L, L), (0, 0, 0, 0))
    dm = ImageDraw.Draw(miolo)
    passos = 60
    for i in range(passos):
        t = i / (passos - 1)
        r = r_ext * (1 - t)
        cor = tuple(int(FUNDO[k] + (52 - FUNDO[k]) * t * 0.9) for k in range(3))
        alfa = int(112 + 40 * (1 - t))
        dm.ellipse([c - r, c - r - L * 0.03 * t, c + r, c + r - L * 0.03 * t], fill=cor + (alfa,))
    im.alpha_composite(miolo)
    d = ImageDraw.Draw(im)
    # aro principal (degradê vertical: claro em cima, ouro escuro embaixo)
    larg = L * aro * (1.5 if grosso else 1.0)
    aro_img = Image.new("RGBA", (L, L), (0, 0, 0, 0))
    da = ImageDraw.Draw(aro_img)
    da.ellipse([c - r_ext, c - r_ext, c + r_ext, c + r_ext], outline=(255, 255, 255, 255), width=int(larg))
    grad = Image.new("RGBA", (L, L))
    gd = ImageDraw.Draw(grad)
    for y in range(L):
        t = y / L
        cor = tuple(int(MARFIM[k] * (1 - t) + OURO_ESC[k] * t) for k in range(3))
        gd.line([(0, y), (L, y)], fill=cor + (255,))
    grad.putalpha(aro_img.split()[3])
    im.alpha_composite(grad)
    # aro fino de dentro
    r2 = r_ext - larg * 2.6
    d.ellipse([c - r2, c - r2, c + r2, c + r2], outline=OURO + (90,), width=max(2, int(larg * 0.35)))
    if enfeites:
        # quatro losangos pequenos sobre o aro (norte, sul, leste, oeste)
        for k in range(4):
            a = k * math.pi / 2 - math.pi / 2
            x, y = c + math.cos(a) * r_ext, c + math.sin(a) * r_ext
            s = larg * (1.15 if grosso else 1.5)
            d.polygon([(x, y - s), (x + s * 0.8, y), (x, y + s), (x - s * 0.8, y)], fill=MARFIM + (255,),
                      outline=OURO_ESC + (255,))
    im = im.resize((lado, lado), Image.LANCZOS)
    im.save(os.path.join(SAIDA, nome + ".png"))


def brilho(nome, lado, cor=(255, 214, 130)):
    L = lado
    im = Image.new("RGBA", (L, L), (0, 0, 0, 0))
    px = im.load()
    for y in range(L):
        for x in range(L):
            dd = math.hypot(x - L / 2 + 0.5, y - L / 2 + 0.5) / (L / 2)
            a = max(0.0, 1 - dd)
            px[x, y] = cor + (int(255 * a ** 2.2),)
    im.save(os.path.join(SAIDA, nome + ".png"))


def anel(nome, lado):
    """Anel de 'carregando' / destaque (só o contorno, para girar no jogo)."""
    L = lado * SS
    c = L / 2
    im = Image.new("RGBA", (L, L), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    r = L * 0.47
    for k in range(3):
        a0 = k * 120 + 10
        d.arc([c - r, c - r, c + r, c + r], a0, a0 + 95, fill=MARFIM + (230,), width=int(L * 0.018))
    im.resize((lado, lado), Image.LANCZOS).save(os.path.join(SAIDA, nome + ".png"))


def joystick():
    # base: anel duplo com 4 setinhas
    L = 320 * SS
    c = L / 2
    im = Image.new("RGBA", (L, L), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    r = L * 0.46
    d.ellipse([c - r, c - r, c + r, c + r], fill=(10, 9, 16, 70), outline=MARFIM + (150,), width=int(L * 0.012))
    r2 = r * 0.9
    d.ellipse([c - r2, c - r2, c + r2, c + r2], outline=OURO + (70,), width=int(L * 0.006))
    for k in range(4):
        a = k * math.pi / 2 - math.pi / 2
        x, y = c + math.cos(a) * r * 0.78, c + math.sin(a) * r * 0.78
        s = L * 0.032
        px, py = math.cos(a), math.sin(a)
        qx, qy = -py, px
        pts = [(x + px * s, y + py * s), (x - px * s * 0.6 + qx * s, y - py * s * 0.6 + qy * s),
               (x - px * s * 0.6 - qx * s, y - py * s * 0.6 - qy * s)]
        d.polygon(pts, fill=MARFIM + (170,))
    im.resize((320, 320), Image.LANCZOS).save(os.path.join(SAIDA, "joy_base.png"))
    # pino: disco claro com aro
    L = 140 * SS
    c = L / 2
    im = Image.new("RGBA", (L, L), (0, 0, 0, 0))
    sh = Image.new("RGBA", (L, L), (0, 0, 0, 0))
    ImageDraw.Draw(sh).ellipse([L * 0.08, L * 0.12, L * 0.92, L * 0.96], fill=(0, 0, 0, 120))
    im.alpha_composite(sh.filter(ImageFilter.GaussianBlur(L * 0.04)))
    d = ImageDraw.Draw(im)
    r = L * 0.4
    for i in range(40):
        t = i / 39
        rr = r * (1 - t * 0.98)
        cor = tuple(int(OURO_ESC[k] + (MARFIM[k] - OURO_ESC[k]) * t) for k in range(3))
        d.ellipse([c - rr, c - rr - L * 0.03 * t, c + rr, c + rr - L * 0.03 * t], fill=cor + (235,))
    d.ellipse([c - r, c - r, c + r, c + r], outline=(255, 250, 235, 255), width=int(L * 0.025))
    r3 = r * 0.55
    d.ellipse([c - r3, c - r3 - L * 0.02, c + r3, c + r3 - L * 0.02], outline=OURO_ESC + (160,), width=int(L * 0.018))
    im.resize((140, 140), Image.LANCZOS).save(os.path.join(SAIDA, "joy_pino.png"))


def painel(nome, lado=96, raio=22, borda=3):
    """Painel 9-fatias: fundo escuro translúcido, borda dourada e cantos com enfeite."""
    L = lado * SS
    im = Image.new("RGBA", (L, L), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    m = 4 * SS
    d.rounded_rectangle([m, m, L - m, L - m], radius=raio * SS, fill=(14, 12, 20, 205),
                        outline=OURO + (255,), width=borda * SS)
    m2 = m + 6 * SS
    d.rounded_rectangle([m2, m2, L - m2, L - m2], radius=(raio - 6) * SS, outline=OURO + (70,), width=SS)
    k = m + raio * SS * 0.3
    for (x, y) in ((k, k), (L - k, k), (k, L - k), (L - k, L - k)):
        s = 5 * SS
        d.polygon([(x, y - s), (x + s, y), (x, y + s), (x - s, y)], fill=MARFIM + (255,), outline=OURO_ESC + (255,))
    im.resize((lado, lado), Image.LANCZOS).save(os.path.join(SAIDA, nome + ".png"))


def faixa(nome, w=900, h=8):
    """Linha enfeitada usada no letreiro de lugar (some nas pontas, losango no meio)."""
    W, H = w * SS, 40 * SS
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    for x in range(W):
        t = abs(x - W / 2) / (W / 2)
        a = int(255 * max(0.0, 1 - t ** 1.6))
        d.line([(x, H / 2 - SS), (x, H / 2 + SS)], fill=MARFIM + (a,))
    s = 9 * SS
    for dx in (-60 * SS, 0, 60 * SS):
        x, y = W / 2 + dx, H / 2
        k = 1.0 if dx == 0 else 0.6
        d.polygon([(x, y - s * k), (x + s * k, y), (x, y + s * k), (x - s * k, y)], fill=MARFIM + (255,))
    im.resize((w, 40), Image.LANCZOS).save(os.path.join(SAIDA, nome + ".png"))


def barra():
    """Moldura de barra (9 fatias): canal escuro, aro dourado fino e pontas em losango."""
    W, H = 160 * SS, 32 * SS
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    m = 6 * SS
    d.rounded_rectangle([m, 4 * SS, W - m, H - 4 * SS], radius=10 * SS, fill=(10, 8, 14, 190),
                        outline=OURO + (255,), width=2 * SS)
    for x in (m, W - m):
        y = H / 2
        k = 6 * SS
        d.polygon([(x, y - k), (x + k * 0.8, y), (x, y + k), (x - k * 0.8, y)], fill=MARFIM + (255,), outline=OURO_ESC + (255,))
    im.resize((160, 32), Image.LANCZOS).save(os.path.join(SAIDA, "barra_moldura.png"))
    # recheio: degradê vertical claro em cima (brilho), branco para o jogo tingir
    W, H = 64, 32
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    for y in range(H):
        t = y / (H - 1)
        v = int(255 * (1.0 - 0.35 * t))
        brilho = 1.0 if 0.12 < t < 0.32 else 0.0
        for x in range(W):
            im.putpixel((x, y), (min(255, v + int(60 * brilho)),) * 3 + (255,))
    im.save(os.path.join(SAIDA, "barra_recheio.png"))


def medalhao(nome="retrato_moldura", lado=192):
    """Aro grosso do retrato (anel dourado com 8 losangos), centro vazio."""
    L = lado * SS
    c = L / 2
    im = Image.new("RGBA", (L, L), (0, 0, 0, 0))
    sh = Image.new("RGBA", (L, L), (0, 0, 0, 0))
    ImageDraw.Draw(sh).ellipse([L * 0.05, L * 0.08, L * 0.95, L * 0.98], outline=(0, 0, 0, 140), width=int(L * 0.08))
    im.alpha_composite(sh.filter(ImageFilter.GaussianBlur(L * 0.02)))
    d = ImageDraw.Draw(im)
    r = L * 0.44
    larg = L * 0.06
    aro = Image.new("RGBA", (L, L), (0, 0, 0, 0))
    ImageDraw.Draw(aro).ellipse([c - r, c - r, c + r, c + r], outline=(255, 255, 255, 255), width=int(larg))
    grad = Image.new("RGBA", (L, L))
    gd = ImageDraw.Draw(grad)
    for y in range(L):
        t = y / L
        gd.line([(0, y), (L, y)], fill=tuple(int(MARFIM[k] * (1 - t) + OURO_ESC[k] * t) for k in range(3)) + (255,))
    grad.putalpha(aro.split()[3])
    im.alpha_composite(grad)
    r2 = r - larg * 1.05
    d.ellipse([c - r2, c - r2, c + r2, c + r2], outline=(20, 14, 10, 255), width=int(L * 0.012))
    for k in range(8):
        a = k * math.pi / 4 - math.pi / 2
        x, y = c + math.cos(a) * (r - larg / 2), c + math.sin(a) * (r - larg / 2)
        s = larg * (0.75 if k % 2 else 1.0)
        d.polygon([(x, y - s), (x + s * 0.75, y), (x, y + s), (x - s * 0.75, y)], fill=MARFIM + (255,), outline=OURO_ESC + (255,))
    im.resize((lado, lado), Image.LANCZOS).save(os.path.join(SAIDA, nome + ".png"))


def selo(nome="selo", lado=80):
    """Losango para o número do nível."""
    L = lado * SS
    c = L / 2
    im = Image.new("RGBA", (L, L), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    s = L * 0.46
    d.polygon([(c, c - s), (c + s, c), (c, c + s), (c - s, c)], fill=(18, 14, 22, 240), outline=OURO + (255,))
    d.line([(c, c - s), (c + s, c), (c, c + s), (c - s, c), (c, c - s)], fill=OURO + (255,), width=int(L * 0.05))
    s2 = s * 0.78
    d.line([(c, c - s2), (c + s2, c), (c, c + s2), (c - s2, c), (c, c - s2)], fill=OURO + (90,), width=int(L * 0.02))
    im.resize((lado, lado), Image.LANCZOS).save(os.path.join(SAIDA, nome + ".png"))


def slot(nome="slot", lado=96):
    """Moldura quadrada de item (mochila/equipamento)."""
    L = lado * SS
    im = Image.new("RGBA", (L, L), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    m = 5 * SS
    d.rounded_rectangle([m, m, L - m, L - m], radius=12 * SS, fill=(12, 10, 16, 200), outline=(255, 255, 255, 255), width=2 * SS)
    m2 = m + 6 * SS
    d.rounded_rectangle([m2, m2, L - m2, L - m2], radius=7 * SS, outline=(255, 255, 255, 50), width=SS)
    im.resize((lado, lado), Image.LANCZOS).save(os.path.join(SAIDA, nome + ".png"))


def mira_mapa():
    """Aro do minimapa (anel com marca do norte) e a setinha do jogador."""
    L = 320 * SS
    c = L / 2
    im = Image.new("RGBA", (L, L), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    r = L * 0.45
    d.ellipse([c - r, c - r, c + r, c + r], outline=OURO + (255,), width=int(L * 0.022))
    r2 = r - L * 0.03
    d.ellipse([c - r2, c - r2, c + r2, c + r2], outline=(20, 14, 10, 200), width=int(L * 0.01))
    for k in range(4):
        a = k * math.pi / 2 - math.pi / 2
        x, y = c + math.cos(a) * r, c + math.sin(a) * r
        s = L * (0.045 if k == 0 else 0.025)
        d.polygon([(x, y - s), (x + s * 0.75, y), (x, y + s), (x - s * 0.75, y)], fill=MARFIM + (255,), outline=OURO_ESC + (255,))
    im.resize((320, 320), Image.LANCZOS).save(os.path.join(SAIDA, "mapa_aro.png"))
    L = 64 * SS
    c = L / 2
    im = Image.new("RGBA", (L, L), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    pts = [(c, L * 0.1), (L * 0.8, L * 0.85), (c, L * 0.66), (L * 0.2, L * 0.85)]
    d.polygon(pts, fill=(255, 236, 170, 255), outline=(40, 25, 10, 255))
    d.line(pts + [pts[0]], fill=(40, 25, 10, 255), width=int(L * 0.05))
    im.resize((64, 64), Image.LANCZOS).save(os.path.join(SAIDA, "mapa_seta.png"))


def aba(nome, ativa):
    """Aba do menu grande (fundo da aba de cima)."""
    W, H = 160 * SS, 120 * SS
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    m = 4 * SS
    if ativa:
        d.rounded_rectangle([m, m, W - m, H - m], radius=16 * SS, fill=(48, 38, 30, 230), outline=OURO + (255,), width=2 * SS)
        d.line([(W * 0.25, H - m - 4 * SS), (W * 0.75, H - m - 4 * SS)], fill=MARFIM + (255,), width=3 * SS)
    else:
        d.rounded_rectangle([m, m, W - m, H - m], radius=16 * SS, fill=(14, 12, 20, 150), outline=OURO + (90,), width=SS)
    im.resize((160, 120), Image.LANCZOS).save(os.path.join(SAIDA, nome + ".png"))


def main():
    os.makedirs(SAIDA, exist_ok=True)
    for nome, cam in LISTA_ICONES.items():
        icone(nome, cam)
    disco("botao_grande", 256, enfeites=True, aro=0.03, grosso=True)
    disco("botao", 192, enfeites=True, aro=0.035)
    disco("botao_pequeno", 128, enfeites=False, aro=0.045)
    brilho("brilho", 128)
    anel("anel", 256)
    joystick()
    painel("painel")
    faixa("faixa")
    barra()
    medalhao()
    selo()
    slot()
    mira_mapa()
    aba("aba", False)
    aba("aba_ativa", True)
    open(os.path.join(SAIDA, "CREDITOS.txt"), "w").write(
        "Ícones: game-icons.net (CC BY 3.0) — Lorc, Delapouite, sbed. https://game-icons.net\n"
        + "\n".join("  icone_%s.png <- %s" % (k, v) for k, v in LISTA_ICONES.items())
        + "\nFontes: Cinzel e Alegreya Sans (SIL Open Font License, Google Fonts) — licenças em fontes/.\n"
        "Botões, joystick, painéis e faixas: desenhados por ferramentas/aventura/interface.py.\n")
    print("ok")


main()
