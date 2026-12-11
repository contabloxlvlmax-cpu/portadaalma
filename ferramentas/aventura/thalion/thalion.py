# Thalion — modelo feito à mão (peça por peça) em cima do esqueleto "Heroi" do guardiao.glb.
# blender -b --factory-startup -P thalion.py -- ENTRADA.glb SAIDA.glb rosto.png
import bpy, bmesh, sys, math
from mathutils import Vector, Matrix

args = sys.argv[sys.argv.index("--") + 1:]
ENTRADA, SAIDA, ROSTO = args[0], args[1], args[2]

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=ENTRADA)
arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
velho = bpy.data.objects.get("heroi_malha")
if velho:
    bpy.data.objects.remove(velho, do_unlink=True)
B = {b.name: (b.head_local.copy(), b.tail_local.copy()) for b in arm.data.bones}
def H(n): return B[n][0]

def srgb(c):  # o jogo lê a cor do vértice como sRGB (vertex_color_is_srgb), então guarda a cor como está
    return tuple(c) + (1.0,)

PELE = (0.93, 0.75, 0.63)
CABELO = (0.40, 0.21, 0.10)
CABELO_ESC = (0.27, 0.13, 0.06)
JAQUETA = (0.47, 0.45, 0.20)
JAQUETA_ESC = (0.36, 0.34, 0.15)
CAMISA = (0.16, 0.19, 0.15)
METAL = (0.78, 0.79, 0.81)
METAL_ESC = (0.55, 0.56, 0.6)
COURO = (0.38, 0.23, 0.13)
COURO_CLARO = (0.50, 0.32, 0.18)
CALCA = (0.27, 0.23, 0.18)
BOTA = (0.47, 0.29, 0.16)
BOTA_ESC = (0.34, 0.20, 0.11)
FIVELA = (0.72, 0.72, 0.70)

partes = []   # (objeto, ossos permitidos)

def novo_obj(nome, bm):
    me = bpy.data.meshes.new(nome)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(nome, me)
    bpy.context.scene.collection.objects.link(o)
    return o

def pintar(o, fn):
    me = o.data
    at = me.color_attributes.get("Color") or me.color_attributes.new("Color", "FLOAT_COLOR", "CORNER")
    for p in me.polygons:
        cen = p.center
        for li in p.loop_indices:
            v = me.vertices[me.loops[li].vertex_index].co
            at.data[li].color = srgb(fn(v, cen, p.normal))

