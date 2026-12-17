extends Node
# Soulgate Aventura — TECLADO E MOUSE (para jogar no PC: Windows/Linux, ou teclado bluetooth no celular).
# Igual ao controle: AUTOMÁTICO (esquema padrão de PC) ou NORMAL ("aperte a tecla para ATACAR"...).
# No PC o mouse gira a câmera (o cursor some enquanto joga; Esc abre o menu e mostra o cursor).
#   Padrão: WASD anda, mouse olha, clique esquerdo ataca, clique direito (segurar) escudo, Q apara,
#           Shift rola, Espaço pula, Tab foca, roda do mouse troca de alvo, C câmera para trás,
#           1/2 poções, E interage, M mapa, Esc menu.

signal mudou

const ARQUIVO := "user://teclado.cfg"

const ACOES := [
	["frente", "Andar para frente", "segura"],
	["tras", "Andar para trás", "segura"],
	["esquerda", "Andar para a esquerda", "segura"],
	["direita", "Andar para a direita", "segura"],
	["interagir", "Interagir", "aperta"],
	["atacar", "Atacar", "aperta"],
	["defender", "Escudo (segurar)", "segura"],
	["aparar", "Aparar", "aperta"],
	["rolar", "Rolar", "aperta"],
	["pular", "Pular", "aperta"],
	["focar", "Focar no inimigo", "aperta"],
	["alvo_esq", "Trocar alvo (esquerda)", "aperta"],
	["alvo_dir", "Trocar alvo (direita)", "aperta"],
	["camera", "Câmera para trás", "aperta"],
	["aproximar", "Aproximar câmera", "aperta"],
	["afastar", "Afastar câmera", "aperta"],
	["pocao_vida", "Poção de vida", "aperta"],
	["pocao_mana", "Poção de mana", "aperta"],
	["mapa", "Mapa", "aperta"],
	["menu", "Menu", "aperta"],
]

const PADRAO := {
	"frente": ["k", KEY_W], "tras": ["k", KEY_S], "esquerda": ["k", KEY_A], "direita": ["k", KEY_D],
	"atacar": ["m", MOUSE_BUTTON_LEFT], "defender": ["m", MOUSE_BUTTON_RIGHT], "aparar": ["k", KEY_Q],
	"rolar": ["k", KEY_SHIFT], "pular": ["k", KEY_SPACE], "focar": ["k", KEY_TAB],
	"alvo_esq": ["m", MOUSE_BUTTON_WHEEL_UP], "alvo_dir": ["m", MOUSE_BUTTON_WHEEL_DOWN],
	"aproximar": ["k", KEY_EQUAL], "afastar": ["k", KEY_MINUS],
	"camera": ["k", KEY_C], "pocao_vida": ["k", KEY_1], "pocao_mana": ["k", KEY_2],
	"interagir": ["k", KEY_E], "mapa": ["k", KEY_M], "menu": ["k", KEY_ESCAPE],
}

var hud: CanvasLayer
var mapa := {}
var modo := "automatico"
var mouse_camera := true          # no PC o mouse gira a câmera
var inverter_y := false
var sensibilidade := 1.0
var botoes_tela := false          # mostrar os botões de toque no PC
var capturando := ""
var _fila: Array = []
var _segurando := {}              # ação -> apertada
var _andava := false
var _arrasto_foco := 0.0
var pc := false
var _cursor_livre := false
var _recapturar := false         # o menu soltou o mouse: ao fechar, prende de novo


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	pc = OS.has_feature("pc") or OS.get_name() in ["Windows", "Linux", "macOS"]
	botoes_tela = not pc
	_carregar()


# ---------------------------------------------------------------- nomes
func nome_ligacao(l: Array) -> String:
	if l.is_empty():
		return "—"
	if l[0] == "m":
		match int(l[1]):
			MOUSE_BUTTON_LEFT: return "Mouse esquerdo"
			MOUSE_BUTTON_RIGHT: return "Mouse direito"
			MOUSE_BUTTON_MIDDLE: return "Mouse do meio"
			MOUSE_BUTTON_WHEEL_UP: return "Roda para cima"
			MOUSE_BUTTON_WHEEL_DOWN: return "Roda para baixo"
			MOUSE_BUTTON_XBUTTON1: return "Mouse lateral 1"
			MOUSE_BUTTON_XBUTTON2: return "Mouse lateral 2"
		return "Mouse %d" % int(l[1])
	match int(l[1]):
		KEY_SPACE: return "Espaço"
		KEY_ESCAPE: return "Esc"
		KEY_SHIFT: return "Shift"
		KEY_CTRL: return "Ctrl"
		KEY_ALT: return "Alt"
		KEY_TAB: return "Tab"
		KEY_ENTER: return "Enter"
		KEY_UP: return "↑"
		KEY_DOWN: return "↓"
		KEY_LEFT: return "←"
		KEY_RIGHT: return "→"
	return OS.get_keycode_string(int(l[1]))


