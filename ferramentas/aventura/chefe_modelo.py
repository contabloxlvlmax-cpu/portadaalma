# Soulgate Aventura — modelo do CHEFE "Vorhal, o Cavaleiro Uivante" (versão 2, feito à mão no Blender).
# Desenho próprio, no estilo dos heróis do jogo (Guardião, Oráculo, Dutra): formas arredondadas e grossas,
# proporções estilizadas e cor "pintada" nos vértices (luz de cima, sombra embaixo, bordas claras, ruído leve).
# Armadura inteira em placas presas aos ossos do esqueleto do herói (25 ossos -> mesmas animações),
# cota de malha por baixo, capa carmesim rasgada, gola de pele, elmo fechado com chifres e fenda de brasa
# e o ESPADÃO na mão direita (a lâmina aponta para -Y no repouso, como a espada do herói).
#
# Uso: python3 -I ferramentas/aventura/chefe_modelo.py   (gera aventura/modelos/chefe/vorhal.glb)

import bpy, bmesh, math, os, random
from mathutils import Vector, Matrix, noise
from mathutils.bvhtree import BVHTree

RAIZ = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
ENTRADA = os.path.join(RAIZ, "modelos", "herois", "n.glb")
SAIDA = os.path.join(RAIZ, "aventura", "modelos", "chefe", "vorhal.glb")
random.seed(3)

ACO = (0.20, 0.22, 0.28)        # aço azulado escuro
ACO2 = (0.29, 0.31, 0.37)
MALHA = (0.12, 0.12, 0.14)
OURO = (0.74, 0.54, 0.26)
CARMIM = (0.52, 0.07, 0.07)
COURO = (0.28, 0.16, 0.09)
PELE = (0.24, 0.20, 0.18)
CHIFRE = (0.88, 0.82, 0.68)
LAMINA = (0.64, 0.66, 0.72)
BRASA = (1.0, 0.45, 0.1)

arm = None
P = {}
pecas = []
brasas = []
VERT = Matrix.Rotation(math.radians(90), 4, 'X')      # torno: eixo local Y -> para cima (Z do Blender)


# ---------------------------------------------------------------- formas
def frame(origem, eixo, frente=Vector((0, -1, 0))):
    """matriz com Y ao longo do eixo e Z para a 'frente'"""
    y = Vector(eixo).normalized()
    f = Vector(frente)
    z = f - y * f.dot(y)
    if z.length < 1e-4:
        z = Vector((0, 0, 1)) - y * y.z
    z.normalize()
    x = y.cross(z)
    m = Matrix((x, y, z)).transposed().to_4x4()
    m.translation = origem
    return m


def torno(bm, perfil, seg=20, m=Matrix(), escala_x=1.0, escala_z=1.0, arco=None, fechar=True):
    """sólido de revolução em volta do Y local. perfil = [(raio, y), ...]"""
    cheio = arco is None
    a0, a1 = (0.0, math.tau) if cheio else arco
    n = seg if cheio else seg + 1
    aneis = []
    for r, y in perfil:
        aneis.append([bm.verts.new(m @ Vector((math.cos(a0 + (a1 - a0) * k / seg) * r * escala_x, y,
                                                 math.sin(a0 + (a1 - a0) * k / seg) * r * escala_z))) for k in range(n)])
    for i in range(len(aneis) - 1):
        for k in range(seg):
            bm.faces.new((aneis[i][k], aneis[i][(k + 1) % n], aneis[i + 1][(k + 1) % n], aneis[i + 1][k]))
    if fechar and cheio:
        if perfil[0][0] > 1e-4:
            bm.faces.new(list(reversed(aneis[0])))
        if perfil[-1][0] > 1e-4:
            bm.faces.new(aneis[-1])


def cubo(bm, m, tam, chanfro=0.0):
    r = bmesh.ops.create_cube(bm, size=1.0)
    vs = r["verts"]
    bmesh.ops.scale(bm, vec=tam, verts=vs)
    if chanfro > 0:
        es = list({e for v in vs for e in v.link_edges})
        res = bmesh.ops.bevel(bm, geom=vs + es, offset=chanfro, segments=2, affect='EDGES')
        vs = list({v for f in res["faces"] for v in f.verts} | {v for v in vs if v.is_valid})
    vs = [v for v in vs if v.is_valid]
    for v in vs:
        v.co = m @ v.co