def loft(nome, pts, rad, nseg=16, ref=Vector((1, 0, 0)), tampa=(True, True), arco=None, cor=None, ossos=None, fechar_forma=None):
    """Tubo por anéis. pts: centros; rad: (rx, ry) por anel. arco=(a0,a1) faz só um pedaço (placa)."""
    bm = bmesh.new()
    aneis = []
    n = len(pts)
    for i, c in enumerate(pts):
        c = Vector(c)
        t = (Vector(pts[min(i + 1, n - 1)]) - Vector(pts[max(i - 1, 0)])).normalized()
        s = (ref - t * ref.dot(t)).normalized()
        f = t.cross(s)
        rx, ry = rad[i][0], rad[i][1]
        anel = []
        cnt = nseg if arco is None else nseg + 1
        for k in range(cnt):
            a = (2 * math.pi * k / nseg) if arco is None else (arco[0] + (arco[1] - arco[0]) * k / nseg)
            ca, sa = math.cos(a), math.sin(a)
            if fechar_forma:
                ca, sa = fechar_forma(ca, sa, i)
            anel.append(bm.verts.new(c + s * rx * ca + f * ry * sa))
        aneis.append(anel)
    cnt = len(aneis[0])
    for i in range(n - 1):
        for k in range(cnt if arco is None else cnt - 1):
            k2 = (k + 1) % cnt
            bm.faces.new((aneis[i][k], aneis[i][k2], aneis[i + 1][k2], aneis[i + 1][k]))
    if arco is None:
        if tampa[0]:
            bm.faces.new(list(reversed(aneis[0])))
        if tampa[1]:
            bm.faces.new(aneis[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    o = novo_obj(nome, bm)
    if cor:
        pintar(o, cor if callable(cor) else (lambda v, c, nn, cc=cor: cc))
    partes.append((o, ossos))
    return o

def esfera(nome, centro, esc, cor, ossos, u=16, v=10, rot=None, corte=None):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=u, v_segments=v, radius=1.0)
    if corte:
        bmesh.ops.delete(bm, geom=[vv for vv in bm.verts if corte(vv.co)], context="VERTS")
    for vv in bm.verts:
        vv.co = Vector((vv.co.x * esc[0], vv.co.y * esc[1], vv.co.z * esc[2]))
        if rot:
            vv.co = rot @ vv.co
        vv.co += Vector(centro)
    o = novo_obj(nome, bm)
    pintar(o, cor if callable(cor) else (lambda v, c, nn, cc=cor: cc))
    partes.append((o, ossos))
    return o

def caixa(nome, centro, tam, cor, ossos, rot=None, bisel=0.008):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for vv in bm.verts:
        vv.co = Vector((vv.co.x * tam[0], vv.co.y * tam[1], vv.co.z * tam[2]))
        if rot:
            vv.co = rot @ vv.co
        vv.co += Vector(centro)
    if bisel:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bisel, segments=2, affect="EDGES", profile=0.5)
    o = novo_obj(nome, bm)
    pintar(o, cor if callable(cor) else (lambda v, c, nn, cc=cor: cc))
    partes.append((o, ossos))
    return o

def lerp(a, b, t): return a + (b - a) * t

# ------------------------------------------------------------------ TRONCO (jaqueta curta + camisa escura na abertura)
TR = [  # z, rx, ry, y do centro
    (0.86, 0.150, 0.105, -0.005),
    (0.93, 0.150, 0.100, -0.005),
    (1.00, 0.140, 0.095, -0.003),
    (1.07, 0.140, 0.095, 0.0),
    (1.15, 0.155, 0.102, 0.0),
    (1.24, 0.172, 0.110, 0.005),
    (1.31, 0.180, 0.108, 0.01),
    (1.36, 0.170, 0.100, 0.015),
    (1.40, 0.120, 0.085, 0.02),
    (1.425, 0.065, 0.060, 0.025),
]
def raio_tronco(z):
    for i in range(len(TR) - 1):
        if TR[i][0] <= z <= TR[i + 1][0]:
            t = (z - TR[i][0]) / (TR[i + 1][0] - TR[i][0])
            return (lerp(TR[i][1], TR[i + 1][1], t), lerp(TR[i][2], TR[i + 1][2], t), lerp(TR[i][3], TR[i + 1][3], t))
    return TR[-1][1:] if z > TR[-1][0] else TR[0][1:]

def cor_tronco(v, c, nn):
    z = c.z
    if z < 0.965:
        return CALCA
    abertura = 0.022 + max(0.0, 1.30 - z) * 0.11
    if c.y < -0.03 and abs(c.x) < abertura and z < 1.36:
        return CAMISA
    if z < 1.0 and z >= 0.965:
        return JAQUETA_ESC
    return JAQUETA
loft("tronco", [(0, t[3], t[0]) for t in TR], [(t[1], t[2]) for t in TR], nseg=24, ref=Vector((1, 0, 0)),
     tampa=(True, False), cor=cor_tronco, ossos=["Hips", "Spine", "Spine1", "Spine2", "Neck", "LeftUpLeg", "RightUpLeg"])

# barra da jaqueta (borda grossa um pouco para fora, na cintura)
loft("barra_jaqueta", [(0, -0.003, 0.995), (0, -0.003, 1.03)], [(0.150, 0.104), (0.148, 0.103)], nseg=24,
     tampa=(False, False), cor=JAQUETA_ESC, ossos=["Hips", "Spine"])

