extends Node
# Clareira estática com movimento limitado ao fogo.
const SAVE := preload("res://aventura/save.gd")

var fonte: FontVariation
var fonte_fina: FontVariation
# tela de carregamento (a vila é grande: no celular leva alguns segundos e antes parecia travado)
var _indo := ""
var _barra: ProgressBar
var _aviso: Label
var _t_carga := 0.0
var _pintou := 0
# música do menu (feita pelo usuário no Gemini, 13/12/2026): entra suave, repete, some ao entrar no jogo
var musica: AudioStreamPlayer
var fase := "capa"
var resumo: Label
var dados_heroi := []
var bloco_titulo: VBoxContainer
var bloco_menu: VBoxContainer
var toque: Label
var _escala_antes := 1.0
var _fps_antes := 0
var _msaa_antes := Viewport.MSAA_DISABLED


func _ready() -> void:
	SAVE.migrar()
	_fontes()
	_tela()
	_montar_idiomas()
	_musica()
	var vp := get_viewport()
	_escala_antes = vp.scaling_3d_scale
	_msaa_antes = vp.msaa_3d
	_fps_antes = Engine.max_fps
	vp.scaling_3d_scale = 0.6
	vp.msaa_3d = Viewport.MSAA_DISABLED
	Engine.max_fps = 30


func _input(ev: InputEvent) -> void:
	if idiomas and idiomas.visible:
		return
	if engrenagem and (ev is InputEventScreenTouch or ev is InputEventMouseButton) and engrenagem.get_global_rect().has_point(ev.position):
		return
	if fase not in ["capa"]:
		return
	var tocou: bool = (ev is InputEventScreenTouch and ev.pressed) or (ev is InputEventMouseButton and ev.pressed) \
		or (ev is InputEventKey and ev.pressed and not ev.echo)
	if tocou:
		get_viewport().set_input_as_handled()
		tocar()


func tocar() -> void:
	if fase == "capa":
		toque.hide()
		fase = "menu"
		bloco_menu.show()


