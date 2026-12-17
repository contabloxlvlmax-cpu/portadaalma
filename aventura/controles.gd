extends Control
# Soulgate Aventura — controles de toque com a arte nova (aventura/interface/*.png).
# Vários dedos ao mesmo tempo:
#   metade esquerda  -> joystick (aparece onde o dedo encosta; parado, fica no canto)
#   metade direita   -> arrastar gira a câmera
#   botões redondos  -> ATACAR (grande), PULAR, ROLAR, ESCUDO (segurar = defender), APARAR;
#                       FOCAR (mira ou solta o inimigo) junto dos botões de luta; no alto: menu (só existe o Guerreiro, não troca de herói)
#   focado num inimigo, arrastar o dedo para o lado troca de alvo
# Os botões de habilidade (que virão depois) têm lugar reservado em volta do ATACAR (VAGAS_HABILIDADE).

const AJ := preload("res://aventura/ajustes_combate.gd")
signal botao(nome: String)

const JOY_RAIO := 100.0
const UI := "res://aventura/interface/"

var heroi: CharacterBody3D
var camera: Node3D
var joy_id := -1
var joy_centro := Vector2.ZERO
var joy_dedo := Vector2.ZERO
var cam_id := -1
var cam_ultimo := Vector2.ZERO
var pinca_id := -1
var pinca_ultimo := Vector2.ZERO
var _sem_folego := false
var _armado_visto := true
const BOTOES_LUTA := ["atacar", "defender", "aparar", "camera"]


# treino (ex.: aparo com o Roderic): só estes botões aparecem e funcionam. Vazio = todos.
# Sem "joystick" na lista, o joystick some e o herói fica parado.
var so_estes: Array = []
var pocoes := 0               # quantas poções de vida (o número aparece no botão)
var _pocoes_vistas := -1

# botões de luta só aparecem depois que ele tem espada e escudo
func _vale(nome: String) -> bool:
	if not so_estes.is_empty():
		return nome in so_estes
	return heroi == null or not ("armado" in heroi) or heroi.armado or not (nome in BOTOES_LUTA)


func joystick_livre() -> bool:
	return so_estes.is_empty() or "joystick" in so_estes


func limitar(lista: Array) -> void:
	so_estes = lista
	soltar_tudo()
	queue_redraw()
var botao_id := {}            # toque -> nome do botão
var botoes: Array = []        # {nome, icone, centro, raio, base}
var tela := Vector2.ZERO
var teclado := false
var apertos := {}             # nome -> 1.0 quando aperta, cai até 0 (animação)
var texturas := {}
var _arrasto_foco := 0.0
var _foco_visto := false
var ignorar_mouse := false     # no PC com o mouse preso, os "toques" que o mouse imita não contam
const VAGAS_HABILIDADE := [Vector2(-330, -235), Vector2(-268, -352), Vector2(-150, -395)]


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for n in ["botao_grande", "botao", "botao_pequeno", "brilho", "joy_base", "joy_pino", "icone_atacar",
			"icone_pular", "icone_rolar", "icone_menu", "icone_camera", "icone_heroi", "icone_defender",
			"icone_aparar", "icone_foco", "icone_pocao"]:
		texturas[n] = load(UI + n + ".png")
	_montar()


# usa o tamanho da tela de verdade (o "size" do Control pode ainda ser zero no começo)
func _montar() -> void:
	var t := get_viewport_rect().size
	tela = t
	botoes = [
		{"nome": "atacar", "icone": "icone_atacar", "centro": Vector2(t.x - 165, t.y - 150), "raio": 84.0, "base": "botao_grande"},
		{"nome": "pular", "icone": "icone_pular", "centro": Vector2(t.x - 72, t.y - 300), "raio": 54.0, "base": "botao"},
		{"nome": "rolar", "icone": "icone_rolar", "centro": Vector2(t.x - 318, t.y - 84), "raio": 54.0, "base": "botao"},
		{"nome": "menu", "icone": "icone_menu", "centro": Vector2(t.x - 54, 50), "raio": 36.0, "base": "botao_pequeno"},
		# FOCAR no inimigo: junto dos botões de luta (antes ficava pequeno lá em cima e ninguém achava)
		{"nome": "camera", "icone": "icone_camera", "centro": Vector2(t.x - 420, t.y - 372), "raio": 46.0, "base": "botao"},
		{"nome": "defender", "icone": "icone_defender", "centro": Vector2(t.x - 462, t.y - 96), "raio": 54.0, "base": "botao"},
		{"nome": "aparar", "icone": "icone_aparar", "centro": Vector2(t.x - 478, t.y - 232), "raio": 46.0, "base": "botao"},
		# POÇÃO (13/12): em cima do joystick, à mão do polegar esquerdo, com o número de poções
		{"nome": "pocao", "icone": "icone_pocao", "centro": Vector2(96, t.y - 372), "raio": 44.0, "base": "botao"},
	]
	queue_redraw()