# cinto + fivela + bolsinha
loft("cinto", [(0, -0.004, 0.955), (0, -0.004, 0.985)], [(0.157, 0.110), (0.156, 0.109)], nseg=24,
     tampa=(False, False), cor=COURO, ossos=["Hips"])
caixa("fivela", (0.035, -0.112, 0.970), (0.04, 0.012, 0.03), FIVELA, ["Hips"], bisel=0.004)
caixa("bolsa", (-0.150, -0.075, 0.925), (0.075, 0.045, 0.085), COURO_CLARO, ["Hips"],
      rot=Matrix.Rotation(math.radians(-30), 3, "Z"), bisel=0.012)
caixa("bolsa_tampa", (-0.153, -0.081, 0.955), (0.078, 0.05, 0.03), COURO, ["Hips"],
      rot=Matrix.Rotation(math.radians(-30), 3, "Z"), bisel=0.008)

# peitoral de metal (placa sobre o peito) — pedaço de tubo na frente, um pouco maior que o tronco
pz = [1.15, 1.20, 1.26, 1.31, 1.35, 1.375]
prad = []
pc = []
for z in pz:
    rx, ry, yc = raio_tronco(z)
    prad.append((rx * 0.98 + 0.012, ry + 0.022))
    pc.append((0, yc, z))
placa = loft("peitoral", pc, prad, nseg=14, arco=(math.radians(-150), math.radians(-30)),
             cor=lambda v, c, nn: METAL if c.z > 1.18 else METAL_ESC, ossos=["Spine1", "Spine2"])
for v in placa.data.vertices:
    lado_x = min(1.0, abs(v.co.x) / 0.16)
    zb = 1.15 + 0.075 * lado_x ** 1.6           # borda de baixo sobe para os lados
    zt = 1.375 - 0.03 * lado_x ** 2             # borda de cima arredonda
    t = (v.co.z - 1.15) / (1.375 - 1.15)
    nz = zb + (zt - zb) * t
    rx, ry, yc = raio_tronco(nz)
    ang = math.atan2(v.co.y - yc, v.co.x)
    # cume no meio: a frente fica um pouco mais para fora no centro
    cume = 0.012 * max(0.0, 1 - abs(v.co.x) / 0.05)
    v.co = Vector((math.cos(ang) * (rx + 0.014), yc + math.sin(ang) * (ry + 0.022 + cume), nz))
sol = placa.modifiers.new("s", "SOLIDIFY"); sol.thickness = 0.012; sol.offset = 1

# gola alta em pé
loft("gola", [(0, 0.02, 1.405), (0, 0.022, 1.45), (0, 0.024, 1.49)], [(0.078, 0.072), (0.074, 0.068), (0.078, 0.072)],
     nseg=18, tampa=(False, False), cor=JAQUETA, ossos=["Neck", "Spine2"])

# alça de couro na diagonal (ombro esquerdo -> quadril direito) por cima do peitoral
alca = []
for i in range(9):
    t = i / 8
    z = lerp(1.39, 0.99, t)
    x = lerp(0.13, -0.15, t)
    rx, ry, yc = raio_tronco(z)
    a = math.atan2(-1.0, x / max(rx, 0.01))
    ang = math.atan2(-ry * 1.0, 0) if False else None
    # ponto na superfície da frente: resolve y pelo elipse
    u = max(-0.98, min(0.98, x / (rx + 0.03)))
    y = yc - (ry + 0.03) * math.sqrt(1 - u * u)
    alca.append((x, y, z))
loft("alca", alca, [(0.018, 0.006)] * len(alca), nseg=6, ref=Vector((0, -1, 0)), cor=COURO, ossos=["Spine2", "Spine1", "Spine", "Hips"])

# ------------------------------------------------------------------ PESCOÇO + CABEÇA (rosto em textura) + ORELHAS
loft("pescoco", [(0, 0.02, 1.40), (0, 0.012, 1.47), (0, 0.005, 1.55)], [(0.048, 0.048), (0.046, 0.046), (0.05, 0.054)],
     nseg=12, tampa=(False, False), cor=PELE, ossos=["Neck", "Head"])

