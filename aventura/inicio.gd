extends Node
# Soulgate Aventura — TELA INICIAL (cena principal do projeto separado).
# 1ª vez (abertura ainda não vista): vai direto para a abertura narrada.
# Céu do Entremundos girando devagar, título SOULGATE, o herói salvo e UM botão: Jogar.
# (14/12/2026) Todo save novo começa pela abertura narrada (a lore); ela tem um "Pular" pequeno no canto.
# (15/12/2026) CAPA NOVA: a Vila de Arinar de longe, ao entardecer, com a câmera girando devagar (cena 3D de verdade,
# como no Soulgate Online). "Toque na tela" -> a câmera mergulha até a porta da Guilda e o menu aparece.
# A vila vem do arinar.gd em modo cinema (sem herói, HUD, moradores, inimigos, grama nem portal).
# Env para teste: INICIO_CAPA_HORA (hora do dia, padrão 17.6).

const SAVE := preload("res://aventura/save.gd")

var cam: Camera3D
var fonte: FontVariation
var fonte_fina: FontVariation
var t := 0.0
# tela de carregamento (a vila é grande: no celular leva alguns segundos e antes parecia travado)
var _indo := ""
var _barra: ProgressBar
var _aviso: Label
var _t_carga := 0.0
var _pintou := 0
# música do menu (feita pelo usuário no Gemini, 13/12/2026): entra suave, repete, some ao entrar no jogo
var musica: AudioStreamPlayer
# capa
var vila: Node3D
var fase := "preparando"        # preparando -> capa -> zoom -> menu
var t_zoom := 0.0
const DUR_ZOOM := 2.8
var centro := Vector3(62.0, 18.0, 78.0)
var ang0 := 0.0
var de_pos := Vector3.ZERO
var de_olho := Vector3.ZERO
var perto_pos := Vector3.ZERO
var perto_olho := Vector3.ZERO
var bloco_titulo: VBoxContainer
var bloco_menu: VBoxContainer
var toque: Label
var cortina: ColorRect
var _escala_antes := 1.0
const CASAS := "res://aventura/modelos/arinar/arinar.gltf"
var _carregando_casas := false
var _inicio_carga := 0
var _fps_antes := 0
var _msaa_antes := Viewport.MSAA_DISABLED


func _ready() -> void:
	SAVE.migrar()
	_fontes()
	cam = Camera3D.new()
	cam.fov = 58.0
	cam.far = 1500.0
	add_child(cam)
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
	_inicio_carga = Time.get_ticks_msec()
	if not FileAccess.file_exists("res://aventura/dados/arinar_terreno.bin") or not FileAccess.file_exists("res://aventura/dados/arinar_altura.bin"):
		_menu_simples()
		return
	_carregando_casas = ResourceLoader.load_threaded_request(CASAS) == OK
	if not _carregando_casas:
		_menu_simples()


func _preparar_capa() -> void:
	if Time.get_ticks_msec() - _inicio_carga > 8000:
		_menu_simples()
		return
	if not _carregando_casas:
		return
	var estado := ResourceLoader.load_threaded_get_status(CASAS)
	if estado == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return
	_carregando_casas = false
	var casas := ResourceLoader.load_threaded_get(CASAS) as PackedScene
	if casas == null:
		_menu_simples()
		return
	_montar_vila(casas)


func _menu_simples() -> void:
	# A capa 3D é opcional. Um toque durante a leitura abre o menu imediatamente.
	toque.hide()
	bloco_titulo.scale = Vector2(0.72,0.72)
	_abrir_menu()


func _montar_vila(casas: PackedScene) -> void:
	vila = preload("res://aventura/arinar.gd").new()
	vila.cinema = true
	vila.voo_abertura = true
	vila.casas_do_voo = casas
	vila._criar_ruido()
	add_child(vila)
	if not vila.ciclo or vila.porta_guilda == Vector2.ZERO:
		vila.queue_free()
		vila = null
		_menu_simples()
		return
	move_child(cam, -1)
	cam.make_current()
	var hora := float(OS.get_environment("INICIO_CAPA_HORA")) if OS.get_environment("INICIO_CAPA_HORA") != "" else 17.6
	vila.ciclo.hora = hora
	vila.ciclo.set_process(false)
	vila.ciclo.atualizar_agora()
	# de longe: névoa leve que cresce com a distância (no jogo a névoa fecha em 95 m)
	vila.env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	vila.env.fog_density = 0.0017
	vila.env.fog_sky_affect = 0.35
	centro.y = vila.altura(centro.x, centro.z) + 4.0
	var porta := Vector3(vila.porta_guilda.x, vila.porta_y, vila.porta_guilda.y)
	var n: Vector2 = vila.porta_normal
	var lado := Vector2(-n.y, n.x)
	var pp := Vector2(porta.x, porta.z) + n * 19.0 + lado * 7.0
	perto_pos = Vector3(pp.x, porta.y + 7.5, pp.y)
	perto_olho = porta + Vector3(0, 3.2, 0) - Vector3(lado.x, 0, lado.y) * 2.0
	# a capa começa olhando a vila do lado da porta da Guilda (o mergulho fica curto e bonito)
	ang0 = atan2(n.y, n.x) + 0.5
	t = 0.0
	_pose_capa()
	fase = "capa"
	var tw := create_tween()
	tw.tween_property(cortina, "color:a", 0.0, 1.6).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func(): cortina.visible = false)