# ---------------------------------------------------------------- mapeamento
func automatico() -> void:
	modo = "automatico"
	mapa = PADRAO.duplicate(true)
	capturando = ""
	_fila.clear()
	_salvar()
	mudou.emit()


func mapear(acao: String) -> void:
	capturando = acao
	_fila.clear()
	mudou.emit()


func mapear_tudo() -> void:
	_fila.clear()
	for a in ACOES:
		_fila.append(a[0])
	capturando = _fila.pop_front()
	mudou.emit()


func cancelar_mapeamento() -> void:
	capturando = ""
	_fila.clear()
	mudou.emit()


func _capturar(l: Array) -> void:
	var acao := capturando
	for k in mapa.keys():
		if k != acao and mapa[k] == l:
			mapa.erase(k)
	mapa[acao] = l
	modo = "normal"
	capturando = _fila.pop_front() if not _fila.is_empty() else ""
	_salvar()
	mudou.emit()


func _salvar() -> void:
	var cf := ConfigFile.new()
	cf.set_value("teclado", "modo", modo)
	cf.set_value("teclado", "mapa", mapa)
	cf.set_value("teclado", "mouse_camera", mouse_camera)
	cf.set_value("teclado", "inverter_y", inverter_y)
	cf.set_value("teclado", "sensibilidade", sensibilidade)
	cf.set_value("teclado", "botoes_tela", botoes_tela)
	cf.save(ARQUIVO)


func salvar_opcoes() -> void:
	_salvar()
	mudou.emit()


func _carregar() -> void:
	mapa = PADRAO.duplicate(true)
	var cf := ConfigFile.new()
	if cf.load(ARQUIVO) != OK:
		return
	modo = str(cf.get_value("teclado", "modo", "automatico"))
	mouse_camera = bool(cf.get_value("teclado", "mouse_camera", true))
	inverter_y = bool(cf.get_value("teclado", "inverter_y", false))
	sensibilidade = float(cf.get_value("teclado", "sensibilidade", 1.0))
	botoes_tela = bool(cf.get_value("teclado", "botoes_tela", not pc))
	if modo == "normal":
		var m = cf.get_value("teclado", "mapa", {})
		if m is Dictionary and not m.is_empty():
			mapa = m
			# Perfis antigos podem já usar E para outro comando.
			if not mapa.has("interagir"):
				for tecla in [KEY_E, KEY_F, KEY_R]:
					if _acao_de(["k", tecla]) == "":
						mapa["interagir"] = ["k", tecla]
						break


func _acao_de(l: Array) -> String:
	for k in mapa:
		if mapa[k] == l:
			return k
	return ""


# ---------------------------------------------------------------- entrada
func olhando_com_mouse() -> bool:
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED


func _em_interacao() -> bool:
	return hud != null and (hud._quadro != null or (hud.dialogo != null and hud.dialogo.ativo))


func _input(ev: InputEvent) -> void:
	if pc and ev is InputEventKey and ev.keycode == KEY_ALT and not ev.echo:
		if not ev.pressed:
			_cursor_livre = false
		elif capturando == "" and _acao_de(["k", KEY_ALT]) == "":
			_cursor_livre = true
			_soltar_mouse()
			return
	# Durante a conversa, deixe o cursor livre para escolher uma resposta.
	if _em_interacao():
		_soltar_mouse()
		if ev is InputEventKey and ev.pressed and not ev.echo:
			var tecla: int = ev.physical_keycode if ev.physical_keycode != KEY_NONE else ev.keycode
			if _acao_de(["k", tecla]) == "interagir" and hud.dialogo and hud.dialogo.ativo:
				get_viewport().set_input_as_handled()
				hud.dialogo._avancar()
		return
	var l: Array = []
	var apertado := false
	if ev is InputEventKey:
		var k := ev as InputEventKey
		if k.echo:
			return
		var codigo := k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
		l = ["k", codigo]
		apertado = k.pressed
		if capturando != "" and apertado:
			if codigo == KEY_ESCAPE:
				cancelar_mapeamento()
			else:
				_capturar(l)
			get_viewport().set_input_as_handled()
			return
	elif ev is InputEventMouseButton:
		var b := ev as InputEventMouseButton
		l = ["m", b.button_index]
		apertado = b.pressed
		if capturando != "" and apertado:
			_capturar(l)
			get_viewport().set_input_as_handled()
			return
		# Deixa o cartão receber o clique antes de capturar o cursor.
		if pc and (_cursor_livre or not olhando_com_mouse()) and not _menu_aberto() and not get_tree().paused:
			if hud and hud.sobre_missao(b.position) and b.button_index == MOUSE_BUTTON_LEFT:
				get_viewport().set_input_as_handled()
				if apertado and not hud.heroi.em_cena and not hud._indo:
					hud.quadro_missao.pressed.emit()
				return
			if _cursor_livre:
				return
		# no PC, clicar no jogo prende o mouse (para olhar em volta)
		if pc and mouse_camera and apertado and not olhando_com_mouse() and not _menu_aberto() and not get_tree().paused:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			get_viewport().set_input_as_handled()
			return
		if not olhando_com_mouse() and l[1] in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			return     # cursor solto: o clique é para a tela (botões, menu)
	elif ev is InputEventMouseMotion and olhando_com_mouse() and not get_tree().paused:
		var m := ev as InputEventMouseMotion
		_olhar(m.relative)
		return
	else:
		return
	if capturando != "":
		return
	_evento(l, apertado)