HC = Vector((0.0, -0.008, 1.652))
KC = 1.13
def forma_cabeca(co):
    x, y, z = co.x, co.y, co.z
    if z < 0:  # parte de baixo: queixo fino e um pouco para frente
        k = -z
        x *= 1 - 0.38 * k ** 1.6
        y *= 1 - 0.22 * k ** 1.4
        if y < 0:
            y -= 0.10 * k ** 2
    return Vector((x * 0.112 * KC, y * 0.122 * KC, z * (0.135 if z > 0 else 0.125) * KC))
bm = bmesh.new()
bmesh.ops.create_uvsphere(bm, u_segments=28, v_segments=18, radius=1.0)
for vv in bm.verts:
    vv.co = forma_cabeca(vv.co) + HC
cab = novo_obj("cabeca", bm)
me = cab.data
uv = me.uv_layers.new(name="UVMap")
for p in me.polygons:
    for li in p.loop_indices:
        co = me.vertices[me.loops[li].vertex_index].co
        xo = co.x / KC; zo = 1.695 + (co.z - HC.z) / KC
        uv.data[li].uv = ((xo + 0.13) / 0.26, (zo - 1.55) / 0.30)
pintar(cab, lambda v, c, nn: PELE)
partes.append((cab, ["Head", "Neck"]))
for lado in (1, -1):
    esfera("orelha", (lado * 0.122, 0.010, 1.635), (0.018, 0.03, 0.038), PELE, ["Head"], u=8, v=6)

# ------------------------------------------------------------------ CABELO castanho espetado
def cor_cabelo(v, c, nn):
    return CABELO if nn.z > -0.2 else CABELO_ESC
# calota (cobre topo, trás e lados; deixa a testa e o rosto livres)
def corte_calota(co):
    # tira a frente-baixo (rosto) e o fundo
    return (co.z < -0.15 and co.y < 0.2) or (co.z < -0.6) or (co.y < -0.35 and co.z < 0.5)
esfera("calota", HC + Vector((0, 0.01, 0.014)), (0.121 * KC, 0.133 * KC, 0.142 * KC), cor_cabelo, ["Head"], u=24, v=14, corte=corte_calota)

def mecha(base, direcao, comp, raio, achata=0.55, cai=0.35):
    d = Vector(direcao).normalized()
    pts, rr = [], []
    seg = 5
    for i in range(seg + 1):
        t = i / seg
        curva = Vector((0, 0, -cai * comp * t * t))  # as pontas caem
        pts.append(Vector(base) + d * comp * t + curva)
        r = raio * (1 - t) ** 0.85 + 0.002
        rr.append((r, r * achata))
    ref = Vector((0, 0, 1)) if abs(d.z) < 0.8 else Vector((1, 0, 0))
    loft("mecha", pts, rr, nseg=6, ref=ref, tampa=(True, False), cor=cor_cabelo, ossos=["Head"])

import random
rnd = random.Random(7)
R = Vector((0.121 * KC, 0.133 * KC, 0.142 * KC))
def na_calota(dirv, folga=0.0):
    return HC + Vector((0, 0.01, 0.014)) + Vector((dirv.x * (R.x + folga), dirv.y * (R.y + folga), dirv.z * (R.z + folga)))
# camadas desarrumadas: saem da calota e caem para trás e para baixo (cabelo médio, não espetado)
for anel, (el, n, comp, cai) in enumerate([(0.95, 6, 0.09, 0.9), (0.6, 11, 0.11, 1.1), (0.25, 13, 0.12, 1.3), (-0.15, 12, 0.10, 1.2)]):
    for i in range(n):
        a = 2 * math.pi * (i + 0.5 * (anel % 2)) / n + rnd.uniform(-0.12, 0.12)
        dirv = Vector((math.cos(a) * math.cos(el), math.sin(a) * math.cos(el), math.sin(el)))
        if dirv.y < -0.55 and el < 0.7:
            continue  # rosto fica livre (a franja cuida da testa)
        if el < 0 and dirv.y < -0.1:
            continue
        base = na_calota(dirv, -0.008)
        saida = Vector((dirv.x * 0.9, dirv.y * 0.9 + 0.25, max(dirv.z, 0.1) * 0.6 - 0.15))
        mecha(base, saida, comp * rnd.uniform(0.85, 1.15), 0.045, cai=cai)
