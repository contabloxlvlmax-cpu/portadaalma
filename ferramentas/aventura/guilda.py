# Soulgate Aventura — GUILDA DOS AVENTUREIROS (por dentro), no estilo novo.
# Mesma planta da guilda do jogo antigo (ferramentas/guilda/guilda.py): salão de 26 x 18 m, mezanino com escada
# no canto noroeste, quadro de missões (Anciã Mirtes), balcão do bar (Dutra), tesouraria (Bárbara), lareira com
# o Rei e a Rainha, palco do Mago Orlan, mesas, lustres, tapetes, armas e estandartes.
# Peças: "Medieval Village MegaKit" + "Fantasy Props MegaKit" (Quaternius, CC0) + texturas próprias
# (guilda_texturas.py). Uso:  python3 -I ferramentas/aventura/guilda.py
# Saída: aventura/modelos/guilda/guilda.gltf (+ .bin + tex/) e aventura/dados/guilda.json
#        (colisões, luzes, janelas, chamas, moradores, porta, desenho do mapa)
#
# Coordenadas do GODOT: x = leste, z = sul, y = altura. Porta no meio da parede sul (x 16, z 21).
# Cada parede é um nó separado (parede_n/s/l/o): o jogo esconde a parede que fica entre a câmera e o herói.

import sys, os, json, math, random, shutil
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit
import bpy, bmesh
from mathutils import Vector

RAIZ = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SAIDA = os.path.join(RAIZ, "aventura", "modelos", "guilda")
DADOS = os.path.join(RAIZ, "aventura", "dados")
TEX = os.path.join(os.path.dirname(os.path.abspath(__file__)), "guilda_tex")
R = random.Random(11)

X0, X1, Z0, Z1 = 3.0, 29.0, 3.0, 21.0      # dentro das paredes
ANDAR = 3.0
TETO = 6.1
PORTA_X = 16.0
MEZ = (3.0, 11.0, 3.0, 7.0, 3.0)           # x0, x1, z0, z1, altura
CAMA = (10.15, 3.0, 5.15)                  # cama do Thalion no mezanino (Bed_Twin1 do Fantasy Props MegaKit)

# peças pesadas demais para o celular: fica só esta fração dos triângulos
kit.REDUCAO[:0] = [("Bed_Twin", 0.5), ("Chandelier", 0.3), ("CandleStick_Stand", 0.22), ("CandleStick_Triple", 0.3), ("CandleStick", 0.5),
                   ("Shelf_Small_Bottles", 0.3), ("Cabinet", 0.5), ("Bookcase", 0.6), ("WeaponStand", 0.5),
                   ("Dummy", 0.4), ("Workbench", 0.7), ("Coin_Pile", 0.2), ("Crate_Metal", 0.35), ("Sword_Bronze", 0.35),
                   ("Shield_Wooden", 0.4), ("Stair_Interior_Rails", 0.45), ("Mug", 0.6), ("Bottle_1", 0.5),
                   ("Banner_1", 0.7), ("BookStand", 0.4), ("Pouch", 0.3), ("Scroll", 0.3), ("Book_", 0.5),
                   ("Vase", 0.6), ("Bag", 0.5), ("Rope", 0.3), ("Key_", 0.2), ("Pot_1", 0.4), ("Torch_Metal", 0.3),
                   ("Barrel_Holder", 0.4), ("Chair_1", 0.8), ("Table_Plate", 0.5), ("Lantern_Wall", 0.15),
                   ("Balcony_Simple", 0.35)]

grupos = {}
colisoes = []          # [cx, cy, cz, sx, sy, sz, giro_y, giro_x]
cilindros = []         # [cx, cy, cz, raio, altura]
luzes = []             # [x, y, z, cor, energia, alcance, tipo]
janelas = []           # [x, y, z, nx, nz, raio_de_sol]
chamas = []            # [x, y, z, tamanho]
desenho = []           # mapa: [tipo, ...]


def G(nome):
    return grupos.setdefault(nome, [])


# ------------------------------------------------------------------ materiais
def mat_cor(nome, cor, emissao=None, forca=0.0, rug=0.9):
    if nome in bpy.data.materials:
        return bpy.data.materials[nome]
    m = bpy.data.materials.new(nome)
    m.use_fake_user = True       # senão o kit apaga (limpa materiais sem uso a cada peça importada)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*cor, 1.0)
    b.inputs["Roughness"].default_value = rug
    if emissao:
        b.inputs["Emission Color"].default_value = (*emissao, 1.0)
        b.inputs["Emission Strength"].default_value = forca
    return m


def mat_tex(nome, arquivo):
    if nome in bpy.data.materials:
        return bpy.data.materials[nome]
    m = bpy.data.materials.new(nome)
    m.use_fake_user = True
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Roughness"].default_value = 0.95
    n = m.node_tree.nodes.new("ShaderNodeTexImage")
    n.image = bpy.data.images.load(os.path.join(TEX, arquivo))
    m.node_tree.links.new(n.outputs["Color"], b.inputs["Base Color"])
    return m


# faixas da textura de madeira do kit (T_WoodTrim é uma "trim sheet": faixas horizontais que se repetem em u)
# valores em v do Blender (= 1 - v do glTF)
FAIXA = {"escura": (0.447, 0.686), "clara": (0.756, 0.994), "metal": (0.065, 0.2), "topo": (0.22, 0.375)}


def M(nome):
    return bpy.data.materials[nome]


# ------------------------------------------------------------------ peças do kit
def por(grupo, nome, x, y, z, giro=0.0, escala=(1, 1, 1), rx=0.0, ry=0.0):
    """giro em graus (em volta do eixo de cima, como no Godot); rx/ry em radianos no Blender (antes do giro)."""
    o = kit.por(nome, x, y, z, giro, escala)
    if rx or ry:
        o.rotation_euler = (rx, ry, math.radians(giro))
    G(grupo).append(o)
    return o


