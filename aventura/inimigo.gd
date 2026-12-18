extends CharacterBody3D
# Soulgate Aventura — inimigo que luta como no Dark Souls (o primeiro: o Cavaleiro Sombrio).
# Vê o herói, anda até ele, rodeia, PREPARA o golpe devagar (dá para ver e reagir) e golpeia.
# O herói pode: rolar (esquiva), defender com o escudo (gasta fôlego) ou APARAR no tempo certo.
# Aparado, o inimigo fica tonto um tempinho: um ataque do herói na frente vira CONTRA-ATAQUE
# (estocada forte, o inimigo cai e depois levanta). Morto, some e volta depois de um tempo.
# Usa o esqueleto e as animações dos heróis (aventura/modelos/anim/<classe>.glb).
#
# Uso: var e := preload("res://aventura/inimigo.gd").new(); e.position = ...; add_child(e)
#      (procura o herói sozinho no grupo "heroi")

signal morreu(quem: Node3D)

const AJ := preload("res://aventura/ajustes_combate.gd")   # painel de ajustes do combate

var nome := "Cavaleiro Sombrio"
var nivel := 5
var vida_max := 420.0      # escala do Dark Souls (herói novo bate ~90 por golpe: morre em 4-5 golpes)
var dano := 150.0          # herói novo (594 de vida, defesa ~57) perde ~95 por golpe
var classe := "n"                       # modelo e animações de qual herói
var cor := Color(0.72, 0.66, 0.8)        # tinge o modelo (um pouco mais frio e escuro que o herói)
var xp := 90
var tipo := "cavaleiro"               # para a missão contar (Profanados da Noite em Chamas: "profanado")
var volta := true                       # depois de morto, renasce no lugar (false: some de vez)
var ouro := 12

var vida := 240.0
var heroi: CharacterBody3D
var estado := "parado"
var t_estado := 0.0
var rumo := 0.0
var ponto_inicio := Vector3.ZERO
var visual: Node3D
var modelo: Node3D
var anim: AnimationPlayer
var anim_atual := ""
var camada: SkeletonModifier3D
var golpe: Dictionary = {}
var ja_bateu := false
var ja_viu_esquiva := false             # o herói rolou para fora do golpe no último instante
var t_pensar := 0.0
var lado := 1.0
var t_mostrar := 0.0                    # a barra de vida aparece por um tempo depois de apanhar
var _voz: AudioStreamPlayer3D
var _sons := {}
var _brilho: Sprite3D                   # brilho na lâmina quando prepara o golpe
var _osso_mao := -1
var _sk: Skeleton3D

const VISAO := 12.0
const LONGE_DEMAIS := 22.0
const PERTO := 2.1
const VEL_ANDAR := 2.0
const VEL_CORRER := 4.0
const GRAVIDADE := 20.0
# golpes: animação, até onde é preparação (fração), velocidade na preparação e no golpe,
# janela em que acerta (frações da animação), força e alcance
const GOLPES := [
	{"anim": "av_espada", "prep": 0.25, "v_prep": 0.5, "v": 1.1, "acerta": [0.31, 0.52], "forca": 1.0, "alcance": 2.6},
	{"anim": "av_golpe_b", "prep": 0.45, "v_prep": 0.42, "v": 0.85, "acerta": [0.5, 0.74], "forca": 0.7, "alcance": 2.4},
]


func _ready() -> void:
	add_to_group("inimigos")
	collision_layer = 2
	collision_mask = 1 | 2
	floor_snap_length = 0.4
	vida = vida_max
	ponto_inicio = global_position
	var forma := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.36
	cap.height = 1.8
	forma.shape = cap
	forma.position.y = 0.9
	add_child(forma)
	visual = Node3D.new()
	add_child(visual)
	_carregar_modelo()
	_voz = AudioStreamPlayer3D.new()
	_voz.unit_size = 6.0
	_voz.volume_db = -4.0
	add_child(_voz)
	for s in ["inimigo_golpe", "acerto"]:
		if ResourceLoader.exists("res://aventura/sons/%s.wav" % s):
			_sons[s] = load("res://aventura/sons/%s.wav" % s)
	_brilho = Sprite3D.new()
	_brilho.texture = load("res://aventura/interface/brilho.png")
	_brilho.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_brilho.shaded = false
	_brilho.no_depth_test = true
	_brilho.pixel_size = 0.004
	_brilho.modulate = Color(1.0, 0.85, 0.55, 0.0)
	_brilho.top_level = true
	add_child(_brilho)
	rumo = randf() * TAU
	visual.rotation.y = rumo


