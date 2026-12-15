# Soulgate Aventura — monta a VILA DE ARINAR "no morro" com o kit medieval (Quaternius, CC0) no Blender.
# O traçado (relevo, ruas, platôs, muros, escadas) vem de arinar_plano.py.
# Uso:  python3 -I ferramentas/aventura/vila_arinar.py      (faz TUDO de Arinar de uma vez)
# Saída: aventura/modelos/arinar/arinar.gltf (+ .bin + tex/), aventura/dados/arinar.json (colisões, portas, luzes...),
#        as saídas do plano (alturas, malha do chão, arinar_plano.json), a máscara do chão e o mapa.

import sys, os, json, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit
import arinar_plano as AP
import bpy, bmesh
from mathutils import Vector

RAIZ = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SAIDA = os.path.join(RAIZ, "aventura", "modelos", "arinar")
DADOS = os.path.join(RAIZ, "aventura", "dados")
R = random.Random(42)

TELHADOS = {4: [4, 6, 8], 6: [4, 6, 8, 10, 12, 14], 8: [8, 10, 12, 14]}

colisoes = []      # caixas: [cx, cy, cz, sx, sy, sz, giro]
info = {"portas": [], "casas": [], "torres": [], "chamines": [], "barracas": [], "luzes": []}
PL = None          # o plano (arinar_plano.Plano)


def rot(x, z, giro):
    t = math.radians(giro)
    return (x * math.cos(t) + z * math.sin(t), -x * math.sin(t) + z * math.cos(t))


def giro_de(tx, tz):
    """giro que leva o x local para a direção (tx, tz)"""
    return math.degrees(math.atan2(-tz, tx))


_escuro = []


def material_escuro():
    if not _escuro:
        m = bpy.data.materials.new("MI_Escuro")
        m.use_nodes = True
        bsdf = m.node_tree.nodes.get("Principled BSDF")
        bsdf.inputs["Base Color"].default_value = (0.02, 0.018, 0.016, 1)
        bsdf.inputs["Roughness"].default_value = 1.0
        _escuro.append(m)
    return _escuro[0]


class Bloco:
    """Uma construção montada em coordenadas locais (cumeeira do telhado ao longo do z local)."""

    def __init__(self, cx, cz, giro, y0=0.0):
        self.cx, self.cz, self.giro, self.y0 = cx, cz, giro, y0
        self.objs = []
        self.estilo = None      # paleta de cores da casa (o jogo pinta; ver ESTILOS no arinar.gd)

    def por(self, nome, x, y, z, g=0.0, escala=(1, 1, 1)):
        wx, wz = rot(x, z, self.giro)
        o = kit.por(nome, self.cx + wx, self.y0 + y, self.cz + wz, self.giro + g, escala)
        self.objs.append(o)
        return o

    def fundo(self, x, y, z, g, larg, h0, h1, prof=0.16):
        """placa escura atrás de uma abertura (porta/janela): pelas frestas não se vê o oco da casa"""
        cos_ = []
        for lx, ly in ((-larg / 2, h0), (larg / 2, h0), (larg / 2, h1), (-larg / 2, h1)):
            px, pz = rot(lx, -prof, g)
            wx, wz = rot(x + px, z + pz, self.giro)
            cos_.append(kit.gb(self.cx + wx, self.y0 + y + ly, self.cz + wz))
        me = bpy.data.meshes.new("fundo")
        me.from_pydata(cos_, [], [(0, 1, 2, 3)])
        nx, nz = rot(*rot(0, 1, g), self.giro)
        n = kit.gb(nx, 0, nz)
        me.update()
        if me.polygons[0].normal.dot(n) < 0:
            me.flip_normals()
        me.materials.append(material_escuro())
        o = bpy.data.objects.new("fundo", me)
        bpy.context.scene.collection.objects.link(o)
        self.objs.append(o)
        return o

    def caixa(self, x, y, z, sx, sy, sz):
        wx, wz = rot(x, z, self.giro)
        colisoes.append([round(self.cx + wx, 3), round(self.y0 + y, 3), round(self.cz + wz, 3),
                         sx, sy, sz, self.giro])

    def mundo(self, x, z):
        wx, wz = rot(x, z, self.giro)
        return self.cx + wx, self.cz + wz


# ------------------------------------------------------------------ geometria feita aqui (muros, ponte, pás)
class Geo:
    """Junta quads por material, em coordenadas do Godot, e vira um objeto do Blender."""

    def __init__(self):
        self.por_mat = {}

    def quad(self, mat, pts, uvs, normal):
        pts = [Vector(p) for p in pts]
        n = (pts[1] - pts[0]).cross(pts[2] - pts[0])
        if n.dot(Vector(normal)) < 0:
            pts = pts[::-1]
            uvs = uvs[::-1]
        lst = self.por_mat.setdefault(mat, [])
        lst.append((pts, uvs))

    def caixa(self, mat, centro, tam, giro, uvfun, faces=("frente", "tras", "cima", "baixo", "esq", "dir")):
        """caixa girada (giro em volta do y). uvfun(ponto_mundo, normal) -> (u, v)"""
        cx, cy, cz = centro
        hx, hy, hz = tam[0] / 2, tam[1] / 2, tam[2] / 2
        def P(x, y, z):
            wx, wz = rot(x, z, giro)
            return (cx + wx, cy + y, cz + wz)
        def N(x, y, z):
            wx, wz = rot(x, z, giro)
            return (wx, y, wz)
        lados = {
            "frente": ([(-hx, -hy, hz), (hx, -hy, hz), (hx, hy, hz), (-hx, hy, hz)], (0, 0, 1)),
            "tras": ([(hx, -hy, -hz), (-hx, -hy, -hz), (-hx, hy, -hz), (hx, hy, -hz)], (0, 0, -1)),
            "cima": ([(-hx, hy, hz), (hx, hy, hz), (hx, hy, -hz), (-hx, hy, -hz)], (0, 1, 0)),
            "baixo": ([(-hx, -hy, -hz), (hx, -hy, -hz), (hx, -hy, hz), (-hx, -hy, hz)], (0, -1, 0)),
            "esq": ([(-hx, -hy, -hz), (-hx, -hy, hz), (-hx, hy, hz), (-hx, hy, -hz)], (-1, 0, 0)),
            "dir": ([(hx, -hy, hz), (hx, -hy, -hz), (hx, hy, -hz), (hx, hy, hz)], (1, 0, 0)),
        }
        for f in faces:
            cs, nl = lados[f]
            pts = [P(*c) for c in cs]
            n = N(*nl)
            self.quad(mat, pts, [uvfun(p, n) for p in pts], n)

    def objeto(self, nome):
        if not self.por_mat:
            return None
        bm = bmesh.new()
        uvl = bm.loops.layers.uv.new("UVMap")
        mats = []
        for mat, quads in self.por_mat.items():
            mi = len(mats)
            mats.append(mat)
            for pts, uvs in quads:
                vs = [bm.verts.new(kit.gb(p.x, p.y, p.z)) for p in pts]
                try:
                    f = bm.faces.new(vs)
                except ValueError:
                    continue
                f.material_index = mi
                for lp, uv in zip(f.loops, uvs):
                    lp[uvl].uv = uv
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.001)
        me = bpy.data.meshes.new(nome)
        bm.to_mesh(me)
        bm.free()
        for m in mats:
            me.materials.append(bpy.data.materials[m])
        o = bpy.data.objects.new(nome, me)
        bpy.context.scene.collection.objects.link(o)
        return o