def viga(grupo, a, b, grossura=1.0):
    """Viga de madeira (Corner_Exterior_Wood, 3 m) de 'a' até 'b' (pontos do Godot), em pedaços de até 3 m."""
    a, b = Vector(a), Vector(b)
    d = b - a
    comp = d.length
    n = max(1, math.ceil(comp / 3.0 - 0.01))
    passo = comp / n
    for i in range(n):
        p = a + d * (i / n)
        if abs(d.y) > 0.9 * comp:          # vertical
            por(grupo, "Corner_Exterior_Wood", p.x, p.y, p.z, 0, (grossura, grossura, passo / 3.0))
        elif abs(d.x) > abs(d.z):            # ao longo de x
            o = por(grupo, "Corner_Exterior_Wood", p.x if d.x > 0 else p.x - passo, p.y, p.z, 0,
                    (grossura, grossura, passo / 3.0), ry=math.pi / 2)
        else:                                 # ao longo de z
            o = por(grupo, "Corner_Exterior_Wood", p.x, p.y, p.z if d.z > 0 else p.z - passo, 0,
                    (grossura, grossura, passo / 3.0), rx=math.pi / 2)


# ------------------------------------------------------------------ geometria própria (caixas com UV)
def _malha(grupo, nome, verts, faces, uvs, mat):
    me = bpy.data.meshes.new(nome)
    bm = bmesh.new()
    uvl = bm.loops.layers.uv.new("UVMap")
    vs = [bm.verts.new(kit.gb(*v)) for v in verts]
    for f, uv in zip(faces, uvs):
        face = bm.faces.new([vs[i] for i in f])
        for lp, t in zip(face.loops, uv):
            lp[uvl].uv = t
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mat)
    o = bpy.data.objects.new(nome, me)
    bpy.context.scene.collection.objects.link(o)
    G(grupo).append(o)
    return o


def _rot(p, rx, ry):
    """gira um ponto local: primeiro em volta de x (rx), depois de y (ry), em radianos (sentido do Godot)."""
    x, y, z = p
    y, z = y * math.cos(rx) - z * math.sin(rx), y * math.sin(rx) + z * math.cos(rx)
    x, z = x * math.cos(ry) + z * math.sin(ry), -x * math.sin(ry) + z * math.cos(ry)
    return (x, y, z)


