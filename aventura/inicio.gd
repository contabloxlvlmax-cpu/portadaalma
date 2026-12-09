extends Node
# Soulgate Aventura — TELA INICIAL (cena principal do projeto separado).
# 1ª vez (abertura ainda não vista): vai direto para a abertura narrada.
# Depois: céu do Entremundos girando devagar, título SOULGATE, o herói salvo e os botões Jogar / Ver a abertura.

const SAVE := preload("res://aventura/save.gd")

var cam: Camera3D
var fonte: FontVariation
var fonte_fina: FontVariation
var t := 0.0


func _ready() -> void:
	SAVE.migrar()
	var conf := ConfigFile.new()
	conf.load("user://config.cfg")
	if not bool(conf.get_value("aventura", "abertura_vista", false)) and OS.get_environment("INICIO_SEM_ABERTURA") == "":
		get_tree().change_scene_to_file.call_deferred("res://aventura/abertura.tscn")
		return
	_fontes()
	_ceu()
	_tela()


func _fontes() -> void:
	var ts := TextServerManager.get_primary_interface()
	fonte = FontVariation.new()
	fonte.base_font = load("res://aventura/interface/fontes/Cinzel.ttf")
	fonte.variation_opentype = {ts.name_to_tag("wght"): 700}
	fonte_fina = FontVariation.new()
	fonte_fina.base_font = fonte.base_font
	fonte_fina.variation_opentype = {ts.name_to_tag("wght"): 500}


func _ceu() -> void:
	var fn := FastNoiseLite.new()
	fn.seed = 11
	fn.frequency = 0.012
	fn.fractal_octaves = 4
	var img := fn.get_seamless_image(256, 256)
	img.generate_mipmaps()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://aventura/shaders/espaco.gdshader")
	mat.set_shader_parameter("ruido", ImageTexture.create_from_image(img))
	var ceu := Sky.new()
	ceu.sky_material = mat
	ceu.radiance_size = Sky.RADIANCE_SIZE_32
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = ceu
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.8
	env.glow_hdr_threshold = 0.85
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	cam = Camera3D.new()
	cam.fov = 60.0
	add_child(cam)


func _rotulo(txt: String, tam: int, cor: Color, f: Font) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", cor)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.02, 0.9))
	l.add_theme_constant_override("outline_size", maxi(6, tam / 9))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _botao(txt: String, acao: Callable) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(340, 64)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", fonte)
	b.add_theme_font_size_override("font_size", 26)
	for estado in ["normal", "hover", "pressed"]:
		var st := StyleBoxFlat.new()
		st.bg_color = {"normal": Color(0.12, 0.08, 0.06, 0.82), "hover": Color(0.22, 0.14, 0.08, 0.9), "pressed": Color(0.35, 0.22, 0.1, 0.95)}[estado]
		st.border_color = Color(0.9, 0.7, 0.38)
		st.set_border_width_all(2)
		st.set_corner_radius_all(10)
		b.add_theme_stylebox_override(estado, st)
	b.add_theme_color_override("font_color", Color(1.0, 0.88, 0.6))
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.95, 0.8))
	b.add_theme_color_override("font_pressed_color", Color(1.0, 1.0, 1.0))
	b.pressed.connect(acao)
	return b


func _tela() -> void:
	var ui := CanvasLayer.new()
	add_child(ui)
	var caixa := VBoxContainer.new()
	caixa.set_anchors_preset(Control.PRESET_FULL_RECT)
	caixa.alignment = BoxContainer.ALIGNMENT_CENTER
	caixa.add_theme_constant_override("separation", 14)
	ui.add_child(caixa)
	var titulo := _rotulo("SOULGATE", 104, Color(1.0, 0.86, 0.55), fonte)
	titulo.add_theme_color_override("font_shadow_color", Color(1.0, 0.55, 0.2, 0.5))
	titulo.add_theme_constant_override("shadow_outline_size", 26)
	titulo.add_theme_constant_override("shadow_offset_y", 0)
	caixa.add_child(titulo)
	caixa.add_child(_rotulo("A V E N T U R A", 26, Color(0.9, 0.86, 0.8), fonte_fina))
	var esp := Control.new()
	esp.custom_minimum_size = Vector2(0, 26)
	caixa.add_child(esp)
	# o herói salvo
	var slot := SAVE.escolher_slot()
	var cf := SAVE.ler(slot)
	var heroi := "Novo herói"
	if cf != null:
		heroi = "%s  ·  nível %d" % [str(cf.get_value("heroi", "nome", "Herói")), int(cf.get_value("heroi", "nivel", 4))]
	caixa.add_child(_rotulo(heroi, 22, Color(0.85, 0.88, 1.0), fonte_fina))
	for par in [["Jogar", "res://aventura/arinar.tscn"], ["Ver a abertura", "res://aventura/abertura.tscn"]]:
		var linha := CenterContainer.new()
		var cena: String = par[1]
		linha.add_child(_botao(par[0], func(): get_tree().change_scene_to_file(cena)))
		caixa.add_child(linha)
	# NOVO JOGO: apaga o herói e começa do zero (precisa tocar 2 vezes)
	if cf != null:
		var linha := CenterContainer.new()
		var b := _botao("Novo jogo", func(): pass)
		b.add_theme_font_size_override("font_size", 20)
		b.custom_minimum_size = Vector2(240, 48)
		var confirmar := [false]
		b.pressed.connect(func():
			if not confirmar[0]:
				confirmar[0] = true
				b.text = "Apagar o herói? Toque de novo"
				b.custom_minimum_size = Vector2(380, 48)
				return
			SAVE.apagar_tudo()
			get_tree().reload_current_scene())
		linha.add_child(b)
		caixa.add_child(linha)


func _process(delta: float) -> void:
	if cam == null:
		return
	t += delta
	cam.rotation = Vector3(0.25 + sin(t * 0.05) * 0.05, t * 0.02, 0.0)
