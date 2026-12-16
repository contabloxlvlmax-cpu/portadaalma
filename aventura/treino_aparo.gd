extends Node
# Soulgate Aventura — TREINO DE APARO com o Guarda Roderic (13/12/2026).
# O próprio Roderic ensina ali mesmo, na frente da Guilda: pega uma espada de madeira e ataca o Thalion.
# Durante o treino só o botão APARAR fica na tela (sem andar, sem atacar, sem pular).
# Cada golpe: ele PREPARA devagar (a espada brilha) e desce. Aparou no tempo certo = conta.
# Errou: ele diz se foi cedo ou tarde. O terceiro golpe é diferente (mais lento), para aprender a LER o golpe.
# Uso: var t := preload("res://aventura/treino_aparo.gd").new(); t.roderic = npc; t.heroi = ...; t.hud = ...
#      add_child(t); await t.terminou

signal terminou

var roderic: Node3D
var heroi: CharacterBody3D
var hud: CanvasLayer
var camera: Node3D
var qtd := 3
var feitos := 0

var _ap: AnimationPlayer
var _sk: Skeleton3D
var _espada: Node3D
var _brilho: Sprite3D
var _fala: Label3D
var _fase := "comeco"
var _t := 0.0
var _bateu := false
var _golpe: Dictionary
var _n_golpes := 0
var _rot0 := 0.0
var _pos0 := Vector3.ZERO
var _anim0 := ""
var _apertou_em := -1.0          # quando (em _t do golpe) o herói apertou aparar
var _acabou := false
var ainda_vale: Callable          # a missão ainda está neste passo? (se acabou por outro caminho, o treino para)

# os mesmos golpes do Cavaleiro Sombrio (aventura/inimigo.gd), um pouco mais lentos para aprender
const GOLPES := [
	{"anim": "av/av_espada", "prep": 0.25, "v_prep": 0.42, "v": 1.0, "acerta": 0.33},
	{"anim": "av/av_espada", "prep": 0.25, "v_prep": 0.5, "v": 1.05, "acerta": 0.33},
	{"anim": "av/av_golpe_b", "prep": 0.45, "v_prep": 0.32, "v": 0.85, "acerta": 0.52},
]
const ELOGIOS := ["Isso!", "Boa, novato!", "Perfeito!"]


func _ready() -> void:
	_pos0 = roderic.global_position
	_rot0 = roderic.rotation.y
	var aps := roderic.find_children("*", "AnimationPlayer", true, false)
	if not aps.is_empty():
		_ap = aps[0] as AnimationPlayer
		_anim0 = _ap.current_animation
		_carregar_golpes()
	var sks := roderic.find_children("*", "Skeleton3D", true, false)
	if not sks.is_empty():
		_sk = sks[0] as Skeleton3D
		_montar_espada()
	_fala = Label3D.new()
	_fala.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_fala.no_depth_test = true
	_fala.pixel_size = 0.005
	_fala.font_size = 64
	_fala.outline_size = 16
	_fala.modulate = Color(1.0, 0.93, 0.55, 0.0)
	_fala.outline_modulate = Color(0.15, 0.08, 0.02, 0.0)
	_fala.position = Vector3(0, 2.95, 0)
	roderic.add_child(_fala)
	# o herói fica de frente para o guarda, a 2,3 m; só o botão de aparar
	var frente := Vector3(sin(_rot0), 0.0, cos(_rot0))
	var alvo := _pos0 + frente * 2.3
	alvo.y = heroi.global_position.y
	heroi.global_position = Vector3(alvo.x, heroi.global_position.y, alvo.z)
	heroi.velocity = Vector3.ZERO
	_olhar()
	if hud and hud.controles:
		hud.controles.limitar(["aparar"])
	if hud and hud.has_method("esconder_interacao"):
		hud.esconder_interacao()
	if camera:
		# câmera de lado: dá para ver o Roderic inteiro e a espada descendo
		camera.yaw = heroi.rumo + PI + 1.05
		camera.pitch = -0.14
	if hud and hud.has_method("faixa_grande"):
		hud.faixa_grande("Treino de Aparo", "Toque em APARAR quando a espada do Roderic descer", "missao")
	_dizer("Em guarda!", 2.2)