def nova_peca(nome, osso, construir, cor, brilho=False, suave=True, pesos=None, ouro_borda=False):
    me = bpy.data.meshes.new(nome)
    o = bpy.data.objects.new(nome, me)
    bpy.context.scene.collection.objects.link(o)
    bm = bmesh.new()
    construir(bm)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = suave
    bm.to_mesh(me)
    bm.free()
    o["cor"] = cor
    o["ouro_borda"] = ouro_borda
    if pesos is None:
        o.vertex_groups.new(name=osso).add(list(range(len(me.vertices))), 1.0, 'REPLACE')
    else:
        pesos(o)
    o.parent = arm
    o.modifiers.new("Armature", 'ARMATURE').object = arm
    (brasas if brilho else pecas).append(o)
    return o


# ---------------------------------------------------------------- pintura
ARVORE = None
DIRS = []


def preparar_oclusao():
    """árvore com todas as peças (para escurecer os cantos e as dobras: sombra 'pintada')"""
    global ARVORE, DIRS
    bm = bmesh.new()
    for o in pecas + brasas:
        bm.from_mesh(o.data)
    ARVORE = BVHTree.FromBMesh(bm)
    bm.free()
    random.seed(9)
    while len(DIRS) < 14:
        v = Vector((random.uniform(-1, 1), random.uniform(-1, 1), random.uniform(-1, 1)))
        if 0.2 < v.length <= 1.0:
            DIRS.append(v.normalized())


def oclusao(p, n):
    tot, acerto = 0, 0.0
    for d in DIRS:
        if d.dot(n) <= 0.05:
            d = -d
        if d.dot(n) <= 0.05:
            continue
        tot += 1
        hit = ARVORE.ray_cast(p + n * 0.006, d, 0.15)
        if hit[0] is not None:
            acerto += 1.0 - hit[3] / 0.15 * 0.6
    return acerto / max(tot, 1)


def pintar(o):
    me = o.data
    base = Vector(o["cor"])
    cor = me.color_attributes.new("Color", 'FLOAT_COLOR', 'POINT')
    zs = [v.co.z for v in me.vertices]
    z0, z1 = min(zs), max(zs) + 1e-6
    viz = [[] for _ in me.vertices]
    conta = {}
    for f in me.polygons:
        for ek in f.edge_keys:
            conta[ek] = conta.get(ek, 0) + 1
    borda_aberta = [False] * len(me.vertices)
    for ek, c in conta.items():
        if c == 1:
            borda_aberta[ek[0]] = borda_aberta[ek[1]] = True
    for e in me.edges:
        a, b = e.vertices
        viz[a].append(b)
        viz[b].append(a)
    for i, v in enumerate(me.vertices):
        n = v.normal
        luz = 0.70 + 0.32 * max(n.z, -0.4) + 0.06 * (-n.y)
        alt = 0.86 + 0.14 * ((v.co.z - z0) / (z1 - z0))
        conv = 0.0
        if viz[i]:
            media = sum((me.vertices[j].co for j in viz[i]), Vector()) / len(viz[i])
            conv = max(-0.2, min(0.3, (v.co - media).dot(n) * 50.0))
        ao = oclusao(v.co, n)
        k = (luz * alt + conv + noise.noise(v.co * 9.0) * 0.05) * (1.0 - 0.45 * ao)
        c = base * k
        if borda_aberta[i]:
            c = c * 0.55
        if o["ouro_borda"] and conv > 0.16:
            c = c.lerp(Vector(OURO) * (0.95 + conv), min(1.0, (conv - 0.08) * 6.0))
        cor.data[i].color = (min(c.x, 1), min(c.y, 1), min(c.z, 1), 1.0)


