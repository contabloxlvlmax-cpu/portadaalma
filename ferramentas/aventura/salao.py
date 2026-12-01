# Soulgate Aventura — SALÃO DO UIVO: a arena do chefe Vorhal (ruína de um coliseu ao entardecer).
# Montado com o "Medieval Village MegaKit", o "Fantasy Props MegaKit" e o "Stylized Nature MegaKit"
# (Quaternius, CC0) por kit.py. Saída: aventura/modelos/salao/salao.gltf + aventura/dados/salao.json
# (paredes para colisão, tochas, rochas, portão de névoa e onde o herói e o chefe começam).
#
# Uso: python3 -I ferramentas/aventura/salao.py

import sys, os, math, json, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import kit
kit.REDUCAO[:0] = [("DeadTree", 0.35), ("TwistedTree", 0.3), ("Torch_Metal", 0.5), ("WeaponStand", 0.4)]

RAIZ = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SAIDA = os.path.join(RAIZ, "aventura", "modelos", "salao")
DADOS = os.path.join(RAIZ, "aventura", "dados")

N = 56                                    # pedaços de muro (2 m cada) no círculo
R = 1.0 / math.sin(math.pi / N)           # raio do muro (~17,8 m)
PORTAO = [0, N - 1]                       # pedaços abertos (entrada, ao sul: +z)
random.seed(7)

grupos = {"salao_chao": [], "salao_muro": [], "salao_enfeites": [], "salao_arvores": []}
colisoes = []      # caixas: [x, z, largura, profundidade, giro_graus, altura]
cilindros = []     # [x, z, raio, altura]
tochas = []        # [x, y, z]
estandartes = []


def ang(i):
    return (i + 0.5) * 2 * math.pi / N


def no_muro(i, r=R):
    a = ang(i)
    return math.sin(a) * r, math.cos(a) * r, a