# ---------------------------------------------------------------- o Roderic usa as animações de luta do herói
# (os dois modelos têm o mesmo esqueleto, só o caminho do nó muda)
func _carregar_golpes() -> void:
	if _ap.has_animation_library("av"):
		return
	var src: Node = load("res://aventura/modelos/anim/g.glb").instantiate()
	var ap2 := src.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var raiz_r := _ap.get_node(_ap.root_node)
	var sks := roderic.find_children("*", "Skeleton3D", true, false)
	var caminho_sk := str(raiz_r.get_path_to(sks[0])) if not sks.is_empty() else "npc_roderic/Skeleton3D"
	var lib := AnimationLibrary.new()
	for n in ["av_espada", "av_golpe_b", "av_dor", "av_parado", "av_escudo", "av_interagir"]:
		if not ap2.has_animation(n):
			continue
		var a: Animation = ap2.get_animation(n).duplicate(true)
		for i in a.get_track_count():
			var tp := str(a.track_get_path(i))
			var osso := tp.get_slice(":", 1)
			a.track_set_path(i, NodePath(caminho_sk + ":" + osso))
			# a bacia do Roderic é 5 cm mais baixa: não deixa ele flutuar
			if a.track_get_type(i) == Animation.TYPE_POSITION_3D:
				for k in a.track_get_key_count(i):
					a.track_set_key_value(i, k, (a.track_get_key_value(i, k) as Vector3) * 0.95)
		a.loop_mode = Animation.LOOP_LINEAR if n in ["av_parado", "av_escudo"] else Animation.LOOP_NONE
		lib.add_animation(n, a)
	_ap.add_animation_library("av", lib)
	src.free()


func _montar_espada() -> void:
	var ba := BoneAttachment3D.new()
	ba.bone_name = "RightHand"
	_sk.add_child(ba)
	_espada = Node3D.new()
	ba.add_child(_espada)
	var madeira := StandardMaterial3D.new()
	madeira.albedo_color = Color(0.62, 0.42, 0.24)
	madeira.roughness = 0.85
	var escura := StandardMaterial3D.new()
	escura.albedo_color = Color(0.34, 0.21, 0.11)
	# lâmina de madeira (ao longo de +Z da mão), guarda e cabo
	var lamina := MeshInstance3D.new()
	var bl := BoxMesh.new()
	bl.size = Vector3(0.06, 0.022, 0.72)
	lamina.mesh = bl
	lamina.material_override = madeira
	lamina.position = Vector3(0, 0, 0.44)
	_espada.add_child(lamina)
	var guarda := MeshInstance3D.new()
	var bg := BoxMesh.new()
	bg.size = Vector3(0.2, 0.04, 0.045)
	guarda.mesh = bg
	guarda.material_override = escura
	guarda.position = Vector3(0, 0, 0.07)
	_espada.add_child(guarda)
	var cabo := MeshInstance3D.new()
	var bc := CylinderMesh.new()
	bc.top_radius = 0.018
	bc.bottom_radius = 0.018
	bc.height = 0.16
	cabo.mesh = bc
	cabo.material_override = escura
	cabo.rotation.x = PI * 0.5
	cabo.position = Vector3(0, 0, -0.02)
	_espada.add_child(cabo)
	# na mão fechada do esqueleto Mixamo: dedos ao longo de +Y, a lâmina sai pelo polegar
	_espada.position = Vector3(0.0, 0.08, 0.02)
	_espada.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
	_brilho = Sprite3D.new()
	_brilho.texture = load("res://aventura/interface/brilho.png")
	_brilho.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_brilho.shaded = false
	_brilho.no_depth_test = true
	_brilho.pixel_size = 0.004
	_brilho.modulate = Color(1.0, 0.85, 0.5, 0.0)
	_brilho.position = Vector3(0, 0, 0.75)
	_espada.add_child(_brilho)


func _tocar(nome: String, vel := 1.0, mistura := 0.12) -> void:
	if _ap == null or not _ap.has_animation(nome):
		return
	_ap.speed_scale = vel
	if _ap.current_animation != nome:
		_ap.play(nome, mistura)


