# Soulgate Aventura — exporta o escudo redondo de madeira (Fantasy Props MegaKit, Quaternius, CC0)
# para aventura/modelos/escudo/escudo.gltf, com o centro da alça na origem e a frente virada para +z.
# Uso: python3 -I ferramentas/aventura/escudo.py
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit, bpy
from mathutils import Vector

RAIZ = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
kit.limpar()
o = kit.por("Shield_Wooden", 0, 0, 0)
o.data = o.data.copy()          # peça do kit vem compartilhada
# (o escudo já vem com o centro em x/y = 0 e as costas em z = 0: a frente aponta para +z)
kit.materiais_leves()
bpy.ops.object.select_all(action='DESELECT')
o.select_set(True)
SAIDA = os.path.join(RAIZ, "aventura", "modelos", "escudo")
os.makedirs(SAIDA, exist_ok=True)
bpy.ops.export_scene.gltf(filepath=os.path.join(SAIDA, "escudo.gltf"), export_format='GLTF_SEPARATE',
                          export_texture_dir="tex", use_selection=True, export_apply=True, export_yup=True,
                          export_animations=False)
import subprocess
subprocess.run([sys.executable, "-I", os.path.join(os.path.dirname(os.path.abspath(__file__)), "otimizar_gltf.py"),
                os.path.join(SAIDA, "escudo.gltf")])