# franja: mechas grossas caindo sobre a testa até perto das sobrancelhas, abertas para os lados
for x, comp, inc in [(-0.085, 0.085, -0.5), (-0.055, 0.075, -0.3), (-0.025, 0.08, -0.12), (0.005, 0.07, 0.05), (0.035, 0.08, 0.2), (0.065, 0.075, 0.35), (0.09, 0.085, 0.55)]:
    base = HC + Vector((x * KC, -0.098 * KC, 0.125 * KC))
    mecha(base, (inc, -0.55, -0.85), comp, 0.04, achata=0.45, cai=0.25)
# mechas do lado (na frente das orelhas) e nuca
for lado in (1, -1):
    mecha(HC + Vector((lado * 0.118 * KC, -0.045, 0.06)), (lado * 0.2, -0.1, -1.0), 0.12, 0.036, cai=0.1)
    mecha(HC + Vector((lado * 0.115 * KC, 0.04, 0.07)), (lado * 0.35, 0.3, -1.0), 0.12, 0.04, cai=0.1)
for x in (-0.07, -0.025, 0.025, 0.07):
    mecha(HC + Vector((x, 0.125 * KC, -0.01)), (x * 1.5, 0.35, -1.0), 0.11, 0.04, cai=0.1)

# ------------------------------------------------------------------ BRAÇOS (manga bufante, punho, mão)
for lado, L in ((1, "Left"), (-1, "Right")):
    om = H(L + "Arm"); co = H(L + "ForeArm"); mao = H(L + "Hand")
    ombro_ini = Vector((lado * 0.15, 0.02, 1.37))
    eixo1 = (co - om)
    eixo2 = (mao - co)
    pts = [ombro_ini, om + Vector((0, 0, 0.02)), om + eixo1 * 0.35, om + eixo1 * 0.75, co,
           co + eixo2 * 0.3, co + eixo2 * 0.6, co + eixo2 * 0.82, co + eixo2 * 0.9]
    rad = [(0.07, 0.07), (0.072, 0.07), (0.066, 0.064), (0.062, 0.06), (0.062, 0.06),
           (0.07, 0.068), (0.072, 0.07), (0.058, 0.056), (0.046, 0.046)]
    def cor_manga(v, c, nn, mao=mao, co=co):
        return JAQUETA
    loft("manga", pts, rad, nseg=14, ref=Vector((0, 1, 0)), tampa=(True, False), cor=JAQUETA,
         ossos=[L + "Shoulder", L + "Arm", L + "ForeArm", "Spine2"])
    # punho (dobra escura)
    loft("punho", [co + eixo2 * 0.80, co + eixo2 * 0.93], [(0.052, 0.05), (0.05, 0.048)], nseg=14, ref=Vector((0, 1, 0)),
         cor=JAQUETA_ESC, ossos=[L + "ForeArm", L + "Hand"])
    # mão: pulso, palma e dedos juntos (luva de pele) + polegar
    dmao = (mao - co).normalized()
    p0 = co + eixo2 * 0.92
    mpts = [p0, mao + dmao * 0.025, mao + dmao * 0.08, mao + dmao * 0.14, mao + dmao * 0.18]
    mrad = [(0.034, 0.03), (0.042, 0.024), (0.048, 0.022), (0.044, 0.019), (0.026, 0.013)]
    loft("mao", mpts, mrad, nseg=10, ref=Vector((0, 1, 0)), cor=PELE, ossos=[L + "Hand", L + "ForeArm"])
    polegar = [mao + dmao * 0.03 + Vector((0, -0.025, 0)), mao + dmao * 0.06 + Vector((0, -0.045, 0)), mao + dmao * 0.085 + Vector((0, -0.05, 0))]
    loft("polegar", polegar, [(0.016, 0.016), (0.014, 0.014), (0.009, 0.009)], nseg=8, ref=Vector((1, 0, 0)),
         cor=PELE, ossos=[L + "Hand"])
    # tira de couro no braço
    loft("tira_braco", [om + eixo1 * 0.48, om + eixo1 * 0.56], [(0.068, 0.066), (0.067, 0.065)], nseg=14,
         ref=Vector((0, 1, 0)), tampa=(False, False), cor=COURO, ossos=[L + "Arm"])