func _pose_capa() -> void:
	var a := ang0 + t * 0.018
	var p := centro + Vector3(cos(a) * 150.0, 0.0, sin(a) * 150.0)
	p.y = maxf(vila.altura(p.x, p.z) + 20.0, centro.y + 46.0)
	cam.global_position = p
	cam.look_at(centro + Vector3(0, 24.0, 0))


# toque/clique em qualquer lugar da capa: mergulha na vila
func _input(ev: InputEvent) -> void:
	if idiomas and idiomas.visible:
		return
	if engrenagem and (ev is InputEventScreenTouch or ev is InputEventMouseButton) and engrenagem.get_global_rect().has_point(ev.position):
		return
	if fase not in ["preparando", "capa"]:
		return
	var tocou: bool = (ev is InputEventScreenTouch and ev.pressed) or (ev is InputEventMouseButton and ev.pressed) \
		or (ev is InputEventKey and ev.pressed and not ev.echo)
	if tocou:
		get_viewport().set_input_as_handled()
		tocar()


func tocar() -> void:
	if fase == "preparando":
		_menu_simples()
		return
	if fase != "capa":
		return
	fase = "zoom"
	t_zoom = 0.0
	de_pos = cam.global_position
	de_olho = centro + Vector3(0, 24.0, 0)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(toque, "modulate:a", 0.0, 0.35)
	tw.tween_property(bloco_titulo, "position:y", -get_viewport().get_visible_rect().size.y * 0.3, 1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(bloco_titulo, "scale", Vector2(0.72, 0.72), 1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _abrir_menu() -> void:
	fase = "menu"
	bloco_menu.visible = true
	bloco_menu.modulate.a = 0.0
	create_tween().tween_property(bloco_menu, "modulate:a", 1.0, 0.6)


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
	# degradê escuro em cima e embaixo (o título e os botões ficam legíveis sobre a vila)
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
	bloco_titulo.position.y = -get_viewport().get_visible_rect().size.y * 0.22   # na capa o título fica no céu, a vila embaixo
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
	# "Toque na tela" piscando devagar, embaixo
	toque = _rotulo("Toque na tela", 26, Color(1.0, 0.93, 0.78), fonte_fina)
	toque.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	toque.offset_top = -120
	toque.offset_bottom = -70
	ui.add_child(toque)
	var pisca := create_tween().set_loops()
	pisca.tween_property(toque, "self_modulate:a", 0.25, 1.1).set_trans(Tween.TRANS_SINE)
	pisca.tween_property(toque, "self_modulate:a", 1.0, 1.1).set_trans(Tween.TRANS_SINE)
	# menu (aparece depois do mergulho)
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
	var heroi := "Novo herói"
	if cf != null:
		heroi = "%s  ·  nível %d" % [str(cf.get_value("heroi", "nome", "Herói")), int(cf.get_value("heroi", "nivel", 4))]
	caixa.add_child(_rotulo(heroi, 22, Color(0.85, 0.88, 1.0), fonte_fina))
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
	# cortina preta do começo (some quando a vila fica pronta)
	cortina = ColorRect.new()
	cortina.color = Color(0.02, 0.015, 0.01, 1.0)
	cortina.set_anchors_preset(Control.PRESET_FULL_RECT)
	cortina.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(cortina)
	ui.move_child(cortina, 1)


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
	if fase == "preparando":
		_preparar_capa()
		return
	if cam == null or vila == null or not cam.is_inside_tree():
		return
	t += delta
	if fase == "capa":
		_pose_capa()
	elif fase == "zoom":
		t_zoom += delta
		var u := clampf(t_zoom / DUR_ZOOM, 0.0, 1.0)
		var e := u * u * u * (u * (u * 6.0 - 15.0) + 10.0)      # começa e termina devagar
		# arco: sobe um pouco no meio antes de descer na porta da Guilda
		var p := de_pos.lerp(perto_pos, e) + Vector3(0, sin(e * PI) * 18.0, 0)
		cam.global_position = p
		cam.look_at(de_olho.lerp(perto_olho, e))
		cam.fov = lerpf(58.0, 52.0, e)
		if u >= 1.0:
			t = 0.0
			_abrir_menu()
	elif fase == "menu":
		# respira de leve perto da Guilda
		cam.global_position = perto_pos + Vector3(sin(t * 0.3) * 0.6, sin(t * 0.21) * 0.25, cos(t * 0.27) * 0.4)
		cam.look_at(perto_olho)

# Se o jogador saiu antes do fim da leitura, libera a referência sem parar o menu.
func _exit_tree() -> void:
	if _carregando_casas:
		_liberar_casas(get_tree())


static func _liberar_casas(arvore: SceneTree) -> void:
	while ResourceLoader.load_threaded_get_status(CASAS) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await arvore.process_frame
	ResourceLoader.load_threaded_get(CASAS)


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
	idiomas.hide()
