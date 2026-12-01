# Soulgate Aventura — exporta as plantas e pedras do "Stylized Nature MegaKit" (Quaternius, CC0)
# mais leves para o celular. Cada peça vira um nó com o próprio nome, na origem; o Godot espalha
# com MultiMesh (aventura/arinar.gd).
# Uso: python3 -I ferramentas/aventura/natureza.py

import sys, os, subprocess
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit
import bpy

RAIZ = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SAIDA = os.path.join(RAIZ, "aventura", "modelos", "natureza")

PECAS = {
    # nome: fração de triângulos que fica
    "CommonTree_1": 0.4, "CommonTree_2": 0.4, "CommonTree_3": 0.45, "CommonTree_4": 0.4, "CommonTree_5": 0.4,
    "Pine_1": 0.45, "Pine_2": 0.45, "Pine_3": 0.45,
    "TwistedTree_1": 0.4,
    "Bush_Common": 0.5, "Bush_Common_Flowers": 0.45,
    "Flower_3_Group": 0.35, "Flower_4_Group": 0.3, "Flower_3_Single": 0.5,
    "Clover_1": 0.5, "Fern_1": 0.6, "Plant_1": 0.8, "Plant_7": 0.5,
    "Rock_Medium_1": 0.6, "Rock_Medium_2": 0.6, "Rock_Medium_3": 0.6,
    "Pebble_Round_1": 0.6, "Pebble_Round_2": 0.6, "Pebble_Square_1": 0.6,
    "Mushroom_Common": 0.5,
    "Grass_Wispy_Short": 0.35,
}


def main():
    kit.limpar()
    kit.REDUCAO[:0] = list(PECAS.items())   # a redução vale para estas peças também
    objs = []
    for nome in PECAS:
        me = kit.peca(nome)
        o = bpy.data.objects.new(nome, me)
        bpy.context.scene.collection.objects.link(o)
        objs.append(o)
    kit.materiais_leves()
    tot = 0
    for o in objs:
        t = sum(len(p.vertices) - 2 for p in o.data.polygons)
        tot += t
        print("PECA %-22s %6d triângulos" % (o.name, t))
    print("TOTAL", tot)
    os.makedirs(SAIDA, exist_ok=True)
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(SAIDA, "natureza.gltf"), export_format='GLTF_SEPARATE',
                              export_texture_dir="tex", use_selection=True, export_apply=True, export_yup=True,
                              export_animations=False, export_image_format='AUTO')
    subprocess.run([sys.executable, "-I", os.path.join(os.path.dirname(os.path.abspath(__file__)), "otimizar_gltf.py"),
                    os.path.join(SAIDA, "natureza.gltf")])


main()