def caixa(grupo, mat, a, b, uv="pedra", rx=0.0, ry=0.0, so=None):
    """Caixa de 'a' até 'b' (cantos no Godot). uv: pedra (repete a cada 2 m), escura/clara/metal/topo (madeira do
    kit, veio no lado mais comprido), papel:N (célula N dos papéis, só na frente +z), tapete. rx/ry giram em volta
    do centro. so = lista de faces ('+x','-z',...) para criar só algumas."""
    c = [(a[i] + b[i]) / 2 for i in range(3)]
    h = [abs(b[i] - a[i]) / 2 for i in range(3)]
    tam = [2 * v for v in h]
    verts, faces, uvs = [], [], []
    eixos = {0: (1, 2), 1: (2, 0), 2: (0, 1)}
    for ax in range(3):
        for s in (1, -1):
            nome = ("+" if s > 0 else "-") + "xyz"[ax]
            if so and nome not in so:
                continue
            bx, cx = eixos[ax]
            if s < 0:
                bx, cx = cx, bx
            quad = []
            for (ub, uc) in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                p = [0.0, 0.0, 0.0]
                p[ax] = s * h[ax]
                p[bx] = ub * h[bx]
                p[cx] = uc * h[cx]
                quad.append(p)
            k = len(verts)
            for p in quad:
                q = _rot(p, rx, ry)
                verts.append((c[0] + q[0], c[1] + q[1], c[2] + q[2]))
            faces.append([k, k + 1, k + 2, k + 3])
            uvq = []
            for p in quad:
                w = [c[i] + p[i] for i in range(3)]       # posição sem giro (textura não "anda" com o giro)
                if uv == "pedra":
                    uvq.append((w[bx] / 2.0, w[cx] / 2.0))
                elif uv in FAIXA:
                    f0, f1 = FAIXA[uv]
                    veio = bx if tam[bx] >= tam[cx] else cx
                    outro = cx if veio == bx else bx
                    larg = max(tam[outro], 0.01)
                    t = (p[outro] + h[outro]) / larg
                    uvq.append((w[veio] * 1.0, f0 + (f1 - f0) * min(1.0, larg / 2.0) * t))
                elif uv.startswith("papel"):
                    n = int(uv.split(":")[1])
                    u0, v0 = (n % 4) * 0.25, 1.0 - (n // 4 + 1) * 0.5
                    tu = (p[0] + h[0]) / tam[0]
                    tv = (p[1] + h[1]) / tam[1]
                    uvq.append((u0 + tu * 0.25, v0 + tv * 0.5))
                elif uv == "tapete":
                    # tapete comprido no sentido do lado maior
                    if tam[0] > tam[2]:
                        uvq.append(((p[2] + h[2]) / tam[2], (p[0] + h[0]) / tam[0]))
                    else:
                        uvq.append(((p[0] + h[0]) / tam[0], (p[2] + h[2]) / tam[2]))
                else:
                    uvq.append((0.5, 0.5))
            uvs.append(uvq)
    return _malha(grupo, "caixa", verts, faces, uvs, mat)


def cilindro(grupo, mat, c, r, h, seg=16, eixo="y", uv="escura", tampa=True):
    """cilindro no Godot: c = centro da base (eixo y) ou do meio (eixo x/z)."""
    verts, faces, uvs = [], [], []
    for i in range(seg + 1):
        a = 2 * math.pi * i / seg
        ca, sa = math.cos(a) * r, math.sin(a) * r
        for t in (0.0, 1.0):
            if eixo == "y":
                verts.append((c[0] + ca, c[1] + h * t, c[2] + sa))
            elif eixo == "x":
                verts.append((c[0] - h / 2 + h * t, c[1] + ca, c[2] + sa))
            else:
                verts.append((c[0] + ca, c[1] + sa, c[2] - h / 2 + h * t))
    f0, f1 = FAIXA.get(uv, (0.0, 1.0))
    for i in range(seg):
        k = i * 2
        # lado de fora: normal para fora pela regra da mão direita
        if eixo == "y":
            faces.append([k, k + 1, k + 3, k + 2][::-1])
        else:
            faces.append([k, k + 1, k + 3, k + 2] if eixo == "x" else [k, k + 1, k + 3, k + 2][::-1])
        uq = []
        for j in faces[-1]:
            ii, t = j // 2, j % 2
            uq.append((t * h, f0 + (f1 - f0) * ii / seg))
        uvs.append(uq)
    if tampa:
        for t in (0, 1):
            ids = [i * 2 + t for i in range(seg)]
            if (eixo == "y") == (t == 1):
                ids = ids[::-1]
            if eixo == "x":
                ids = ids[::-1]
            faces.append(ids)
            ft = FAIXA["topo"]
            uvs.append([(0.5 + 0.06 * math.cos(2 * math.pi * (i // 2) / seg), ft[0] + (ft[1] - ft[0]) * (0.5 + 0.45 * math.sin(2 * math.pi * (i // 2) / seg))) for i in ids])
    return _malha(grupo, "cil", verts, faces, uvs, mat)


def colide(a, b, giro=0.0, rx=0.0, parede=False):
    """parede=True: a câmera atravessa (a parede some quando fica na frente); o resto segura a câmera."""
    c = [(a[i] + b[i]) / 2 for i in range(3)]
    s = [abs(b[i] - a[i]) for i in range(3)]
    colisoes.append([round(v, 3) for v in c + s] + [giro, rx, 1 if parede else 0])


# ------------------------------------------------------------------ chão, teto, paredes
def chao_e_teto():
    for x in range(2, 31, 2):
        for z in range(2, 23, 2):
            por("chao", "Floor_WoodDark", x, 0.0, z, 90 if (x // 2 + z // 2) % 3 == 0 else 0)
            por("teto", "Floor_WoodDark", x, TETO, z, 0, rx=math.pi)
    desenho.append(["chao", X0, Z0, X1, Z1])


PAREDES = {
    # lado: (peças de baixo, peças de cima) — "r" reta, "j" janela redonda, "jf" janela reta, "p" porta, "g" grade
    "n": ({}, {8: "j", 14: "j", 24: "j"}),
    "s": ({10: "jf", 16: "p", 22: "jf"}, {8: "j", 16: "j", 24: "j", 12: "g", 20: "g"}),
    "o": ({14: "j", 16: "j"}, {6: "j", 12: "j", 18: "j"}),
    "l": ({}, {8: "j", 20: "j"}),
}


def paredes():
    pedra = {"r": "Wall_UnevenBrick_Straight", "j": "Wall_UnevenBrick_Window_Wide_Round", "jf": "Wall_UnevenBrick_Window_Wide_Flat",
             "p": "Wall_UnevenBrick_Door_Round", "g": "Wall_UnevenBrick_Straight"}
    reboco = {"r": "Wall_Plaster_Straight", "j": "Wall_Plaster_Window_Wide_Round", "jf": "Wall_Plaster_Window_Wide_Flat",
              "p": "Wall_Plaster_Door_Round", "g": "Wall_Plaster_WoodGrid"}
    vidro = {"j": "Window_Wide_Round1", "jf": "Window_Wide_Flat1"}
    for lado in "nslo":
        estilo = pedra if lado in "nl" else reboco
        grupo = "parede_" + lado
        for andar, mapa in enumerate(PAREDES[lado]):
            y = andar * ANDAR
            ks = range(4, 29, 2) if lado in "ns" else range(4, 21, 2)
            for k in ks:
                tipo = mapa.get(k, "r")
                if lado == "n":
                    x, z, g, nx, nz = k, Z0 - 0.09, 0, 0, 1
                elif lado == "s":
                    x, z, g, nx, nz = k, Z1 + 0.09, 180, 0, -1
                elif lado == "o":
                    x, z, g, nx, nz = X0 - 0.09, k, 90, 1, 0
                else:
                    x, z, g, nx, nz = X1 + 0.09, k, -90, -1, 0
                por(grupo, estilo[tipo], x, y, z, g)
                if tipo in vidro:
                    por(grupo, vidro[tipo], x, y, z, g)
                    # sol entra pelas janelas de cima do sul e do oeste (o sol fica a sudoeste)
                    sol = 1 if (andar == 1 and lado in "so") else 0
                    janelas.append([round(x + nx * 0.05, 2), round(y + 1.9, 2), round(z + nz * 0.05, 2), nx, nz, sol])
                if tipo == "p":
                    hx = 0.53 if lado == "s" else -0.53
                    por(grupo, "Door_1_Round", x + hx, y, z, g)
        # faixa de madeira entre os andares e em cima, e postes nos cantos
        if lado in "ns":
            zz = Z0 + 0.11 if lado == "n" else Z1 - 0.11
            for yy in (2.92, 5.85):
                viga(grupo, (X0, yy, zz), (X1, yy, zz), 1.1)
        else:
            xx = X0 + 0.11 if lado == "o" else X1 - 0.11
            for yy in (2.92, 5.85):
                viga(grupo, (xx, yy, Z0), (xx, yy, Z1), 1.1)
    for (x, z, lado) in ((X0 + 0.12, Z0 + 0.12, "n"), (X1 - 0.12, Z0 + 0.12, "n"), (X0 + 0.12, Z1 - 0.12, "s"), (X1 - 0.12, Z1 - 0.12, "s")):
        viga("parede_" + lado, (x, 0, z), (x, TETO, z), 1.5)
    # colunas de madeira nas paredes de pedra (norte e leste), como na guilda antiga
    for x in (11.0, 15.55, 23.6):
        viga("parede_n", (x, 0, Z0 + 0.12), (x, TETO, Z0 + 0.12), 1.4)
    for z in (5.6, 10.6, 16.0):
        viga("parede_l", (X1 - 0.12, 0, z), (X1 - 0.12, TETO, z), 1.4)
    colide((X0 - 0.6, 0, Z0 - 0.4), (X1 + 0.6, TETO + 0.3, Z0), parede=True)
    colide((X0 - 0.6, 0, Z1), (X1 + 0.6, TETO + 0.3, Z1 + 0.4), parede=True)
    colide((X0 - 0.4, 0, Z0), (X0, TETO + 0.3, Z1), parede=True)
    colide((X1, 0, Z0), (X1 + 0.4, TETO + 0.3, Z1), parede=True)
    colide((X0, TETO, Z0), (X1, TETO + 0.3, Z1))
    colide((X0 - 1, -0.5, Z0 - 1), (X1 + 1, 0.0, Z1 + 1))     # chão
    desenho.append(["porta", PORTA_X - 0.8, Z1 - 0.1, PORTA_X + 0.8, Z1 + 0.3])


def estrutura():
    # pilares do salão com mãos-francesas, vigas no comprido (em cima dos pilares) e vigas de lado a lado
    for px in (13.6, 18.4):
        caixa("estrutura", M("MI_UnevenBrick"), (px - 0.32, 0, 14.0 - 0.32), (px + 0.32, 0.4, 14.0 + 0.32))
        viga("estrutura", (px, 0.4, 14.0), (px, 5.3, 14.0), 1.8)
        for g in (0, 180):
            por("estrutura", "Prop_Support", px, 5.3 - 2.92, 14.0, g)
        viga("estrutura", (px, 5.3, Z0), (px, 5.3, Z1), 1.6)
        colide((px - 0.25, 0, 13.75), (px + 0.25, 5.3, 14.25))
        desenho.append(["pilar", px, 14.0, 0.3])
    for z in (8.5, 14.0, 19.5):
        viga("estrutura", (X0, 5.65, z), (X1, 5.65, z), 1.8)


# ------------------------------------------------------------------ mezanino e escada (canto noroeste)
def mezanino():
    x0, x1, z0, z1, alt = MEZ
    for x in range(4, 11, 2):
        for z in (4, 6):
            por("mezanino", "Floor_WoodDark", x, alt, z)
            por("mezanino", "Floor_WoodDark", x, alt - 0.03, z, 0, rx=math.pi)
    viga("mezanino", (x0, alt - 0.2, z1 - 0.1), (x1, alt - 0.2, z1 - 0.1), 1.3)
    viga("mezanino", (x1 - 0.1, alt - 0.2, z0), (x1 - 0.1, alt - 0.2, z1), 1.3)
    for px in (6.9, x1 - 0.12):
        viga("mezanino", (px, 0, z1 - 0.12), (px, alt - 0.1, z1 - 0.12), 1.5)
        por("mezanino", "Prop_Support", px, alt - 0.1 - 2.92, z1 - 0.12, 180)
    # parapeito
    for x in (6, 8, 10):
        por("mezanino", "Balcony_Simple_Straight", x, alt, z1 - 1.0, 0)
    for z in (4, 6):
        por("mezanino", "Balcony_Simple_Straight", x1 - 1.0, alt, z, 90)
    # escada encostada na parede oeste, subindo para o norte
    por("mezanino", "Stair_Interior_Solid", 4.0, 0, z1 + 4.35, 0)
    por("mezanino", "Stair_Interior_Rails", 4.0, 0, z1 + 4.35, 0)
    # embaixo: depósito de barris e caixotes
    for (x, z, n) in ((3.8, 3.8, "Barrel"), (4.65, 3.7, "Barrel"), (3.8, 4.65, "Barrel"), (5.9, 3.8, "Barrel_Apples"),
                      (8.7, 3.9, "Bag"), (9.7, 3.9, "FarmCrate_Carrot"), (10.3, 5.6, "Rope_2"), (6.0, 6.2, "Barrel")):
        por("mezanino", n, x, 0, z, R.uniform(0, 360))
    por("mezanino", "Crate_Wooden", 7.3, 0, 3.8, 12)
    por("mezanino", "Crate_Wooden", 7.4, 1.13, 3.85, -8, (0.75, 0.75, 0.75))
    # em cima: estantes, mesa de leitura
    por("mezanino", "Bookcase_2", 4.6, alt, z0 + 0.24, 0)
    por("mezanino", "Bookcase_2", 10.1, alt, z0 + 0.24, 0)
    por("mezanino", "Table_Large", 7.6, alt, 5.0, 0, (0.75, 1, 0.85))
    for (x, z, g) in ((6.7, 5.95, 180), (8.5, 5.95, 180), (7.6, 4.05, 0)):
        por("mezanino", "Chair_1", x, alt, z, g + R.uniform(-12, 12))
    por("mezanino", "CandleStick_Triple", 7.6, alt + 0.81, 5.0, 10)
    por("mezanino", "Book_Stack_1", 6.9, alt + 0.81, 4.8, 30)
    por("mezanino", "Scroll_2", 8.3, alt + 0.81, 5.15, 70)
    por("mezanino", "Barrel", 3.7, alt, 6.4)
    # a cama do Thalion (ele cresceu na Guilda, deixado na porta quando bebê): canto leste do mezanino
    por("mezanino", "Bed_Twin1", CAMA[0], alt, CAMA[2], 0, (0.8, 0.8, 0.8))
    colide((CAMA[0] - 0.76, alt, CAMA[2] - 0.97), (CAMA[0] + 0.76, alt + 0.62, CAMA[2] + 0.97))
    chamas.append([7.6, alt + 1.3, 5.0, 0.5])
    luzes.append([7.6, alt + 1.5, 5.0, "#ffcf96", 0.7, 5.0, "vela"])
    # colisões: bloco embaixo (em cima dele é o piso), parapeito e a rampa da escada
    colide((x0, 0, z0), (x1, alt, z1))
    colide((5.0, alt, z1 - 0.12), (x1, alt + 1.1, z1 + 0.05))
    colide((x1 - 0.05, alt, z0), (x1 + 0.12, alt + 1.1, z1))
    zb, zt = z1 + 4.6, z1
    comp = math.hypot(zb - zt, alt)
    th = math.atan2(alt, zb - zt)
    mz, my = (zb + zt) / 2, alt / 2
    nzz, nyy = math.sin(th), math.cos(th)
    c = (4.0, my - nyy * 0.15, mz - nzz * 0.15)
    colisoes.append([4.0, round(c[1], 3), round(c[2], 3), 1.76, 0.3, round(comp, 3), 0, round(math.degrees(th), 2), 0])
    desenho.append(["mezanino", x0, z0, x1, z1])
    desenho.append(["escada", 3.1, z1, 4.9, zb])


# ------------------------------------------------------------------ quadro de missões (Anciã Mirtes)
def quadro():
    cx, z = 13.5, Z0
    g = "parede_n"
    escura, clara = M("MI_WoodTrim"), M("MI_WoodTrim")
    caixa(g, escura, (cx - 1.3, 0.95, z), (cx + 1.3, 2.55, z + 0.08), "escura")
    for (a, b) in (((cx - 1.4, 2.55, z), (cx + 1.4, 2.66, z + 0.15)), ((cx - 1.4, 0.84, z), (cx + 1.4, 0.95, z + 0.15)),
                   ((cx - 1.4, 0.84, z), (cx - 1.3, 2.66, z + 0.15)), ((cx + 1.3, 0.84, z), (cx + 1.4, 2.66, z + 0.15))):
        caixa(g, clara, a, b, "clara")
    viga(g, (cx - 1.42, 0, z + 0.13), (cx - 1.42, 2.75, z + 0.13), 0.9)
    viga(g, (cx + 1.42, 0, z + 0.13), (cx + 1.42, 2.75, z + 0.13), 0.9)
    # telhadinho de tábuas e a placa "MISSÕES"
    caixa(g, clara, (cx - 1.6, 3.12, z), (cx + 1.6, 3.18, z + 0.75), "clara", rx=math.radians(24))
    caixa(g, M("Guilda_Papel"), (cx - 0.75, 2.7, z + 0.02), (cx + 0.75, 3.05, z + 0.1), "papel:7", so=["+z"])
    caixa(g, escura, (cx - 0.78, 2.68, z), (cx + 0.78, 3.07, z + 0.06), "escura")
    papeis = [(12.65, 2.1, 0, 0.5), (13.28, 2.18, 1, 0.52), (13.95, 2.05, 4, 0.48), (14.55, 2.15, 6, 0.42),
              (12.78, 1.42, 2, 0.46), (13.45, 1.36, 3, 0.5), (14.2, 1.45, 5, 0.46)]
    for (x, y, n, t) in papeis:
        ang = math.radians(R.uniform(-9, 9))
        _papel(g, x, y, z + 0.085 + R.uniform(0, 0.004), t, n, ang)
        caixa(g, M("Guilda_Ferro"), (x - 0.02, y + t * 0.42, z + 0.09), (x + 0.02, y + t * 0.42 + 0.04, z + 0.11), "x")
    for x in (cx - 1.65, cx + 1.65):
        por(g, "Torch_Metal", x, 1.85, z, 0)
        chamas.append([x, 2.3, z + 0.3, 0.42, "parede_n"])
    luzes.append([cx, 2.3, z + 1.3, "#ffc488", 0.6, 4.5, "tocha"])
    colide((cx - 1.5, 0, z), (cx + 1.5, 3.2, z + 0.3))
    desenho.append(["quadro", cx - 1.4, z, cx + 1.4, z + 0.3])


def _papel(grupo, x, y, z, lado, n, ang):
    u0, v0 = (n % 4) * 0.25, 1.0 - (n // 4 + 1) * 0.5
    h = lado / 2
    cs, sn = math.cos(ang), math.sin(ang)
    pts = [(-h, -h), (h, -h), (h, h), (-h, h)]
    verts = [(x + px * cs - py * sn, y + px * sn + py * cs, z) for px, py in pts]
    uv = [(u0, v0), (u0 + 0.25, v0), (u0 + 0.25, v0 + 0.5), (u0, v0 + 0.5)]
    _malha(grupo, "papel", verts, [[0, 1, 2, 3]], [uv], M("Guilda_Papel"))


# ------------------------------------------------------------------ bar (Dutra)
def bar():
    g = "bar"
    w = M("MI_WoodTrim")
    caixa(g, w, (15.9, 0.0, 7.05), (23.1, 1.0, 7.75), "escura")
    caixa(g, w, (15.75, 1.0, 6.95), (23.25, 1.1, 7.9), "clara")
    caixa(g, w, (15.85, 0.0, 7.75), (23.15, 0.14, 7.82), "metal")
    for x in (16.0, 17.8, 19.5, 21.2, 23.0):
        caixa(g, w, (x - 0.07, 0.14, 7.75), (x + 0.07, 1.0, 7.84), "clara")
    # atrás do balcão: armários, prateleiras de garrafas e o barril grande
    for x in (16.7, 21.3):
        por(g, "Cabinet", x, 0, Z0 + 0.2, 0)
        por(g, "Shelf_Small_Bottles", x, 1.32, Z0, 0)
        por(g, "Shelf_Small_Bottles", x, 2.05, Z0, 0)
    por(g, "Barrel_Holder", 19.0, 0, Z0 + 0.45, 0)
    por("parede_n", "Banner_1", 19.0 - 0.805, 4.35, Z0 + 0.12, 0)
    # em cima do balcão
    for (x, z, rot) in ((16.4, 7.25, 20), (17.25, 7.5, 140), (18.3, 7.35, 80), (20.6, 7.45, 200), (21.8, 7.3, 300), (22.6, 7.55, 30)):
        por(g, "Mug", x, 1.1, z, rot)
    for (x, z) in ((17.75, 7.2), (21.25, 7.25), (22.9, 7.2)):
        por(g, "Bottle_1", x, 1.1, z)
    por(g, "CandleStick_Triple", 19.4, 1.1, 7.25, 0)
    chamas.append([19.4, 1.6, 7.25, 0.4])
    for x in (16.7, 17.9, 20.1, 21.3):
        por(g, "Stool", x, 0, 8.45, R.uniform(0, 90))
    luzes.append([19.2, 2.1, 6.2, "#ffd29e", 0.75, 5.5, "bar"])
    colide((15.75, 0, 6.95), (23.25, 1.1, 7.9))
    colide((15.9, 0, Z0), (22.1, 1.3, Z0 + 0.9))
    desenho.append(["balcao", 15.75, 6.95, 23.25, 7.9])
    desenho.append(["moveis", 15.9, Z0, 22.1, Z0 + 0.6])


# ------------------------------------------------------------------ canto nordeste: barris e tesouraria (Bárbara)
def tesouraria():
    g = "moveis"
    for x in (25.3, 27.5):
        por(g, "Barrel_Holder", x, 0, Z0 + 0.45, 0)
    por(g, "Barrel", 28.4, 0, 5.3, 40)
    por(g, "Crate_Metal", 27.7, 0, 6.05, 8)
    colide((24.5, 0, Z0), (X1, 1.3, Z0 + 0.9))
    colide((28.0, 0, 4.9), (X1, 0.9, 5.7))
    colide((27.2, 0, 5.6), (28.2, 0.9, 6.5))
    # mesa da tesoureira
    por(g, "Workbench", 26.4, 0, 9.5, 0)
    y = 0.89
    for (n, x, z, r) in (("Coin_Pile", 25.95, 9.4, 0), ("Coin_Pile_2", 26.35, 9.75, 40), ("Coin_Pile", 26.1, 9.75, 90),
                         ("Pouch_Large", 26.9, 9.3, 20), ("Scroll_1", 25.65, 9.75, 75), ("Book_Stack_1", 27.1, 9.65, 10),
                         ("CandleStick", 25.55, 9.3, 0), ("Key_Gold", 26.65, 9.85, 50)):
        por(g, n, x, y, z, r)
    chamas.append([25.55, y + 0.25, 9.3, 0.3])
    colide((25.4, 0, 9.0), (27.4, 0.9, 10.0))
    por("parede_l", "Bookcase_2", X1 - 0.22, 0, 7.75, -90)
    colide((X1 - 0.45, 0, 7.0), (X1, 2.5, 8.5))
    desenho.append(["mesa", 25.4, 9.0, 27.4, 10.0])
    desenho.append(["moveis", 24.5, Z0, X1, Z0 + 0.9])
    desenho.append(["moveis", X1 - 0.45, 7.0, X1, 8.5])


# ------------------------------------------------------------------ lareira (parede leste) com o brasão
def lareira():
    g = "lareira"
    p = M("MI_UnevenBrick")
    w = M("MI_WoodTrim")
    z0, z1 = 11.9, 15.1
    caixa(g, p, (27.4, 0, z0), (X1, 0.12, z1))
    caixa(g, p, (27.9, 0.12, z0), (X1, 1.75, 12.6))
    caixa(g, p, (27.9, 0.12, 14.4), (X1, 1.75, z1))
    caixa(g, p, (27.85, 1.75, z0), (X1, 2.35, z1))
    caixa(g, w, (27.7, 2.35, z0 - 0.15), (X1, 2.48, z1 + 0.15), "escura")
    caixa(g, p, (28.15, 2.48, 12.2), (X1, TETO, 14.8))
    caixa(g, M("Guilda_Fuligem"), (28.75, 0.12, 12.6), (X1, 1.75, 14.4), "x")
    caixa(g, M("Guilda_Fuligem"), (27.95, 1.6, 12.6), (28.8, 1.75, 14.4), "x", so=["-y"])
    caixa(g, M("Guilda_Brasa"), (28.05, 0.12, 12.75), (28.7, 0.15, 14.25), "x")
    for (x, y, z, r) in ((28.3, 0.22, 13.35, 0.09), (28.5, 0.22, 13.75, 0.08), (28.4, 0.36, 13.55, 0.08)):
        cilindro(g, w, (x, y, z), r, 0.85, 8, "z", "clara")
    por(g, "Pot_1_Lid", 27.75, 0.12, 12.25, 30)
    for z in (12.35, 14.65):
        por(g, "CandleStick_Triple", 28.35, 2.48, z, -90)
        chamas.append([28.35, 2.95, z, 0.36])
    por(g, "Vase_4", 28.4, 2.48, 13.2, 0)
    # brasão: escudo com duas espadas cruzadas
    for s in (1, -1):
        por(g, "Sword_Bronze", 28.12, 3.35, 13.5, -90, (1.4, 1.4, 1.4), ry=s * 0.75)
    por(g, "Shield_Wooden", 28.13, 3.75, 13.5, -90, (1.5, 1.5, 1.5))
    luzes.append([27.9, 0.8, 13.5, "#ff9c50", 1.6, 7.5, "fogo"])
    colide((27.4, 0, z0), (X1, 2.5, z1))
    colide((28.15, 2.5, 12.2), (X1, TETO, 14.8))
    caixa("tapetes", M("Guilda_Tapete"), (24.6, 0.0, 11.6), (27.3, 0.015, 15.4), "tapete", so=["+y"])
    desenho.append(["lareira", 27.4, z0, X1, z1])
    desenho.append(["tapete", 24.6, 11.6, 27.3, 15.4])


# ------------------------------------------------------------------ palco do Mago Orlan
def palco():
    g = "palco"
    cx, cz, r, h = 8.2, 15.0, 2.2, 0.45
    seg = 28
    verts, faces, uvs = [], [], []
    f0, f1 = FAIXA["escura"]
    for i in range(seg + 1):
        a = 2 * math.pi * i / seg
        verts += [(cx + math.cos(a) * r, 0.0, cz + math.sin(a) * r), (cx + math.cos(a) * r, h, cz + math.sin(a) * r)]
    for i in range(seg):
        k = i * 2
        faces.append([k, k + 2, k + 3, k + 1])
        uvs.append([(i * 0.5, f0), ((i + 1) * 0.5, f0), ((i + 1) * 0.5, f1), (i * 0.5, f1)])
    _malha(g, "palco_lado", verts, faces, uvs, M("MI_WoodTrim"))
    # tampa com o medalhão do tapete
    verts = [(cx, h, cz)] + [(cx + math.cos(2 * math.pi * i / seg) * r, h, cz + math.sin(2 * math.pi * i / seg) * r) for i in range(seg)]
    faces, uvs = [], []
    for i in range(seg):
        a, b = 1 + i, 1 + (i + 1) % seg
        faces.append([0, b, a])
        uv = lambda k: (0.5 + (verts[k][0] - cx) / r * 0.36, 0.5 - (verts[k][2] - cz) / r * 0.18)
        uvs.append([uv(0), uv(b), uv(a)])
    _malha(g, "palco_topo", verts, faces, uvs, M("Guilda_Tapete"))
    # anel de runas que brilha
    verts, faces, uvs = [], [], []
    for i in range(seg + 1):
        a = 2 * math.pi * i / seg
        for rr in (1.5, 1.62):
            verts.append((cx + math.cos(a) * rr, h + 0.012, cz + math.sin(a) * rr))
    for i in range(seg):
        k = i * 2
        faces.append([k, k + 1, k + 3, k + 2])
        uvs.append([(0, 0), (1, 0), (1, 1), (0, 1)])
    _malha(g, "runas", verts, faces, uvs, M("Guilda_Runa"))
    for x in (6.55, 9.85):
        por(g, "CandleStick_Stand", x, h, 16.45, R.uniform(0, 60))
        chamas.append([x, h + 1.32, 16.45, 0.55])
    por(g, "BookStand", 8.2, h, 13.25, 180)
    por(g, "Book_7", 8.2, h + 1.42, 13.28, 180, (1.3, 1.3, 1.3), rx=0.35)
    luzes.append([8.2, 1.6, 15.0, "#b896ff", 0.8, 5.0, "palco"])
    cilindros.append([cx, h / 2, cz, r, h])
    desenho.append(["palco", cx, cz, r])


# ------------------------------------------------------------------ armas, boneco de treino, estandartes
def armas():
    por("moveis", "WeaponStand", 4.1, 0, 19.45, 90)
    for (z, rr) in ((18.95, 0.08), (19.45, -0.06), (19.95, 0.1)):
        por("moveis", "Sword_Bronze", 4.25, 0.18, z, 90, (1.2, 1.2, 1.2), rx=rr)
    por("moveis", "Dummy", 6.1, 0, 19.7, 35)
    colide((3.5, 0, 18.7), (4.7, 1.1, 20.2))
    colide((5.8, 0, 19.4), (6.4, 1.8, 20.0))
    for z in (17.6, 20.1):
        por("parede_o", "Shield_Wooden", X0 + 0.02, 2.35, z, 90, (1.2, 1.2, 1.2))
    por("parede_o", "Banner_1", X0 + 0.12, 4.45, 9.0 + 0.805, 90)
    por("parede_l", "Banner_1", X1 - 0.12, 4.45, 17.2 - 0.805, -90)
    por("parede_n", "Banner_1", 28.0 - 0.805, 4.45, Z0 + 0.12, 0)
    # canto sudeste
    por("parede_l", "Bookcase_2", X1 - 0.22, 0, 19.75, -90)
    por("moveis", "Barrel", 28.35, 0, 18.25, 10)
    por("moveis", "Bag", 27.4, 0, 20.4, 200)
    por("moveis", "Crate_Wooden", 26.4, 0, 20.4, 18, (0.7, 0.7, 0.7))
    colide((X1 - 0.45, 0, 19.0), (X1, 2.5, 20.5))
    colide((27.9, 0, 17.8), (X1, 0.9, 18.7))
    colide((25.9, 0, 19.9), (27.8, 0.8, Z1))
    # lampiões na parede sul, dos lados da porta, e no oeste
    for x in (14.5, 17.5):
        por("parede_s", "Lantern_Wall", x, 1.55, Z1, 180)
        chamas.append([x, 1.85, Z1 - 1.05, 0.45, "parede_s"])
    desenho.append(["moveis", 3.5, 18.7, 4.7, 20.2])
    desenho.append(["moveis", X1 - 0.45, 19.0, X1, 20.5])


# ------------------------------------------------------------------ mesas, lustres e tapetes
MESAS = [(11.0, 19.0), (21.5, 19.0), (21.0, 11.2), (11.6, 10.2)]
LUSTRES = [(16.0, 14.0), (11.0, 19.5), (21.5, 19.5)]


def salao():
    g = "moveis"
    for (x, z) in MESAS:
        por(g, "Table_Large", x, 0, z, 0)
        for s in (1, -1):
            por(g, "Bench", x + R.uniform(-0.1, 0.1), 0, z + s * 0.85, R.uniform(-3, 3))
            colide((x - 1.39, 0, z + s * 0.85 - 0.26), (x + 1.39, 0.53, z + s * 0.85 + 0.26))
        y = 0.81
        for (dx, dz) in ((-0.8, -0.2), (0.6, 0.25)):
            por(g, "Table_Plate", x + dx, y, z + dz)
        for (dx, dz) in ((-0.4, 0.3), (0.9, -0.25), (0.2, -0.3)):
            por(g, "Mug", x + dx, y, z + dz, R.uniform(0, 360))
        por(g, "CandleStick", x + 0.05, y, z + 0.05, R.uniform(0, 360))
        chamas.append([x + 0.05, y + 0.25, z + 0.05, 0.3])
        colide((x - 1.42, 0, z - 0.55), (x + 1.42, 0.81, z + 0.55))
        desenho.append(["mesa", x - 1.42, z - 0.55, x + 1.42, z + 0.55])
        desenho.append(["banco", x - 1.39, z - 1.11, x + 1.39, z - 0.59])
        desenho.append(["banco", x - 1.39, z + 0.59, x + 1.39, z + 1.11])
    for (x, z) in LUSTRES:
        por("lustres", "Chandelier", x, 4.65, z, R.uniform(0, 90))
        cilindro("lustres", M("Guilda_Ferro"), (x, 4.68, z), 0.025, 5.65 - 4.68, 6, "y", "x", tampa=False)
        chamas.append([x, 3.55, z, 1.4])
        luzes.append([x, 3.4, z, "#ffd6a6", 1.25, 10.0, "lustre"])
    caixa("tapetes", M("Guilda_Tapete"), (14.8, 0.0, 9.2), (17.2, 0.015, 20.7), "tapete", so=["+y"])
    desenho.append(["tapete", 14.8, 9.2, 17.2, 20.7])


# ------------------------------------------------------------------ moradores (mesmos da guilda antiga)
MORADORES = [
    {"id": "mirtes", "nome": "Anciã Mirtes", "modelo": "res://modelos/moradores/npc_mirtes.glb", "x": 13.5, "z": 4.6, "olha": [13.5, 10]},
    {"id": "dutra", "nome": "Dutra, a bardenter", "modelo": "res://modelos/moradores/npc_dutra.glb", "x": 19.0, "z": 6.1, "olha": [19.0, 10]},
    {"id": "barbara", "nome": "Bárbara, a Tesoureira", "modelo": "res://modelos/moradores/npc_barbara.glb", "x": 26.4, "z": 8.45, "olha": [26.0, 12]},
    {"id": "rei", "nome": "Rei Aldemar", "modelo": "res://modelos/moradores/npc_rei.glb", "x": 25.7, "z": 12.5, "olha": [20, 13.5]},
    {"id": "rainha", "nome": "Rainha Isolda", "modelo": "res://modelos/moradores/npc_rainha.glb", "x": 25.7, "z": 14.6, "olha": [20, 13.8]},
    {"id": "orlan", "nome": "Mago Orlan", "modelo": "res://modelos/moradores/npc_orlan.glb", "x": 8.2, "z": 15.35, "y": 0.45, "olha": [13, 13.5]},
]


def _cor_branca(objs):
    """Peças sem cor nos vértices ganham cor branca: juntando com peças que têm cor, elas ficariam pretas
    (o glTF multiplica a cor do material pela do vértice)."""
    nome, tipo, dom = None, "BYTE_COLOR", "CORNER"
    for o in objs:
        ca = o.data.color_attributes
        if len(ca):
            nome, tipo, dom = ca[0].name, ca[0].data_type, ca[0].domain
            break
    if nome is None:
        return
    for o in objs:
        me = o.data
        if me.color_attributes.get(nome) is None:
            a = me.color_attributes.new(nome, tipo, dom)
            for d in a.data:
                d.color = (1.0, 1.0, 1.0, 1.0)


def main():
    kit.limpar()
    # materiais do kit (vêm com as peças) e os próprios
    kit.peca("Floor_WoodDark")
    kit.peca("Floor_UnevenBrick")
    mat_tex("Guilda_Tapete", "tapete.png")
    mat_tex("Guilda_Papel", "papeis.png")
    mat_cor("Guilda_Ferro", (0.08, 0.075, 0.07), rug=0.6)
    mat_cor("Guilda_Fuligem", (0.03, 0.025, 0.02), rug=1.0)
    mat_cor("Guilda_Brasa", (0.5, 0.12, 0.02), (1.0, 0.35, 0.06), 4.0)
    mat_cor("Guilda_Runa", (0.3, 0.6, 1.0), (0.45, 0.75, 1.0), 3.0)
    chao_e_teto()
    paredes()
    estrutura()
    mezanino()
    quadro()
    bar()
    tesouraria()
    lareira()
    palco()
    armas()
    salao()
    kit.materiais_leves()
    kit.vidro_opaco()

    finais = []
    for objs in grupos.values():
        _cor_branca(objs)
    for nome, objs in grupos.items():
        finais.append(kit.juntar(objs, nome))
    tris = {o.name: sum(len(p.vertices) - 2 for p in o.data.polygons) for o in finais}
    print("TRIANGULOS", sum(tris.values()), tris)
    os.makedirs(SAIDA, exist_ok=True)
    bpy.ops.object.select_all(action='DESELECT')
    for o in finais:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(SAIDA, "guilda.gltf"), export_format='GLTF_SEPARATE',
                              export_texture_dir="tex", use_selection=True, export_apply=True, export_yup=True,
                              export_animations=False, export_image_format='AUTO')
    info = {"sala": [X0, Z0, X1, Z1, TETO], "porta": [PORTA_X, Z1], "entrada": [PORTA_X, 19.6],
            "colisoes": colisoes, "cilindros": cilindros, "luzes": luzes, "janelas": janelas, "chamas": chamas,
            "moradores": MORADORES, "desenho": desenho, "cama": list(CAMA)}
    os.makedirs(DADOS, exist_ok=True)
    json.dump(info, open(os.path.join(DADOS, "guilda.json"), "w"), ensure_ascii=False)
    print("COLISOES", len(colisoes), "LUZES", len(luzes), "JANELAS", len(janelas), "CHAMAS", len(chamas))


main()

import subprocess
subprocess.run([shutil.which("python3") or sys.executable, "-I", os.path.join(os.path.dirname(os.path.abspath(__file__)), "otimizar_gltf.py"),
                os.path.join(SAIDA, "guilda.gltf")])
