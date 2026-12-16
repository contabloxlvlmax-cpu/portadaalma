extends CanvasLayer
# Soulgate Aventura — CAIXA DE DIÁLOGO (prólogo e todas as conversas).
# Uso:  var escolha: int = await hud.dialogo.falar([
#           {"q": "Anciã Mirtes", "t": "Até que enfim, dorminhoco."},
#           {"q": "Thalion", "t": "...", "op": ["Eu nasci pra isso!", "E se eu não for bom o bastante?"]},
#       ])
#   - o texto aparece letra por letra (com "tique"); tocar/apertar completa a frase, tocar de novo passa para a próxima;
#   - "op": botões de resposta (a função devolve o índice da última escolha; -1 se não houve);
#   - "q" vazio = narração (sem plaquinha de nome). Teclado: Espaço/Enter/E. Controle: A.
signal terminou

const LETRAS_POR_SEG := 42.0
const MARFIM := Color(0.96, 0.92, 0.84)
const OURO := Color(1.0, 0.82, 0.45)

var ativo := false
var _painel: Panel
var _nome_fundo: Panel
var _nome: Label
var _texto: Label
var _seta: Label
var _opcoes: VBoxContainer
var _som: AudioStreamPlayer
var _fila: Array = []
var _i := 0
var _vis := 0.0                 # letras visíveis (vai subindo)
var _escolha := -1
var _esperando_opcao := false
var _t := 0.0
var _fonte_titulo: FontVariation
var _fonte: Font


func _ready() -> void:
	layer = 70
	process_mode = Node.PROCESS_MODE_ALWAYS
	var ts := TextServerManager.get_primary_interface()
	_fonte_titulo = FontVariation.new()
	_fonte_titulo.base_font = load("res://aventura/interface/fontes/Cinzel.ttf")
	_fonte_titulo.variation_opentype = {ts.name_to_tag("wght"): 700}
	_fonte = load("res://aventura/interface/fontes/AlegreyaSans-ExtraBold.ttf")
	_painel = Panel.new()
	_painel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_painel.offset_left = -560
	_painel.offset_right = 560
	_painel.offset_top = -236
	_painel.offset_bottom = -26
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.07, 0.05, 0.04, 0.9)
	st.border_color = Color(0.85, 0.66, 0.36)
	st.set_border_width_all(3)
	st.set_corner_radius_all(14)
	st.shadow_color = Color(0, 0, 0, 0.5)
	st.shadow_size = 10
	_painel.add_theme_stylebox_override("panel", st)
	_painel.mouse_filter = Control.MOUSE_FILTER_STOP
	_painel.gui_input.connect(_toque_painel)
	add_child(_painel)
	_nome_fundo = Panel.new()
	var sn := StyleBoxFlat.new()
	sn.bg_color = Color(0.32, 0.2, 0.1, 0.97)
	sn.border_color = Color(1.0, 0.82, 0.45)
	sn.set_border_width_all(2)
	sn.set_corner_radius_all(10)
	_nome_fundo.add_theme_stylebox_override("panel", sn)
	_nome_fundo.position = Vector2(34, -26)
	_nome_fundo.size = Vector2(300, 50)
	_nome_fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_painel.add_child(_nome_fundo)
	_nome = Label.new()
	_nome.add_theme_font_override("font", _fonte_titulo)
	_nome.add_theme_font_size_override("font_size", 26)
	_nome.add_theme_color_override("font_color", OURO)
	_nome.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_nome.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_nome.set_anchors_preset(Control.PRESET_FULL_RECT)
	_nome_fundo.add_child(_nome)
	_texto = Label.new()
	_texto.add_theme_font_override("font", _fonte)
	_texto.add_theme_font_size_override("font_size", 30)
	_texto.add_theme_color_override("font_color", MARFIM)
	_texto.add_theme_constant_override("line_spacing", 4)
	_texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_texto.position = Vector2(40, 40)
	_texto.size = Vector2(1040, 150)
	_texto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_painel.add_child(_texto)
	_seta = Label.new()
	_seta.text = "▼"
	_seta.add_theme_font_size_override("font_size", 24)
	_seta.add_theme_color_override("font_color", OURO)
	_seta.position = Vector2(1070, 170)
	_seta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_painel.add_child(_seta)
	_opcoes = VBoxContainer.new()
	_opcoes.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_opcoes.offset_left = 120
	_opcoes.offset_right = 560
	_opcoes.offset_top = -420
	_opcoes.offset_bottom = -250
	_opcoes.alignment = BoxContainer.ALIGNMENT_END
	_opcoes.add_theme_constant_override("separation", 10)
	add_child(_opcoes)
	_som = AudioStreamPlayer.new()
	_som.volume_db = -14.0
	if ResourceLoader.exists("res://aventura/sons/letra.wav"):
		_som.stream = load("res://aventura/sons/letra.wav")
	add_child(_som)
	visible = false


