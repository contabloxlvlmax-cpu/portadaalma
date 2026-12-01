extends Control
# Soulgate Aventura — relógio em meia-lua (como no Valdora): o sol/lua anda pelo arco e mostra a hora.
# Tocar no relógio acelera o tempo (tocar de novo volta ao normal).

var ciclo: Node
var fonte: Font
var tex_sol: Texture2D
var tex_lua: Texture2D
var tex_brilho: Texture2D
const RAIO := 58.0
const MARFIM := Color(0.965, 0.925, 0.82)
const OURO := Color(0.886, 0.769, 0.518)


func _ready() -> void:
	var f := FontVariation.new()
	f.base_font = load("res://aventura/interface/fontes/Cinzel.ttf")
	f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 700}
	fonte = f
	tex_sol = load("res://aventura/interface/icone_sol.png")
	tex_lua = load("res://aventura/interface/icone_lua.png")
	tex_brilho = load("res://aventura/interface/brilho.png")
	custom_minimum_size = Vector2(170, 92)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed and not get_tree().paused:
		if get_global_rect().grow(10).has_point((ev as InputEventScreenTouch).position):
			ciclo.acelerado = not ciclo.acelerado
			get_viewport().set_input_as_handled()


func _process(_d: float) -> void:
	queue_redraw()


func _draw() -> void:
	var c := Vector2(size.x * 0.5, size.y - 14.0)
	var noite: float = ciclo.noite_fator()
	var cor := MARFIM.lerp(Color(0.78, 0.85, 1.0), noite)
	# fundo em meia-lua
	var meia := PackedVector2Array()
	for k in 33:
		var a0 := PI + k * PI / 32.0
		meia.append(c + Vector2(cos(a0), sin(a0)) * (RAIO + 12.0))
	meia.append(c + Vector2(RAIO + 12.0, 10.0))
	meia.append(c + Vector2(-RAIO - 12.0, 10.0))
	draw_colored_polygon(meia, Color(0.055, 0.047, 0.078, 0.62))
	draw_arc(c, RAIO + 12.0, PI, TAU, 48, OURO, 2.0, true)
	draw_line(c + Vector2(-RAIO - 12.0, 10.0), c + Vector2(RAIO + 12.0, 10.0), OURO, 2.0, true)
	draw_arc(c, RAIO - 4.0, PI, TAU, 48, Color(cor, 0.45), 1.2, true)
	for k in 7:
		var a := PI + k * PI / 6.0
		var dentro := RAIO - (9.0 if k % 3 == 0 else 6.0)
		draw_line(c + Vector2(cos(a), sin(a)) * dentro, c + Vector2(cos(a), sin(a)) * (RAIO - 1.0), Color(cor, 0.8), 1.6, true)
	for k in [0, 1]:
		var p0 := c + Vector2((RAIO + 12.0) * (1 if k else -1), 10.0)
		draw_colored_polygon(PackedVector2Array([p0 + Vector2(0, -6), p0 + Vector2(5, 0), p0 + Vector2(0, 6), p0 + Vector2(-5, 0)]), MARFIM)
	# astro andando no arco: dia 6h->18h, noite 18h->6h
	var h: float = ciclo.hora
	var dia := h >= 6.0 and h < 18.0
	var f := (h - 6.0) / 12.0 if dia else fmod(h + 6.0, 24.0) / 12.0
	var a2 := PI + f * PI
	var p := c + Vector2(cos(a2), sin(a2)) * RAIO
	var cor_astro := Color(1.0, 0.82, 0.38) if dia else Color(0.86, 0.9, 1.0)
	draw_texture_rect(tex_brilho, Rect2(p - Vector2(26, 26), Vector2(52, 52)), false, Color(cor_astro, 0.7))
	draw_texture_rect(tex_sol if dia else tex_lua, Rect2(p - Vector2(15, 15), Vector2(30, 30)), false, cor_astro)
	var txt: String = ciclo.texto_hora()
	var w := fonte.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	draw_string_outline(fonte, c + Vector2(-w * 0.5, -6.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 6, Color(0, 0, 0, 0.5))
	draw_string(fonte, c + Vector2(-w * 0.5, -6.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, MARFIM)
	if ciclo.acelerado:
		var t2 := "» » »"
		var w2 := fonte.get_string_size(t2, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		draw_string(fonte, c + Vector2(-w2 * 0.5, 7.0), t2, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, OURO)
