# Marca as texturas 3D para VRAM comprimida + mipmaps (rodar na raiz do projeto: python3 ferramentas/comprimir_texturas.py)
import glob, re, os, sys
pastas = ["aventura/modelos/*/tex/*", "modelos/herois/*", "modelos/moradores/*", "modelos/*", "aventura/texturas/*"]
n = 0
for pat in pastas:
    for f in glob.glob(pat):
        if not f.endswith(".import"): continue
        s = open(f).read()
        if 'importer="texture"' not in s: continue
        base = os.path.basename(f)
        if "_mascara" in base or "_mapa" in base: continue
        s2 = re.sub(r"compress/mode=\d", "compress/mode=2", s)
        s2 = re.sub(r"mipmaps/generate=\w+", "mipmaps/generate=true", s2)
        s2 = re.sub(r"detect_3d/compress_to=\d", "detect_3d/compress_to=0", s2)
        if s2 != s:
            open(f, "w").write(s2); n += 1
print("alterados", n)
