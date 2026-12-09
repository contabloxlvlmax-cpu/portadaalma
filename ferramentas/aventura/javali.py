# Soulgate Aventura — JAVALI CORROMPIDO (1º inimigo do prólogo), feito no Blender 5.3 a partir do
# "Pig" do Farm Animals Pack da Quaternius (CC0, domínio público: opengameart.org/content/lowpoly-animated-farm-animal-pack).
# O que este script faz:
#   - pelo escuro, cascos pretos;
#   - presas curvas, olhos (o jogo faz brilhar), crina de espinhos e CRISTAIS violeta nas costas
#     (pedaços das almas dos deuses que caíram e corromperam os bichos) — cada peça presa ao osso mais perto;
#   - animações novas: "Cavar" (aviso: raspa a pata no chão, cabeça baixa) e "Ataque" (cabeçada para cima com as presas);
#   - exporta aventura/modelos/inimigos/javali.glb com todas as animações (Idle, Walk, WalkSlow, Run, Jump, Death, Cavar, Ataque).
# Uso: blender -b Pig.blend --factory-startup -P ferramentas/aventura/javali.py -- --saida aventura/modelos/inimigos/javali.glb
import bpy, bmesh, math, sys
from mathutils import Vector, Matrix, Quaternion

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
SAIDA = args[args.index("--saida") + 1] if "--saida" in args else "//javali.glb"

arm = bpy.data.objects["Armature"]
pig = bpy.data.objects["Pig"]
pig.name = "Javali"
cena = bpy.context.scene
cena.render.fps = 24


def linear(h):
    """cor sRGB #rrggbb -> linear"""
    c = [int(h[i:i + 2], 16) / 255.0 for i in (1, 3, 5)]
    return tuple(((x + 0.055) / 1.055) ** 2.4 if x > 0.04045 else x / 12.92 for x in c) + (1.0,)


def material(nome, cor, rug=0.8):
    """material limpo: só Principled -> Saída (os originais têm 3 saídas e um Diffuse que o glTF ignora = branco)"""
    m = bpy.data.materials.get(nome) or bpy.data.materials.new(nome)
    nos = m.node_tree.nodes
    nos.clear()
    bsdf = nos.new("ShaderNodeBsdfPrincipled")
    saida = nos.new("ShaderNodeOutputMaterial")
    saida.is_active_output = True
    m.node_tree.links.new(bsdf.outputs["BSDF"], saida.inputs["Surface"])
    bsdf.inputs["Base Color"].default_value = linear(cor)
    bsdf.inputs["Roughness"].default_value = rug
    m.diffuse_color = linear(cor)
    return m


# ---------------------------------------------------------------- materiais
pelo = pig.material_slots[0].material
pelo.name = "Pelo"
material("Pelo", "#5e4642", 0.9)
casco = pig.material_slots[1].material
casco.name = "Casco"
material("Casco", "#16100f", 0.7)
for nome, cor, rug in (("Presa", "#e8dcc0", 0.45), ("Cristal", "#9a4dff", 0.2), ("Olho", "#ff3a5a", 0.3), ("Crina", "#1c1416", 0.95)):
    pig.data.materials.append(material(nome, cor, rug))
IDX = {s.material.name: i for i, s in enumerate(pig.material_slots)}

# ---------------------------------------------------------------- peças novas (bmesh) presas ao osso mais perto
OSSOS_CORPO = ["Head", "Neck", "Shoulders", "Torso", "Hips", "Back"]


def osso_mais_perto(p):
    melhor, dmin = "Torso", 1e9
    for n in OSSOS_CORPO:
        b = arm.data.bones[n]
        a, c = b.head_local, b.tail_local
        ab = c - a
        t = max(0.0, min(1.0, (p - a).dot(ab) / ab.length_squared))
        d = (p - (a + ab * t)).length
        if d < dmin:
            melhor, dmin = n, d
    return melhor


pecas = []   # (lista de vértices, faces, material, osso)


def cone(base, direcao, comp, raio, lados=5, curva=Vector((0, 0, 0)), segs=3):
    """cone curvo: anéis que afinam ao longo de 'direcao' + 'curva'"""
    direcao = direcao.normalized()
    lado = direcao.cross(Vector((0, 0, 1)))
    if lado.length < 0.01:
        lado = Vector((1, 0, 0))
    lado.normalize()
    cima = lado.cross(direcao).normalized()
    vs, fs = [], []
    for s in range(segs):
        t = s / segs
        c = base + direcao * comp * t + curva * (t * t)
        r = raio * (1.0 - t)
        for k in range(lados):
            ang = 2 * math.pi * k / lados
            vs.append(c + (lado * math.cos(ang) + cima * math.sin(ang)) * r)
    ponta = base + direcao * comp + curva
    vs.append(ponta)
    for s in range(segs - 1):
        for k in range(lados):
            a = s * lados + k
            b = s * lados + (k + 1) % lados
            fs.append((a, b, b + lados, a + lados))
    ult = (segs - 1) * lados
    for k in range(lados):
        fs.append((ult + k, ult + (k + 1) % lados, len(vs) - 1))
    fs.append(tuple(range(lados - 1, -1, -1)))   # tampa da base
    return vs, fs