# ---------------------------------------------------------------- elmo
def elmo():
    cab = P["Head"]

    def casco(bm):
        perfil = [(0.165, -0.09), (0.18, -0.06), (0.195, 0.02), (0.205, 0.12), (0.2, 0.22), (0.18, 0.3),
                  (0.14, 0.36), (0.08, 0.39), (0.0, 0.4)]
        antes = set(bm.verts)
        torno(bm, perfil, 28, Matrix.Translation(cab) @ VERT, 0.95, 1.12)
        for v in bm.verts:
            if v in antes:
                continue
            rel = v.co - cab
            if rel.y < 0:          # máscara avança na frente, com uma aresta no meio (nariz)
                v.co.y -= 0.03 * max(0.0, 1.0 - abs(rel.x) / 0.19) + 0.025 * max(0.0, 1.0 - abs(rel.x) / 0.05)
        torno(bm, [(0.14, 0.0), (0.18, -0.05), (0.21, -0.11), (0.19, -0.14)], 24,
              Matrix.Translation(cab + Vector((0, 0.0, -0.06))) @ VERT, 1.05, 1.05)     # gorjal

    def crista(bm):
        # arco de ouro por cima do elmo (da testa até a nuca)
        pts = []
        for k in range(14):
            a = math.radians(-80 + k * 12.3)
            pts.append(cab + Vector((0, math.sin(a) * 0.205 * 1.12 * 1.0, 0.17 + math.cos(a) * 0.235)))
        for i in range(len(pts) - 1):
            d = pts[i + 1] - pts[i]
            torno(bm, [(0.0, 0.0), (0.022, 0.0), (0.022, d.length), (0.0, d.length)], 6, frame(pts[i], d, Vector((1, 0, 0))), 1.0, 0.6)

    def chifres(bm):
        for s in (-1, 1):
            base = cab + Vector((s * 0.17, -0.02, 0.25))
            d = Vector((s * 1.0, -0.1, 0.15)).normalized()
            curva = Vector((s * -0.5, -1.0, 0.9))
            p = base.copy()
            aneis = []
            passos = 12
            for i in range(passos + 1):
                t = i / passos
                raio = 0.068 * (1 - t) ** 0.85 + 0.004
                lado = d.cross(Vector((0, 0, 1)))
                lado = lado.normalized() if lado.length > 0.1 else Vector((1, 0, 0))
                cima = lado.cross(d).normalized()
                aneis.append([bm.verts.new(p + (lado * math.cos(k / 10 * math.tau) + cima * math.sin(k / 10 * math.tau)) * raio) for k in range(10)])
                p = p + d * (0.6 / passos)
                d = (d + curva * (1.5 / passos)).normalized()
            for i in range(passos):
                for k in range(10):
                    bm.faces.new((aneis[i][k], aneis[i][(k + 1) % 10], aneis[i + 1][(k + 1) % 10], aneis[i + 1][k]))
            bm.faces.new(list(reversed(aneis[0])))
            bm.faces.new(aneis[-1])

    def aneis_chifre(bm):
        for s in (-1, 1):
            base = cab + Vector((s * 0.17, -0.02, 0.25))
            torno(bm, [(0.075, -0.02), (0.088, 0.0), (0.075, 0.03)], 12, frame(base, Vector((s * 1.0, -0.1, 0.15))))

    def fenda(bm):
        c = cab + Vector((0, -0.255, 0.18))
        for sx in (-1, 1):       # olhos: fendas inclinadas (cara brava)
            cubo(bm, Matrix.Translation(c + Vector((sx * 0.062, 0, 0))) @ Matrix.Rotation(sx * math.radians(-12), 4, 'Y'), (0.085, 0.03, 0.026))
        for k in range(4):       # respiros
            cubo(bm, Matrix.Translation(c + Vector(((k - 1.5) * 0.034, 0.012, -0.1))), (0.014, 0.03, 0.05))

    nova_peca("elmo", "Head", casco, ACO2)
    nova_peca("elmo_crista", "Head", crista, OURO)
    nova_peca("elmo_chifres", "Head", chifres, CHIFRE)
    nova_peca("elmo_aneis", "Head", aneis_chifre, OURO)
    nova_peca("elmo_fenda", "Head", fenda, BRASA, brilho=True, suave=False)