func _dizer(t: String, seg := 1.6, cor := Color(1.0, 0.93, 0.55)) -> void:
	_fala.text = t
	_fala.modulate = cor
	_fala.outline_modulate = Color(0.15, 0.08, 0.02, 1.0)
	var tw := create_tween()
	_fala.scale = Vector3.ONE * 0.6
	tw.tween_property(_fala, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(seg)
	tw.tween_property(_fala, "modulate:a", 0.0, 0.3)
	tw.parallel().tween_property(_fala, "outline_modulate:a", 0.0, 0.3)


func _olhar() -> void:
	var d := _pos0 - heroi.global_position
	if heroi.estado in ["livre", "aparando"]:
		heroi.rumo = atan2(d.x, d.z)
		heroi.visual.rotation.y = heroi.rumo
	roderic.rotation.y = atan2(-d.x, -d.z)


# ---------------------------------------------------------------- o golpe
func _process(delta: float) -> void:
	if _acabou or heroi == null:
		return
	_t += delta
	if ainda_vale.is_valid() and not bool(ainda_vale.call()) and _fase != "tonto":
		feitos = qtd
		_fim()
		return
	_olhar()
	heroi.entrada = Vector2.ZERO
	# não deixa o herói ficar sem vida no treino
	if heroi.ficha != null and float(heroi.ficha.hp) < float(heroi.ficha.hp_max) * 0.35:
		heroi.ficha.hp = float(heroi.ficha.hp_max) * 0.6
	if heroi.estado == "aparando" and _apertou_em < 0.0 and _fase in ["preparo", "golpe"]:
		_apertou_em = _t
	match _fase:
		"comeco":
			_tocar("av/av_parado")
			if _t > 3.8:          # espera a faixa "Treino de Aparo" sumir
				_novo_golpe()
		"espera":
			_tocar("av/av_parado")
			if _t > _golpe.get("espera", 1.4):
				_novo_golpe()
		"preparo":
			var len := _ap.current_animation_length if _ap else 1.0
			var pos := _ap.current_animation_position / len if _ap else 1.0
			_brilho.modulate.a = clampf(pos / float(_golpe["prep"]), 0.0, 1.0) * 0.9
			_brilho.scale = Vector3.ONE * (0.8 + 0.5 * _brilho.modulate.a)
			if pos >= float(_golpe["prep"]):
				_fase = "golpe"
				_ap.speed_scale = float(_golpe["v"])
		"golpe":
			var len2 := _ap.current_animation_length if _ap else 1.0
			var pos2 := _ap.current_animation_position / len2 if _ap else 1.0
			_brilho.modulate.a = maxf(_brilho.modulate.a - delta * 3.0, 0.0)
			if not _bateu and pos2 >= float(_golpe["acerta"]):
				_bateu = true
				_acertar()
			if pos2 >= 0.95 or not _ap.is_playing():
				_fase = "espera"
				_t = 0.0
		"tonto":
			if _t > 1.3:
				if feitos >= qtd:
					_fim()
				else:
					_fase = "espera"
					_t = 0.0


func _novo_golpe() -> void:
	_golpe = (GOLPES[mini(feitos, GOLPES.size() - 1)] as Dictionary).duplicate()
	_golpe["espera"] = randf_range(1.1, 2.0)
	_n_golpes += 1
	_bateu = false
	_apertou_em = -1.0
	_fase = "preparo"
	_t = 0.0
	if _ap:
		_ap.play(str(_golpe["anim"]), 0.1)
		_ap.seek(0.0, true)
		_ap.speed_scale = float(_golpe["v_prep"])
	if feitos == qtd - 1 and _n_golpes > 1 and str(_golpe["anim"]) == "av/av_golpe_b":
		_dizer("Agora um golpe diferente. Leia!", 1.4)


func _acertar() -> void:
	var dano := float(heroi.vida_max()) * 0.07
	var estado_antes: String = heroi.estado
	var r: String = heroi.receber_golpe(dano, roderic)
	if OS.has_environment("DBG_TREINO"):
		printerr("DBG treino golpe ", _n_golpes, " -> ", r, " heroi ", estado_antes, " t_estado ", snappedf(heroi.t_estado, 0.01), " fps ", Engine.get_frames_per_second())
	match r:
		"aparado":
			feitos += 1
			_dizer(ELOGIOS[mini(feitos - 1, ELOGIOS.size() - 1)], 1.3, Color(0.75, 1.0, 0.6))
			_tocar("av/av_dor", 1.0, 0.05)
			if _ap:
				_ap.seek(0.0, true)
			if hud and hud.has_method("mostrar_aviso") and feitos < qtd:
				hud.mostrar_aviso(tr("Aparos: %d/%d") % [feitos, qtd])
			_fase = "tonto"
			_t = 0.0
		"defendido", "quebrou":
			_dizer("Nada de escudo! APARE!", 1.6, Color(1.0, 0.7, 0.45))
		_:
			if estado_antes == "aparando" or _apertou_em >= 0.0:
				_dizer("Cedo demais!", 1.4, Color(1.0, 0.6, 0.45))
			else:
				_dizer("Tarde! Quando a espada DESCER!", 1.6, Color(1.0, 0.6, 0.45))


func _fim() -> void:
	_acabou = true
	if hud and hud.controles:
		hud.controles.limitar([])
	_dizer("Chega! Muito bem.", 1.8, Color(0.75, 1.0, 0.6))
	if heroi.ficha != null:
		heroi.ficha.hp = heroi.ficha.hp_max
	await get_tree().create_timer(0.6).timeout
	limpar()
	terminou.emit()


# volta o Roderic ao normal (também se a cena acabar no meio)
func limpar() -> void:
	if hud and hud.controles:
		hud.controles.limitar([])
	if _espada and is_instance_valid(_espada):
		_espada.get_parent().queue_free()
		_espada = null
	if _ap and is_instance_valid(_ap):
		_ap.speed_scale = 1.0
		if _ap.has_animation("idle"):
			_ap.play("idle", 0.3)
	if roderic and is_instance_valid(roderic):
		roderic.rotation.y = _rot0


func _exit_tree() -> void:
	if not _acabou:
		limpar()