def chao():
    # piso de pedra irregular (e um círculo de tijolos no meio, onde o chefe espera)
    passo = 2.0
    k = int(R // passo) + 2
    for gx in range(-k, k + 1):
        for gz in range(-k, k + 1):
            x, z = gx * passo, gz * passo
            d = math.hypot(x, z)
            if d > R + 1.2:
                continue
            nome = "Floor_Brick" if d < 4.2 else "Floor_UnevenBrick"
            grupos["salao_chao"].append(kit.por(nome, x, 0.0, z, random.choice([0, 90, 180, 270])))
    # caminho de fora até o portão
    for gz in range(int(R) + 1, int(R) + 16, 2):
        for gx in (-2, 0, 2):
            grupos["salao_chao"].append(kit.por("Floor_Brick", gx, 0.0, gz + 1, random.choice([0, 90, 180, 270])))


def muro():
    quebrados = {5, 6, 13, 21, 22, 23, 31, 38, 39, 47}
    for i in range(N):
        x, z, a = no_muro(i)
        g = math.degrees(a)
        if i in PORTAO:
            # verga por cima da entrada (o vão fica embaixo)
            grupos["salao_muro"].append(kit.por("Wall_UnevenBrick_Straight", x, 3.12, z, g + 180))
            continue
        grupos["salao_muro"].append(kit.por("Wall_UnevenBrick_Straight", x, 0.0, z, g + 180))
        if i not in quebrados:
            grupos["salao_muro"].append(kit.por("Wall_UnevenBrick_Straight", x, 3.12, z, g + 180))
        else:
            for k in range(4):     # entulho no pé do muro quebrado
                rx, rz, _ = no_muro(i, R - 0.9 - random.random() * 0.9)
                grupos["salao_enfeites"].append(kit.por(random.choice(["Prop_Brick1", "Prop_Brick2", "Prop_Brick3"]),
                    rx + random.uniform(-0.6, 0.6), 0.08, rz + random.uniform(-0.6, 0.6), random.uniform(0, 360)))
        colisoes.append([round(x, 3), round(z, 3), 2.1, 0.8, round(g, 2), 8.0])
    # colunas nas juntas (escondem as emendas)
    for i in range(0, N, 4):
        a = i * 2 * math.pi / N
        x, z = math.sin(a) * (R - 0.12), math.cos(a) * (R - 0.12)
        g = math.degrees(a)
        for y in (0.0, 3.0):
            grupos["salao_muro"].append(kit.por("Corner_Exterior_Brick", x, y, z, g + 180 + 45))
    # colunas do portão
    for s in (-1, 1):
        a = s * 2 * math.pi / N * 1.0
        x, z = math.sin(a) * (R - 0.12), math.cos(a) * (R - 0.12)
        for y in (0.0, 3.0):
            grupos["salao_muro"].append(kit.por("Corner_Exterior_Brick", x, y, z, math.degrees(a) + 180 + 45))


def enfeites():
    # tochas na parede de dentro
    for i in range(3, N, 7):
        if i in PORTAO:
            continue
        x, z, a = no_muro(i, R - 0.35)
        grupos["salao_enfeites"].append(kit.por("Torch_Metal", x, 2.3, z, math.degrees(a) + 180))
        fx, fz, _ = no_muro(i, R - 0.62)
        tochas.append([round(fx, 3), 2.95, round(fz, 3)])
    # estandartes rasgados no fundo (norte)
    for i in (24, 28, 32):
        x, z, a = no_muro(i, R - 0.38)
        grupos["salao_enfeites"].append(kit.por("Banner_1_Cloth", x, 5.9, z, math.degrees(a) + 180))
        estandartes.append([round(x, 3), round(z, 3)])
    # rochas caídas
    for (i, r, esc) in ((9, R - 2.0, 0.8), (17, R - 1.6, 0.6), (35, R - 2.2, 0.9), (44, R - 1.7, 0.7), (51, R - 1.5, 0.55)):
        x, z, a = no_muro(i, r)
        grupos["salao_enfeites"].append(kit.por(random.choice(["Rock_Medium_1", "Rock_Medium_2", "Rock_Medium_3"]),
            x, -0.1, z, random.uniform(0, 360), (esc, esc, esc)))
        cilindros.append([round(x, 3), round(z, 3), round(1.5 * esc, 3), 2.5])
    # suportes de armas abandonados
    for i in (12, 41):
        x, z, a = no_muro(i, R - 1.0)
        grupos["salao_enfeites"].append(kit.por("WeaponStand", x, 0.0, z, math.degrees(a) + 180))
    # espadas fincadas no chão (antigos desafiantes)
    for (x, z, g) in ((-6.5, 4.0, 20), (7.2, -3.0, -35), (3.0, 9.5, 60), (-9.0, -7.5, 110), (10.5, 6.5, -80)):
        try:
            o = kit.por("Sword_Bronze", x, 0.55, z, g)
            o.rotation_euler[0] = math.radians(160)
            grupos["salao_enfeites"].append(o)
        except FileNotFoundError:
            pass


def arvores():
    # árvores mortas e retorcidas do lado de fora (aparecem por cima do muro)
    for k in range(11):
        a = k / 11 * 2 * math.pi + random.uniform(-0.12, 0.12)
        if abs(math.atan2(math.sin(a), math.cos(a))) < 0.5:
            continue          # deixa a entrada livre
        r = R + random.uniform(4.0, 9.0)
        nome = random.choice(["DeadTree_1", "DeadTree_2", "DeadTree_3", "DeadTree_4", "DeadTree_5", "TwistedTree_1", "TwistedTree_3"])
        e = random.uniform(0.75, 1.05)
        grupos["salao_arvores"].append(kit.por(nome, math.sin(a) * r, -0.2, math.cos(a) * r, random.uniform(0, 360), (e, e, e)))
    # duas na entrada, emoldurando o caminho
    for s in (-1, 1):
        grupos["salao_arvores"].append(kit.por("DeadTree_2", s * 6.5, -0.2, R + 8.0, random.uniform(0, 360), (0.8, 0.8, 0.8)))


def main():
    kit.limpar()
    chao()
    muro()
    enfeites()
    arvores()
    kit.materiais_leves()
    finais = []
    for nome, objs in grupos.items():
        if objs:
            finais.append(kit.juntar(objs, nome))
    tris = {o.name: sum(len(p.vertices) - 2 for p in o.data.polygons) for o in finais}
    print("TRIANGULOS", sum(tris.values()), tris)
    os.makedirs(SAIDA, exist_ok=True)
    bpy.ops.object.select_all(action='DESELECT')
    for o in finais:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(SAIDA, "salao.gltf"), export_format='GLTF_SEPARATE',
                              export_texture_dir="tex", use_selection=True, export_apply=True, export_yup=True,
                              export_animations=False, export_image_format='AUTO')
    info = {"raio": R, "colisoes": colisoes, "cilindros": cilindros, "tochas": tochas, "estandartes": estandartes,
            "portao": [0.0, R, 4.2], "heroi": [0.0, R + 10.5], "chefe": [0.0, -3.0]}
    os.makedirs(DADOS, exist_ok=True)
    json.dump(info, open(os.path.join(DADOS, "salao.json"), "w"), ensure_ascii=False)
    print("COLISOES", len(colisoes), "TOCHAS", len(tochas))


main()

import subprocess
subprocess.run([sys.executable, "-I", os.path.join(os.path.dirname(os.path.abspath(__file__)), "otimizar_gltf.py"),
                os.path.join(SAIDA, "salao.gltf")])