func _musica() -> void:
	musica = AudioStreamPlayer.new()
	var st: AudioStream = load("res://aventura/sons/musica_menu.ogg")
	if st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = true
	musica.stream = st
	musica.volume_db = -30.0
	musica.bus = "Musica"
	add_child(musica)
	musica.play()
	create_tween().tween_property(musica, "volume_db", -4.0, 2.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _fontes() -> void:
	var ts := TextServerManager.get_primary_interface()
	fonte = FontVariation.new()
	fonte.base_font = load("res://aventura/interface/fontes/Cinzel.ttf")
	fonte.variation_opentype = {ts.name_to_tag("wght"): 700}
	fonte_fina = FontVariation.new()
	fonte_fina.base_font = fonte.base_font
	fonte_fina.variation_opentype = {ts.name_to_tag("wght"): 500}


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
	var fundo := TextureRect.new()
	fundo.texture = preload("res://aventura/interface/clareira.webp")
	fundo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fundo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var chama := ShaderMaterial.new()
	chama.shader = preload("res://aventura/chama.gdshader")
	fundo.material = chama
	ui.add_child(fundo)
	var sombra := TextureRect.new()
	var gt := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.set_color(0, Color(0, 0, 0, 0.55))
	gr.set_color(1, Color(0, 0, 0, 0.6))
	gr.add_point(0.35, Color(0, 0, 0, 0.0))
	gr.add_point(0.62, Color(0, 0, 0, 0.0))
	gt.gradient = gr
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	sombra.texture = gt
	sombra.set_anchors_preset(Control.PRESET_FULL_RECT)
	sombra.stretch_mode = TextureRect.STRETCH_SCALE
	sombra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(sombra)
	bloco_titulo = VBoxContainer.new()
	bloco_titulo.set_anchors_preset(Control.PRESET_FULL_RECT)
	bloco_titulo.alignment = BoxContainer.ALIGNMENT_CENTER
	bloco_titulo.add_theme_constant_override("separation", 6)
	bloco_titulo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(bloco_titulo)
	bloco_titulo.pivot_offset = get_viewport().get_visible_rect().size * 0.5
	bloco_titulo.position.y = -get_viewport().get_visible_rect().size.y * 0.22   # na capa o título fica no céu, a fogueira embaixo
	var caixa := bloco_titulo
	# logo desenhado (ouro com contorno e brilho; ferramentas/logo/logo.py). Saiu o "AVENTURA" (15/12: o dono achou feio)
	var logo := TextureRect.new()
	logo.texture = load("res://aventura/interface/logo_soulgate.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var tam_tela := get_viewport().get_visible_rect().size
	logo.custom_minimum_size = Vector2(tam_tela.x * 0.5, tam_tela.x * 0.5 * 263.0 / 1200.0)
	logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caixa.add_child(logo)
	toque = _rotulo("Toque na tela", 26, Color(1.0, 0.93, 0.78), fonte_fina)
	toque.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	toque.offset_top = -120
	toque.offset_bottom = -70
	ui.add_child(toque)
	bloco_menu = VBoxContainer.new()
	bloco_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	bloco_menu.alignment = BoxContainer.ALIGNMENT_END
	bloco_menu.add_theme_constant_override("separation", 14)
	bloco_menu.offset_bottom = -56
	bloco_menu.visible = false
	ui.add_child(bloco_menu)
	caixa = bloco_menu
	# o herói salvo
	var slot := SAVE.escolher_slot()
	var cf := SAVE.ler(slot)
	resumo = _rotulo("Novo herói", 22, Color(0.85, 0.88, 1.0), fonte_fina)
	caixa.add_child(resumo)
	if cf != null:
		dados_heroi = [str(cf.get_value("heroi", "nome", "Herói")), int(cf.get_value("heroi", "nivel", 4))]
		_atualizar_resumo()
	# save novo (herói ainda não acordou) -> abertura narrada primeiro; ela termina e leva para o jogo
	var novo: bool = cf == null or (int(cf.get_value("heroi", "missao", 0)) == 0
		and not bool((cf.get_value("heroi", "marcos", {}) as Dictionary).get("acordou", false)))
	var destino: String = "res://aventura/abertura.tscn" if novo and OS.get_environment("INICIO_SEM_ABERTURA") == "" else SAVE.cena_de_jogo()
	var linha_j := CenterContainer.new()
	linha_j.add_child(_botao("Jogar", func(): _carregar(destino)))
	caixa.add_child(linha_j)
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


func _carregar(cena: String) -> void:
	if _indo != "":
		return
	_indo = cena
	engrenagem.hide()
	# devolve a qualidade normal para o jogo
	Engine.max_fps = _fps_antes
	get_viewport().scaling_3d_scale = _escala_antes
	get_viewport().msaa_3d = _msaa_antes
	if musica:
		create_tween().tween_property(musica, "volume_db", -40.0, 1.2)
	var ui := CanvasLayer.new()
	ui.layer = 50
	add_child(ui)
	var fundo := ColorRect.new()
	fundo.color = Color(0.02, 0.015, 0.01, 1.0)
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fundo.mouse_filter = Control.MOUSE_FILTER_STOP
	ui.add_child(fundo)
	var caixa := VBoxContainer.new()
	caixa.set_anchors_preset(Control.PRESET_FULL_RECT)
	caixa.alignment = BoxContainer.ALIGNMENT_CENTER
	caixa.add_theme_constant_override("separation", 18)
	fundo.add_child(caixa)
	caixa.add_child(_rotulo("Carregando...", 34, Color(0.95, 0.86, 0.66), fonte))
	var centro := CenterContainer.new()
	_barra = ProgressBar.new()
	_barra.custom_minimum_size = Vector2(420, 14)
	_barra.show_percentage = false
	var cheio := StyleBoxFlat.new()
	cheio.bg_color = Color(1.0, 0.78, 0.4)
	cheio.set_corner_radius_all(7)
	var vazio := StyleBoxFlat.new()
	vazio.bg_color = Color(1, 1, 1, 0.12)
	vazio.set_corner_radius_all(7)
	_barra.add_theme_stylebox_override("fill", cheio)
	_barra.add_theme_stylebox_override("background", vazio)
	centro.add_child(_barra)
	caixa.add_child(centro)
	_aviso = _rotulo("A primeira vez depois de atualizar demora mais.", 20, Color(0.8, 0.8, 0.85), fonte_fina)
	caixa.add_child(_aviso)
	ResourceLoader.load_threaded_request(cena)


func _seguir_carga(delta: float) -> void:
	_t_carga += delta
	var prog := []
	var st := ResourceLoader.load_threaded_get_status(_indo, prog)
	if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		_barra.value = lerpf(_barra.value, float(prog[0]) * 85.0, minf(delta * 6.0, 1.0))
		return
	if st != ResourceLoader.THREAD_LOAD_LOADED:
		# deu errado em outra thread: carrega do jeito antigo
		get_tree().change_scene_to_file(_indo)
		set_process(false)
		return
	# carregou: mostra "Montando o mundo" e espera 2 quadros para a tela aparecer antes do trabalho pesado
	_barra.value = 92.0
	_aviso.text = "Montando o mundo..."
	_pintou += 1
	if _pintou < 3:
		return
	set_process(false)
	get_tree().change_scene_to_packed(ResourceLoader.load_threaded_get(_indo))


func _process(delta: float) -> void:
	if _indo != "":
		_seguir_carga(delta)
		return


func _atualizar_resumo() -> void:
	if not dados_heroi.is_empty():
		resumo.text = tr("%s  ·  nível %d") % dados_heroi



var engrenagem: Button
var idiomas: ColorRect

func _montar_idiomas() -> void:
	var camada := CanvasLayer.new()
	camada.layer = 40
	add_child(camada)
	engrenagem = Button.new()
	camada.add_child(engrenagem)
	engrenagem.icon = preload("res://aventura/interface/icone_opcoes.png")
	engrenagem.expand_icon = true
	engrenagem.tooltip_text = "Configurações"
	engrenagem.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	engrenagem.offset_left = -102
	engrenagem.offset_right = -22
	engrenagem.offset_top = 18
	engrenagem.offset_bottom = 98
	idiomas = ColorRect.new()
	camada.add_child(idiomas)
	idiomas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	idiomas.color = Color(0.02,0.015,0.01,0.93)
	var centro := CenterContainer.new()
	idiomas.add_child(centro)
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var lista := VBoxContainer.new()
	centro.add_child(lista)
	lista.add_theme_constant_override("separation",12)
	lista.add_child(_rotulo("Idioma",32,Color("ffdfac"),fonte))
	var nomes := ["Português (Brasil)","English","Español"]
	for i in nomes.size():
		lista.add_child(_botao(nomes[i],_trocar_idioma.bind(Idiomas.CODIGOS[i])))
	lista.add_child(_botao("Voltar",idiomas.hide))
	idiomas.hide()
	engrenagem.pressed.connect(idiomas.show)


func _trocar_idioma(codigo: String) -> void:
	Idiomas.escolher(codigo)
	_atualizar_resumo()
	idiomas.hide()