# ---------------------------------------------------------------- ombreiras
def ombreiras():
    for lado, s in (("Left", 1), ("Right", -1)):
        base = P[lado + "Arm"]
        camadas = ((0.06, 0.2, 0.14), (-0.04, 0.185, 0.12), (-0.13, 0.165, 0.1))

        def m_de(i, dz, s=s, base=base):
            c = base + Vector((s * (0.05 + i * 0.012), 0.0, dz))
            return Matrix.Translation(c) @ Matrix.Rotation(s * math.radians(34), 4, 'Y') @ VERT

        def construir(bm):
            for i, (dz, r, alt) in enumerate(camadas):
                perfil = [(math.sin(k / 7 * math.pi * 0.5) * r, math.cos(k / 7 * math.pi * 0.5) * alt) for k in range(8)]
                perfil.append((r * 1.02, -0.02))
                torno(bm, perfil, 22, m_de(i, dz), 1.0, 1.12)

        def borda(bm):
            for i, (dz, r, alt) in enumerate(camadas[:1]):
                torno(bm, [(r * 0.99, -0.03), (r * 1.07, -0.012), (r * 1.01, 0.008)], 22, m_de(i, dz), 1.0, 1.12)

        def espinhos(bm):
            for k, (dz, dy) in enumerate(((0.19, 0.0), (0.14, -0.1), (0.14, 0.1))):
                c = base + Vector((s * 0.1, dy, dz))
                torno(bm, [(0.045, 0.0), (0.03, 0.08), (0.0, 0.2 - k * 0.05)], 8, frame(c, Vector((s * 0.45, dy * 2, 1.0))))

        nova_peca("ombreira_" + lado, lado + "Arm", construir, ACO2)
        nova_peca("ombreira_borda_" + lado, lado + "Arm", borda, OURO)
        nova_peca("ombreira_espinhos_" + lado, lado + "Arm", espinhos, ACO)


# ---------------------------------------------------------------- tronco
def peso_altura(nomes):
    def f(o):
        gs = {n: o.vertex_groups.new(name=n) for n, _ in nomes}
        for v in o.data.vertices:
            z = v.co.z
            if z >= nomes[0][1]:
                gs[nomes[0][0]].add([v.index], 1.0, 'REPLACE')
                continue
            if z <= nomes[-1][1]:
                gs[nomes[-1][0]].add([v.index], 1.0, 'REPLACE')
                continue
            for k in range(len(nomes) - 1):
                (na, za), (nb, zb) = nomes[k], nomes[k + 1]
                if zb <= z <= za:
                    w = (z - zb) / max(za - zb, 1e-4)
                    gs[na].add([v.index], w, 'REPLACE')
                    gs[nb].add([v.index], 1 - w, 'REPLACE')
                    break
    return f


def tronco():
    h, sp, sp1, sp2 = P["Hips"], P["Spine"], P["Spine1"], P["Spine2"]
    nomes = [("Spine2", sp2.z + 0.05), ("Spine1", sp1.z + 0.02), ("Spine", sp.z), ("Hips", h.z + 0.05)]

    def peitoral(bm):
        perfil = [(0.19, 0.0), (0.215, 0.06), (0.245, 0.15), (0.26, 0.24), (0.255, 0.31), (0.22, 0.37), (0.14, 0.41), (0.1, 0.42)]
        antes = set(bm.verts)
        torno(bm, perfil, 28, Matrix.Translation(Vector((0, 0.01, sp1.z - 0.05))) @ VERT, 1.18, 0.84)
        for v in bm.verts:
            if v not in antes and v.co.y < -0.04:
                v.co.y -= 0.04 * max(0.0, 1 - abs(v.co.x) / 0.27) * max(0.0, 1 - abs(v.co.z - sp2.z) / 0.25)

    def barriga(bm):
        for i in range(3):
            z0 = sp.z + 0.02 - i * 0.065
            torno(bm, [(0.205 - i * 0.004, 0.0), (0.218 - i * 0.004, 0.035), (0.206 - i * 0.004, 0.07)], 24,
                  Matrix.Translation(Vector((0, 0.01, z0))) @ VERT, 1.13, 0.8)

    def malha(bm):
        torno(bm, [(0.17, 0.0), (0.185, 0.2), (0.2, 0.45), (0.15, 0.6)], 16,
              Matrix.Translation(Vector((0, 0.01, h.z - 0.12))) @ VERT, 1.1, 0.85)

    def cinto(bm):
        torno(bm, [(0.212, 0.0), (0.224, 0.02), (0.224, 0.07), (0.212, 0.09)], 24,
              Matrix.Translation(Vector((0, 0.01, h.z - 0.01))) @ VERT, 1.13, 0.82)

    def fivela(bm):
        cubo(bm, Matrix.Translation(Vector((0, -0.19, h.z + 0.035))), (0.11, 0.035, 0.1), 0.012)

    def emblema(bm):
        c = Vector((0, -0.272, sp2.z + 0.03))
        torno(bm, [(0.0, 0.0), (0.045, 0.0), (0.045, 0.012), (0.0, 0.018)], 12, frame(c, Vector((0, -1, 0)), Vector((0, 0, 1))))
        for k in range(8):
            a = k / 8 * math.tau
            d = Vector((math.cos(a), 0, math.sin(a)))
            cubo(bm, Matrix.Translation(c + d * 0.072) @ Matrix.Rotation(-a + math.pi / 2, 4, 'Y'), (0.018, 0.012, 0.05))

    def moldura(bm):
        c = Vector((0, -0.266, sp2.z + 0.03))
        torno(bm, [(0.105, -0.006), (0.125, 0.0), (0.108, 0.01)], 18, frame(c, Vector((0, -1, 0)), Vector((0, 0, 1))))

    nova_peca("malha_tronco", "Spine", malha, MALHA, pesos=peso_altura(nomes))
    nova_peca("peitoral", "Spine2", peitoral, ACO, pesos=peso_altura(nomes))
    nova_peca("barriga", "Spine", barriga, ACO2, pesos=peso_altura(nomes))
    nova_peca("cinto", "Hips", cinto, COURO)
    nova_peca("fivela", "Hips", fivela, OURO)
    nova_peca("emblema", "Spine2", emblema, BRASA, brilho=True)
    nova_peca("emblema_moldura", "Spine2", moldura, OURO)