def cristal(base, direcao, comp, raio):
    """cristal de 6 lados com ponta (prisma + pirâmide)"""
    direcao = direcao.normalized()
    lado = direcao.cross(Vector((0, 1, 0)))
    if lado.length < 0.01:
        lado = Vector((1, 0, 0))
    lado.normalize()
    cima = lado.cross(direcao).normalized()
    vs, fs = [], []
    for anel, (t, r) in enumerate(((0.0, raio * 0.8), (0.72, raio))):
        c = base + direcao * comp * t
        for k in range(6):
            ang = 2 * math.pi * k / 6
            vs.append(c + (lado * math.cos(ang) + cima * math.sin(ang)) * r)
    vs.append(base + direcao * comp)
    for k in range(6):
        fs.append((k, (k + 1) % 6, 6 + (k + 1) % 6, 6 + k))
        fs.append((6 + k, 6 + (k + 1) % 6, 12))
    fs.append(tuple(range(5, -1, -1)))
    return vs, fs


# presas: saem do focinho, para frente/fora, curvando para cima
for sx in (-1, 1):
    v, f = cone(Vector((0.5 * sx, -4.72, 2.2)), Vector((0.32 * sx, -0.75, 0.25)), 1.0, 0.16, 6,
                curva=Vector((0.08 * sx, 0.15, 0.75)), segs=4)
    pecas.append((v, f, "Presa", "Head"))
# olhos
for sx in (-1, 1):
    c = Vector((0.66 * sx, -4.05, 3.2))
    s = 0.13
    v = [c + Vector((dx * 0.06 * sx, dy * s, dz * s * 0.75)) for dx in (-1, 1) for dy in (-1, 1) for dz in (-1, 1)]
    f = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    pecas.append((v, f, "Olho", "Head"))
# crina: espinhos ao longo do lombo, deitados para trás
TOPO = {-2.6: 4.05, -2.0: 4.25, -1.4: 4.33, -0.8: 4.4, -0.2: 4.5, 0.4: 4.55, 1.0: 4.52, 1.6: 4.5}
for i, (y, z) in enumerate(TOPO.items()):
    alt = 0.75 if -1.5 < y < 0.6 else 0.5
    v, f = cone(Vector((0.0, y, z - 0.12)), Vector((0.0, 0.55, 1.0)), alt, 0.2, 4, segs=2)
    pecas.append((v, f, "Crina", None))
# cristais violeta saindo das costas (a corrupção)
for base, d, comp, r in (((0.35, -0.5, 4.3), (0.25, 0.15, 1.0), 1.25, 0.24),
                         ((-0.4, 0.3, 4.35), (-0.3, -0.1, 1.0), 1.0, 0.2),
                         ((0.15, 1.3, 4.3), (0.1, 0.35, 1.0), 0.85, 0.17),
                         ((-0.25, -1.4, 4.15), (-0.2, -0.25, 1.0), 0.7, 0.15)):
    v, f = cristal(Vector(base), Vector(d), comp, r)
    pecas.append((v, f, "Cristal", None))

bm = bmesh.new()
bm.from_mesh(pig.data)
dvl = bm.verts.layers.deform.verify()
grupos = {g.name: g.index for g in pig.vertex_groups}
for vs, fs, mat, osso in pecas:
    novos = [bm.verts.new(p) for p in vs]
    centro = sum(vs, Vector()) / len(vs)
    o = osso or osso_mais_perto(centro)
    for nv in novos:
        nv[dvl][grupos[o]] = 1.0
    for f in fs:
        try:
            face = bm.faces.new([novos[i] for i in f])
            face.material_index = IDX[mat]
            face.smooth = False
        except ValueError:
            pass
bm.normal_update()
bm.to_mesh(pig.data)
bm.free()
pig.data.update()

# ---------------------------------------------------------------- animações novas
M = {b.name: b.matrix_local.to_3x3().normalized() for b in arm.data.bones}


def rot_local(osso, eixo, graus):
    """rotação no espaço do esqueleto -> rotation_quaternion do osso"""
    R = Matrix.Rotation(math.radians(graus), 3, Vector(eixo))
    m = M[osso]
    return (m.inverted() @ R @ m).to_quaternion()


