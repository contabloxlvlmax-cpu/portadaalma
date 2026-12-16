extends Node
# Soulgate Aventura — CONTROLE (bluetooth ou com fio) para jogar sem tocar na tela.
# O Android pareia o controle pelo Bluetooth do próprio celular; quando ele liga, o Godot avisa e o jogo
# passa a ouvir os botões. Dois jeitos de configurar (aba "Controle" do menu):
#   AUTOMÁTICO : usa a lista de controles que o Godot já conhece (Xbox, PlayStation, Switch, 8BitDo e vários
#                genéricos) com o esquema do Dark Souls (R1 ataca, L1 escudo, L2 apara...).
#   NORMAL     : o jogador escolhe: "aperte o botão para ATACAR" e assim por diante (salvo no celular).
# Analógico esquerdo anda, direito gira a câmera (ou troca de alvo quando focado).
# Com o menu aberto: setas/analógico escolhem, A confirma, B fecha, LB/RB trocam de aba.

signal mudou                      # conectou/desconectou/mapa mudou (a aba Controle se redesenha)
signal capturado(acao: String)    # mapeamento normal: pegou o botão da ação

const ARQUIVO := "user://controle.cfg"
const ZONA_MORTA := 0.22
const GATILHO := 0.5             # quanto o gatilho (L2/R2) precisa descer para valer como apertado

# [id, nome na tela, tipo] — tipo "aperta" (um toque) ou "segura" (enquanto estiver apertado)
const ACOES := [
	["atacar", "Atacar", "aperta"],
	["defender", "Escudo (segurar)", "segura"],
	["aparar", "Aparar", "aperta"],
	["rolar", "Rolar", "aperta"],
	["pular", "Pular", "aperta"],
	["focar", "Focar no inimigo", "aperta"],
	["camera", "Câmera para trás", "aperta"],
	["pocao_vida", "Poção de vida", "aperta"],
	["pocao_mana", "Poção de mana", "aperta"],
	["alvo_esq", "Trocar alvo (esquerda)", "aperta"],
	["alvo_dir", "Trocar alvo (direita)", "aperta"],
	["menu", "Menu", "aperta"],
	["mapa", "Mapa", "aperta"],
]

# esquema automático (posições do controle padrão do Godot: A embaixo, B à direita, X à esquerda, Y em cima)
const PADRAO := {
	"atacar": ["b", JOY_BUTTON_RIGHT_SHOULDER],
	"defender": ["b", JOY_BUTTON_LEFT_SHOULDER],
	"aparar": ["e", JOY_AXIS_TRIGGER_LEFT],
	"rolar": ["b", JOY_BUTTON_B],
	"pular": ["b", JOY_BUTTON_A],
	"focar": ["b", JOY_BUTTON_RIGHT_STICK],
	"camera": ["b", JOY_BUTTON_LEFT_STICK],
	"pocao_vida": ["b", JOY_BUTTON_X],
	"pocao_mana": ["b", JOY_BUTTON_Y],
	"alvo_esq": ["b", JOY_BUTTON_DPAD_LEFT],
	"alvo_dir": ["b", JOY_BUTTON_DPAD_RIGHT],
	"menu": ["b", JOY_BUTTON_START],
	"mapa": ["b", JOY_BUTTON_BACK],
}

var hud: CanvasLayer
var mapa := {}                    # ação -> ["b", botão] ou ["e", eixo] (eixo = gatilho / direção do analógico)
var modo := "automatico"          # "automatico" ou "normal"
var inverter_y := false
var sensibilidade := 1.0
var capturando := ""              # ação esperando o botão (mapeamento normal)
var _fila: Array = []             # "mapear tudo": ações que ainda faltam
var _eixos_apertados := {}        # eixo -> bool (gatilho funcionando como botão)
var _segurando := {}
var _usou_controle := false
var eixos := {}                   # eixo -> valor (vem dos eventos: funciona com qualquer controle)
var _t_sem_controle := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_carregar()
	Input.joy_connection_changed.connect(_conexao)


# ---------------------------------------------------------------- estado do controle
func conectados() -> Array:
	return Input.get_connected_joypads()


func nome_controle() -> String:
	var j := conectados()
	if j.is_empty():
		return ""
	return Input.get_joy_name(j[0])


func conhecido() -> bool:
	var j := conectados()
	return not j.is_empty() and Input.is_joy_known(j[0])


func estilo() -> String:
	# para escrever os nomes dos botões do jeito do controle
	var n := nome_controle().to_lower()
	if n.contains("ps") or n.contains("dualsense") or n.contains("dualshock") or n.contains("sony") or n.contains("playstation"):
		return "ps"
	if n.contains("nintendo") or n.contains("switch") or n.contains("joy-con"):
		return "nin"
	return "xbox"