# mostra as falas uma a uma; devolve a última escolha (-1 se nenhuma)
func falar(linhas: Array) -> int:
	_fila = linhas
	_i = 0
	_escolha = -1
	ativo = true
	visible = true
	_mostrar_linha()
	await terminou
	return _escolha


func _mostrar_linha() -> void:
	var l: Dictionary = _fila[_i]
	var quem := str(l.get("q", ""))
	_nome_fundo.visible = quem != ""
	_nome.text = quem
	_nome_fundo.size.x = maxf(220.0, 34.0 + 17.0 * quem.length())
	_texto.text = tr(str(l.get("t", "")))
	_texto.add_theme_color_override("font_color", MARFIM if quem != "" else Color(0.85, 0.82, 0.95))
	_vis = 0.0
	_texto.visible_characters = 0
	for c in _opcoes.get_children():
		c.queue_free()
	_esperando_opcao = false


func _process(delta: float) -> void:
	if not ativo:
		return
	_t += delta
	var total := _texto.text.length()
	if _vis < total:
		var antes := int(_vis)
		_vis = minf(_vis + LETRAS_POR_SEG * delta / maxf(Engine.time_scale, 0.05), float(total))
		_texto.visible_characters = int(_vis)
		if int(_vis) / 3 != antes / 3 and _som.stream != null:
			_som.pitch_scale = randf_range(0.92, 1.1)
			_som.play()
		if int(_vis) >= total:
			_terminou_texto()
	_seta.visible = _vis >= total and not _esperando_opcao
	_seta.position.y = 166.0 + sin(_t * 6.0) * 4.0


func _terminou_texto() -> void:
	var l: Dictionary = _fila[_i]
	if l.has("op"):
		_esperando_opcao = true
		var k := 0
		for txt in l["op"]:
			var b := Button.new()
			b.text = str(txt)
			b.custom_minimum_size = Vector2(440, 62)
			b.add_theme_font_override("font", _fonte)
			b.add_theme_font_size_override("font_size", 26)
			b.add_theme_color_override("font_color", MARFIM)
			b.add_theme_color_override("font_hover_color", OURO)
			for nome_st in ["normal", "hover", "pressed", "focus"]:
				var st := StyleBoxFlat.new()
				st.bg_color = {"normal": Color(0.12, 0.08, 0.05, 0.92), "hover": Color(0.25, 0.16, 0.08, 0.95),
					"pressed": Color(0.4, 0.26, 0.1, 0.97), "focus": Color(0.25, 0.16, 0.08, 0.95)}[nome_st]
				st.border_color = OURO
				st.set_border_width_all(2)
				st.set_corner_radius_all(10)
				b.add_theme_stylebox_override(nome_st, st)
			var idx := k
			b.pressed.connect(func(): _escolher(idx))
			_opcoes.add_child(b)
			k += 1
		if _opcoes.get_child_count() > 0:
			(_opcoes.get_child(0) as Button).grab_focus.call_deferred()


func _escolher(idx: int) -> void:
	_escolha = idx
	_esperando_opcao = false
	_proxima()


func _avancar() -> void:
	if not ativo or _esperando_opcao:
		return
	if _vis < _texto.text.length():
		_vis = float(_texto.text.length())     # completa a frase
		_texto.visible_characters = -1
		_terminou_texto()
		return
	_proxima()


func _proxima() -> void:
	_i += 1
	if _i >= _fila.size():
		ativo = false
		visible = false
		for c in _opcoes.get_children():
			c.queue_free()
		terminou.emit()
		return
	_mostrar_linha()


func _toque_painel(ev: InputEvent) -> void:
	if (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) or (ev is InputEventScreenTouch and ev.pressed):
		_avancar()
		get_viewport().set_input_as_handled()


func _unhandled_input(ev: InputEvent) -> void:
	if not ativo:
		return
	var vai := false
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_E]:
		vai = true
	elif ev is InputEventJoypadButton and ev.pressed and ev.button_index == JOY_BUTTON_A and not _esperando_opcao:
		vai = true
	elif (ev is InputEventScreenTouch and ev.pressed) or (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT):
		vai = true                       # toque em qualquer lugar da tela também avança
	if vai:
		_avancar()
		get_viewport().set_input_as_handled()