func _carregar_modelo() -> void:
	var dados: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/classes.json"))["classes"]
	var c: Dictionary = dados.get(classe, dados.values()[0])
	modelo = load(str(c.get("modelo", "res://modelos/guardiao.glb"))).instantiate()
	visual.add_child(modelo)
	for n in modelo.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s)
			if mat is StandardMaterial3D:
				var m := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
				if m.albedo_texture == null:
					m.vertex_color_use_as_albedo = true
					m.vertex_color_is_srgb = true
				m.albedo_color = m.albedo_color * cor
				m.metallic = 0.0
				mi.set_surface_override_material(s, m)
	var aps := modelo.find_children("*", "AnimationPlayer", true, false)
	if aps.is_empty():
		return
	anim = aps[0] as AnimationPlayer
	var src: Node = load("res://aventura/modelos/anim/%s.glb" % classe).instantiate()
	var ap2 := src.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var lib := AnimationLibrary.new()
	for n in ap2.get_animation_list():
		var a: Animation = ap2.get_animation(n).duplicate()
		a.loop_mode = Animation.LOOP_LINEAR if str(n) in ["av_parado", "av_andar", "av_trote", "av_escudo"] else Animation.LOOP_NONE
		lib.add_animation(n, a)
	anim.add_animation_library("av", lib)
	src.free()
	var sks := modelo.find_children("*", "Skeleton3D", true, false)
	if not sks.is_empty():
		_sk = sks[0] as Skeleton3D
		_osso_mao = _sk.find_bone("RightHand")
		camada = preload("res://aventura/camada_corpo.gd").new()
		_sk.add_child(camada)
		camada.preparar(null)
	_tocar("av_parado")


# ---------------------------------------------------------------- para o herói e a tela
func vivo() -> bool:
	return estado != "morto" and is_inside_tree()


func fracao_vida() -> float:
	return clampf(vida / vida_max, 0.0, 1.0)


func ponto_mira() -> Vector3:
	return global_position + Vector3.UP * 1.25


func pode_estocada() -> bool:
	return estado == "tonto"


# golpe = qual golpe do combo do herói (0, 1, 2 = o último, mais forte); -1 = outro dano
func receber_dano(valor: float, de: Node3D, golpe := -1) -> void:
	if not vivo() or estado in ["caido", "estocado"]:
		return
	vida -= valor
	t_mostrar = 4.0
	var final := golpe == 2
	_numero(valor, final)
	# reação que se vê: pisca em branco e "amassa" (mesmo no meio do golpe dele)
	Efeitos.piscar(visual)
	Efeitos.esmagar(visual, AJ.ESMAGAR * (1.7 if final else 1.0))
	var tranco := (global_position - de.global_position) * Vector3(1, 0, 1)
	tranco = tranco.normalized() * (AJ.EMPURRAO_COMBO[golpe] if golpe >= 0 else 2.5)
	if vida <= 0.0:
		# golpe que mata ARREMESSA o corpo (Dark Souls): desliza ~2 m e cai solto
		velocity = tranco.normalized() * AJ.EMPURRAO_MORTE * (1.2 if final else 1.0)
		_morrer(de)
		return
	heroi = de as CharacterBody3D
	# no meio do golpe não para (como no Dark Souls: troca de golpes); só o último do combo empurra mesmo assim
	if estado == "golpe":
		if final:
			velocity += tranco * 0.5
		return
	if estado == "tonto":
		return
	_mudar("dor")
	_tocar("av_dor", 1.0, 0.04, true)
	velocity += tranco


func preparar_estocada(de: Node3D) -> void:
	_mudar("estocado")
	rumo = atan2(de.global_position.x - global_position.x, de.global_position.z - global_position.z)
	visual.rotation.y = rumo
	_tocar("av_guarda_quebrada", 0.0, 0.05)


func levar_estocada(valor: float, de: Node3D) -> void:
	vida -= valor
	t_mostrar = 4.0
	_numero(valor, true)
	velocity = (global_position - de.global_position).normalized() * 3.0
	if vida <= 0.0:
		velocity = velocity.normalized() * AJ.EMPURRAO_MORTE * 1.2
		_morrer(de)
		return
	_mudar("caido")
	_tocar("av_derrubado", 1.0, 0.05, true)


# ---------------------------------------------------------------- cérebro
func _mudar(e: String) -> void:
	estado = e
	t_estado = 0.0