def saia():
    h = P["Hips"]

    def placas(bm):
        for fila, (z, alt, r) in enumerate(((h.z - 0.03, 0.15, 0.235), (h.z - 0.15, 0.17, 0.25))):
            for k in range(7):
                if fila == 1 and k in (0, 6):
                    continue
                a = math.radians(-60 + k * 50)
                torno(bm, [(r, 0.0), (r + 0.03, -alt)], 6, Matrix.Translation(Vector((0, 0.01, z))) @ VERT,
                      1.13, 0.83, arco=(a - math.radians(25), a + math.radians(25)), fechar=False)
        geo = bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=0.012)

    def peso_saia(o):
        gh = o.vertex_groups.new(name="Hips")
        gl = o.vertex_groups.new(name="LeftUpLeg")
        gr = o.vertex_groups.new(name="RightUpLeg")
        for v in o.data.vertices:
            baixo = max(0.0, min(1.0, (h.z - v.co.z) / 0.3))
            lado = max(0.0, min(1.0, abs(v.co.x) / 0.18))
            wl = baixo * 0.75 * lado
            gh.add([v.index], 1.0 - wl, 'REPLACE')
            (gl if v.co.x > 0 else gr).add([v.index], wl, 'REPLACE')

    nova_peca("saia", "Hips", placas, ACO2, pesos=peso_saia, ouro_borda=True)