def loc_local(osso, delta):
    return M[osso].inverted() @ Vector(delta)


def nova_acao(nome, quadros):
    arm.animation_data_create()
    act = bpy.data.actions.new(nome)
    act.use_fake_user = True
    arm.animation_data.action = act
    # tudo no lugar (rest) no começo e no fim: nada "vaza" de outra animação
    for f in (0, quadros):
        cena.frame_set(f)
        for pb in arm.pose.bones:
            pb.location = (0, 0, 0)
            pb.rotation_quaternion = (1, 0, 0, 0)
            pb.scale = (1, 1, 1)
            for c in ("location", "rotation_quaternion", "scale"):
                pb.keyframe_insert(c, frame=f)
    return act


def chave(f, poses):
    """poses: {osso: {"rot": (eixo, graus) ou [(eixo, graus), ...], "loc": (dx, dy, dz)}}"""
    cena.frame_set(f)
    for osso, p in poses.items():
        pb = arm.pose.bones[osso]
        if "rot" in p:
            rs = p["rot"] if isinstance(p["rot"], list) else [p["rot"]]
            q = Quaternion()
            for eixo, g in rs:
                q = rot_local(osso, eixo, g) @ q
            pb.rotation_quaternion = q
            pb.keyframe_insert("rotation_quaternion", frame=f)
        if "loc" in p:
            pb.location = loc_local(osso, p["loc"])
            pb.keyframe_insert("location", frame=f)


X = (1, 0, 0)
Z = (0, 0, 1)
Y = (0, 1, 0)
# Cavar (aviso da investida, em loop): corpo baixo e para trás, cabeça baixa e sacudindo, pata da frente direita raspa o chão
nova_acao("Cavar", 30)
base = {"Body": {"loc": (0, 0.25, -0.25)}, "Neck": {"rot": (X, 14)}, "Head": {"rot": (X, 10)}}
# meia volta com a pata direita, meia com a esquerda: levanta, crava na frente, arrasta para trás
R = ((0, (0, 0, 0)), (4, (0, -0.6, 0.9)), (8, (0, -0.9, 0.0)), (13, (0, 1.1, 0.0)), (15, (0, 0, 0)))
for f, pe in R:
    chave(f, {"FrontFoot.R": {"loc": pe}})
    chave(f + 15, {"FrontFoot.L": {"loc": pe}})
for f, cab in ((0, 0), (4, 6), (8, -4), (13, 5), (19, 6), (23, -4), (28, 5), (30, 0)):
    poses = dict(base)
    poses["Head"] = {"rot": [(X, 12 + cab), (Z, cab * 1.2)]}
    chave(f, poses)
# Ataque: abaixa (prepara) -> estoca para frente e joga as presas para cima -> volta
nova_acao("Ataque", 20)
chave(0, {"Body": {"loc": (0, 0, 0)}, "Neck": {"rot": (X, 0)}, "Head": {"rot": (X, 0)}})
chave(4, {"Body": {"loc": (0, 0.35, -0.3)}, "Neck": {"rot": (X, 22)}, "Head": {"rot": (X, 18)}})
chave(8, {"Body": {"loc": (0, -0.9, 0.05)}, "Neck": {"rot": (X, -22)}, "Head": {"rot": (X, -30)}})
chave(11, {"Body": {"loc": (0, -0.95, 0.1)}, "Neck": {"rot": (X, -26)}, "Head": {"rot": (X, -34)}})
chave(20, {"Body": {"loc": (0, 0, 0)}, "Neck": {"rot": (X, 0)}, "Head": {"rot": (X, 0)}})
arm.animation_data.action = bpy.data.actions["Idle"]

# ---------------------------------------------------------------- exportar
for a in bpy.data.actions:
    a.use_fake_user = True
for o in bpy.context.view_layer.objects:
    o.select_set(False)
arm.select_set(True)
pig.select_set(True)
bpy.context.view_layer.objects.active = arm
saida = bpy.path.abspath(SAIDA)
res = bpy.ops.export_scene.gltf(filepath=saida, export_format="GLB", use_selection=True,
                                export_animation_mode="ACTIONS", export_force_sampling=True,
                                export_apply=False, export_yup=True, export_morph=False)
print("EXPORT", res, saida)
print("ACOES", [a.name for a in bpy.data.actions])
print("TRIS", sum(len(p.vertices) - 2 for p in pig.data.polygons))
bpy.ops.wm.save_as_mainfile(filepath=bpy.path.abspath("//javali.blend"), copy=True)