func _botao_em(p: Vector2) -> String:
	for b in botoes:
		if _vale(b["nome"]) and p.distance_to(b["centro"]) <= float(b["raio"]) + 16.0:
			return b["nome"]
	return ""


func _notification(aviso: int) -> void:
	if aviso == NOTIFICATION_APPLICATION_FOCUS_OUT or aviso == NOTIFICATION_APPLICATION_PAUSED or aviso == NOTIFICATION_PAUSED:
		soltar_tudo()


func _soltar_dedo(id: int) -> void:
	if id == joy_id:
		joy_id = -1
		heroi.entrada = Vector2.ZERO
	elif id == cam_id:
		# Continua o giro com o dedo que restou, sem saltar.
		cam_id = pinca_id
		cam_ultimo = pinca_ultimo
		pinca_id = -1
		_arrasto_foco = 0.0
	elif id == pinca_id:
		pinca_id = -1
	if botao_id.get(id, "") == "defender":
		heroi.defender(false)
	botao_id.erase(id)


func _input(ev: InputEvent) -> void:
	if get_tree().paused:
		return
	if ignorar_mouse and (ev is InputEventScreenTouch or ev is InputEventScreenDrag) and ev.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if ev is InputEventScreenTouch:
		var t := ev as InputEventScreenTouch
		if t.pressed and not t.canceled:
			# O Android pode reutilizar o índice se a soltura anterior se perdeu.
			_soltar_dedo(t.index)
			var nome := _botao_em(t.position)
			if nome != "":
				botao_id[t.index] = nome
				_apertar(nome)
			elif t.position.x < tela.x * 0.45 and joy_id == -1 and joystick_livre():
				joy_id = t.index
				joy_centro = t.position
				joy_dedo = t.position
			elif cam_id == -1:
				cam_id = t.index
				cam_ultimo = t.position
			elif pinca_id == -1:
				pinca_id = t.index
				pinca_ultimo = t.position
				_arrasto_foco = 0.0
		else:
			_soltar_dedo(t.index)
		queue_redraw()
	elif ev is InputEventScreenDrag:
		var d := ev as InputEventScreenDrag
		if d.index == joy_id:
			joy_dedo = d.position
			var v := (joy_dedo - joy_centro) / JOY_RAIO
			heroi.entrada = Vector2(v.x, -v.y).limit_length(1.0)
			queue_redraw()
		elif pinca_id != -1 and (d.index == cam_id or d.index == pinca_id):
			# Distância mínima evita um salto quando os dedos se cruzam.
			var antes := maxf(48.0, cam_ultimo.distance_to(pinca_ultimo))
			if d.index == cam_id:
				cam_ultimo = d.position
			else:
				pinca_ultimo = d.position
			var agora := maxf(48.0, cam_ultimo.distance_to(pinca_ultimo))
			camera.ajustar_zoom(antes / agora)
		elif d.index == cam_id:
			if heroi.foco != null:
				# focado: arrastar para o lado troca de alvo
				_arrasto_foco += d.position.x - cam_ultimo.x
				if absf(_arrasto_foco) > 90.0:
					heroi.trocar_foco(1 if _arrasto_foco > 0.0 else -1)
					_arrasto_foco = 0.0
			else:
				_arrasto_foco = 0.0
				camera.girar(d.position.x - cam_ultimo.x, d.position.y - cam_ultimo.y)
			cam_ultimo = d.position


# chamado ao pausar: com o jogo pausado os dedos soltos não chegam aqui, então limpa tudo
func soltar_tudo() -> void:
	joy_id = -1
	cam_id = -1
	pinca_id = -1
	_arrasto_foco = 0.0
	botao_id.clear()
	if heroi:
		heroi.entrada = Vector2.ZERO
		heroi.defender(false)
	queue_redraw()


func _apertar(nome: String) -> void:
	apertos[nome] = 1.0
	match nome:
		"atacar":
			if heroi.has_method("atacar"):
				heroi.atacar()
		"pular":
			heroi.pular()
		"rolar":
			heroi.rolar()
		"camera":
			heroi.focar()
		"defender":
			heroi.defender(true)
		"aparar":
			heroi.aparar()
		"pocao":
			if heroi.has_method("beber"):
				heroi.beber()
	botao.emit(nome)


