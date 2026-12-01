# Soulgate Aventura — desenha a "máscara" do chão de Arinar (o que é calçada, terra, casa ou grama).
# Canal R = calçada de pedra, G = terra batida, B = embaixo de construção (sem grama).
# Cobre o mundo inteiro do plano (arinar_plano.py: ORIGEM .. ORIGEM+TAM nos dois eixos), 2048 px.
# Uso: python3 -I ferramentas/aventura/mascara_arinar.py   (depois do vila_arinar.py)

import json, os, math, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from PIL import Image, ImageDraw, ImageFilter
import arinar_plano as AP

RAIZ = AP.RAIZ
ORIGEM, TAM, PX = AP.ORIGEM, AP.TAM, 2048
K = PX / TAM


def p(x, z):
    return ((x - ORIGEM) * K, (z - ORIGEM) * K)


def main(plano=None):
    pl = plano or AP.Plano()
    info = json.load(open(os.path.join(RAIZ, "aventura", "dados", "arinar.json")))
    pedra = Image.new("L", (PX, PX), 0)
    terra = Image.new("L", (PX, PX), 0)
    casa = Image.new("L", (PX, PX), 0)
    dp, dt, dc = ImageDraw.Draw(pedra), ImageDraw.Draw(terra), ImageDraw.Draw(casa)

    def disco(d, x, z, r):
        cx, cy = p(x, z)
        d.ellipse([cx - r * K, cy - r * K, cx + r * K, cy + r * K], fill=255)

    for r in pl.ruas:
        d = dp if r["tipo"] in ("pedra", "escadaria") else dt
        pts = r["pts"]
        if r["ponte"]:
            a, b = r["ponte"]
            pts = pts[:a + 1] + pts[b:]
            partes = [r["pts"][:a + 2], r["pts"][b - 1:]]
        else:
            partes = [pts]
        for parte in partes:
            d.line([p(x, z) for x, z, _ in parte], fill=255, width=int(r["larg"] * K), joint="curve")
            for x, z, _ in parte[::6]:
                disco(d, x, z, r["larg"] / 2)
            # beira de terra em volta da calçada
            if r["tipo"] == "pedra":
                dt.line([p(x, z) for x, z, _ in parte], fill=200, width=int((r["larg"] + 1.6) * K), joint="curve")
    for c in pl.circs:
        d = dp if c["tipo"] == "pedra" else dt
        disco(d, c["x"], c["z"], c["r"])
    # escadas: pedra
    for e in pl.escadas:
        a = p(e["x0"], e["z0"])
        b = p(e["x0"] + e["fx"] * e["L"], e["z0"] + e["fz"] * e["L"])
        (dp if e.get("tipo") == "escada" else dt).line([a, b], fill=255, width=int(2 * e["meia"] * K))
    # terra na frente de cada porta
    for porta in info["portas"]:
        disco(dt, porta["x"], porta["z"], 2.0)
    # embaixo das casas (sem grama)
    for c in info["casas"]:
        x, z, W, D, g = c[0], c[1], c[2], c[3], c[4]
        t = math.radians(g)
        cs = []
        for ax, az in ((-W / 2 - 0.4, -D / 2 - 0.4), (W / 2 + 0.4, -D / 2 - 0.4), (W / 2 + 0.4, D / 2 + 0.4), (-W / 2 - 0.4, D / 2 + 0.4)):
            cs.append(p(x + ax * math.cos(t) + az * math.sin(t), z - ax * math.sin(t) + az * math.cos(t)))
        dc.polygon(cs, fill=255)
    for t_ in info["torres"]:
        cx, cy = p(t_[0], t_[1])
        dc.rectangle([cx - 2.3 * K, cy - 2.3 * K, cx + 2.3 * K, cy + 2.3 * K], fill=255)
    pedra = pedra.filter(ImageFilter.GaussianBlur(2.5))
    terra = terra.filter(ImageFilter.GaussianBlur(3.5))
    casa = casa.filter(ImageFilter.GaussianBlur(1.5))
    img = Image.merge("RGB", (pedra, terra, casa))
    pasta = os.path.join(RAIZ, "aventura", "texturas")
    os.makedirs(pasta, exist_ok=True)
    img.save(os.path.join(pasta, "arinar_mascara.png"))
    print("mascara ok")
    return pl


if __name__ == "__main__":
    main()