# ombreira de metal no ombro ESQUERDO (dele)
om = H("LeftArm")
esfera("ombreira", om + Vector((0.02, 0.005, 0.03)), (0.085, 0.095, 0.06), lambda v, c, nn: METAL if nn.z > 0.2 else METAL_ESC,
       ["LeftShoulder", "LeftArm"], u=16, v=10, rot=Matrix.Rotation(math.radians(-28), 3, "Y"), corte=lambda co: co.z < -0.25)
esfera("ombreira2", om + Vector((0.045, 0.005, -0.01)), (0.07, 0.085, 0.045), METAL_ESC,
       ["LeftArm"], u=14, v=8, rot=Matrix.Rotation(math.radians(-40), 3, "Y"), corte=lambda co: co.z < -0.2)

# ------------------------------------------------------------------ PERNAS (calça) e BOTAS altas
for lado, L in ((1, "Left"), (-1, "Right")):
    a = H(L + "UpLeg"); j = H(L + "Leg"); p = H(L + "Foot"); t = H(L + "ToeBase")
    coxa = j - a
    canela = p - j
    pts = [a + Vector((-lado * 0.012, 0, 0.05)), a, a + coxa * 0.35, a + coxa * 0.7, j, j + canela * 0.18, j + canela * 0.3]
    rad = [(0.092, 0.095), (0.088, 0.09), (0.08, 0.083), (0.068, 0.07), (0.062, 0.064), (0.058, 0.06), (0.056, 0.058)]
    loft("calca", pts, rad, nseg=16, ref=Vector((1, 0, 0)), tampa=(False, True), cor=CALCA,
         ossos=["Hips", L + "UpLeg", L + "Leg"])
    # bota: cano largo dobrado em cima, fino no tornozelo
    bpts = [j + canela * 0.12, j + canela * 0.2, j + canela * 0.28, j + canela * 0.5, j + canela * 0.75, j + canela * 0.95, p + Vector((0, 0, -0.04))]
    brad = [(0.07, 0.072), (0.072, 0.074), (0.066, 0.068), (0.06, 0.062), (0.054, 0.056), (0.05, 0.055), (0.054, 0.068)]
    def cor_bota(v, c, nn, topo=(j + canela * 0.24).z):
        return BOTA_ESC if c.z > topo else BOTA
    loft("bota", bpts, brad, nseg=16, ref=Vector((1, 0, 0)), tampa=(False, False), cor=cor_bota,
         ossos=[L + "Leg", L + "Foot"])
    # pé da bota: do calcanhar até a ponta, achatado
    fz = 0.035
    fp = [Vector((p.x, p.y + 0.075, fz)), Vector((p.x, p.y + 0.02, fz + 0.005)), Vector((p.x + lado * 0.004, t.y + 0.06, fz)),
          Vector((t.x, t.y, fz - 0.003)), Vector((t.x, t.y - 0.05, fz - 0.006)), Vector((t.x, t.y - 0.075, fz - 0.008))]
    frad = [(0.05, 0.045), (0.055, 0.05), (0.052, 0.04), (0.05, 0.032), (0.042, 0.026), (0.022, 0.016)]
    loft("pe", fp, frad, nseg=14, ref=Vector((1, 0, 0)), cor=lambda v, c, nn: BOTA_ESC if c.z < 0.012 else BOTA,
         ossos=[L + "Foot", L + "ToeBase"])
    # sola
    caixa("sola", (lerp(p.x, t.x, 0.5), lerp(p.y + 0.075, t.y - 0.07, 0.5), 0.008), (0.1, abs((p.y + 0.09) - (t.y - 0.08)), 0.016),
          BOTA_ESC, [L + "Foot", L + "ToeBase"], bisel=0.006)