func _physics_process(delta: float) -> void:
	t_estado += delta
	t_mostrar = maxf(t_mostrar - delta, 0.0)
	if heroi == null or not is_instance_valid(heroi):
		var hs := get_tree().get_nodes_in_group("heroi")
		heroi = hs[0] if not hs.is_empty() else null
	# 17/12: longe do herói (mais de 85 m, já sumido na névoa) fica parado: não gasta física no celular
	if heroi != null and global_position.distance_squared_to(heroi.global_position) > 7225.0:
		return
	var quer := Vector3.ZERO           # para onde quer andar (velocidade)
	var olhar := true
	var d_heroi := 99.0
	var para_heroi := Vector3.ZERO
	var heroi_ok: bool = heroi != null and heroi.estado != "morto"
	if heroi != null:
		para_heroi = heroi.global_position - global_position
		para_heroi.y = 0.0
		d_heroi = para_heroi.length()
	var torcer := 0.0
	match estado:
		"parado":
			_tocar("av_parado")
			olhar = false
			if heroi_ok and d_heroi < VISAO:
				_mudar("perseguir")
			elif global_position.distance_to(ponto_inicio) > 1.5:
				_mudar("voltar")
		"voltar":
			olhar = false
			var v := ponto_inicio - global_position
			v.y = 0.0
			vida = minf(vida + vida_max * 0.25 * delta, vida_max)
			if v.length() < 0.8:
				_mudar("parado")
			else:
				quer = v.normalized() * VEL_ANDAR
				rumo = lerp_angle(rumo, atan2(v.x, v.z), clampf(delta * 6.0, 0.0, 1.0))
				_tocar("av_andar", 1.2)
			if heroi_ok and d_heroi < VISAO * 0.6:
				_mudar("perseguir")
		"perseguir":
			if not heroi_ok or d_heroi > LONGE_DEMAIS or global_position.distance_to(ponto_inicio) > LONGE_DEMAIS:
				_mudar("voltar")
			elif d_heroi > PERTO + 0.3:
				var correr := d_heroi > 6.0
				quer = para_heroi.normalized() * (VEL_CORRER if correr else VEL_ANDAR)
				_tocar("av_trote" if correr else "av_andar", 1.0 if correr else 1.3)
			else:
				_mudar("rodear")
				t_pensar = randf_range(0.5, 1.4)
				lado = 1.0 if randf() < 0.5 else -1.0
		"rodear":
			# anda de lado em volta do herói, esperando a hora de atacar
			if not heroi_ok:
				_mudar("voltar")
			elif d_heroi > PERTO + 1.4:
				_mudar("perseguir")
			else:
				var lado_v := Vector3(para_heroi.z, 0.0, -para_heroi.x).normalized() * lado
				var ajuste := para_heroi.normalized() * clampf(d_heroi - PERTO, -1.0, 1.0)
				quer = (lado_v * 1.1 + ajuste * 1.5)
				# pernas para o lado, peito para o herói
				var yaw_heroi := atan2(para_heroi.x, para_heroi.z)
				rumo = lerp_angle(rumo, yaw_heroi + lado * 0.9, clampf(delta * 6.0, 0.0, 1.0))
				torcer = clampf(wrapf(yaw_heroi - rumo, -PI, PI), -1.2, 1.2)
				olhar = false
				_tocar("av_andar", 0.9)
				t_pensar -= delta
				if t_pensar <= 0.0:
					_comecar_golpe()
		"preparar":
			# levantando a espada devagar (dá para ver): ainda vira atrás do herói
			if anim and anim.current_animation_position >= _dur(golpe["anim"]) * float(golpe["prep"]):
				_mudar("golpe")
				anim.speed_scale = float(golpe["v"])
				ja_bateu = false
				ja_viu_esquiva = false
				_som("inimigo_golpe")
			_brilho.modulate.a = clampf(t_estado * 2.0, 0.0, 0.9)
		"golpe":
			olhar = false
			var f := Vector3(sin(rumo), 0.0, cos(rumo))
			if t_estado < 0.15:
				quer = f * 2.6
			_brilho.modulate.a = maxf(_brilho.modulate.a - delta * 4.0, 0.0)
			var pos: float = anim.current_animation_position / _dur(golpe["anim"]) if anim else 1.0
			var j: Array = golpe["acerta"]
			# o herói rolou para fora bem na hora em que o golpe ia pegar: conta como esquiva perfeita
			if not ja_bateu and not ja_viu_esquiva and pos >= float(j[0]) and heroi_ok and heroi.estado == "rolando" \
					and d_heroi <= float(golpe["alcance"]) + 1.6 and heroi.has_method("desviou_perto"):
				ja_viu_esquiva = true
				heroi.desviou_perto(self)
			if not ja_bateu and pos >= float(j[0]) and pos <= float(j[1]) and heroi_ok:
				if d_heroi <= float(golpe["alcance"]) and f.dot(para_heroi.normalized()) > 0.45 and absf(heroi.global_position.y - global_position.y) < 1.3:
					ja_bateu = true
					var r: String = heroi.receber_golpe(dano * float(golpe["forca"]), self)
					if r == "aparado":
						_ser_aparado()
						return
			if pos >= 0.98 or not anim.is_playing():
				_mudar("recuperar")
		"recuperar":
			olhar = false
			_tocar("av_parado", 1.0, 0.2)
			if t_estado > randf_range(0.45, 0.8):
				_mudar("rodear")
				t_pensar = randf_range(0.6, 1.6)
				lado = -lado
		"dor":
			olhar = false
			if t_estado > 0.4:
				_mudar("rodear")
				t_pensar = randf_range(0.2, 0.7)
		"tonto":
			# aparado: fica aberto para o contra-ataque
			olhar = false
			if t_estado > 1.6:
				_mudar("rodear")
				t_pensar = randf_range(0.3, 0.8)
		"estocado":
			olhar = false
			if t_estado > 1.2:
				_mudar("caido")
				_tocar("av_derrubado", 1.0, 0.05, true)
		"caido":
			olhar = false
			if t_estado > 1.6 and anim_atual != "av/av_levantar":
				_tocar("av_levantar", 1.1, 0.1, true)
			if t_estado > 1.6 + _dur("av_levantar") / 1.1:
				_mudar("rodear")
				t_pensar = randf_range(0.3, 0.9)
		"morto":
			olhar = false
			if t_estado > 3.5:
				visual.position.y = -minf((t_estado - 3.5) * 0.6, 2.0)
			if t_estado > 7.0:
				visual.visible = false
			if t_estado > 14.0 and volta:
				_renascer()
			elif t_estado > 8.0 and not volta:
				queue_free()
	if olhar and heroi != null and d_heroi > 0.1:
		rumo = lerp_angle(rumo, atan2(para_heroi.x, para_heroi.z), clampf(delta * 5.0, 0.0, 1.0))
	visual.rotation.y = rumo
	if camada:
		camada.torcao = lerp(camada.torcao, torcer, clampf(delta * 8.0, 0.0, 1.0))
	# movimento
	var acel := 12.0 if is_on_floor() else 3.0
	velocity.x = move_toward(velocity.x, quer.x, acel * delta)
	velocity.z = move_toward(velocity.z, quer.z, acel * delta)
	velocity.y = 0.0 if is_on_floor() else velocity.y - GRAVIDADE * delta
	if estado != "morto" or t_estado < 1.5:
		move_and_slide()
	_mover_brilho()