# ---------------------------------------------------------------- braços e pernas
def bracos():
    for lado, s in (("Left", 1), ("Right", -1)):
        a0, a1 = P[lado + "Arm"], P[lado + "ForeArm"]
        f1 = P[lado + "Hand"]
        La, Lf = (a1 - a0).length, (f1 - a1).length

        def braco(bm, a0=a0, a1=a1, La=La):
            torno(bm, [(0.0, 0.06), (0.088, 0.08), (0.092, La * 0.5), (0.082, La * 0.95), (0.0, La * 0.97)], 14, frame(a0, a1 - a0))

        def cotovelo(bm, a1=a1, f1=f1, s=s):
            torno(bm, [(0.0, -0.08), (0.065, -0.06), (0.09, 0.0), (0.065, 0.06), (0.0, 0.08)], 12, frame(a1, f1 - a1))
            torno(bm, [(0.0, 0.0), (0.05, 0.02), (0.0, 0.12)], 8, frame(a1 + Vector((s * 0.02, 0.05, 0)), Vector((s * 0.25, 0.9, -0.25))))

        def antebraco(bm, a1=a1, f1=f1, Lf=Lf):
            torno(bm, [(0.0, 0.05), (0.078, 0.06), (0.084, Lf * 0.45), (0.076, Lf * 0.78), (0.1, Lf * 0.84),
                       (0.106, Lf * 0.92), (0.0, Lf * 0.93)], 14, frame(a1, f1 - a1))

        def manopla(bm, a1=a1, f1=f1):
            m = frame(f1, f1 - a1)
            torno(bm, [(0.0, -0.01), (0.062, 0.0), (0.07, 0.07), (0.06, 0.13), (0.0, 0.16)], 12, m, 1.1, 0.75)
            for k in range(4):
                torno(bm, [(0.0, 0.0), (0.018, 0.01), (0.017, 0.08), (0.0, 0.095)], 6,
                      m @ Matrix.Translation(Vector(((k - 1.5) * 0.031, 0.14, -0.01))) @ Matrix.Rotation(math.radians(-25), 4, 'X'))

        def malha_b(bm, a0=a0, a1=a1, La=La):
            torno(bm, [(0.0, -0.02), (0.072, 0.0), (0.066, La), (0.0, La + 0.02)], 10, frame(a0, a1 - a0))

        nova_peca("braco_" + lado, lado + "Arm", braco, ACO)
        nova_peca("malha_braco_" + lado, lado + "Arm", malha_b, MALHA)
        nova_peca("cotovelo_" + lado, lado + "ForeArm", cotovelo, ACO2)
        nova_peca("antebraco_" + lado, lado + "ForeArm", antebraco, ACO)
        nova_peca("punho_" + lado, lado + "ForeArm", lambda bm, a1=a1, f1=f1, Lf=Lf: torno(bm, [(0.1, Lf * 0.835), (0.112, Lf * 0.88), (0.104, Lf * 0.925)], 14, frame(a1, f1 - a1)), OURO)
        nova_peca("manopla_" + lado, lado + "Hand", manopla, ACO2)


def pernas():
    for lado, s in (("Left", 1), ("Right", -1)):
        c0, c1 = P[lado + "UpLeg"], P[lado + "Leg"]
        k1 = P[lado + "Foot"]
        dedo = P[lado + "ToeBase"]
        Lc, Lk = (c1 - c0).length, (k1 - c1).length

        def coxa(bm, c0=c0, c1=c1, Lc=Lc):
            torno(bm, [(0.0, 0.02), (0.125, 0.05), (0.135, Lc * 0.35), (0.115, Lc * 0.8), (0.1, Lc * 0.95), (0.0, Lc * 0.97)], 14, frame(c0, c1 - c0), 1.0, 1.05)

        def joelho(bm, c1=c1, k1=k1):
            torno(bm, [(0.0, -0.09), (0.075, -0.07), (0.1, 0.0), (0.075, 0.07), (0.0, 0.09)], 12, frame(c1 + Vector((0, -0.05, 0)), k1 - c1), 1.0, 0.9)
            torno(bm, [(0.0, 0.0), (0.03, 0.01), (0.0, 0.07)], 8, frame(c1 + Vector((0, -0.13, 0.0)), Vector((0, -1, 0.15))))

        def canela(bm, c1=c1, k1=k1, Lk=Lk):
            torno(bm, [(0.0, 0.04), (0.092, 0.06), (0.108, Lk * 0.3), (0.092, Lk * 0.7), (0.108, Lk * 0.92), (0.0, Lk * 0.95)], 14, frame(c1, k1 - c1), 1.0, 1.1)

        def bota(bm, k1=k1):
            torno(bm, [(0.0, 0.0), (0.105, 0.0), (0.115, 0.06), (0.105, 0.16), (0.0, 0.17)], 14,
                  Matrix.Translation(Vector((k1.x, k1.y + 0.02, 0.0))) @ VERT, 1.0, 1.2)
            for i in range(3):
                torno(bm, [(0.078 - i * 0.008, -0.045), (0.083 - i * 0.008, 0.0), (0.072 - i * 0.008, 0.045)], 10,
                      frame(Vector((k1.x, k1.y - 0.1 - i * 0.07, 0.07 - i * 0.014)), Vector((0, -1, -0.15)), Vector((0, 0, 1))), 1.0, 0.7)
            torno(bm, [(0.0, 0.0), (0.062, 0.0), (0.0, 0.06)], 10, frame(Vector((k1.x, k1.y - 0.3, 0.035)), Vector((0, -1, -0.1)), Vector((0, 0, 1))), 1.0, 0.6)

        def peso_bota(o, lado=lado, k1=k1):
            gp = o.vertex_groups.new(name=lado + "Foot")
            gd = o.vertex_groups.new(name=lado + "ToeBase")
            for v in o.data.vertices:
                w = max(0.0, min(1.0, (k1.y - 0.12 - v.co.y) / 0.08))
                gp.add([v.index], 1.0 - w, 'REPLACE')
                gd.add([v.index], w, 'REPLACE')

        nova_peca("coxa_" + lado, lado + "UpLeg", coxa, ACO)
        nova_peca("joelho_" + lado, lado + "Leg", joelho, ACO2)
        nova_peca("canela_" + lado, lado + "Leg", canela, ACO)
        nova_peca("canela_aro_" + lado, lado + "Leg", lambda bm, c1=c1, k1=k1, Lk=Lk: torno(bm, [(0.094, 0.05), (0.104, 0.075), (0.098, 0.1)], 14, frame(c1, k1 - c1), 1.0, 1.1), OURO)
        nova_peca("bota_" + lado, lado + "Foot", bota, ACO2, pesos=peso_bota)