func _menu_aberto() -> bool:
	return hud != null and hud.menu != null and hud.menu.visible


func _olhar(rel: Vector2) -> void:
	var c = hud.controles
	if c == null:
		return
	var h = c.heroi
	if h.foco != null:
		# focado: empurrar o mouse para o lado troca de alvo
		_arrasto_foco += rel.x
		if absf(_arrasto_foco) > 140.0:
			h.trocar_foco(1 if _arrasto_foco > 0.0 else -1)
			_arrasto_foco = 0.0
		return
	_arrasto_foco = 0.0
	var s := 0.55 * sensibilidade
	c.camera.girar(rel.x * s, (rel.y if not inverter_y else -rel.y) * s)


func _evento(l: Array, apertado: bool) -> void:
	var acao := _acao_de(l)
	if acao == "":
		return
	if _menu_aberto():
		if apertado and acao in ["menu", "mapa"]:
			hud.fechar_menu()
			get_viewport().set_input_as_handled()
		return
	if hud == null or hud.controles == null or get_tree().paused:
		return
	var c = hud.controles
	var h = c.heroi
	# treino que só deixa alguns botões (ex.: só aparar): o resto do teclado não faz nada
	if not c.so_estes.is_empty():
		var vale: String = {"frente": "joystick", "tras": "joystick", "esquerda": "joystick", "direita": "joystick",
			"pocao_vida": "pocao", "focar": "camera"}.get(acao, acao)
		if not vale in c.so_estes and acao != "menu":
			return
	if acao in ["frente", "tras", "esquerda", "direita"]:
		_segurando[acao] = apertado
		return
	if acao == "defender":
		_segurando["defender"] = apertado
		h.defender(apertado)
		return
	if not apertado:
		return
	get_viewport().set_input_as_handled()
	match acao:
		"interagir":
			hud.interagir()
		"atacar", "pular", "rolar", "aparar":
			c._apertar(acao)
		"menu":
			_soltar_mouse()
			c._apertar("menu")
		"focar":
			h.focar()
			c.queue_redraw()
		"camera":
			c.camera.atras_do_heroi()
		"aproximar", "afastar":
			c.camera.ajustar_zoom(0.85 if acao == "aproximar" else 1.0 / 0.85)
		"pocao_vida":
			c._apertar("pocao")
		"pocao_mana":
			if hud.estado != null:
				hud._usar_pocao(1)
		"alvo_esq":
			h.trocar_foco(-1)
		"alvo_dir":
			h.trocar_foco(1)
		"mapa":
			_soltar_mouse()
			hud.abrir_menu("mapa")


func _soltar_mouse() -> void:
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_recapturar = true


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_soltar_mouse()
		_recapturar = false
		_cursor_livre = false
		_segurando.clear()


func _process(_delta: float) -> void:
	if hud == null or hud.controles == null:
		return
	var c = hud.controles
	# botões de toque: no PC ficam escondidos (opção na aba PC)
	c.visible = botoes_tela
	c.ignorar_mouse = olhando_com_mouse() or (pc and not botoes_tela)
	if _menu_aberto() or get_tree().paused or _em_interacao():
		_segurando.clear()
		_soltar_mouse()
		return
	if capturando != "":
		return
	if _recapturar and not _cursor_livre and pc and mouse_camera and not hud._indo:
		_recapturar = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	# andar com as teclas (as setas também andam)
	var v := Vector2(
		float(_segurando.get("direita", false) or Input.is_physical_key_pressed(KEY_RIGHT)) - float(_segurando.get("esquerda", false) or Input.is_physical_key_pressed(KEY_LEFT)),
		float(_segurando.get("frente", false) or Input.is_physical_key_pressed(KEY_UP)) - float(_segurando.get("tras", false) or Input.is_physical_key_pressed(KEY_DOWN)))
	# Um toque emulado pelo mouse pode perder a soltura ao capturar a câmera.
	if pc and c.joy_id != -1 and (not botoes_tela or v != Vector2.ZERO):
		c.soltar_tudo()
	if c.joy_id == -1 and c.joystick_livre():
		if v != Vector2.ZERO:
			c.heroi.entrada = v.limit_length(1.0)
			_andava = true
		elif _andava:
			c.heroi.entrada = Vector2.ZERO
			_andava = false