def uv_tijolo(p, n):
    """MI_UnevenBrick: 0,5 u/m na horizontal, 0,473 v/m na vertical (como na peça do kit)"""
    p = Vector(p)
    if abs(n[1]) > 0.7:
        return (p.x * 0.5, p.z * 0.5)
    t = Vector((-n[2], 0, n[0]))
    return ((p.x * t.x + p.z * t.z) * 0.5, p.y * 0.473)


def uv_borda(p, n):
    """MI_RockTrim: faixa de pedra lisa (v 0,41..0,66) — bom para capas de muro e degraus"""
    p = Vector(p)
    if abs(n[1]) > 0.7:
        return ((p.x + p.z) * 0.255, 0.41 + (p.x * 0.7 - p.z * 0.7) % 0.25)
    t = Vector((-n[2], 0, n[0]))
    return ((p.x * t.x + p.z * t.z) * 0.255, 0.41 + min(0.25, max(0.0, (p.y % 1.0) * 0.25)))


def uv_madeira(p, n):
    """MI_WoodTrim: faixa de tábua (v 0,45..0,69)"""
    p = Vector(p)
    return ((p.x + p.z * 0.7 + p.y * 0.3) * 0.5, 0.45 + ((p.y * 0.9 + p.x * 0.13) % 0.24))


# ------------------------------------------------------------------ paredes e casas (kit)
PEDRA = {"reto": "Wall_UnevenBrick_Straight", "jan_r": "Wall_UnevenBrick_Window_Wide_Round",
         "jan_f": "Wall_UnevenBrick_Window_Wide_Flat", "jan_fina": "Wall_UnevenBrick_Window_Thin_Round",
         "porta": "Wall_UnevenBrick_Door_Round", "porta_f": "Wall_UnevenBrick_Door_Flat"}
REBOCO = {"reto": "Wall_Plaster_Straight", "jan_r": "Wall_Plaster_Window_Wide_Round",
          "jan_f": "Wall_Plaster_Window_Wide_Flat", "jan_fina": "Wall_Plaster_Window_Thin_Round",
          "porta": "Wall_Plaster_Door_Round", "porta_f": "Wall_Plaster_Door_Flat",
          "grade": "Wall_Plaster_WoodGrid", "base": "Wall_Plaster_Straight_Base"}
JANELA = {"jan_r": "Window_Wide_Round1", "jan_f": "Window_Wide_Flat1", "jan_fina": "Window_Thin_Round1"}
VENEZ_F = {"jan_r": "WindowShutters_Wide_Round_Closed", "jan_f": "WindowShutters_Wide_Flat_Closed",
           "jan_fina": "WindowShutters_Thin_Round_Closed"}


FUNDO_JANELA = {"jan_r": (1.5, 0.95, 2.85), "jan_f": (1.7, 0.9, 2.6), "jan_fina": (0.95, 0.95, 2.75)}


def parede(b, estilo, tipo, x, y, z, g):
    nome = estilo.get(tipo, estilo["reto"])
    b.por(nome, x, y, z, g)
    if tipo in JANELA:
        b.por(JANELA[tipo], x, y, z, g)
        larg, h0, h1 = FUNDO_JANELA[tipo]
        b.fundo(x, y, z, g, larg, h0, h1)
        if 0.45 <= R.random() < 0.55:
            b.por(VENEZ_F[tipo], x, y, z, g)