# ---------------------------------------------------------------- capa e gola
def capa():
    sp2, h = P["Spine2"], P["Hips"]

    def pano(bm):
        cols, rows = 16, 14
        topo, baixo = sp2.z + 0.17, 0.14
        grade = []
        for j in range(rows + 1):
            t = j / rows
            linha = []
            for i in range(cols + 1):
                u = i / cols * 2 - 1
                z = topo + (baixo - topo) * t
                if j == rows:
                    z += (0.5 + 0.5 * math.sin(i * 2.3)) * 0.13 * (0.5 + random.random())
                larg = 0.27 + 0.22 * t
                y = 0.24 + 0.15 * t - 0.05 * (1 - u * u) + 0.03 * math.sin(u * 7 + t * 3) * t
                linha.append(bm.verts.new(Vector((u * larg, y, z))))
            grade.append(linha)
        for j in range(rows):
            for i in range(cols):
                if j == rows - 1 and i % 5 == 2:
                    continue
                bm.faces.new((grade[j][i], grade[j][i + 1], grade[j + 1][i + 1], grade[j + 1][i]))
        bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=0.014)

    nomes = [("Spine2", sp2.z + 0.1), ("Spine1", P["Spine1"].z), ("Spine", P["Spine"].z), ("Hips", h.z)]
    nova_peca("capa", "Spine2", pano, CARMIM, pesos=peso_altura(nomes))

    def gola(bm):
        c = Vector((0, 0.03, sp2.z + 0.15))
        for k in range(24):
            a = k / 24 * math.tau
            d = Vector((math.cos(a) * 1.3, math.sin(a) * 0.95, 0))
            tufo = Vector((d.x * 0.55, d.y * 0.55, 0.4 + 0.3 * random.random())).normalized()
            torno(bm, [(0.0, -0.02), (0.065, 0.0), (0.055, 0.05), (0.0, 0.1 + 0.06 * random.random())], 6, frame(c + d * 0.2, tufo))

    nova_peca("gola", "Spine2", gola, PELE)