func _comecar_golpe() -> void:
	golpe = GOLPES[0] if randf() < 0.6 else GOLPES[1]
	_mudar("preparar")
	_tocar(golpe["anim"], float(golpe["v_prep"]), 0.08, true)


func _ser_aparado() -> void:
	_mudar("tonto")
	_brilho.modulate.a = 0.0
	velocity = -Vector3(sin(rumo), 0.0, cos(rumo)) * 1.0
	_tocar("av_guarda_quebrada", 0.75, 0.04, true)


func _morrer(_de: Node3D) -> void:
	_mudar("morto")
	vida = 0.0
	_brilho.modulate.a = 0.0
	collision_layer = 0
	_tocar("av_morrer", 1.0, 0.08, true)
	morreu.emit(self)
	get_tree().call_group("recompensa", "ganhar", xp, ouro)
	get_tree().call_group("recompensa", "abateu", tipo)


func _renascer() -> void:
	global_position = ponto_inicio
	velocity = Vector3.ZERO
	vida = vida_max
	visual.position.y = 0.0
	visual.visible = true
	collision_layer = 2
	anim_atual = ""
	_mudar("parado")


# ---------------------------------------------------------------- ajudantes
func _tocar(nome: String, vel := 1.0, mistura := 0.15, do_inicio := false) -> void:
	if anim == null:
		return
	anim.speed_scale = vel
	var n := "av/" + nome
	if not anim.has_animation(n):
		return
	if anim_atual == n and not do_inicio:
		return
	anim_atual = n
	anim.play(n, mistura)
	if do_inicio:
		anim.seek(0.0, true)


func _dur(nome: String) -> float:
	if anim and anim.has_animation("av/" + nome):
		return anim.get_animation("av/" + nome).length
	return 1.0


func _som(nome: String) -> void:
	if _sons.has(nome):
		_voz.stream = _sons[nome]
		_voz.pitch_scale = randf_range(0.9, 1.1)
		_voz.play()


func _mover_brilho() -> void:
	if _sk == null or _osso_mao < 0 or _brilho.modulate.a <= 0.01:
		return
	_brilho.global_position = _sk.global_transform * _sk.get_bone_global_pose(_osso_mao).origin


func _numero(valor: float, forte := false) -> void:
	# número do dano em cima do inimigo: SOMA os golpes seguidos (como no Dark Souls)
	Efeitos.numero_dano(self, valor, forte, 2.2)