def casa(cx, cz, W, D, giro, y0, andares=2, terreo="pedra", chamine=True, sacada=False, trepadeira=True,
         nome="casa", lampiao=True, porao=0.0):
    """W = vão (largura, x local), D = comprimento (z local, ao longo da cumeeira); porta no +z local.
    porao: quanto a parede de pedra desce abaixo do chão (casa na beira do platô)."""
    b = Bloco(cx, cz, giro, y0)
    for f in range(andares):
        y = f * 3.0
        est = PEDRA if (f == 0 and terreo == "pedra") else REBOCO
        for lado, n, pos in (("+z", W // 2, lambda i: (-W / 2 + 1 + i * 2, D / 2, 0)),
                             ("-z", W // 2, lambda i: (W / 2 - 1 - i * 2, -D / 2, 180)),
                             ("+x", D // 2, lambda i: (W / 2, D / 2 - 1 - i * 2, 90)),
                             ("-x", D // 2, lambda i: (-W / 2, -D / 2 + 1 + i * 2, -90))):
            meio = n // 2
            for i in range(n):
                x, z, g = pos(i)
                if f == 0 and lado == "+z" and i == meio:
                    parede(b, est, "porta", x, y, z, g)
                    # a folha da porta do kit (1,07 m) é mais estreita que o vão (1,3 m): estica e põe um pouco para dentro
                    hx, hz = rot(-0.6, -0.07, g)
                    b.por("Door_1_Round", x + hx, y, z + hz, g, (1.2, 1, 1.06))
                    b.fundo(x, y, z, g, 1.5, 0.0, 2.65, 0.2)
                    wx, wz = rot(x, z, giro)
                    fx, fz = AP.frente(giro)
                    info["portas"].append({"casa": nome, "x": round(cx + wx + fx, 2), "z": round(cz + wz + fz, 2),
                                           "y": round(y0, 3), "nx": round(fx, 4), "nz": round(fz, 4)})
                    if lampiao:
                        lx, lz = rot(1.25, 0, g)
                        b.por("Lantern_Wall", x + lx, y + 1.6, z + lz, g)
                        px, pz = rot(*rot(1.25, 0.6, g), giro)
                        info["luzes"].append([round(cx + wx + px, 2), round(y0 + y + 2.3, 2), round(cz + wz + pz, 2)])
                    continue
                r = R.random()
                if f == 0:
                    tipo = "reto" if r < 0.35 else ("jan_f" if r < 0.6 else ("jan_fina" if r < 0.8 else "jan_r"))
                else:
                    tipo = "jan_r" if r < 0.35 else ("jan_f" if r < 0.55 else ("grade" if r < 0.75 else ("jan_fina" if r < 0.9 else "reto")))
                parede(b, est, tipo, x, y, z, g)
                if f > 0 and sacada and lado in ("+x", "-x") and i in (meio - 1, meio) and n >= 4:
                    b.por("Balcony_Simple_Straight", x, y, z, g)
                if trepadeira and f == andares - 1 and R.random() < 0.18:
                    b.por(R.choice(["Prop_Vine1", "Prop_Vine2", "Prop_Vine4", "Prop_Vine5"]), x + R.uniform(-0.5, 0.5), y + 3.0, z, g)
                if f == 0 and porao > 0.2:
                    # alicerce de pedra até o chão de baixo (casa na beira do platô)
                    b.por("Wall_UnevenBrick_Straight", x, -porao, z, g, (1, 1, porao / 3.12))
        for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            b.por("Corner_Exterior_Wood", sx * W / 2, y, sz * D / 2, 0)
    topo = andares * 3.0
    comp = min(TELHADOS[W], key=lambda c: abs(c - D))
    b.por("Roof_RoundTiles_%dx%d" % (W, comp), 0, topo, 0, 0, (1, D / comp, 1))
    b.por("Roof_Front_Brick%d" % W, 0, topo, D / 2, 0)
    b.por("Roof_Front_Brick%d" % W, 0, topo, -D / 2, 180)
    if chamine:
        chx, chz = R.choice([-1, 1]) * W * 0.2, R.uniform(-D / 4, D / 4)
        b.por(R.choice(["Prop_Chimney", "Prop_Chimney2"]), chx, topo + W * 0.25, chz)
        wx, wz = rot(chx, chz, giro)
        info["chamines"].append([round(cx + wx, 2), round(y0 + topo + W * 0.25 + 3.1, 2), round(cz + wz, 2)])
    b.caixa(0, topo / 2, 0, W + 0.1, topo, D + 0.1)
    info["casas"].append([round(cx, 3), round(cz, 3), W, D, giro, round(y0 + topo, 3), {4: 3.7, 6: 4.9, 8: 6.0}[W], round(y0, 3)])
    b.caixa(0, topo + 1.2, 0, W + 0.9, 2.4, D + 0.9)
    return b


def torre(cx, cz, y0, andares=4, giro=0.0, base_extra=0.0):
    b = Bloco(cx, cz, giro, y0)
    for f in range(andares):
        y = f * 3.0
        est = PEDRA if f < 2 else REBOCO
        for lado, (x, z, g) in enumerate(((-1, 2, 0), (1, 2, 0), (1, -2, 180), (-1, -2, 180),
                                         (2, 1, 90), (2, -1, 90), (-2, -1, -90), (-2, 1, -90))):
            parede(b, est, "jan_fina" if (f > 0 and lado % 2 == 0) else "reto", x, y, z, g)
            if f == 0 and base_extra > 0.2:
                b.por("Wall_UnevenBrick_Straight", x, -base_extra, z, g, (1, 1, base_extra / 3.12))
        for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            b.por("Corner_Exterior_Wood", sx * 2, y, sz * 2, 0)
    b.por("Roof_Tower_RoundTiles", 0, andares * 3.0, 0)
    info["torres"].append([round(cx, 3), round(cz, 3), round(y0 + andares * 3.0, 3)])
    b.caixa(0, andares * 1.5 - base_extra / 2, 0, 4.2, andares * 3.0 + base_extra, 4.2)
    return b


construcoes = []
extras = []          # objetos soltos (pás do moinho)


# cada casa tem uma paleta (telhado, reboco, madeira, pedra, portas/janelas) — as cores ficam no arinar.gd
ESTILOS = ["terracota", "ardosia", "ocre", "carvao", "salmao", "musgo", "vinho", "celeste", "creme", "azul_noite"]
ESTILO_FIXO = {"guilda": "guilda", "emporio": "vinho", "ferraria": "carvao", "padaria": "ocre"}
DETALHE = ("Door_", "WindowShutters", "Window_Wide", "Window_Thin", "Balcony")


def casas():
    k_estilo = 0
    for c in PL.casas:
        n_portas = len(info["portas"])
        x, z, W, D, g, y = c["x"], c["z"], c["W"], c["D"], c["giro"], c["y"]
        # quanto o chão em volta da casa fica abaixo do platô (alicerce aparente)
        nome = c["id"]
        if c["tipo"] == "guilda":
            b = casa(x, z, W, D, g, y, andares=3, terreo="pedra", sacada=True, nome=nome)
            construcoes.append(b)
            tx, tz = b.mundo(W / 2 + 2.2, -D / 4)
            construcoes.append(torre(tx, tz, y, 4, g))
            # estandartes nos lados da porta
            for sx in (-1.9, 1.9):
                b.por("Banner_1", sx, 0, D / 2 + 0.6, 0)
        elif c["tipo"] == "moinho":
            construcoes.append(torre(x, z, y, 3, g))
            moinho(x, z, y, g)
        elif c["tipo"] in ("emporio", "ferraria"):
            b = casa(x, z, W, D, g, y, andares=c["andares"], terreo="pedra", nome=nome)
            construcoes.append(b)
            if c["tipo"] == "ferraria":
                b.por("Anvil_Log", W / 2 + 1.0, 0, D / 2 + 1.3, 30)
                b.por("Workbench", -W / 2 - 0.2, 0, D / 2 + 1.0, 90)
                b.por("WeaponStand", W / 2 + 0.9, 0, D / 2 - 1.0, -90)
                b.caixa(W / 2 + 1.0, 0.45, D / 2 + 1.3, 1.2, 0.9, 0.8)
            else:
                b.por("Barrel_Apples", W / 2 - 0.6, 0, D / 2 + 1.0, 0)
                b.por("FarmCrate_Apple", -W / 2 + 0.8, 0, D / 2 + 1.1, 10)
        else:
            b = casa(x, z, W, D, g, y, andares=c["andares"], terreo=R.choice(["pedra", "pedra", "reboco"]),
                     sacada=(c["tipo"] == "grande" or R.random() < 0.3), nome=nome, lampiao=R.random() < 0.6)
            construcoes.append(b)
            if R.random() < 0.6:
                b.por(R.choice(["Barrel", "Prop_Crate", "Barrel_Apples"]), W / 2 + 0.5, 0, D / 2 + 0.6, R.uniform(0, 360))
        for pt in info["portas"][n_portas:]:
            if "acesso" in c:
                pt["acesso"] = c["acesso"]
        # paleta: as casas comuns vão alternando (vizinhas ficam diferentes)
        est = ESTILO_FIXO.get(nome) or ESTILO_FIXO.get(c["tipo"])
        if est is None and c["tipo"] != "moinho":
            est = ESTILOS[(k_estilo * 3) % len(ESTILOS)]
            k_estilo += 1
        if c["tipo"] == "moinho":
            est = "moinho"
        for b2 in construcoes:
            if b2.estilo is None:
                b2.estilo = est


# ------------------------------------------------------------------ moinho (pás separadas, o jogo gira)
def moinho(x, z, y, g):
    fx, fz = AP.frente(g)
    hub = (x + fx * 3.0, y + 8.9, z + fz * 3.0)
    geo = Geo()
    # coordenadas locais das pás: plano xy, eixo +z = para fora da torre
    def caixa_local(cx, cy, w, h, ang, prof=0.12):
        c, s = math.cos(ang), math.sin(ang)
        # gira (cx, cy) e o retângulo em volta do eixo z
        px, py = cx * c - cy * s, cx * s + cy * c
        pts = []
        for dx, dy in ((-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2)):
            pts.append((px + dx * c - dy * s, py + dx * s + dy * c))
        for zz, nz in ((prof / 2, 1), (-prof / 2, -1)):
            geo.quad("MI_WoodTrim", [(p[0], p[1], zz) for p in pts], [uv_madeira((p[0], p[1], 0), (0, 0, 1)) for p in pts], (0, 0, nz))
        for k in range(4):
            a, b2 = pts[k], pts[(k + 1) % 4]
            mx, my = (a[0] + b2[0]) / 2 - px, (a[1] + b2[1]) / 2 - py
            geo.quad("MI_WoodTrim", [(a[0], a[1], -prof / 2), (b2[0], b2[1], -prof / 2), (b2[0], b2[1], prof / 2), (a[0], a[1], prof / 2)],
                     [uv_madeira((a[0], a[1], 0), (0, 0, 1)), uv_madeira((b2[0], b2[1], 0), (0, 0, 1)),
                      uv_madeira((b2[0], b2[1], 0.3), (0, 0, 1)), uv_madeira((a[0], a[1], 0.3), (0, 0, 1))], (mx, my, 0))
    for k in range(4):
        ang = k * math.pi / 2 + 0.3
        caixa_local(3.1, 0, 6.2, 0.22, ang, 0.2)                  # vara
        for r in range(9):
            caixa_local(1.4 + r * 0.6, 0.75, 0.07, 1.5, ang)     # travessas
        caixa_local(3.8, 1.5, 4.9, 0.08, ang)                     # trilho de fora
        caixa_local(3.8, 0.02, 4.9, 0.08, ang)
    caixa_local(0, 0, 0.7, 0.7, 0.785, 0.5)                       # cubo
    o = geo.objeto("moinho_pas")
    # a malha foi escrita em coordenadas locais (godot): vira o objeto no lugar do cubo
    o.location = kit.gb(*hub)
    o.rotation_euler = (0, 0, math.radians(g))
    extras.append(o)
    # eixo
    b = Bloco(x, z, g, y)
    geo2 = Geo()
    geo2.caixa("MI_WoodTrim", (hub[0] - fx * 0.6, hub[1], hub[2] - fz * 0.6), (0.3, 0.3, 1.4), g, uv_madeira)
    o2 = geo2.objeto("moinho_eixo")
    b.objs.append(o2)
    construcoes.append(b)
    info["moinho"] = {"no": "moinho_pas", "x": round(hub[0], 3), "y": round(hub[1], 3), "z": round(hub[2], 3)}
    # sacos e caixotes em volta
    b2 = Bloco(x, z, g, y)
    b2.por("Bag", 2.8, 0, 1.0, 20)
    b2.por("Bag", 3.1, 0, 0.2, 80)
    b2.por("FarmCrate_Carrot", -2.9, 0, 1.2, 0)
    b2.por("Prop_Wagon", 4.5, 0, -2.0, 15)
    b2.caixa(4.5, 0.8, -2.0, 2.0, 1.6, 3.2)
    construcoes.append(b2)


# ------------------------------------------------------------------ muros de arrimo, muretas e cercas
def muros():
    grupos = {}
    for m in PL.muros:
        x0, z0, x1, z1, nx, nz = m["x0"], m["z0"], m["x1"], m["z1"], m["nx"], m["nz"]
        topo, base = m["topo"], m["base"]
        tx, tz = x1 - x0, z1 - z0
        L = math.hypot(tx, tz)
        k = (int(((x0 + x1) / 2 + 200) // 48), int(((z0 + z1) / 2 + 200) // 48))
        geo = grupos.setdefault(k, Geo())
        F0 = Vector((x0 + nx * 0.03, 0, z0 + nz * 0.03))
        F1 = Vector((x1 + nx * 0.03, 0, z1 + nz * 0.03))
        fino = m["alto"] == "escada"
        prof = 0.3 if fino else 1.0
        B0 = Vector((x0 - nx * prof, 0, z0 - nz * prof))
        B1 = Vector((x1 - nx * prof, 0, z1 - nz * prof))
        def v(p, y):
            return (p.x, y, p.z)
        n = (nx, 0, nz)
        geo.quad("MI_UnevenBrick", [v(F0, base), v(F1, base), v(F1, topo), v(F0, topo)],
                 [uv_tijolo(v(F0, base), n), uv_tijolo(v(F1, base), n), uv_tijolo(v(F1, topo), n), uv_tijolo(v(F0, topo), n)], n)
        for (Fa, Ba, sg) in ((F0, B0, -1), (F1, B1, 1)):
            ns = (tx / L * sg, 0, tz / L * sg)
            geo.quad("MI_UnevenBrick", [v(Fa, base), v(Ba, base), v(Ba, topo), v(Fa, topo)],
                     [uv_tijolo(v(Fa, base), ns), uv_tijolo(v(Ba, base), ns), uv_tijolo(v(Ba, topo), ns), uv_tijolo(v(Fa, topo), ns)], ns)
        # capa de pedra lisa em cima
        g = giro_de(tx, tz)
        meio = Vector(((x0 + x1) / 2, 0, (z0 + z1) / 2))
        capa = 0.42 if fino else 1.12
        c = meio + Vector((nx, 0, nz)) * (0.1 - capa / 2)
        geo.caixa("MI_RockTrim", (c.x, topo + 0.07, c.z), (L + 0.04, 0.14, capa), g, uv_borda, ("frente", "tras", "cima", "esq", "dir"))
        cc = meio - Vector((nx, 0, nz)) * (prof / 2 - 0.05)
        colisoes.append([round(cc.x, 3), round((topo + base) / 2 + 0.07, 3), round(cc.z, 3), round(L, 3), round(topo - base + 0.14, 3), prof, round(g, 2)])
        altura = topo - m["baixo"]
        if m["alto"] in ("praca", "largo"):
            # mureta de pedra na beira da praça
            c2 = meio - Vector((nx, 0, nz)) * 0.25
            geo.caixa("MI_UnevenBrick", (c2.x, topo + 0.14 + 0.32, c2.z), (L + 0.02, 0.64, 0.34), g, uv_tijolo, ("frente", "tras", "esq", "dir"))
            geo.caixa("MI_RockTrim", (c2.x, topo + 0.14 + 0.64 + 0.06, c2.z), (L + 0.06, 0.12, 0.46), g, uv_borda, ("frente", "tras", "cima", "esq", "dir"))
            colisoes.append([round(c2.x, 3), round(topo + 0.5, 3), round(c2.z, 3), round(L, 3), 0.9, 0.4, round(g, 2)])
        elif altura > 1.3 and m["alto"] != "escada":
            # cerca de madeira na beira do barranco
            c2 = meio - Vector((nx, 0, nz)) * 0.32
            cerca.append((c2.x, topo + 0.14, c2.z, g, L))
            colisoes.append([round(c2.x, 3), round(topo + 0.6, 3), round(c2.z, 3), round(L, 3), 0.95, 0.16, round(g, 2)])
    for k, geo in grupos.items():
        o = geo.objeto("muros_%d_%d" % k)
        if o:
            b = Bloco(0, 0, 0)
            b.objs.append(o)
            construcoes.append(b)


cerca = []


def cercas():
    grupos = {}
    for (x, y, z, g, L) in cerca:
        k = (int((x + 200) // 48), int((z + 200) // 48))
        b = grupos.setdefault(k, Bloco(0, 0, 0))
        b.por("Prop_WoodenFence_Single", x, y, z, g, (L / 2.06, 1, 1))
    construcoes.extend(grupos.values())


def escadas():
    b = Bloco(0, 0, 0)
    # escadaria de pedra (rua de degraus): da praça até o largo da guilda
    for r in PL.ruas:
        if r["tipo"] != "escadaria":
            continue
        A, B = r["pts"][0], r["pts"][-1]
        if A[2] > B[2]:
            A, B = B, A
        tx, tz = B[0] - A[0], B[1] - A[1]
        L = math.hypot(tx, tz)
        ax, az = tx / L, tz / L
        dh = B[2] - A[2]
        n = max(1, int(round(dh)))
        run, rise = L / n, dh / n
        g = math.degrees(math.atan2(-ax, -az))
        info.setdefault("rampas", []).append([round(A[0], 3), round(A[2], 3), round(A[1], 3), round(B[0], 3), round(B[2], 3), round(B[1], 3), r["larg"]])
        colunas = 2
        larg = r["larg"] / colunas
        for k in range(n):
            for c in range(colunas):
                off = (c + 0.5) * larg - r["larg"] / 2
                px = A[0] + ax * (k + 0.5) * run + (-az) * off
                pz = A[1] + az * (k + 0.5) * run + ax * off
                b.por("Stairs_Exterior_Straight", px, A[2] + k * rise, pz, g, (larg / 2.0, run / 2.0, rise / 1.0))
    for e in PL.escadas:
        if e.get("tipo") != "escada":
            continue
        dh = e["y1"] - e["y0"]
        n = max(1, int(round(abs(dh))))
        L = e["L"]
        if dh > 0:      # sobe para fora
            lx, lz, ax, az, ylow = e["x0"], e["z0"], e["fx"], e["fz"], e["y0"]
        else:           # sobe para dentro (o platô é o alto)
            lx, lz = e["x0"] + e["fx"] * L, e["z0"] + e["fz"] * L
            ax, az, ylow = -e["fx"], -e["fz"], e["y1"]
        g = math.degrees(math.atan2(-ax, -az))
        info.setdefault("rampas", []).append([round(lx, 3), round(ylow, 3), round(lz, 3), round(lx + ax * L, 3), round(ylow + abs(dh), 3),
                                              round(lz + az * L, 3), round(e["meia"] * 2, 3)])
        run, rise = L / n, abs(dh) / n
        for k in range(n):
            px, pz = lx + ax * (k + 0.5) * run, lz + az * (k + 0.5) * run
            b.por("Stairs_Exterior_Straight", px, ylow + k * rise, pz, g, (e["meia"] / 1.0, run / 2.0, rise / 1.0))
    construcoes.append(b)


# ------------------------------------------------------------------ pontes de pedra
def pontes():
    for r in PL.ruas:
        if not r["ponte"]:
            continue
        a, b = r["ponte"]
        A, B = r["pts"][a], r["pts"][b]
        y = (A[2] + B[2]) / 2
        tx, tz = B[0] - A[0], B[1] - A[1]
        L0 = math.hypot(tx, tz)
        tx, tz = tx / L0, tz / L0
        ext = 2.5
        L = L0 + ext * 2
        sx, sz = A[0] - tx * ext, A[1] - tz * ext
        W = r["larg"] + 1.0
        wx, wz = -tz, tx          # para o lado
        geo = Geo()
        vaos = max(2, int(round(L / 11.0)))
        pilar = 1.8
        fundo = AP.AGUA - 3.0
        def debaixo(u):
            # embaixo do tabuleiro: arcos entre os pilares; nas pontas, desce até o barranco
            if u < ext + 0.5 or u > L - ext - 0.5:
                return fundo
            vao = (L - 2 * ext) / vaos
            uu = u - ext
            k = min(vaos - 1, int(uu / vao))
            c = (k + 0.5) * vao
            meia = (vao - pilar) / 2
            d = abs(uu - c)
            if d >= meia:
                return fundo
            return AP.AGUA + 0.2 + (y - 0.9 - AP.AGUA - 0.2) * math.sqrt(max(0.0, 1 - (d / meia) ** 2))
        us = [i * 0.5 for i in range(int(L / 0.5) + 1)]
        if us[-1] < L:
            us.append(L)
        def P(u, w, yy):
            return (sx + tx * u + wx * w, yy, sz + tz * u + wz * w)
        for u0, u1 in zip(us[:-1], us[1:]):
            d0, d1 = debaixo(u0), debaixo(u1)
            for sg in (-1, 1):
                w = sg * W / 2
                n = (wx * sg, 0, wz * sg)
                pts = [P(u0, w, d0), P(u1, w, d1), P(u1, w, y + 0.9), P(u0, w, y + 0.9)]
                geo.quad("MI_UnevenBrick", pts, [uv_tijolo(p, n) for p in pts], n)
                # parapeito: lado de dentro
                wi = sg * (W / 2 - 0.4)
                ni = (-wx * sg, 0, -wz * sg)
                pts = [P(u0, wi, y), P(u1, wi, y), P(u1, wi, y + 0.9), P(u0, wi, y + 0.9)]
                geo.quad("MI_UnevenBrick", pts, [uv_tijolo(p, ni) for p in pts], ni)
                # capa do parapeito
                pts = [P(u0, w + sg * 0.06, y + 1.02), P(u1, w + sg * 0.06, y + 1.02), P(u1, wi - sg * 0.06, y + 1.02), P(u0, wi - sg * 0.06, y + 1.02)]
                geo.quad("MI_RockTrim", pts, [uv_borda(p, (0, 1, 0)) for p in pts], (0, 1, 0))
                for wa, wb, nn in ((w + sg * 0.06, wi - sg * 0.06, None),):
                    for ww, nsg in ((wa, sg), (wb, -sg)):
                        pts = [P(u0, ww, y + 0.9), P(u1, ww, y + 0.9), P(u1, ww, y + 1.02), P(u0, ww, y + 1.02)]
                        geo.quad("MI_RockTrim", pts, [uv_borda(p, (wx * nsg, 0, wz * nsg)) for p in pts], (wx * nsg, 0, wz * nsg))
            # chão da ponte
            pts = [P(u0, -W / 2 + 0.4, y), P(u1, -W / 2 + 0.4, y), P(u1, W / 2 - 0.4, y), P(u0, W / 2 - 0.4, y)]
            geo.quad("MI_UnevenBrick", pts, [uv_tijolo(p, (0, 1, 0)) for p in pts], (0, 1, 0))
            # embaixo (arco)
            pts = [P(u0, -W / 2, d0), P(u1, -W / 2, d1), P(u1, W / 2, d1), P(u0, W / 2, d0)]
            geo.quad("MI_UnevenBrick", pts, [uv_tijolo(p, (0, -1, 0)) for p in pts], (0, -1, 0))
        o = geo.objeto("ponte_" + r["nome"])
        bl = Bloco(0, 0, 0)
        bl.objs.append(o)
        construcoes.append(bl)
        g = giro_de(tx, tz)
        mx, mz = sx + tx * L / 2, sz + tz * L / 2
        colisoes.append([round(mx, 3), round(y - 0.4, 3), round(mz, 3), round(L, 3), 0.8, round(W, 3), round(g, 2)])
        for sg in (-1, 1):
            colisoes.append([round(mx + wx * sg * (W / 2 - 0.2), 3), round(y + 0.5, 3), round(mz + wz * sg * (W / 2 - 0.2), 3),
                             round(L, 3), 1.0, 0.4, round(g, 2)])
        # lampiões nas pontas
        for u in (1.0, L - 1.0):
            for sg in (-1, 1):
                if (u < 2 and sg < 0) or (u > 2 and sg > 0):
                    px, pz = sx + tx * u + wx * sg * (W / 2 - 0.2), sz + tz * u + wz * sg * (W / 2 - 0.2)
                    poste(px, y + 1.02, pz, g + (90 if sg > 0 else -90))
        info.setdefault("pontes", []).append([round(mx, 3), round(mz, 3), round(y, 3), round(L, 3), round(W, 3), round(g, 2)])


# ------------------------------------------------------------------ postes de luz
postes = Bloco(0, 0, 0)


def poste(x, y, z, g, alto=2.6):
    """poste de madeira com lampião pendurado num braço; g = para onde o braço aponta (giro do x local)"""
    geo = Geo()
    geo.caixa("MI_WoodTrim", (x, y + alto / 2, z), (0.16, alto, 0.16), g, uv_madeira)
    bx, bz = rot(0.4, 0, g)
    geo.caixa("MI_WoodTrim", (x + bx, y + alto - 0.1, z + bz), (0.85, 0.1, 0.1), g, uv_madeira)
    geo.caixa("MI_RockTrim", (x, y + 0.15, z), (0.34, 0.3, 0.34), g, uv_borda)
    o = geo.objeto("poste")
    postes.objs.append(o)
    lx, lz = rot(0.72, 0, g)
    postes.objs.append(kit.por("Lantern_Wall", x + lx, y + alto - 1.05, z + lz, g - 90))
    info["luzes"].append([round(x + lx, 2), round(y + alto - 0.5, 2), round(z + lz, 2)])
    colisoes.append([round(x, 3), round(y + alto / 2, 3), round(z, 3), 0.25, alto, 0.25, 0])


def postes_ruas():
    for r in PL.ruas:
        if r["nome"] not in ("principal", "ribeira", "leste", "oeste"):
            continue
        pts = r["pts"]
        L = 0.0
        prox = 10.0
        lado = 1
        for i in range(1, len(pts)):
            a, b = pts[i - 1], pts[i]
            L += math.hypot(b[0] - a[0], b[1] - a[1])
            if r["ponte"] and r["ponte"][0] - 6 <= i <= r["ponte"][1] + 6:
                continue
            if L < prox:
                continue
            # só perto da vila
            if math.hypot(b[0] - 62, b[1] - 80) > 80:
                prox = L + 14
                continue
            tx, tz = b[0] - a[0], b[1] - a[1]
            l = math.hypot(tx, tz)
            tx, tz = tx / l, tz / l
            wx, wz = -tz * lado, tx * lado
            px, pz = b[0] + wx * (r["larg"] / 2 + 0.5), b[1] + wz * (r["larg"] / 2 + 0.5)
            if PL._na_escada(px, pz, 1.0) or longe_de_tudo(px, pz) < 2.0:
                prox = L + 3
                continue
            poste(px, PL.altura(px, pz), pz, giro_de(-wx, -wz))
            prox = L + 17
            lado = -lado


def longe_de_tudo(x, z):
    """distância até a construção mais perto"""
    d = 1e9
    for c in PL.casas:
        d = min(d, math.hypot(x - c["x"], z - c["z"]) - max(c["W"], c["D"]) / 2 - 0.5)
    for m in PL.muros:
        mx, mz = (m["x0"] + m["x1"]) / 2, (m["z0"] + m["z1"]) / 2
        d = min(d, math.hypot(x - mx, z - mz) - 1.0)
    return d


# ------------------------------------------------------------------ praça: fonte, barracas, bancos
def fonte(cx, cz, y0):
    """Fonte octogonal de pedra (feita aqui, com a textura de pedra do kit)."""
    mat = bpy.data.materials.get("MI_RockTrim")
    objs = []
    def anel(r_out, r_in, ya, yb, nome):
        ya += y0
        yb += y0
        bm = bmesh.new()
        n = 8
        def pt(r, a, y):
            return bm.verts.new(kit.gb(cx + r * math.cos(a), y, cz + r * math.sin(a)))
        for k in range(n):
            a0 = (k + 0.5) * 2 * math.pi / n
            a1 = (k + 1.5) * 2 * math.pi / n
            vs = {}
            for nome_v, r, y in (("ob", r_out, ya), ("ot", r_out, yb), ("it", r_in, yb), ("ib", r_in, ya)):
                vs[nome_v] = (pt(r, a0, y), pt(r, a1, y))
            bm.faces.new((vs["ob"][0], vs["ob"][1], vs["ot"][1], vs["ot"][0]))
            bm.faces.new((vs["ot"][0], vs["ot"][1], vs["it"][1], vs["it"][0]))
            bm.faces.new((vs["it"][0], vs["it"][1], vs["ib"][1], vs["ib"][0]))
        me = bpy.data.meshes.new(nome)
        bm.to_mesh(me)
        bm.free()
        me.materials.append(mat)
        uv = me.uv_layers.new()
        for poly in me.polygons:
            for li in poly.loop_indices:
                co = me.vertices[me.loops[li].vertex_index].co
                uv.data[li].uv = ((co.x + co.y) * 0.25, co.z * 0.25 + 0.5)
        o = bpy.data.objects.new(nome, me)
        bpy.context.scene.collection.objects.link(o)
        objs.append(o)
    anel(3.4, 2.9, 0.0, 0.75, "fonte_borda")
    anel(0.7, 0.0, 0.0, 1.6, "fonte_coluna")
    anel(1.5, 1.2, 1.6, 1.9, "fonte_bacia")
    anel(0.35, 0.0, 1.9, 2.7, "fonte_topo")
    colisoes.append([cx, y0 + 0.4, cz, 6.6, 0.8, 6.6, 0])
    colisoes.append([cx, y0 + 1.3, cz, 1.4, 2.6, 1.4, 0])
    info["fonte"] = [cx, cz, y0]
    b = Bloco(0, 0, 0)
    b.objs = objs
    construcoes.append(b)


def praca():
    pr = [c for c in PL.circs if c["nome"] == "praca"][0]
    cx, cz, y = pr["x"], pr["z"], pr["h"]
    fonte(cx, cz, y)
    b = Bloco(0, 0, 0, y)
    for ang, quem in AP.BARRACAS:
        a = math.radians(ang)
        x, z = cx + 8.6 * math.cos(a), cz + 8.6 * math.sin(a)
        # o balcão olha para a fonte
        g = math.degrees(math.atan2(cx - x, cz - z)) + 180
        b.por("Stall_Empty", x, 0, z, g)
        bx, bz = rot(1.3, 1.2, g)
        b.por(R.choice(["Barrel_Apples", "Barrel", "Crate_Wooden"]), x + bx, 0, z + bz, 0)
        colisoes.append([round(x, 3), y + 1.0, round(z, 3), 2.0, 2.0, 1.0, round(g, 2)])
        info["barracas"].append([round(x, 3), round(z, 3), y])
    for k in range(4):
        a = k * math.pi / 2 + math.pi / 4 + 0.35
        x, z = cx + 5.6 * math.cos(a), cz + 5.6 * math.sin(a)
        b.por("Bench", x, 0, z, -math.degrees(a) + 90)
    construcoes.append(b)
    # largo da guilda e mirante: bancos
    lg = [c for c in PL.circs if c["nome"] == "largo"][0]
    b2 = Bloco(0, 0, 0, lg["h"])
    for a in (math.radians(140), math.radians(40)):
        x, z = lg["x"] + (lg["r"] - 1.6) * math.cos(a), lg["z"] + (lg["r"] - 1.6) * math.sin(a)
        b2.por("Bench", x, 0, z, -math.degrees(a) + 90 + 180)
    construcoes.append(b2)
    mi = [c for c in PL.circs if c["nome"] == "mirante"][0]
    b3 = Bloco(0, 0, 0, mi["h"])
    for dx in (-1.6, 1.6):
        b3.por("Bench", mi["x"] + dx, 0, mi["z"] + 2.0, 180)
    construcoes.append(b3)


# ------------------------------------------------------------------ cais da ribeira
def cais():
    alvo = (101.0, 134.0)
    melhor = None
    for (x, z) in AP.catmull(AP.RIO, 1.0):
        d = math.hypot(x - alvo[0], z - alvo[1])
        if melhor is None or d < melhor[0]:
            melhor = (d, x, z)
    _, rx, rz = melhor
    dx, dz = rx - alvo[0], rz - alvo[1]
    l = math.hypot(dx, dz)
    dx, dz = dx / l, dz / l
    meia = AP.RIO_LARG / 2
    ini = (rx - dx * (meia + 2.5), rz - dz * (meia + 2.5))
    comp = 8.5
    y = AP.AGUA + 1.15
    g = math.degrees(math.atan2(dx, dz))      # +z local = para dentro do rio
    b = Bloco(ini[0], ini[1], g, y)
    for k in range(int(comp / 2)):
        for sx in (-1, 1):
            b.por("Floor_WoodDark", sx * 1.0, 0, 1.0 + k * 2.0, 90)
    geo = Geo()
    for k in range(int(comp / 2) + 1):
        for sx in (-1.9, 1.9):
            px, pz = b.mundo(sx, k * 2.0 + 0.2)
            geo.caixa("MI_WoodTrim", (px, y - 1.6, pz), (0.24, 3.6, 0.24), g, uv_madeira)
    o = geo.objeto("cais_postes")
    b.objs.append(o)
    b.por("Barrel", 1.2, 0, comp - 1.0, 0)
    b.por("Prop_Crate", -1.1, 0, comp - 1.3, 30)
    b.por("Rope_1", 0.9, 0, 2.0, 0)
    cx, cz = b.mundo(0, comp / 2)
    colisoes.append([round(cx, 3), y - 0.2, round(cz, 3), 4.0, 0.4, comp, round(g, 2)])
    construcoes.append(b)
    info["cais"] = [round(cx, 3), round(cz, 3), y]


# ------------------------------------------------------------------ portal do Salão do Uivo (fim da trilha do norte)
def portal_salao():
    r = [r for r in PL.ruas if r["nome"] == "mirante"][0]
    alvo = AP.PORTAL
    i = min(range(len(r["pts"])), key=lambda k: math.hypot(r["pts"][k][0] - alvo[0], r["pts"][k][1] - alvo[1]))
    x, z, y = r["pts"][i]
    a, b = r["pts"][max(0, i - 3)], r["pts"][min(len(r["pts"]) - 1, i + 3)]
    dx, dz = b[0] - a[0], b[1] - a[1]
    l = math.hypot(dx, dz)
    dx, dz = dx / l, dz / l          # sentido de quem sai da vila
    wx, wz = -dz, dx
    g = giro_de(wx, wz)
    for sg in (-1, 1):
        tx, tz = x + wx * sg * 4.3, z + wz * sg * 4.3
        construcoes.append(torre(tx, tz, y, 3, g, base_extra=3.5))
    b2 = Bloco(x, z, g, y)
    geo = Geo()
    geo.caixa("MI_UnevenBrick", (x, y + 6.2, z), (6.6, 1.1, 1.0), g, uv_tijolo)
    geo.caixa("MI_RockTrim", (x, y + 6.84, z), (6.9, 0.18, 1.25), g, uv_borda)
    b2.objs.append(geo.objeto("portal_viga"))
    for sx in (-1.6, 1.6):
        b2.por("Banner_2", sx, 3.2, 0.62, 0)
    b2.por("Torch_Metal", -2.6, 0, 1.2, 0)
    b2.por("Torch_Metal", 2.6, 0, 1.2, 0)
    construcoes.append(b2)
    info["portal"] = [round(x, 3), round(y, 3), round(z, 3), round(dx, 4), round(dz, 4)]
    info["luzes"].append([round(x - wx * 2.6 - dx * 1.2, 2), round(y + 1.9, 2), round(z - wz * 2.6 - dz * 1.2, 2)])
    info["luzes"].append([round(x + wx * 2.6 - dx * 1.2, 2), round(y + 1.9, 2), round(z + wz * 2.6 - dz * 1.2, 2)])


# ------------------------------------------------------------------ montagem
def main():
    global PL
    PL = AP.Plano()
    PL.salvar_alturas()
    PL.salvar_terreno()
    AP.salvar_json(PL)
    kit.limpar()
    # carrega as peças cujos materiais a geometria própria usa
    for p in ("Wall_UnevenBrick_Straight", "Prop_ExteriorBorder_Straight1", "Floor_WoodDark", "Stairs_Exterior_Straight"):
        kit.peca(p)
    casas()
    muros()
    cercas()
    escadas()
    pontes()
    praca()
    cais()
    portal_salao()
    postes_ruas()
    construcoes.append(postes)
    kit.materiais_leves()
    kit.vidro_opaco()

    # portas, venezianas e molduras das janelas: material separado (o jogo pinta com a cor de detalhe da casa)
    det_mats = {}
    for b in construcoes:
        if not b.estilo:
            continue
        for o in b.objs:
            if o.type != 'MESH' or not o.name.startswith(DETALHE):
                continue
            o.data = o.data.copy()
            for i, m in enumerate(o.data.materials):
                if m is None or not m.name.startswith("MI_Wood"):
                    continue
                nm = m.name + "__det"
                if nm not in det_mats:
                    det_mats[nm] = m.copy()
                    det_mats[nm].name = nm
                o.data.materials[i] = det_mats[nm]
    finais = []
    for k, b in enumerate(construcoes):
        if not b.objs:
            continue
        finais.append(kit.juntar(b.objs, "parte_%03d" % k + ("__" + b.estilo if b.estilo else "")))
    for k, c in enumerate(PL.casas):
        pass
    tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in finais + extras)
    print("CONSTRUCOES", len(construcoes), "NOS", len(finais), "TRIANGULOS", tris)

    os.makedirs(SAIDA, exist_ok=True)
    bpy.ops.object.select_all(action='DESELECT')
    for o in finais + extras:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(SAIDA, "arinar.gltf"), export_format='GLTF_SEPARATE',
                              export_texture_dir="tex", use_selection=True, export_apply=True, export_yup=True,
                              export_animations=False, export_image_format='AUTO')
    info["colisoes"] = colisoes
    json.dump(info, open(os.path.join(DADOS, "arinar.json"), "w"), ensure_ascii=False)
    print("COLISOES", len(colisoes), "PORTAS", len(info["portas"]), "LUZES", len(info["luzes"]))
    # máscara do chão e mapa (usam as casas e o plano)
    import mascara_arinar, mapa_arinar, nav_arinar
    mascara_arinar.main(PL)
    mapa_arinar.main(PL)
    nav_arinar.main(PL, info, colisoes)


# 15/12: só roda sozinho (a Estrada do Leste importa este arquivo para usar Bloco, Geo, moinho...)
if __name__ == "__main__" and not os.environ.get("SO_BIBLIOTECA"):
    main()
    import subprocess
    subprocess.run([sys.executable, "-I", os.path.join(os.path.dirname(os.path.abspath(__file__)), "otimizar_gltf.py"),
                    os.path.join(SAIDA, "arinar.gltf")])