# ---------------------------------------------------------------- espadão
def espadao():
    pega = P["RightHand"] + Vector((-0.04, -0.01, -0.02))

    def lamina(bm):
        L, larg, esp, y0 = 1.42, 0.088, 0.02, -0.2
        pts = [(0.0, larg * 1.05), (-0.12, larg), (-L * 0.86, larg * 0.92), (-L, 0.0), (-L * 0.86, -larg * 0.92), (-0.12, -larg), (0.0, -larg * 1.05)]
        topo = [bm.verts.new(pega + Vector((0, y0 + y, z))) for y, z in pts]
        fr = [bm.verts.new(pega + Vector((esp, y0 + y, z * 0.45))) for y, z in pts]
        tr = [bm.verts.new(pega + Vector((-esp, y0 + y, z * 0.45))) for y, z in pts]
        for lado in (fr, tr):
            for i in range(len(pts) - 1):
                q = (topo[i], topo[i + 1], lado[i + 1], lado[i])
                bm.faces.new(q if lado is fr else tuple(reversed(q)))
            bm.faces.new(lado if lado is fr else list(reversed(lado)))
        bm.faces.new((topo[0], topo[-1], tr[-1], tr[0]))
        bm.faces.new((topo[-1], topo[0], fr[0], fr[-1]))

    def guarda(bm):
        for s in (-1, 1):
            pts = [pega + Vector((0, -0.17 + 0.08 * (i / 8) ** 2, s * (0.04 + 0.25 * i / 8))) for i in range(9)]
            for i in range(8):
                d = pts[i + 1] - pts[i]
                r0, r1 = 0.032 - 0.016 * i / 8, 0.032 - 0.016 * (i + 1) / 8
                torno(bm, [(0.0, 0.0), (r0, 0.0), (r1, d.length), (0.0, d.length)], 8, frame(pts[i], d))
        torno(bm, [(0.0, -0.05), (0.05, -0.03), (0.056, 0.03), (0.0, 0.05)], 10, frame(pega + Vector((0, -0.17, 0)), Vector((1, 0, 0))))
        torno(bm, [(0.0, -0.035), (0.042, -0.02), (0.047, 0.01), (0.0, 0.05)], 10, frame(pega + Vector((0, 0.2, 0)), Vector((0, 1, 0))))

    def cabo(bm):
        torno(bm, [(0.0, -0.17), (0.026, -0.165), (0.024, 0.0), (0.026, 0.18), (0.0, 0.19)], 10, frame(pega, Vector((0, 1, 0))))

    def runas(bm):
        for i in range(6):
            cubo(bm, Matrix.Translation(pega + Vector((0, -0.36 - i * 0.18, 0))), (0.046, 0.09, 0.016))

    nova_peca("espadao_lamina", "RightHand", lamina, LAMINA, suave=False)
    nova_peca("espadao_guarda", "RightHand", guarda, OURO)
    nova_peca("espadao_cabo", "RightHand", cabo, COURO)
    nova_peca("espadao_runas", "RightHand", runas, BRASA, brilho=True, suave=False)


# ---------------------------------------------------------------- montagem
def material(nome, emissivo=False):
    mat = bpy.data.materials.new(nome)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    if emissivo:
        bsdf.inputs["Base Color"].default_value = (*BRASA, 1.0)
        bsdf.inputs["Emission Color"].default_value = (1.0, 0.42, 0.08, 1.0)
        bsdf.inputs["Emission Strength"].default_value = 3.0
    else:
        attr = nt.nodes.new("ShaderNodeVertexColor")
        attr.layer_name = "Color"
        nt.links.new(attr.outputs["Color"], bsdf.inputs["Base Color"])
        bsdf.inputs["Roughness"].default_value = 0.6
    return mat


def juntar(objs, nome):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    objs[0].name = nome
    return objs[0]


def main():
    global arm
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=ENTRADA)
    arm = [o for o in bpy.data.objects if o.type == 'ARMATURE'][0]
    for o in list(bpy.data.objects):
        if o.type == 'MESH':
            bpy.data.objects.remove(o)
    for b in arm.data.bones:
        P[b.name] = arm.matrix_world @ b.head_local
    elmo()
    ombreiras()
    tronco()
    saia()
    bracos()
    pernas()
    capa()
    espadao()
    preparar_oclusao()
    for o in pecas:
        pintar(o)
    mat = material("vorhal_cores")
    brilho = material("vorhal_brasa", True)
    for o in pecas:
        o.data.materials.append(mat)
    for o in brasas:
        o.data.materials.append(brilho)
    corpo = juntar(pecas, "vorhal")
    luz = juntar(brasas, "vorhal_brasa")
    print("TRIANGULOS", sum(len(p.vertices) - 2 for p in corpo.data.polygons) + sum(len(p.vertices) - 2 for p in luz.data.polygons))
    os.makedirs(os.path.dirname(SAIDA), exist_ok=True)
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.export_scene.gltf(filepath=SAIDA, export_format='GLB', use_selection=True, export_animations=False,
                              export_skins=True, export_def_bones=False)
    print("SAIDA", SAIDA)


main()