func _conexao(_dispositivo: int, ligado: bool) -> void:
	if hud:
		if ligado:
			hud.mostrar_aviso(tr("Controle conectado: ") + nome_controle())
		else:
			hud.mostrar_aviso("Controle desconectado")
			_soltar_tudo()
	mudou.emit()


# ---------------------------------------------------------------- nomes dos botões
func nome_ligacao(l: Array) -> String:
	if l.is_empty():
		return "—"
	var ps := estilo() == "ps"
	if l[0] == "e":
		match int(l[1]):
			JOY_AXIS_TRIGGER_LEFT: return "L2" if ps else "LT"
			JOY_AXIS_TRIGGER_RIGHT: return "R2" if ps else "RT"
			_: return tr("Eixo %d") % int(l[1])
	match int(l[1]):
		JOY_BUTTON_A: return "✕" if ps else "A"
		JOY_BUTTON_B: return "○" if ps else "B"
		JOY_BUTTON_X: return "□" if ps else "X"
		JOY_BUTTON_Y: return "△" if ps else "Y"
		JOY_BUTTON_LEFT_SHOULDER: return "L1" if ps else "LB"
		JOY_BUTTON_RIGHT_SHOULDER: return "R1" if ps else "RB"
		JOY_BUTTON_LEFT_STICK: return "L3"
		JOY_BUTTON_RIGHT_STICK: return "R3"
		JOY_BUTTON_START: return "Options" if ps else "Start"
		JOY_BUTTON_BACK: return "Share" if ps else "Select"
		JOY_BUTTON_GUIDE: return "PS" if ps else "Guia"
		JOY_BUTTON_DPAD_UP: return "↑"
		JOY_BUTTON_DPAD_DOWN: return "↓"
		JOY_BUTTON_DPAD_LEFT: return "←"
		JOY_BUTTON_DPAD_RIGHT: return "→"
	return tr("Botão %d") % int(l[1])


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
	# o mesmo botão não fica em duas ações: tira da outra
	for k in mapa.keys():
		if k != acao and mapa[k] == l:
			mapa.erase(k)
	mapa[acao] = l
	modo = "normal"
	capturado.emit(acao)
	capturando = _fila.pop_front() if not _fila.is_empty() else ""
	_salvar()
	mudou.emit()


func _salvar() -> void:
	var cf := ConfigFile.new()
	cf.set_value("controle", "modo", modo)
	cf.set_value("controle", "mapa", mapa)
	cf.set_value("controle", "inverter_y", inverter_y)
	cf.set_value("controle", "sensibilidade", sensibilidade)
	cf.save(ARQUIVO)


func _carregar() -> void:
	var cf := ConfigFile.new()
	mapa = PADRAO.duplicate(true)
	if cf.load(ARQUIVO) != OK:
		return
	modo = str(cf.get_value("controle", "modo", "automatico"))
	inverter_y = bool(cf.get_value("controle", "inverter_y", false))
	sensibilidade = float(cf.get_value("controle", "sensibilidade", 1.0))
	if modo == "normal":
		var m = cf.get_value("controle", "mapa", {})
		if m is Dictionary and not m.is_empty():
			mapa = m


func salvar_opcoes() -> void:
	_salvar()


# ---------------------------------------------------------------- abrir o Bluetooth do Android
func abrir_bluetooth() -> bool:
	if OS.get_name() != "Android" or not Engine.has_singleton("AndroidRuntime"):
		return false
	var rt = Engine.get_singleton("AndroidRuntime")
	var atividade = rt.getActivity()
	if atividade == null:
		return false
	var Intent = JavaClassWrapper.wrap("android.content.Intent")
	if Intent == null:
		return false
	var i = Intent.Intent()
	i.setAction("android.settings.BLUETOOTH_SETTINGS")
	atividade.startActivity(i)
	return true


# ---------------------------------------------------------------- entrada
func _acao_de(l: Array) -> String:
	for k in mapa:
		if mapa[k] == l:
			return k
	return ""


func _input(ev: InputEvent) -> void:
	if ev is InputEventJoypadButton:
		var b := ev as InputEventJoypadButton
		_marcar_uso()
		if capturando != "":
			if b.pressed:
				_capturar(["b", b.button_index])
				get_viewport().set_input_as_handled()
			return
		_evento(["b", b.button_index], b.pressed)
	elif ev is InputEventJoypadMotion:
		var m := ev as InputEventJoypadMotion
		var eixo := m.axis
		eixos[eixo] = m.axis_value
		if absf(m.axis_value) > ZONA_MORTA:
			_marcar_uso()
		if eixo == JOY_AXIS_TRIGGER_LEFT or eixo == JOY_AXIS_TRIGGER_RIGHT:
			var ap := m.axis_value > GATILHO
			if ap != bool(_eixos_apertados.get(eixo, false)):
				_eixos_apertados[eixo] = ap
				if capturando != "":
					if ap:
						_capturar(["e", eixo])
					return
				_evento(["e", eixo], ap)
	elif (ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed):
		# tocou na tela: os botões da tela voltam a aparecer
		_usou_controle = false
		_t_sem_controle = 0.0