func _process(delta: float) -> void:
	if get_viewport_rect().size != tela:
		_montar()
	var mudou := false
	for k in apertos.keys():
		apertos[k] = maxf(apertos[k] - delta * 4.0, 0.0)
		mudou = true
		if apertos[k] <= 0.0:
			apertos.erase(k)
	if mudou:
		queue_redraw()
	if heroi != null and "vigor" in heroi:
		var sem: bool = heroi.vigor < AJ.CUSTO_ROLAR
		if sem != _sem_folego:
			_sem_folego = sem
			queue_redraw()
	if heroi != null and "armado" in heroi and heroi.armado != _armado_visto:
		_armado_visto = heroi.armado
		queue_redraw()
	if pocoes != _pocoes_vistas:
		_pocoes_vistas = pocoes
		queue_redraw()
	if heroi != null and (heroi.foco != null) != _foco_visto:
		_foco_visto = heroi.foco != null
		queue_redraw()
	# (teclado e mouse ficam em teclado_mouse.gd)


func _tex(nome: String, centro: Vector2, lado: float, cor := Color.WHITE) -> void:
	draw_texture_rect(texturas[nome], Rect2(centro - Vector2(lado, lado) * 0.5, Vector2(lado, lado)), false, cor)


func _draw() -> void:
	# joystick (some no treino que não deixa andar)
	if not joystick_livre():
		_draw_botoes()
		return
	var base := Vector2(200, tela.y - 175)
	var segurando := joy_id != -1
	var centro := joy_centro if segurando else base
	_tex("joy_base", centro, JOY_RAIO * 2.35, Color(1, 1, 1, 1.0 if segurando else 0.7))
	var pino := centro + (joy_dedo - joy_centro).limit_length(JOY_RAIO) if segurando else centro
	_tex("joy_pino", pino, 98.0, Color(1, 1, 1, 1.0 if segurando else 0.8))
	_draw_botoes()


func _draw_botoes() -> void:
	# botões
	for b in botoes:
		var nome: String = b["nome"]
		if not _vale(nome):
			continue
		var apertado: bool = botao_id.values().has(nome)
		var anim: float = apertos.get(nome, 0.0)
		var r: float = b["raio"]
		var c: Vector2 = b["centro"]
		var esc := 1.0 - (0.08 if apertado else 0.0) + anim * 0.06
		if apertado or anim > 0.0:
			_tex("brilho", c, r * 3.4, Color(1, 0.85, 0.5, 0.55 * maxf(anim, 0.6 if apertado else 0.0)))
		if anim > 0.0:
			# onda que se espalha a partir do botão tocado
			draw_arc(c, r * (1.05 + (1.0 - anim) * 0.55), 0.0, TAU, 40, Color(1.0, 0.9, 0.6, anim * 0.8), 4.0 * anim + 1.0, true)
		_tex(b["base"], c, r * 2.3 * esc)
		var ligado: bool = nome == "camera" and heroi != null and heroi.foco != null
		var cor_ic := Color(1.0, 0.86, 0.55) if (apertado or ligado) else Color(0.99, 0.96, 0.9)
		# sem fôlego para esta ação: o ícone fica avermelhado e apagado
		var custo := {"atacar": AJ.CUSTO_GOLPE, "rolar": AJ.CUSTO_ROLAR, "aparar": AJ.CUSTO_APARAR}.get(nome, 0.0) as float
		if custo > 0.0 and heroi != null and "vigor" in heroi and heroi.vigor < custo:
			cor_ic = Color(0.95, 0.45, 0.4, 0.55)
		if ligado:
			_tex("brilho", c, r * 3.0, Color(1, 0.85, 0.5, 0.45))
		if nome == "pocao":
			cor_ic = Color(1.0, 0.45, 0.42) if pocoes > 0 else Color(0.6, 0.55, 0.55, 0.5)
		_tex(b["icone"], c + Vector2(0, -1), r * (1.22 if r > 60.0 else 1.12) * esc, cor_ic)
		if nome == "pocao":
			# bolinha com o número de poções
			var pb := c + Vector2(r * 0.72, r * 0.72)
			draw_circle(pb, 17.0, Color(0.12, 0.07, 0.04, 0.92))
			draw_arc(pb, 17.0, 0.0, TAU, 28, Color(1.0, 0.82, 0.42), 2.5, true)
			var fonte := ThemeDB.fallback_font
			var txt := str(pocoes)
			var tam := fonte.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 22)
			draw_string(fonte, pb + Vector2(-tam.x * 0.5, 8.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1.0, 0.95, 0.85))
