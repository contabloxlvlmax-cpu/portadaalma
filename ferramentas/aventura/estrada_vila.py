# Soulgate Aventura — monta a ESTRADA DO LESTE no Blender (kit medieval Quaternius + geometria feita aqui).
# O relevo vem de estrada_plano.py. Reaproveita Bloco/Geo/moinho do vila_arinar.py (mesmo estilo da vila).
# Uso:  blender -b --factory-startup -P ferramentas/aventura/estrada_vila.py
# Saída: aventura/modelos/estrada/estrada.gltf, aventura/dados/estrada.json (colisões, luzes, placas...),
#        as saídas do plano (alturas, malha do chão, estrada_plano.json), a máscara do chão e o mapa.

import sys, os, json, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.path.append("/usr/local/lib/python3.13/site-packages")     # scipy do sistema (o Python do Blender não tem)
import kit
import vila_arinar as VA
import estrada_plano as EP
import bpy, bmesh
from mathutils import Vector
from vila_arinar import Bloco, Geo, rot, uv_tijolo, uv_borda, uv_madeira

RAIZ = EP.RAIZ
SAIDA = os.path.join(RAIZ, "aventura", "modelos", "estrada")
DADOS = os.path.join(RAIZ, "aventura", "dados")
R = random.Random(7)
PL = None
blocos = []          # construções (cada uma vira um nó)
info = {"luzes": [], "placas": [], "pedras": [], "pontes": [], "casas": [], "torres": [], "chamines": [],
        "fumaca": [], "pisos": []}


def bloco(cx=0.0, cz=0.0, giro=0.0, y0=0.0):
    b = Bloco(cx, cz, giro, y0)
    blocos.append(b)
    return b


def H(x, z):
    return PL.altura(x, z)


# ------------------------------------------------------------------ geometria auxiliar
def _base(d):
    d = Vector(d).normalized()
    up = Vector((0, 1, 0)) if abs(d.y) < 0.95 else Vector((1, 0, 0))
    lado = d.cross(up).normalized()
    cima = lado.cross(d).normalized()
    return d, lado, cima


def viga(geo, mat, p0, p1, larg, esp, uvfun=uv_madeira, giro_extra=0.0):
    """caixa comprida entre dois pontos (tábua, trave, perna de moinho)."""
    p0, p1 = Vector(p0), Vector(p1)
    d, lado, cima = _base(p1 - p0)
    if giro_extra:
        c, s = math.cos(giro_extra), math.sin(giro_extra)
        lado, cima = lado * c + cima * s, cima * c - lado * s
    hl, he = lado * (larg / 2), cima * (esp / 2)
    cs = {}
    for i, pp in enumerate((p0, p1)):
        for a in (-1, 1):
            for b in (-1, 1):
                cs[(i, a, b)] = pp + hl * a + he * b
    faces = [
        ([(0, -1, -1), (1, -1, -1), (1, -1, 1), (0, -1, 1)], -lado),
        ([(0, 1, 1), (1, 1, 1), (1, 1, -1), (0, 1, -1)], lado),
        ([(0, -1, 1), (1, -1, 1), (1, 1, 1), (0, 1, 1)], cima),
        ([(0, 1, -1), (1, 1, -1), (1, -1, -1), (0, -1, -1)], -cima),
        ([(0, -1, -1), (0, -1, 1), (0, 1, 1), (0, 1, -1)], -d),
        ([(1, 1, -1), (1, 1, 1), (1, -1, 1), (1, -1, -1)], d),
    ]
    for ks, n in faces:
        pts = [tuple(cs[k]) for k in ks]
        geo.quad(mat, pts, [uvfun(p, tuple(n)) for p in pts], tuple(n))


def cilindro(geo, mat, p0, p1, r, lados=9, tampas=True, mat_tampa=None, uv_esc=1.0):
    """tronco, roda, poste redondo. UV: u em volta, v ao longo (tábua do MI_WoodTrim)."""
    p0, p1 = Vector(p0), Vector(p1)
    d, a, b = _base(p1 - p0)
    L = (p1 - p0).length
    anel = []
    for k in range(lados + 1):
        t = 2 * math.pi * k / lados
        anel.append(a * math.cos(t) + b * math.sin(t))
    for k in range(lados):
        n0, n1 = anel[k], anel[k + 1]
        pts = [p0 + n0 * r, p0 + n1 * r, p1 + n1 * r, p1 + n0 * r]
        u0, u1 = k / lados * 0.5 * uv_esc, (k + 1) / lados * 0.5 * uv_esc
        uvs = [(0.0, 0.45 + u0 * 0.48), (0.0, 0.45 + u1 * 0.48), (L * 0.5 * uv_esc, 0.45 + u1 * 0.48), (L * 0.5 * uv_esc, 0.45 + u0 * 0.48)]
        geo.quad(mat, [tuple(p) for p in pts], uvs, tuple((n0 + n1) * 0.5))
    if tampas:
        for pp, sg in ((p0, -1), (p1, 1)):
            pts = [tuple(pp + anel[k] * r) for k in range(lados)]
            uvs = [(0.62 + math.cos(2 * math.pi * k / lados) * 0.05, 0.57 + math.sin(2 * math.pi * k / lados) * 0.05) for k in range(lados)]
            geo.quad(mat_tampa or mat, pts, uvs, tuple(d * sg))


def extrudar(geo, mat, origem, ex, ey, poly, prof, uvfun=uv_madeira):
    """polígono (u, v) no plano (ex, ey) puxado prof na direção ex×ey (placa em forma de seta)."""
    o, ex, ey = Vector(origem), Vector(ex).normalized(), Vector(ey).normalized()
    ez = ex.cross(ey).normalized()
    fr = [o + ex * u + ey * v + ez * (prof / 2) for u, v in poly]
    tr = [o + ex * u + ey * v - ez * (prof / 2) for u, v in poly]
    geo.quad(mat, [tuple(p) for p in fr], [uvfun(p, tuple(ez)) for p in fr], tuple(ez))
    geo.quad(mat, [tuple(p) for p in tr[::-1]], [uvfun(p, tuple(-ez)) for p in tr[::-1]], tuple(-ez))
    n = len(poly)
    for k in range(n):
        a, b = k, (k + 1) % n
        pts = [fr[a], tr[a], tr[b], fr[b]]
        meio = (fr[a] + fr[b]) * 0.5 - (o + ez * (prof / 2))
        meio -= ez * meio.dot(ez)
        geo.quad(mat, [tuple(p) for p in pts], [uvfun(p, tuple(meio)) for p in pts], tuple(meio))


def objeto_geo(b, geo, nome):
    o = geo.objeto(nome)
    if o:
        b.objs.append(o)


def colisao(cx, cy, cz, sx, sy, sz, giro=0.0):
    VA.colisoes.append([round(cx, 3), round(cy, 3), round(cz, 3), round(sx, 3), round(sy, 3), round(sz, 3), round(giro, 2)])