func _marcar_uso() -> void:
	_usou_controle = true
	_t_sem_controle = 0.0


func _evento(l: Array, apertado: bool) -> void:
	var acao := _acao_de(l)
	var menu_aberto: bool = hud != null and hud.menu != null and hud.menu.visible
	if menu_aberto:
		_no_menu(l, acao, apertado)
		return
	if hud == null or hud.controles == null or get_tree().paused:
		return
	var c = hud.controles
	var h = c.heroi
	if acao == "defender":
		_segurando["defender"] = apertado
		h.defender(apertado)
		return
	if not apertado or acao == "":
		return
	match acao:
		"atacar", "pular", "rolar", "aparar", "menu":
			c._apertar(acao)
		"focar":
			h.focar()      # foca; se já estiver focado, solta
			c.queue_redraw()
		"camera":
			c.camera.atras_do_heroi()
		"pocao_vida":
			if hud.has_method("_usar_pocao") and hud.estado != null:
				hud._usar_pocao(0)
		"pocao_mana":
			if hud.has_method("_usar_pocao") and hud.estado != null:
				hud._usar_pocao(1)
		"alvo_esq":
			h.trocar_foco(-1)
		"alvo_dir":
			h.trocar_foco(1)
		"mapa":
			hud.abrir_menu("mapa")


# com o menu aberto: LB/RB trocam de aba, B ou Start fecham (A e as setas o Godot já usa para escolher)
func _no_menu(l: Array, acao: String, apertado: bool) -> void:
	if not apertado or l[0] != "b":
		return
	match int(l[1]):
		JOY_BUTTON_LEFT_SHOULDER:
			hud.trocar_aba(-1)
		JOY_BUTTON_RIGHT_SHOULDER:
			hud.trocar_aba(1)
		JOY_BUTTON_B:
			hud.fechar_menu()
		JOY_BUTTON_START:
			hud.fechar_menu()
		_:
			if acao == "menu":
				hud.fechar_menu()


func _soltar_tudo() -> void:
	_segurando.clear()
	_eixos_apertados.clear()
	eixos.clear()
	if hud and hud.controles and hud.controles.heroi:
		hud.controles.heroi.defender(false)
		hud.controles.heroi.entrada = Vector2.ZERO


func _process(delta: float) -> void:
	if hud == null or hud.controles == null:
		return
	var c = hud.controles
	_t_sem_controle += delta
	# botões da tela somem enquanto joga no controle (tocar na tela traz de volta)
	var alvo_alfa := 0.0 if _usou_controle else 1.0
	c.modulate.a = move_toward(c.modulate.a, alvo_alfa, delta * 4.0)
	if get_tree().paused or capturando != "" or eixos.is_empty():
		return
	# analógico esquerdo: andar (o joystick da tela tem prioridade se estiver sendo usado)
	if c.joy_id == -1 and not c.teclado:
		var v := Vector2(float(eixos.get(JOY_AXIS_LEFT_X, 0.0)), -float(eixos.get(JOY_AXIS_LEFT_Y, 0.0)))
		if v.length() < ZONA_MORTA:
			v = Vector2.ZERO
		else:
			v = v.normalized() * inverse_lerp(ZONA_MORTA, 1.0, minf(v.length(), 1.0))
		if v != Vector2.ZERO or _segurando.get("andando", false):
			c.heroi.entrada = v
			_segurando["andando"] = v != Vector2.ZERO
	# analógico direito: câmera (focado: empurrar para o lado troca de alvo)
	var r := Vector2(float(eixos.get(JOY_AXIS_RIGHT_X, 0.0)), float(eixos.get(JOY_AXIS_RIGHT_Y, 0.0)))
	if r.length() > ZONA_MORTA and c.cam_id == -1:
		if c.heroi.foco != null:
			if absf(r.x) > 0.75 and not _segurando.get("troca", false):
				_segurando["troca"] = true
				c.heroi.trocar_foco(1 if r.x > 0 else -1)
		else:
			var k := 560.0 * sensibilidade * delta
			c.camera.girar(r.x * k, (r.y if not inverter_y else -r.y) * k * 0.7)
	if absf(r.x) < 0.4:
		_segurando["troca"] = false
