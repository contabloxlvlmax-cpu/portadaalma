# Desenha a textura do rosto do Thalion (projeção de frente: u=(x+0.13)/0.26, v=(z-1.55)/0.30)
import cairocffi as cairo, math
N = 512
S = cairo.ImageSurface(cairo.FORMAT_RGB24, N, N)
c = cairo.Context(S)
PELE = (0.96, 0.80, 0.68)
c.set_source_rgb(*PELE); c.paint()
def px(x, z): return ((x + 0.13) / 0.26 * N, (1 - (z - 1.55) / 0.30) * N)
# bochechas rosadas
for lado in (-1, 1):
    cx, cy = px(lado * 0.062, 1.648)
    g = cairo.RadialGradient(cx, cy, 0, cx, cy, 34)
    g.add_color_stop_rgba(0, 0.95, 0.62, 0.55, 0.35); g.add_color_stop_rgba(1, 0.95, 0.62, 0.55, 0)
    c.set_source(g); c.arc(cx, cy, 34, 0, 2 * math.pi); c.fill()
def olho(lado):
    cx, cy = px(lado * 0.047, 1.690)
    w, h = 38, 29
    c.save(); c.translate(cx, cy)
    # branco do olho (amêndoa)
    c.move_to(-w, 2)
    c.curve_to(-w * 0.5, -h * 1.05, w * 0.6, -h * 1.05, w, -2 * 1)
    c.curve_to(w * 0.6, h * 0.9, -w * 0.5, h * 0.9, -w, 2)
    c.close_path(); c.set_source_rgb(0.99, 0.98, 0.97); c.fill_preserve()
    c.save(); c.clip()
    # íris castanha com degradê
    ix = lado * 1.5
    g = cairo.RadialGradient(ix, 2, 2, ix, 2, 24)
    g.add_color_stop_rgb(0, 0.82, 0.55, 0.22); g.add_color_stop_rgb(0.7, 0.55, 0.33, 0.12); g.add_color_stop_rgb(1, 0.30, 0.16, 0.06)
    c.set_source(g); c.arc(ix, 2, 24, 0, 2 * math.pi); c.fill()
    c.set_source_rgb(0.12, 0.06, 0.03); c.arc(ix, 3, 11, 0, 2 * math.pi); c.fill()
    # sombra da pálpebra em cima
    c.set_source_rgba(0.35, 0.2, 0.12, 0.35); c.rectangle(-w, -h, 2 * w, 9); c.fill()
    # brilhos
    c.set_source_rgb(1, 1, 1); c.arc(ix - 7, -6, 6, 0, 2 * math.pi); c.fill()
    c.arc(ix + 7, 9, 2.8, 0, 2 * math.pi); c.fill()
    c.restore()
    # cílio de cima grosso, puxando para fora
    c.set_source_rgb(0.18, 0.09, 0.05); c.set_line_cap(cairo.LINE_CAP_ROUND)
    c.set_line_width(6.5)
    c.move_to(-w * lado, 3) if False else None
    sx = -w if lado > 0 else w
    ex = w if lado > 0 else -w
    c.move_to(-w, 1); c.curve_to(-w * 0.5, -h * 1.08, w * 0.6, -h * 1.08, w + 4, -3)
    c.stroke()
    # cantinho de fora
    ox = w + 4
    c.set_line_width(4); c.move_to(ox, -3); c.line_to(ox + 5, 2); c.stroke()
    # linha de baixo fina
    c.set_line_width(2); c.set_source_rgba(0.35, 0.18, 0.1, 0.7)
    c.move_to(-w * 0.6, h * 0.62); c.curve_to(-w * 0.2, h * 0.85, w * 0.4, h * 0.85, w * 0.85, h * 0.35); c.stroke()
    c.restore()
# o desenho do olho foi feito para o lado direito da tela; o outro é espelhado
for lado in (1, -1):
    c.save()
    if lado < 0:
        c.translate(N, 0); c.scale(-1, 1)
    olho(1)
    c.restore()
# o olho com lado=1 foi desenhado com centro em x positivo; ajusta o espelhado
# sobrancelhas grossas e decididas
c.set_source_rgb(0.30, 0.16, 0.08); c.set_line_cap(cairo.LINE_CAP_ROUND)
for lado in (1, -1):
    a = px(lado * 0.022, 1.733); b = px(lado * 0.075, 1.742); m = px(lado * 0.05, 1.748)
    c.set_line_width(7); c.move_to(*a); c.curve_to(m[0], m[1], m[0], m[1], *b); c.stroke()
# nariz (sombra pequena)
c.set_source_rgba(0.75, 0.5, 0.4, 0.8); c.set_line_width(3)
a = px(0.004, 1.663); b = px(-0.004, 1.648)
c.move_to(*a); c.line_to(*b); c.stroke()
# boca: sorriso leve
c.set_source_rgb(0.55, 0.28, 0.22); c.set_line_width(3.5)
a = px(-0.018, 1.618); b = px(0.02, 1.614); m = px(0.004, 1.607)
c.move_to(*a); c.curve_to(m[0], m[1], m[0], m[1], *b); c.stroke()
S.write_to_png("rosto.png")
print("ok")
