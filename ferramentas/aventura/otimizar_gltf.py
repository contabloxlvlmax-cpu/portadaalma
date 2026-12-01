# Deixa as texturas de um .gltf (exportado com texturas separadas) leves para o celular e para o git:
# mapas de relevo (Normal) -> 512 px PNG; cores sem transparência -> JPG 1024 px.
# Uso: python3 otimizar_gltf.py caminho/arquivo.gltf
import sys, os, json
from PIL import Image

g = sys.argv[1]
pasta = os.path.dirname(g)
j = json.load(open(g))
for im in j.get("images", []):
    uri = im["uri"]
    p = os.path.join(pasta, uri)
    if not os.path.exists(p) or not uri.lower().endswith(".png"):
        continue
    img = Image.open(p)
    normal = "normal" in uri.lower()
    lado = 512 if normal else 1024
    if max(img.size) > lado:
        img = img.resize((lado, lado), Image.LANCZOS)
    tem_alfa = img.mode in ("RGBA", "LA") and img.getextrema()[-1][0] < 250
    if normal or tem_alfa:
        img.save(p, optimize=True)
    else:
        novo = uri[:-4] + ".jpg"
        img.convert("RGB").save(os.path.join(pasta, novo), quality=88)
        os.remove(p)
        im["uri"] = novo
        im["mimeType"] = "image/jpeg"
json.dump(j, open(g, "w"))
print("ok", g)