# ------------------------------------------------------------------ juntar, aplicar modificadores, pesos por distância aos ossos
bpy.context.view_layer.update()
def dist_seg(p, a, b):
    ab = b - a
    t = max(0.0, min(1.0, (p - a).dot(ab) / max(ab.length_squared, 1e-9)))
    return (p - (a + ab * t)).length
for o, ossos in partes:
    for m in list(o.modifiers):
        bpy.context.view_layer.objects.active = o
        with bpy.context.temp_override(object=o, active_object=o):
            bpy.ops.object.modifier_apply(modifier=m.name)
    grupos = {n: o.vertex_groups.new(name=n) for n in ossos}
    for v in o.data.vertices:
        ds = []
        for n in ossos:
            a, b = B[n]
            ds.append((dist_seg(v.co, a, b), n))
        ds.sort()
        top = ds[:3]
        ws = [(1.0 / max(d, 0.01) ** 4, n) for d, n in top]
        s = sum(w for w, _ in ws)
        for w, n in ws:
            if w / s > 0.02:
                grupos[n].add([v.index], w / s, "REPLACE")
# materiais: tudo com a cor do vértice; a parte da frente da cabeça usa a textura do rosto
mat_cor = bpy.data.materials.new("thalion_cores")
nt = mat_cor.node_tree
bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
ca = nt.nodes.new("ShaderNodeVertexColor"); ca.layer_name = "Color"
nt.links.new(ca.outputs["Color"], bsdf.inputs["Base Color"])
bsdf.inputs["Roughness"].default_value = 0.75
mat_rosto = bpy.data.materials.new("thalion_rosto")
nt = mat_rosto.node_tree
bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
tex = nt.nodes.new("ShaderNodeTexImage"); tex.image = bpy.data.images.load(ROSTO)
nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
bsdf.inputs["Roughness"].default_value = 0.8
for o, _ in partes:
    o.data.materials.append(mat_cor)
    o.data.materials.append(mat_rosto)
    if o.name.startswith("cabeca"):
        for p in o.data.polygons:
            if p.normal.y < -0.25 and p.center.z > 1.53:
                p.material_index = 1
    for p in o.data.polygons:
        p.use_smooth = True
# UV vazio nas outras partes (para juntar sem perder o UV da cabeça)
for o, _ in partes:
    if not o.data.uv_layers:
        o.data.uv_layers.new(name="UVMap")
objs = [o for o, _ in partes]
bpy.ops.object.select_all(action="DESELECT")
for o in objs:
    o.select_set(True)
bpy.context.view_layer.objects.active = objs[0]
with bpy.context.temp_override(active_object=objs[0], selected_editable_objects=objs, selected_objects=objs):
    bpy.ops.object.join()
corpo = objs[0]
corpo.name = "thalion_malha"
corpo.parent = arm
mod = corpo.modifiers.new("Armature", "ARMATURE"); mod.object = arm
tris = sum(len(p.vertices) - 2 for p in corpo.data.polygons)
print("TRIS", tris, "DIM", tuple(round(v, 3) for v in corpo.dimensions))
bpy.ops.wm.save_as_mainfile(filepath=SAIDA.replace(".glb", ".blend"))
bpy.ops.export_scene.gltf(filepath=SAIDA, export_format="GLB", export_animation_mode="ACTIONS",
                          export_vertex_color="ACTIVE", export_yup=True)
print("EXPORTADO", SAIDA)