_mats = {}


def material_cor(nome, cor, rug=1.0):
    if nome not in _mats:
        m = bpy.data.materials.new(nome)
        m.use_nodes = True
        bsdf = [n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"][0]
        bsdf.inputs["Base Color"].default_value = cor
        bsdf.inputs["Roughness"].default_value = rug
        _mats[nome] = m
    return _mats[nome].name


def material_toldo():
    """toldo listrado vermelho e creme (textura pequena feita aqui)"""
    if "MI_Toldo" in _mats:
        return "MI_Toldo"
    w, h = 64, 8
    img = bpy.data.images.new("T_Toldo", w, h)
    px = []
    for y in range(h):
        for x in range(w):
            listra = (x // 16) % 2 == 0
            c = (0.62, 0.11, 0.1) if listra else (0.9, 0.84, 0.72)
            sujo = 0.93 + 0.07 * ((x * 7 + y * 13) % 5) / 4
            px += [c[0] * sujo, c[1] * sujo, c[2] * sujo, 1.0]
    img.pixels = px
    pasta = os.path.join(SAIDA, "tex")
    os.makedirs(pasta, exist_ok=True)
    img.filepath_raw = os.path.join(pasta, "T_Toldo.png")
    img.file_format = "PNG"
    img.save()
    m = bpy.data.materials.new("MI_Toldo")
    m.use_nodes = True
    nt = m.node_tree
    bsdf = [n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"][0]
    tx = nt.nodes.new("ShaderNodeTexImage")
    tx.image = img
    tx.interpolation = "Closest"
    nt.links.new(tx.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 1.0
    _mats["MI_Toldo"] = m
    return "MI_Toldo"


def musgo():
    return material_cor("MI_Musgo", (0.11, 0.17, 0.06, 1), 1.0)


def escuro():
    return VA.material_escuro().name


def cerne():
    """ponta cortada do tronco (madeira clara)"""
    return material_cor("MI_Cerne", (0.55, 0.38, 0.2, 1), 1.0)


# ------------------------------------------------------------------ ponte de pedra com musgo
def ponte():
    xa, xb, z, y = EP.ESTRADA[EP.PONTE[0]][0], EP.ESTRADA[EP.PONTE[1]][0], 50.0, EP.PONTE_Y
    ext = 2.5
    sx, L = xa - ext, (xb - xa) + ext * 2
    W = EP.LARG + 1.6
    geo = Geo()
    fundo = EP.AGUA - 3.0
    vaos = 3
    pilar = 2.2

    def debaixo(u):
        if u < ext + 1.0 or u > L - ext - 1.0:
            return fundo
        vao = (L - 2 * ext - 2) / vaos
        uu = u - ext - 1
        k = min(vaos - 1, int(uu / vao))
        c = (k + 0.5) * vao
        meia = (vao - pilar) / 2
        d = abs(uu - c)
        if d >= meia:
            return fundo
        return EP.AGUA + 0.1 + (y - 0.8 - EP.AGUA - 0.1) * math.sqrt(max(0.0, 1 - (d / meia) ** 2))

    us = [i * 0.5 for i in range(int(L / 0.5) + 1)] + [L]

    def P(u, w, yy):
        return (sx + u, yy, z + w)
    mus = musgo()
    for u0, u1 in zip(us[:-1], us[1:]):
        if u1 - u0 < 1e-3:
            continue
        d0, d1 = debaixo(u0), debaixo(u1)
        for sg in (-1, 1):
            w = sg * W / 2
            n = (0, 0, sg)
            pts = [P(u0, w, d0), P(u1, w, d1), P(u1, w, y + 0.85), P(u0, w, y + 0.85)]
            geo.quad("MI_UnevenBrick", pts, [uv_tijolo(p, n) for p in pts], n)
            wi = sg * (W / 2 - 0.55)
            ni = (0, 0, -sg)
            pts = [P(u0, wi, y), P(u1, wi, y), P(u1, wi, y + 0.85), P(u0, wi, y + 0.85)]
            geo.quad("MI_UnevenBrick", pts, [uv_tijolo(p, ni) for p in pts], ni)
            # capa do parapeito (blocos grossos)
            for ww, nsg in ((w + sg * 0.08, sg), (wi - sg * 0.08, -sg)):
                pts = [P(u0, ww, y + 0.85), P(u1, ww, y + 0.85), P(u1, ww, y + 1.05), P(u0, ww, y + 1.05)]
                geo.quad("MI_RockTrim", pts, [uv_borda(p, (0, 0, nsg)) for p in pts], (0, 0, nsg))
            pts = [P(u0, w + sg * 0.08, y + 1.05), P(u1, w + sg * 0.08, y + 1.05), P(u1, wi - sg * 0.08, y + 1.05), P(u0, wi - sg * 0.08, y + 1.05)]
            # musgo em cima da capa, em manchas
            mancha = (math.sin(u0 * 0.73 + sg * 2.1) + math.sin(u0 * 1.91 + 1.7 * sg) + math.sin(u0 * 4.7)) > 1.1
            geo.quad(mus if mancha else "MI_RockTrim", pts, [uv_borda(p, (0, 1, 0)) for p in pts], (0, 1, 0))
            if mancha:
                # musgo escorrendo pelo lado de fora
                caida = 0.35 + 0.3 * abs(math.sin(u0 * 3.1))
                pts = [P(u0, w + sg * 0.1, y + 1.05 - caida), P(u1, w + sg * 0.1, y + 1.05 - caida), P(u1, w + sg * 0.1, y + 1.04), P(u0, w + sg * 0.1, y + 1.04)]
                geo.quad(mus, pts, [(0, 0)] * 4, (0, 0, sg))
        pts = [P(u0, -W / 2 + 0.55, y), P(u1, -W / 2 + 0.55, y), P(u1, W / 2 - 0.55, y), P(u0, W / 2 - 0.55, y)]
        geo.quad("MI_UnevenBrick", pts, [uv_tijolo(p, (0, 1, 0)) for p in pts], (0, 1, 0))
        pts = [P(u0, -W / 2, d0), P(u1, -W / 2, d1), P(u1, W / 2, d1), P(u0, W / 2, d0)]
        geo.quad("MI_UnevenBrick", pts, [uv_tijolo(p, (0, -1, 0)) for p in pts], (0, -1, 0))
    # pontas do parapeito: blocos maiores (pilaretes)
    for u in (0.3, L - 0.3):
        for sg in (-1, 1):
            c = (sx + u, y + 0.62, z + sg * (W / 2 - 0.27))
            Geo.caixa(geo, "MI_RockTrim", c, (0.75, 1.3, 0.75), 0, uv_borda)
    b = bloco()
    objeto_geo(b, geo, "ponte")
    mx = sx + L / 2
    colisao(mx, y - 0.4, z, L, 0.8, W - 1.1, 0)
    for sg in (-1, 1):
        colisao(mx, y + 0.55, z + sg * (W / 2 - 0.27), L, 1.1, 0.55, 0)
    info["pontes"].append([round(mx, 3), round(z, 3), round(y, 3), round(L, 3), round(W, 3), 0.0])
    # pedras grandes nas cabeceiras (o jogo põe as pedras do kit de natureza)
    for x, zz, e in ((xa - 6, 42.5, 1.9), (xa - 9, 57.5, 1.6), (xb + 5.5, 43.0, 2.0), (xb + 7.5, 57.8, 1.7),
                     (xa - 2, 44.5, 1.2), (xb + 2.5, 56.0, 1.1), (xa + 3, 41.5, 1.4), (xb - 3, 58.8, 1.3)):
        info["pedras"].append([x, zz, e])


# ------------------------------------------------------------------ placa de madeira (setas)
def placa(x, z):
    y = H(x, z)
    b = bloco()
    geo = Geo()
    viga(geo, "MI_WoodTrim_Wear", (x, y - 0.4, z), (x + 0.04, y + 2.75, z - 0.02), 0.24, 0.22)
    # seta para o leste (Vau das Garças), mais alta; seta para o oeste (Arinar), mais baixa e torta
    for (cx, cy, sent, larg, inc, txt) in ((x + 0.85, y + 2.25, 1, 1.9, 0.05, "Vau das Garças"),
                                           (x - 0.7, y + 1.7, -1, 1.4, -0.08, "Arinar")):
        ex = Vector((sent * math.cos(inc), math.sin(inc), 0))
        ey = Vector((-math.sin(inc) * sent, math.cos(inc), 0))
        a = larg / 2
        poly = [(-a, -0.2), (a - 0.25, -0.2), (a + 0.05, 0.0), (a - 0.25, 0.2), (-a, 0.2)]
        o = Vector((cx, cy, z + 0.16))
        extrudar(geo, "MI_WoodTrim", o, ex, ey, poly if sent > 0 else poly, 0.08)
        info["placas"].append([round(cx, 3), round(cy, 3), round(z + 0.21, 3), round(math.degrees(inc) * sent, 2), txt])
    objeto_geo(b, geo, "placa")
    colisao(x, y + 1.2, z, 0.3, 2.4, 0.3, 0)


# ------------------------------------------------------------------ fazenda abandonada (madeira, telhado quebrado)
def parede_tabuas(geo, b, L, Hh, vaos, centro, giro, esp=0.18):
    """parede de tábuas em coordenadas do bloco: L ao longo do x local da parede, vãos [(u0, u1, v0, v1)].
    centro (x, z) local e giro da parede dentro do bloco."""
    cortes = sorted(vaos)
    xs = [-L / 2]
    pedacos = []
    for u0, u1, v0, v1 in cortes:
        pedacos.append((xs[-1], u0, 0, Hh))
        if v0 > 0.01:
            pedacos.append((u0, u1, 0, v0))
        pedacos.append((u0, u1, v1, Hh))
        xs.append(u1)
    pedacos.append((xs[-1], L / 2, 0, Hh))
    for a, c, v0, v1 in pedacos:
        if c - a < 0.01 or v1 - v0 < 0.01:
            continue
        lx, lz = rot((a + c) / 2, 0, giro)
        wx, wz = b.mundo(centro[0] + lx, centro[1] + lz)
        Geo.caixa(geo, "MI_WoodTrim", (wx, b.y0 + (v0 + v1) / 2, wz), (c - a, v1 - v0, esp), b.giro + giro, uv_madeira)
    # moldura, fundo escuro e folha/veneziana de cada vão
    for k, (u0, u1, v0, v1) in enumerate(cortes):
        for (pa, pb) in (((u0, v0), (u0, v1)), ((u1, v0), (u1, v1)), ((u0, v1), (u1, v1))) + ((((u0, v0), (u1, v0)),) if v0 > 0.01 else ()):
            p0 = Vector(_pt(b, centro, giro, pa[0], pa[1], esp / 2 + 0.03))
            p1 = Vector(_pt(b, centro, giro, pb[0], pb[1], esp / 2 + 0.03))
            dd = (p1 - p0).normalized()
            viga(geo, "MI_WoodTrim_Wear", tuple(p0 - dd * 0.06), tuple(p1 + dd * 0.06), 0.14, 0.08)
        lx, lz = rot((u0 + u1) / 2, -0.05, giro)
        b.fundo(centro[0] + lx, v0, centro[1] + lz, giro, u1 - u0, 0.0, v1 - v0, 0.1)


def _pt(b, centro, giro, u, v, fora):
    lx, lz = rot(u, fora, giro)
    wx, wz = b.mundo(centro[0] + lx, centro[1] + lz)
    return (wx, b.y0 + v, wz)


def fazenda():
    cx, cz, raio, _, _, y0 = EP.PLATOS["fazenda"]
    giro = 8.0
    L, P, Hp = 11.0, 7.0, 3.2
    b = bloco(cx, cz, giro, y0 + 0.45)
    geo = Geo()
    # alicerce de pedra
    Geo.caixa(geo, "MI_UnevenBrick", (*b.mundo(0, 0)[:1], y0 + 0.1, b.mundo(0, 0)[1]), (L + 0.3, 0.9, P + 0.3), giro, uv_tijolo)
    porta = (-3.6, -1.6, 0.0, 2.45)
    paredes = [
        ((0, P / 2), 0, L, [porta, (0.6, 1.8, 1.0, 2.1), (2.9, 4.1, 1.0, 2.1)]),
        ((0, -P / 2), 180, L, [(-1.0, 0.2, 1.0, 2.1)]),
        ((L / 2, 0), 90, P, [(-0.6, 0.6, 1.1, 2.1)]),
        ((-L / 2, 0), -90, P, [(-0.6, 0.6, 1.1, 2.1)]),
    ]
    for centro, g, comp, vaos in paredes:
        parede_tabuas(geo, b, comp, Hp, vaos, centro, g)
    # cantos (postes escuros) e viga de cima
    for sx in (-1, 1):
        for sz in (-1, 1):
            wx, wz = b.mundo(sx * L / 2, sz * P / 2)
            Geo.caixa(geo, "MI_WoodTrim_Wear", (wx, b.y0 + Hp / 2, wz), (0.3, Hp + 0.1, 0.3), giro, uv_madeira)
    # oitões (triângulos de tábua nas pontas)
    alt = P / 2 * math.tan(math.radians(36))
    for sx in (-1, 1):
        x = sx * (L / 2 + 0.02)
        pts = [_ptl(b, x, Hp, -P / 2), _ptl(b, x, Hp, P / 2), _ptl(b, x, Hp + alt, 0)]
        n3 = rot(sx, 0, giro)
        n = (n3[0], 0, n3[1])
        geo.quad("MI_WoodTrim", pts, [uv_madeira(p, n) for p in pts], n)
        pts = [_ptl(b, x - sx * 0.15, Hp, -P / 2), _ptl(b, x - sx * 0.15, Hp, P / 2), _ptl(b, x - sx * 0.15, Hp + alt, 0)]
        geo.quad("MI_WoodTrim", pts, [uv_madeira(p, (-n[0], 0, -n[2])) for p in pts], (-n[0], 0, -n[2]))
    # teto escuro (por dentro, visto pelo buraco do telhado)
    pts = [_ptl(b, -L / 2, Hp - 0.05, -P / 2), _ptl(b, L / 2, Hp - 0.05, -P / 2), _ptl(b, L / 2, Hp - 0.05, P / 2), _ptl(b, -L / 2, Hp - 0.05, P / 2)]
    geo.quad(escuro(), pts, [(0, 0)] * 4, (0, 1, 0))
    # telhado de tábuas tortas, com um rombo na frente
    beiral = 0.55
    inc = math.radians(36)
    comp_agua = (P / 2 + beiral) / math.cos(inc)
    fileiras = int(comp_agua / 0.5)
    for lado in (1, -1):
        for f in range(fileiras):
            s0 = f * comp_agua / fileiras
            s1 = s0 + comp_agua / fileiras + 0.12
            for k in range(12):
                x0 = -L / 2 - 0.45 + k * (L + 0.9) / 12
                x1 = x0 + (L + 0.9) / 12 + 0.02
                xm = (x0 + x1) / 2
                sm = (s0 + s1) / 2 / comp_agua
                if lado == 1 and 0.8 < xm < 4.3 and 0.25 < sm < 0.85 and not (k == 9 and f == 3):
                    continue           # rombo
                if R.random() < 0.04:
                    continue           # tábua faltando
                zz0 = lado * (P / 2 + beiral) - lado * s0 * math.cos(inc)
                zz1 = lado * (P / 2 + beiral) - lado * s1 * math.cos(inc)
                yy0 = Hp - beiral * math.tan(inc) + s0 * math.sin(inc)
                yy1 = Hp - beiral * math.tan(inc) + s1 * math.sin(inc)
                tw = R.uniform(-0.05, 0.05)
                pa = _ptl(b, xm, yy0 + 0.04 + tw, zz0)
                pb = _ptl(b, xm, yy1 + 0.04, zz1)
                viga(geo, "MI_WoodTrim_Wear", pa, pb, x1 - x0, 0.07, uv_madeira, giro_extra=R.uniform(-0.04, 0.04))
        # caibros (aparecem no rombo)
        for k in range(8):
            x = -L / 2 + 0.3 + k * (L - 0.6) / 7
            pa = _ptl(b, x, Hp - beiral * math.tan(inc) - 0.05, lado * (P / 2 + beiral))
            pb = _ptl(b, x, Hp + alt - 0.05, 0)
            viga(geo, "MI_WoodTrim", pa, pb, 0.14, 0.16)
    viga(geo, "MI_WoodTrim", _ptl(b, -L / 2 - 0.5, Hp + alt + 0.05, 0), _ptl(b, L / 2 + 0.5, Hp + alt + 0.05, 0), 0.22, 0.22)
    # tábuas caídas do rombo, encostadas na parede e no chão
    for (x, zz, ang) in ((2.2, P / 2 + 1.2, 0.3), (3.4, P / 2 + 0.8, -0.5), (1.4, P / 2 + 1.8, 1.2)):
        pa = _ptl(b, x, 0.05 - 0.45, zz)
        pb = _ptl(b, x + math.cos(ang) * 1.8, 0.05 - 0.45 + 0.1, zz + math.sin(ang) * 0.6)
        viga(geo, "MI_WoodTrim_Wear", pa, pb, 0.3, 0.05)
    # porta do celeiro meio aberta
    pa = _ptl(b, porta[0], 0.0, P / 2 + 0.1)
    viga(geo, "MI_WoodTrim_Wear", pa, (pa[0], pa[1] + 2.4, pa[2]), 0.12, 0.08)
    ab = math.radians(giro + 62)
    q0 = Vector(_ptl(b, porta[0], 1.2, P / 2 + 0.1))
    q1 = q0 + Vector((math.sin(ab), 0, math.cos(ab))) * 0.0
    Geo.caixa(geo, "MI_WoodTrim_Wear", tuple(q0 + Vector((math.cos(math.radians(giro - 62)), 0, -math.sin(math.radians(giro - 62)))) * 0.95),
              (1.9, 2.35, 0.1), giro - 62, uv_madeira)
    objeto_geo(b, geo, "fazenda")
    # venezianas soltas, chaminé de pedra, coisas no quintal
    b.por("WindowShutters_Wide_Flat_Open", 1.2, 0.95, P / 2 + 0.12, 0, (0.6, 1, 0.9))
    b.por("Prop_Chimney", -L / 2 + 1.6, Hp + 0.55, -1.2, 0)
    b.por("Barrel", 4.8, -0.45, P / 2 + 1.0, 30)
    b.por("Bucket_Wooden_1", 4.1, -0.45, P / 2 + 1.5, 0)
    b.por("Crate_Wooden", -5.2, -0.45, P / 2 + 1.2, 12)
    b.por("Crate_Wooden", -5.0, 0.43, P / 2 + 1.25, 40)
    b.por("FarmCrate_Empty", 5.6, -0.45, -1.0, 75)
    b.caixa(0, Hp / 2 - 0.45, 0, L + 0.3, Hp + 0.9, P + 0.3)
    b.caixa(0, Hp + alt / 2, 0, L, alt, P * 0.6)
    info["pisos"].append(["fazenda", cx, cz, giro, L + 1.2, P + 1.2])


def _ptl(b, x, y, z):
    wx, wz = b.mundo(x, z)
    return (wx, b.y0 + y, wz)


# ------------------------------------------------------------------ moinho de madeira (torre de cavaletes)
def moinho():
    cx, cz, _, _, _, y0 = EP.PLATOS["moinho"]
    g = -25.0
    b = bloco(cx, cz, g, y0)
    geo = Geo()
    base, topo, alt = 2.5, 1.25, 7.6
    cantos = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
    for sx, sz in cantos:
        viga(geo, "MI_WoodTrim_Wear", _ptl(b, sx * base, -0.3, sz * base), _ptl(b, sx * topo, alt, sz * topo), 0.3, 0.3)
    for k in range(4):
        (ax, az), (bx, bz) = cantos[k], cantos[(k + 1) % 4]
        for (h0, h1) in ((0.4, 3.8), (3.8, 7.2)):
            r0 = base + (topo - base) * h0 / alt
            r1 = base + (topo - base) * h1 / alt
            viga(geo, "MI_WoodTrim", _ptl(b, ax * r0, h0, az * r0), _ptl(b, bx * r1, h1, bz * r1), 0.16, 0.12)
            viga(geo, "MI_WoodTrim", _ptl(b, bx * r0, h0, bz * r0), _ptl(b, ax * r1, h1, az * r1), 0.16, 0.12)
            viga(geo, "MI_WoodTrim", _ptl(b, ax * r1, h1, az * r1), _ptl(b, bx * r1, h1, bz * r1), 0.16, 0.14)
    # casinha lá em cima (o eixo das pás sai da frente, +z)
    cab_y = alt
    c = _ptl(b, 0, cab_y + 1.25, 0.3)
    Geo.caixa(geo, "MI_WoodTrim", c, (2.8, 2.5, 4.0), g, uv_madeira)
    inc = math.radians(38)
    for lado in (-1, 1):
        pa = _ptl(b, lado * 1.75, cab_y + 2.4, 0.3)
        pb = _ptl(b, 0, cab_y + 2.5 + 1.4 * math.tan(inc), 0.3)
        q = Vector(pb) - Vector(pa)
        for dz in (-2.3, 2.3):
            pass
        viga(geo, "MI_WoodTrim_Wear", _ptl(b, lado * 0.8, cab_y + 2.5 + 0.8 * math.tan(inc) * 0.75, -2.0),
             _ptl(b, lado * 0.8, cab_y + 2.5 + 0.8 * math.tan(inc) * 0.75, 2.6), 1.9, 0.1, uv_madeira,
             giro_extra=-lado * inc)
    objeto_geo(b, geo, "moinho_torre")
    n_antes = len(VA.construcoes)
    n_col = len(VA.colisoes)
    VA.moinho(cx, cz, y0 + 0.2, g)
    # o moinho da vila põe sacos e uma carroça em volta: aqui não
    sobra = VA.construcoes[n_antes:]
    del VA.construcoes[n_antes:]
    del VA.colisoes[n_col:]
    for s in sobra[:1]:
        blocos.append(s)          # só o eixo
    for s in sobra[1:]:
        for o in s.objs:
            bpy.data.objects.remove(o)
    for sx, sz in cantos:
        wx, wz = b.mundo(sx * (base - 0.2), sz * (base - 0.2))
        colisao(wx, y0 + 1.5, wz, 0.5, 3.0, 0.5, g)
    info["moinho"] = VA.info["moinho"]


# ------------------------------------------------------------------ carroça quebrada
def carroca():
    cx, cz, _, _, _, y0 = EP.PLATOS["carroca"]
    b = bloco(cx, cz, 0, y0)
    o = b.por("Prop_Wagon", 0, 0.0, 0, 70)
    o.rotation_euler[1] += math.radians(13)          # caída para um lado (roda quebrada)
    o.location.z -= 0.18
    geo = Geo()
    # roda solta deitada na grama
    cilindro(geo, "MI_WoodTrim_Wear", (cx + 2.2, y0 + 0.05, cz + 1.7), (cx + 2.25, y0 + 0.2, cz + 1.65), 0.62, 12, mat_tampa="MI_WoodTrim_Wear")
    objeto_geo(b, geo, "roda")
    b.por("Barrel", -1.8, 0, 1.6, 0)
    o2 = b.por("Barrel", -2.6, 0.36, 0.4, 20)
    o2.rotation_euler[0] += math.radians(90)
    b.por("Crate_Wooden", 1.6, 0, -1.9, 33)
    b.por("Bag", -1.1, 0, -1.4, 50)
    colisao(cx, y0 + 0.8, cz, 2.2, 1.6, 4.2, 70)


# ------------------------------------------------------------------ cercas de madeira ao longo da estrada
def cercas():
    pts = EP.catmull([p[:2] for p in EP.ESTRADA], 1.0)
    pts = [(p[0], p[1]) for p in pts]
    trechos = [(-1, 4, 30, 0.85), (1, 8, 34, 0.8), (1, 48, 64, 0.75), (-1, 52, 78, 0.7), (1, 90, 120, 0.8), (-1, 100, 130, 0.75)]
    acum = [0.0]
    for a, c in zip(pts[:-1], pts[1:]):
        acum.append(acum[-1] + math.hypot(c[0] - a[0], c[1] - a[1]))
    grupos = {}
    for lado, x0, x1, chance in trechos:
        s = None
        for i, (x, z) in enumerate(pts):
            if x < x0 or x > x1:
                continue
            if s is not None and acum[i] - s < 2.06:
                continue
            s = acum[i]
            j = min(i + 2, len(pts) - 1)
            tx, tz = pts[j][0] - pts[max(i - 2, 0)][0], pts[j][1] - pts[max(i - 2, 0)][1]
            n = math.hypot(tx, tz)
            tx, tz = tx / n, tz / n
            px, pz = x + (-tz) * 4.3 * lado * -1, z + tx * 4.3 * lado * -1
            if R.random() > chance:
                continue           # pedaço caído
            g = VA.giro_de(tx, tz)
            k = (int((px + 200) // 48), int((pz + 200) // 48))
            bl = grupos.setdefault(k, bloco())
            o = bl.por("Prop_WoodenFence_Single", px, H(px, pz) - 0.05, pz, g)
            if R.random() < 0.2:
                o.rotation_euler[0] += math.radians(R.uniform(-14, 14))


# ------------------------------------------------------------------ torre de vigia em ruínas + bandeira vermelha
def torre():
    cx, cz, _, _, _, y0 = EP.PLATOS["torre"]
    b = bloco(cx, cz, 0, y0)
    geo = Geo()
    Re, Ri, n = 3.7, 2.75, 22
    a_alto = math.atan2(50 - cz, -10 - cx)     # lado alto virado para a ponte (noroeste)
    alturas = []
    for k in range(n):
        a = 2 * math.pi * (k + 0.5) / n
        da = math.atan2(math.sin(a - a_alto), math.cos(a - a_alto))
        hh = 3.2 + 8.0 * max(0.0, math.cos(da)) ** 1.3 + R.uniform(-1.3, 1.1)
        if abs(da) < 1.0 and k % 2 == 0:
            hh += 0.9           # ameias
        alturas.append(hh)
    porta_k = {int(((a_alto + 0.55) % (2 * math.pi)) / (2 * math.pi) * n) % n}
    porta_k |= {(min(porta_k) + 1) % n}
    rombo_k = {int(((a_alto + math.pi * 0.62) % (2 * math.pi)) / (2 * math.pi) * n) % n}
    rombo_k |= {(min(rombo_k) + 1) % n}

    def P(rr, a, yy):
        return (cx + rr * math.cos(a), y0 + yy, cz + rr * math.sin(a))
    for k in range(n):
        a0, a1 = 2 * math.pi * k / n, 2 * math.pi * (k + 1) / n
        hh = alturas[k]
        v0 = 2.7 if k in porta_k else (1.4 if k in rombo_k else -0.6)
        v1 = hh if k not in rombo_k else min(hh, 3.6)
        partes = [(v0, v1)]
        if k in rombo_k:
            partes = [(-0.6, 1.4), (3.6 + 0.5, hh)] if hh > 4.5 else [(-0.6, 1.4)]
        for (va, vb) in partes:
            for rr, sg in ((Re, 1), (Ri, -1)):
                pts = [P(rr, a0, va), P(rr, a1, va), P(rr, a1, vb), P(rr, a0, vb)]
                am = (a0 + a1) / 2
                nn = (math.cos(am) * sg, 0, math.sin(am) * sg)
                geo.quad("MI_UnevenBrick", pts, [uv_tijolo(p, nn) for p in pts], nn)
            pts = [P(Re, a0, vb), P(Re, a1, vb), P(Ri, a1, vb), P(Ri, a0, vb)]
            geo.quad("MI_RockTrim", pts, [uv_borda(p, (0, 1, 0)) for p in pts], (0, 1, 0))
            if va > 0:
                pts = [P(Re, a0, va), P(Re, a1, va), P(Ri, a1, va), P(Ri, a0, va)]
                geo.quad("MI_RockTrim", pts, [uv_borda(p, (0, -1, 0)) for p in pts], (0, -1, 0))
        # lados entre segmentos de alturas diferentes (e beiras da porta)
        kn = (k + 1) % n
        lo_a = 2.7 if kn in porta_k else -0.6
        ya, yb = sorted((alturas[k], alturas[kn]))
        a = a1
        for (va, vb) in ((ya, yb),) + (((-0.6, 2.7),) if (k in porta_k) != (kn in porta_k) else ()):
            if vb - va < 0.05:
                continue
            pts = [P(Ri, a, va), P(Re, a, va), P(Re, a, vb), P(Ri, a, vb)]
            t = (-math.sin(a), 0, math.cos(a))
            geo.quad("MI_UnevenBrick", pts, [uv_tijolo(p, t) for p in pts], t)
            geo.quad("MI_UnevenBrick", pts[::-1], [uv_tijolo(p, t) for p in pts[::-1]], (-t[0], 0, -t[2]))
        # colisão do segmento (menos a porta)
        am = (a0 + a1) / 2
        rm = (Re + Ri) / 2
        corda = 2 * Re * math.sin(math.pi / n) + 0.1
        if k in porta_k:
            colisao(cx + rm * math.cos(am), y0 + (2.7 + hh) / 2, cz + rm * math.sin(am), corda, hh - 2.7, Re - Ri, -math.degrees(am) + 90)
        else:
            colisao(cx + rm * math.cos(am), y0 + hh / 2, cz + rm * math.sin(am), corda, hh, Re - Ri, -math.degrees(am) + 90)
    # verga da porta
    for k in porta_k:
        pass
    # chão de dentro (pedra) com entulho
    pts = [P(Ri, 2 * math.pi * k / 12, 0.05) for k in range(12)]
    geo.quad("MI_UnevenBrick", pts[::-1], [uv_tijolo(p, (0, 1, 0)) for p in pts[::-1]], (0, 1, 0))
    # muros quebrados saindo da torre (como na imagem)
    for (ang, comp, hmax) in ((a_alto + 2.2, 7.0, 4.2), (a_alto - 1.9, 4.5, 2.6)):
        ux, uz = math.cos(ang), math.sin(ang)
        col = 9
        for c in range(col):
            t = (c + 0.5) / col
            hh = max(0.6, hmax * (1 - t) ** 0.6 + R.uniform(-0.5, 0.4))
            dd = Re - 0.3 + t * comp
            px, pz = cx + ux * dd, cz + uz * dd
            yb = H(px, pz) - 0.4
            Geo.caixa(geo, "MI_UnevenBrick", (px, yb + hh / 2, pz), (comp / col + 0.03, hh, 0.85), -math.degrees(ang), uv_tijolo)
            Geo.caixa(geo, "MI_RockTrim", (px, yb + hh + 0.06, pz), (comp / col + 0.03, 0.12, 0.95), -math.degrees(ang), uv_borda)
        mx, mz = cx + ux * (Re + comp / 2), cz + uz * (Re + comp / 2)
        colisao(mx, H(mx, mz) + hmax / 2 - 0.4, mz, comp, hmax, 0.85, -math.degrees(ang))
    # mastro da bandeira no ponto mais alto
    ka = max(range(n), key=lambda k: alturas[k])
    am = 2 * math.pi * (ka + 0.5) / n
    mx, mz = cx + (Re + Ri) / 2 * math.cos(am), cz + (Re + Ri) / 2 * math.sin(am)
    ytop = y0 + alturas[ka]
    cilindro(geo, "MI_WoodTrim_Wear", (mx, ytop - 0.3, mz), (mx, ytop + 4.2, mz), 0.08, 6)
    info["bandeira"] = [round(mx, 3), round(ytop + 4.1, 3), round(mz, 3)]
    objeto_geo(b, geo, "torre")
    # pedras soltas (tijolões caídos) em volta
    for k in range(26):
        a = R.uniform(0, 2 * math.pi)
        rr = R.uniform(Re + 0.5, Re + 7.0)
        px, pz = cx + rr * math.cos(a), cz + rr * math.sin(a)
        e = R.uniform(2.2, 4.0)
        o = kit.por("Prop_Brick%d" % R.randint(1, 4), px, H(px, pz) + 0.08 * e, pz, R.uniform(0, 360), (e, e, e))
        b.objs.append(o)
    info["torres"].append([cx, cz, y0])
    for k in range(6):
        a = a_alto + math.pi + R.uniform(-1.4, 1.4)
        rr = R.uniform(Re + 1.5, Re + 6)
        info["pedras"].append([round(cx + rr * math.cos(a), 2), round(cz + rr * math.sin(a), 2), round(R.uniform(0.9, 1.6), 2)])


# ------------------------------------------------------------------ acampamento: fogueira, banco de tronco e o mercador
def acampamento():
    cx, cz, _, _, _, y0 = EP.PLATOS["acampamento"]
    b = bloco()
    geo = Geo()
    fx, fz = cx - 3.0, cz + 1.0
    fy = H(fx, fz)
    # anel de pedras
    for k in range(9):
        a = 2 * math.pi * k / 9
        e = R.uniform(1.6, 2.1)
        o = kit.por("Prop_Brick%d" % (k % 4 + 1), fx + math.cos(a) * 0.78, fy + 0.07, fz + math.sin(a) * 0.78, math.degrees(a) + 90, (e, e * 1.2, e))
        b.objs.append(o)
    # lenha em pirâmide
    for k in range(5):
        a = 2 * math.pi * k / 5 + 0.3
        cilindro(geo, "MI_WoodTrim_Wear", (fx + math.cos(a) * 0.55, fy + 0.02, fz + math.sin(a) * 0.55), (fx + math.cos(a) * 0.08, fy + 0.62, fz + math.sin(a) * 0.08),
                 0.075, 6, mat_tampa=cerne())
    pts = [(fx + math.cos(2 * math.pi * k / 10) * 0.62, fy + 0.03, fz + math.sin(2 * math.pi * k / 10) * 0.62) for k in range(10)]
    geo.quad(escuro(), pts[::-1], [(0, 0)] * 10, (0, 1, 0))
    info["fogueira"] = [round(fx, 3), round(fy, 3), round(fz, 3)]
    # banco de tronco e toco
    tx, tz = fx + 0.4, fz + 3.0
    ty = H(tx, tz)
    cilindro(geo, "MI_WoodTrim_Wear", (tx - 1.5, ty + 0.27, tz - 0.15), (tx + 1.5, ty + 0.3, tz + 0.15), 0.33, 10, mat_tampa=cerne())
    colisao(tx, ty + 0.3, tz, 3.0, 0.6, 0.7, -5.7)
    sx, sz = fx - 2.7, fz + 1.2
    cilindro(geo, "MI_WoodTrim_Wear", (sx, H(sx, sz) - 0.1, sz), (sx, H(sx, sz) + 0.48, sz), 0.36, 10, mat_tampa=cerne())
    colisao(sx, H(sx, sz) + 0.25, sz, 0.7, 0.5, 0.7)
    objeto_geo(b, geo, "fogueira")
    info["sentar"] = [[round(tx, 2), round(ty + 0.55, 2), round(tz, 2)]]
    # carroça do mercador com toldo listrado e lanternas
    wx, wz = cx + 7.5, cz - 2.5
    wy = H(wx, wz)
    g = 100.0
    m = bloco(wx, wz, g, wy)
    m.por("Prop_Wagon", 0, 0.0, 0, 0)
    toldo = material_toldo()
    geo2 = Geo()
    # o bed da carroça do kit vai de z -3,15 a 0,87 (local); largura ±0,98; o toldo cobre o meio
    z0, z1 = -2.9, 0.55
    base_y, topo_y, meia = 1.25, 2.55, 1.06
    passos = 10
    for i in range(passos):
        t0, t1 = math.pi * i / passos, math.pi * (i + 1) / passos
        def AR(t, zz):
            return _ptl(m, -math.cos(t) * meia, base_y + math.sin(t) * (topo_y - base_y), zz)
        for zz0, zz1 in ((z0, z1),):
            pts = [AR(t0, zz0), AR(t1, zz0), AR(t1, zz1), AR(t0, zz1)]
            nl = rot(-math.cos((t0 + t1) / 2), 0, g)
            nn = (nl[0], math.sin((t0 + t1) / 2), nl[1])
            uvs = [(i / passos * 4, 0), ((i + 1) / passos * 4, 0), ((i + 1) / passos * 4, 1), (i / passos * 4, 1)]
            geo2.quad(toldo, pts, uvs, nn)
            geo2.quad(toldo, pts[::-1], uvs[::-1], (-nn[0], -nn[1], -nn[2]))
    # arcos de madeira do toldo e a parede escura do fundo
    for zz in (z0, (z0 + z1) / 2, z1):
        for i in range(passos):
            t0, t1 = math.pi * i / passos, math.pi * (i + 1) / passos
            pa = _ptl(m, -math.cos(t0) * (meia + 0.03), base_y + math.sin(t0) * (topo_y - base_y + 0.03), zz)
            pb = _ptl(m, -math.cos(t1) * (meia + 0.03), base_y + math.sin(t1) * (topo_y - base_y + 0.03), zz)
            viga(geo2, "MI_WoodTrim", pa, pb, 0.08, 0.08)
    pts = [_ptl(m, -math.cos(math.pi * i / passos) * meia, base_y + math.sin(math.pi * i / passos) * (topo_y - base_y), z0 + 0.05) for i in range(passos + 1)]
    geo2.quad(escuro(), pts, [(0, 0)] * len(pts), tuple(rot(0, 1, g)[i] if False else 0 for i in range(3)))
    # postes das lanternas (dois na frente, um atrás)
    lant = []
    for (lx, lz, alt) in ((1.15, 0.8, 2.6), (-1.15, 0.8, 2.6), (1.15, -3.0, 2.35)):
        pa = _ptl(m, lx, 0.6, lz)
        pb = _ptl(m, lx, alt, lz)
        viga(geo2, "MI_WoodTrim_Wear", pa, pb, 0.1, 0.1)
        sx_ = 1 if lx > 0 else -1
        viga(geo2, "MI_WoodTrim_Wear", _ptl(m, lx, alt - 0.05, lz), _ptl(m, lx + sx_ * 0.45, alt - 0.05, lz), 0.07, 0.07)
        lant.append((lx + sx_ * 0.45, alt - 0.1, lz, sx_))
    objeto_geo(m, geo2, "mercador")
    for lx, ly, lz, sx_ in lant:
        o = m.por("Lantern_Wall", lx, ly - 1.25, lz, 90 if sx_ > 0 else -90, (0.8, 0.8, 0.8))
        p = _ptl(m, lx, ly - 0.55, lz)
        info["luzes"].append([round(p[0], 2), round(p[1], 2), round(p[2], 2)])
    # mercadorias
    m.por("Barrel_Apples", 1.9, 0, -1.2, 0)
    m.por("FarmCrate_Apple", 1.9, 0, 0.3, 10)
    m.por("Crate_Wooden", -1.9, 0, -2.2, 20)
    m.por("Crate_Wooden", -1.95, 0.88, -2.1, 55)
    m.por("Bag", -1.7, 0, 0.6, 0)
    m.por("Barrel", 0.2, 0, 2.2, 0)
    m.por("Crate_Wooden", 0.4, 0.98, -0.6, 15)
    m.caixa(0, 1.0, -1.15, 2.2, 2.0, 4.3)
    info["mercador"] = list(_ptl(m, 1.9, 0.0, -0.2)) + [g]


# ------------------------------------------------------------------ barreira a leste (o Vau das Garças fica para o Ato 1)
def barreira():
    cx, cz, _, _, _, y0 = EP.PLATOS["barreira"]
    b = bloco()
    geo = Geo()
    # árvore caída atravessada na estrada
    a = math.radians(-78)
    dx, dz = math.cos(a) * 5.5, math.sin(a) * 5.5
    cilindro(geo, "MI_WoodTrim_Wear", (cx - dx, H(cx - dx, cz - dz) + 0.45, cz - dz), (cx + dx, H(cx + dx, cz + dz) + 0.62, cz + dz), 0.62, 10, mat_tampa=cerne())
    colisao(cx, y0 + 0.6, cz, 1.3, 1.2, 11.0, math.degrees(-a) - 90)
    # cavaletes de estacas
    for (ox, oz) in ((-2.2, -4.3), (-2.0, 4.6)):
        px, pz = cx + ox, cz + oz
        py = H(px, pz)
        for s in (-1, 1):
            viga(geo, "MI_WoodTrim_Wear", (px - 0.9, py, pz + s * 0.8), (px + 0.9, py + 1.5, pz - s * 0.8), 0.12, 0.12)
            viga(geo, "MI_WoodTrim_Wear", (px + 0.9, py, pz + s * 0.8), (px - 0.9, py + 1.5, pz - s * 0.8), 0.12, 0.12)
        viga(geo, "MI_WoodTrim", (px, py + 0.75, pz - 1.6), (px, py + 0.75, pz + 1.6), 0.16, 0.16)
    objeto_geo(b, geo, "barreira")
    o = kit.por("Crate_Wooden", cx - 1.6, H(cx - 1.6, cz + 2.6), cz + 2.6, 15)
    b.objs.append(o)
    # paredão invisível: daqui para o leste só no Ato 1
    colisao(cx + 3.0, 20.0, 50.0, 1.0, 60.0, 400.0, 0)
    info["placas"].append([round(cx - 2.6, 3), round(y0 + 1.6, 3), round(cz - 2.0, 3), 0.0, "Vau das Garças\n(caminho fechado)"])
    pb = bloco()
    geo3 = Geo()
    px, pz = cx - 2.6, cz - 2.3
    py = H(px, pz)
    viga(geo3, "MI_WoodTrim_Wear", (px, py - 0.3, pz), (px, py + 2.2, pz), 0.2, 0.2)
    Geo.caixa(geo3, "MI_WoodTrim", (px, py + 1.65, pz + 0.18), (1.9, 0.7, 0.07), 0, uv_madeira)
    objeto_geo(pb, geo3, "placa_vau")
    info["placas"][-1][2] = round(pz + 0.23, 3)


# ------------------------------------------------------------------ máscara do chão e mapa
def mascara():
    from PIL import Image, ImageDraw, ImageFilter
    PX = 2048
    K = PX / EP.TAM

    def p(x, z):
        return ((x - EP.ORIGEM) * K, (z - EP.ORIGEM) * K)
    pedra = Image.new("L", (PX, PX), 0)
    terra = Image.new("L", (PX, PX), 0)
    casa = Image.new("L", (PX, PX), 0)
    dp, dt, dc = ImageDraw.Draw(pedra), ImageDraw.Draw(terra), ImageDraw.Draw(casa)

    def disco(d, x, z, r, v=255):
        cx, cy = p(x, z)
        d.ellipse([cx - r * K, cy - r * K, cx + r * K, cy + r * K], fill=v)
    pts = PL.estrada
    dt.line([p(x, z) for x, z in pts], fill=255, width=int(EP.LARG * K), joint="curve")
    for x, z in pts[::5]:
        disco(dt, x, z, EP.LARG / 2)
    # beiradas gastas (manchas de terra perto da estrada)
    for x, z in pts[::7]:
        if R.random() < 0.5:
            disco(dt, x + R.uniform(-3, 3), z + R.uniform(-3, 3), R.uniform(1.0, 2.2), 150)
    for nome, r in (("fazenda", 8.0), ("acampamento", 7.5), ("carroca", 3.2), ("barreira", 5.0), ("moinho", 3.6)):
        cx, cz = EP.PLATOS[nome][:2]
        disco(dt, cx, cz + (3.5 if nome == "fazenda" else 0), r, 210)
    tc = EP.PLATOS["torre"]
    disco(dp, tc[0], tc[1], 5.0, 190)
    disco(dt, tc[0], tc[1], 7.5, 120)
    # trilha da estrada até o acampamento e até a torre
    for a, c in (((40, 47), (40, 66)), ((64, 46), (74, 82))):
        dt.line([p(*a), p(*c)], fill=170, width=int(2.0 * K))
    for nome, cx, cz, g, W, D in info["pisos"]:
        t = math.radians(g)
        cs = []
        for ax, az in ((-W / 2, -D / 2), (W / 2, -D / 2), (W / 2, D / 2), (-W / 2, D / 2)):
            cs.append(p(cx + ax * math.cos(t) + az * math.sin(t), cz - ax * math.sin(t) + az * math.cos(t)))
        dc.polygon(cs, fill=255)
    disco(dc, tc[0], tc[1], 4.0)
    mc = info["mercador"]
    disco(dc, mc[0] - 1.5, mc[2], 2.5)
    pedra = pedra.filter(ImageFilter.GaussianBlur(2.5))
    terra = terra.filter(ImageFilter.GaussianBlur(3.0))
    casa = casa.filter(ImageFilter.GaussianBlur(1.5))
    Image.merge("RGB", (pedra, terra, casa)).save(os.path.join(RAIZ, "aventura", "texturas", "estrada_mascara.png"))
    print("mascara ok")


def main():
    global PL
    PL = EP.Plano()
    PL.salvar()
    EP.salvar_json(PL)
    VA.PL = PL
    kit.limpar()
    for p in ("Wall_UnevenBrick_Straight", "Prop_ExteriorBorder_Straight1", "Floor_WoodDark", "Prop_Wagon", "Prop_WoodenFence_Single"):
        kit.peca(p)
    print("MATS", sorted(m.name for m in bpy.data.materials))
    ponte()
    placa(-3.0, 46.4)
    fazenda()
    moinho()
    carroca()
    cercas()
    torre()
    acampamento()
    barreira()
    kit.materiais_leves()
    kit.vidro_opaco()
    finais = []
    for k, b in enumerate(blocos):
        if not b.objs:
            continue
        finais.append(kit.juntar(b.objs, "parte_%03d" % k))
    extras = VA.extras
    tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in finais + extras)
    print("BLOCOS", len(finais), "TRIANGULOS", tris)
    os.makedirs(SAIDA, exist_ok=True)
    bpy.ops.object.select_all(action='DESELECT')
    for o in finais + extras:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(SAIDA, "estrada.gltf"), export_format='GLTF_SEPARATE',
                              export_texture_dir="tex", use_selection=True, export_apply=True, export_yup=True,
                              export_animations=False, export_image_format='AUTO')
    info["colisoes"] = VA.colisoes
    json.dump(info, open(os.path.join(DADOS, "estrada.json"), "w"), ensure_ascii=False)
    print("COLISOES", len(VA.colisoes), "LUZES", len(info["luzes"]), "PLACAS", len(info["placas"]))
    mascara()


def texturas_da_vila():
    """o gltf aponta para aventura/modelos/arinar/tex quando a textura é a mesma (o repositório não duplica)"""
    import shutil
    g = os.path.join(SAIDA, "estrada.gltf")
    j = json.load(open(g))
    vila = os.path.join(RAIZ, "aventura", "modelos", "arinar", "tex")
    for im in j.get("images", []):
        nome = os.path.basename(im["uri"])
        if os.path.exists(os.path.join(vila, nome)):
            os.remove(os.path.join(SAIDA, im["uri"]))
            im["uri"] = "../arinar/tex/" + nome
    json.dump(j, open(g, "w"))


main()
import subprocess
subprocess.run(["python3", "-I", os.path.join(os.path.dirname(os.path.abspath(__file__)), "otimizar_gltf.py"),
                os.path.join(SAIDA, "estrada.gltf")])
texturas_da_vila()
