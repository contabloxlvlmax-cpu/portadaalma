extends CharacterBody3D
# Soulgate Aventura — JAVALI CORROMPIDO (1º inimigo do prólogo, missão do Pasto da Ribeira).
# Modelo: aventura/modelos/inimigos/javali.glb (Pig da Quaternius, CC0, modificado no Blender por ferramentas/aventura/javali.py:
# presas, crina e CRISTAIS violeta nas costas = pedaços das almas dos deuses que caíram e corromperam o bicho).
# Comportamento (ensina o básico do Dark Souls: ver o aviso, desviar, punir):
#   pastando -> viu o herói -> CAVA o chão (aviso: bufa, poeira, olhos e cristais acendem) -> INVESTIDA em linha reta
#   -> errou: DERRAPA e fica CANSADO (hora de bater) | acertou: derruba o herói
#   de perto: CABEÇADA (abaixa a cabeça = aviso, depois joga as presas para cima)
# Fala com o resto do jogo igual ao Cavaleiro (inimigo.gd): grupo "inimigos", vivo(), receber_dano(), ponto_mira(),
# pode_estocada()/preparar_estocada()/levar_estocada() (aparar -> contra-ataque), desviou_perto (esquiva perfeita).
signal morreu(quem: Node3D)

const AJ := preload("res://aventura/ajustes_combate.gd")
const MODELO := "res://aventura/modelos/inimigos/javali.glb"
const ESCALA := 0.17               # o modelo vem grande: 0,17 deixa ~1,65 m de comprimento e ~0,8 m de altura

# ---------------------------------------------------------------- números (escala do Dark Souls, herói novo bate ~90)
var nome := "Javali Corrompido"
var nivel := 2
var vida_max := 230.0              # 3 golpes do herói novo
var dano := 95.0                   # investida (a cabeçada usa 0,75 disso)
var xp := 70
var ouro := 9
var tipo := "javali"               # para a missão contar
var raio_corpo := 0.55

const VISAO := 11.0
const DESISTE := 24.0
const VEL_PASTO := 0.8
const VEL_ANDAR := 2.2
const VEL_INVESTIDA := 9.5
const CAVAR_TEMPO := 1.15          # quanto tempo cava antes de investir (o aviso)
const INVESTIDA_MAX := 1.25        # segundos correndo em linha reta
const CANSADO_TEMPO := 1.6         # depois de errar: parado, ofegando (janela para bater)
const CABECADA_PERTO := 2.0
const GRAVIDADE := 20.0

var vida := 230.0
var heroi: CharacterBody3D
var estado := "pastando"
var t_estado := 0.0
var rumo := 0.0
var ponto_inicio := Vector3.ZERO
var alvo_pasto := Vector3.ZERO
var visual: Node3D
var anim: AnimationPlayer
var anim_atual := ""
var t_mostrar := 0.0
var t_pensar := 0.0
var ja_bateu := false
var ja_viu_esquiva := false
var dir_investida := Vector3.FORWARD
var _voz: AudioStreamPlayer3D
var _sons := {}
var _mats_brilho: Array = []       # materiais de olho/cristal (acendem no aviso)
var _poeira_pata: CPUParticles3D
var _fumaca: CPUParticles3D        # fiapos violeta saindo dos cristais
var _t_grunhido := 0.0


func _ready() -> void:
	add_to_group("inimigos")
	add_to_group("javalis")
	collision_layer = 2
	collision_mask = 1 | 2
	floor_snap_length = 0.4
	vida = vida_max
	ponto_inicio = global_position
	alvo_pasto = ponto_inicio
	var forma := CollisionShape3D.new()
	var cil := CylinderShape3D.new()
	cil.radius = 0.5
	cil.height = 0.85
	forma.shape = cil
	forma.position.y = 0.45
	add_child(forma)
	visual = Node3D.new()
	add_child(visual)
	_modelo()
	_particulas()
	_voz = AudioStreamPlayer3D.new()
	_voz.unit_size = 7.0
	_voz.max_distance = 40.0
	add_child(_voz)
	for s in ["javali_grunhido_0", "javali_grunhido_1", "javali_grunhido_2", "javali_bufar", "javali_guincho_0",
			"javali_guincho_1", "javali_investida", "javali_morte", "cristal_quebra"]:
		var c := "res://aventura/sons/%s.wav" % s
		if ResourceLoader.exists(c):
			_sons[s] = load(c)
	rumo = randf() * TAU
	visual.rotation.y = rumo
	_t_grunhido = randf_range(2.0, 6.0)
	t_pensar = randf_range(0.5, 3.0)


func _modelo() -> void:
	if not ResourceLoader.exists(MODELO):
		return
	var m: Node3D = load(MODELO).instantiate()
	m.scale = Vector3.ONE * ESCALA
	visual.add_child(m)
	var aps := m.find_children("*", "AnimationPlayer", true, false)
	if not aps.is_empty():
		anim = aps[0]
		for n in ["Idle", "Walk", "WalkSlow", "Run", "Cavar"]:
			if anim.has_animation(n):
				anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	# olhos e cristais brilham (a corrupção); o resto fica como veio do Blender
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var malha: Mesh = (mi as MeshInstance3D).mesh
		for i in malha.get_surface_count():
			var mat := malha.surface_get_material(i)
			if mat == null:
				continue
			var nome_m := mat.resource_name
			if nome_m == "Cristal" or nome_m == "Olho":
				var nm := StandardMaterial3D.new()
				var cor := Color(0.62, 0.32, 1.0) if nome_m == "Cristal" else Color(1.0, 0.22, 0.35)
				nm.albedo_color = cor
				nm.emission_enabled = true
				nm.emission = cor
				nm.emission_energy_multiplier = 1.6 if nome_m == "Cristal" else 2.2
				nm.roughness = 0.2
				nm.metallic_specular = 0.8
				(mi as MeshInstance3D).set_surface_override_material(i, nm)
				_mats_brilho.append([nm, nm.emission_energy_multiplier])


func _particulas() -> void:
	var g := Gradient.new()
	g.set_color(0, Color(0.55, 0.45, 0.35, 0.55))
	g.set_color(1, Color(0.55, 0.45, 0.35, 0.0))
	_poeira_pata = CPUParticles3D.new()
	_poeira_pata.emitting = false
	_poeira_pata.amount = 10
	_poeira_pata.lifetime = 0.7
	_poeira_pata.direction = Vector3(0, 1, 0.6)
	_poeira_pata.spread = 35.0
	_poeira_pata.initial_velocity_min = 0.8
	_poeira_pata.initial_velocity_max = 1.6
	_poeira_pata.gravity = Vector3(0, -1.5, 0)
	_poeira_pata.scale_amount_min = 0.8
	_poeira_pata.scale_amount_max = 1.6
	_poeira_pata.color_ramp = g
	var q := QuadMesh.new()
	q.size = Vector2(0.18, 0.18)
	q.material = _mat_particula(false)
	_poeira_pata.mesh = q
	_poeira_pata.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_poeira_pata.position = Vector3(0.0, 0.05, 0.55)
	visual.add_child(_poeira_pata)
	# fiapos violeta subindo dos cristais (bem poucos: celular)
	var g2 := Gradient.new()
	g2.set_color(0, Color(0.7, 0.4, 1.0, 0.7))
	g2.set_color(1, Color(0.5, 0.2, 0.9, 0.0))
	_fumaca = CPUParticles3D.new()
	_fumaca.amount = 5
	_fumaca.lifetime = 1.4
	_fumaca.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_fumaca.emission_sphere_radius = 0.18
	_fumaca.direction = Vector3.UP
	_fumaca.spread = 15.0
	_fumaca.initial_velocity_min = 0.25
	_fumaca.initial_velocity_max = 0.5
	_fumaca.gravity = Vector3.ZERO
	_fumaca.scale_amount_min = 0.5
	_fumaca.scale_amount_max = 1.0
	_fumaca.color_ramp = g2
	var q2 := QuadMesh.new()
	q2.size = Vector2(0.14, 0.14)
	q2.material = _mat_particula(true)
	_fumaca.mesh = q2
	_fumaca.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fumaca.position = Vector3(0.0, 0.95, 0.0)
	visual.add_child(_fumaca)


static var _tex_bolinha: Texture2D


static func _mat_particula(aditivo: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if aditivo:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _bolinha()
	return m


static func _bolinha() -> Texture2D:
	# bolinha macia (branco no meio, transparente na borda) para poeira e fiapos
	if _tex_bolinha == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 32
		t.height = 32
		_tex_bolinha = t
	return _tex_bolinha


# ---------------------------------------------------------------- o que o resto do jogo pergunta
func vivo() -> bool:
	return estado != "morto" and is_inside_tree()


func fracao_vida() -> float:
	return clampf(vida / vida_max, 0.0, 1.0)


func ponto_mira() -> Vector3:
	return global_position + Vector3.UP * 0.6


func pode_estocada() -> bool:
	return estado == "tonto"


func receber_dano(valor: float, de: Node3D, golpe := -1) -> void:
	if not vivo() or estado in ["caido", "estocado"]:
		return
	vida -= valor
	t_mostrar = 4.0
	var final := golpe == 2
	Efeitos.numero_dano(self, valor, final, 1.5)
	Efeitos.piscar(visual)
	Efeitos.esmagar(visual, AJ.ESMAGAR * (1.8 if final else 1.2))
	var tranco := (global_position - de.global_position) * Vector3(1, 0, 1)
	tranco = tranco.normalized() * (AJ.EMPURRAO_COMBO[golpe] * 1.3 if golpe >= 0 else 3.0)
	heroi = de as CharacterBody3D
	if vida <= 0.0:
		velocity = tranco.normalized() * AJ.EMPURRAO_MORTE * (1.3 if final else 1.1)
		_morrer()
		return
	_som("javali_guincho_%d" % (randi() % 2))
	# na investida e na cabeçada não para (troca de golpes); o golpe final empurra mesmo assim
	if estado in ["investida", "cabecada"]:
		if final:
			velocity += tranco * 0.5
		return
	if estado == "tonto":
		return
	_mudar("dor")
	velocity += tranco


func preparar_estocada(de: Node3D) -> void:
	_mudar("estocado")
	rumo = atan2(de.global_position.x - global_position.x, de.global_position.z - global_position.z)
	visual.rotation.y = rumo


func levar_estocada(valor: float, de: Node3D) -> void:
	vida -= valor
	t_mostrar = 4.0
	Efeitos.numero_dano(self, valor, true, 1.5)
	velocity = (global_position - de.global_position).normalized() * 3.0
	if vida <= 0.0:
		velocity = velocity.normalized() * AJ.EMPURRAO_MORTE * 1.2
		_morrer()
		return
	_mudar("caido")
	_tocar("Death", 1.6, 0.05, true)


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
	var quer := Vector3.ZERO
	var d_heroi := 99.0
	var para_heroi := Vector3.ZERO
	var heroi_ok: bool = heroi != null and heroi.estado != "morto" and not heroi.get("em_cena")
	if heroi != null:
		para_heroi = heroi.global_position - global_position
		para_heroi.y = 0.0
		d_heroi = para_heroi.length()
	var olhar_heroi := false
	var brilho := 1.0
	match estado:
		"pastando":
			# anda devagar por perto do ponto de origem, para e fuça o chão
			t_pensar -= delta
			var v := alvo_pasto - global_position
			v.y = 0.0
			if v.length() > 0.6:
				quer = v.normalized() * VEL_PASTO
				rumo = lerp_angle(rumo, atan2(v.x, v.z), clampf(delta * 3.0, 0.0, 1.0))
				_tocar("WalkSlow", 1.0)
			else:
				_tocar("Idle", 1.0)
				if t_pensar <= 0.0:
					var a := randf() * TAU
					alvo_pasto = ponto_inicio + Vector3(cos(a), 0.0, sin(a)) * randf_range(1.0, 4.5)
					t_pensar = randf_range(2.5, 6.0)
			_grunhir(delta)
			if heroi_ok and d_heroi < VISAO:
				_avistou()
		"alerta":
			# levanta a cabeça e encara o herói um instante
			olhar_heroi = true
			_tocar("Idle", 1.6)
			if t_estado > 0.5:
				_comecar_cavar()
		"cavar":
			# O AVISO: raspa a pata no chão, bufa, olhos e cristais acendem. Ainda mira no herói.
			olhar_heroi = true
			brilho = 1.0 + 1.6 * clampf(t_estado / CAVAR_TEMPO, 0.0, 1.0)
			if not heroi_ok:
				_mudar("pastando")
			elif t_estado >= CAVAR_TEMPO:
				_investir(para_heroi)
		"investida":
			# corre em linha reta (não faz curva): dá para desviar para o lado
			quer = dir_investida * VEL_INVESTIDA
			brilho = 2.4
			_tocar("Run", 1.7)
			if not ja_viu_esquiva and heroi_ok and heroi.estado == "rolando" and d_heroi < 2.6 \
					and dir_investida.dot(para_heroi.normalized()) > 0.3 and heroi.has_method("desviou_perto"):
				ja_viu_esquiva = true
				heroi.desviou_perto(self)
			if not ja_bateu and heroi_ok and d_heroi < 1.25 and dir_investida.dot(para_heroi.normalized()) > 0.2 \
					and absf(heroi.global_position.y - global_position.y) < 1.2:
				ja_bateu = true
				var r: String = heroi.receber_golpe(dano, self, "derruba")
				if r == "aparado":
					_aparado()
					return
				if r in ["defendido", "quebrou"]:
					# bateu no escudo: quica para trás e fica cansado
					velocity = -dir_investida * 3.0
					_cansar()
					return
			if is_on_wall() or t_estado >= INVESTIDA_MAX:
				_derrapar()
			elif ja_bateu and t_estado > 0.25:
				_derrapar()
		"derrapar":
			# freia escorregando (poeira), depois cansa
			quer = Vector3.ZERO
			_tocar("Idle", 0.6, 0.15)
			if t_estado > 0.45:
				_cansar()
		"cansado":
			# A JANELA: ofegando, cabeça baixa. Bater aqui!
			_tocar("Idle", 2.4)
			brilho = 0.6
			if t_estado > CANSADO_TEMPO:
				_mudar("rodear")
				t_pensar = randf_range(0.4, 1.0)
		"rodear":
			olhar_heroi = true
			if not heroi_ok or d_heroi > DESISTE or global_position.distance_to(ponto_inicio) > DESISTE:
				_mudar("voltar")
			elif d_heroi < CABECADA_PERTO:
				_comecar_cabecada()
			else:
				t_pensar -= delta
				# chega um pouco mais perto andando; de vez em quando cava e investe de novo
				if d_heroi > 5.0:
					quer = para_heroi.normalized() * VEL_ANDAR
					_tocar("Walk", 1.2)
				else:
					var lado := Vector3(para_heroi.z, 0.0, -para_heroi.x).normalized()
					quer = lado * 1.2 + para_heroi.normalized() * 0.6
					_tocar("Walk", 0.9)
				if t_pensar <= 0.0:
					_comecar_cavar()
		"cabecada":
			# abaixa a cabeça (aviso, ~0,25 s) e joga as presas para cima com um passo à frente
			var L := _dur("Ataque")
			var pos: float = anim.current_animation_position / L if anim else t_estado / 0.8
			if pos < 0.25:
				olhar_heroi = true
			elif pos < 0.5:
				quer = Vector3(sin(rumo), 0.0, cos(rumo)) * 3.5
			if not ja_viu_esquiva and pos >= 0.3 and heroi_ok and heroi.estado == "rolando" and d_heroi < CABECADA_PERTO + 1.4 \
					and heroi.has_method("desviou_perto"):
				ja_viu_esquiva = true
				heroi.desviou_perto(self)
			if not ja_bateu and pos >= 0.36 and pos <= 0.6 and heroi_ok and d_heroi < 1.7:
				var f := Vector3(sin(rumo), 0.0, cos(rumo))
				if f.dot(para_heroi.normalized()) > 0.4:
					ja_bateu = true
					var r: String = heroi.receber_golpe(dano * 0.75, self)
					if r == "aparado":
						_aparado()
						return
			if pos >= 0.97 or (anim and not anim.is_playing()):
				_mudar("rodear")
				t_pensar = randf_range(0.8, 1.8)
		"voltar":
			var v := ponto_inicio - global_position
			v.y = 0.0
			vida = minf(vida + vida_max * 0.3 * delta, vida_max)
			if v.length() < 1.0:
				_mudar("pastando")
			else:
				quer = v.normalized() * VEL_ANDAR
				rumo = lerp_angle(rumo, atan2(v.x, v.z), clampf(delta * 5.0, 0.0, 1.0))
				_tocar("Walk", 1.2)
			if heroi_ok and d_heroi < VISAO * 0.6:
				_avistou()
		"dor":
			_tocar("Idle", 2.0, 0.05)
			if t_estado > 0.35:
				_mudar("rodear")
				t_pensar = randf_range(0.3, 0.9)
		"tonto":
			# foi aparado: aberto para o contra-ataque
			_tocar("Idle", 0.5, 0.1)
			brilho = 0.4
			if t_estado > 1.8:
				_mudar("rodear")
				t_pensar = randf_range(0.5, 1.0)
		"estocado":
			if t_estado > 1.0:
				_mudar("caido")
				_tocar("Death", 1.6, 0.05, true)
		"caido":
			if t_estado > 1.8:
				_tocar("Idle", 1.0, 0.25, true)
				_mudar("rodear")
				t_pensar = randf_range(0.3, 0.8)
		"morto":
			brilho = maxf(0.0, 1.0 - t_estado)
			if t_estado > 5.0:
				visual.position.y = -minf((t_estado - 5.0) * 0.35, 1.0)
			if t_estado > 8.0:
				visual.visible = false
			if t_estado > 45.0 and (heroi == null or global_position.distance_to(heroi.global_position) > 25.0):
				_renascer()
	if olhar_heroi and heroi != null and d_heroi > 0.1:
		rumo = lerp_angle(rumo, atan2(para_heroi.x, para_heroi.z), clampf(delta * 6.0, 0.0, 1.0))
	visual.rotation.y = rumo
	_brilhar(brilho, delta)
	var acel := 14.0 if estado != "derrapar" else 9.0
	if estado == "investida":
		acel = 30.0
	velocity.x = move_toward(velocity.x, quer.x, acel * delta)
	velocity.z = move_toward(velocity.z, quer.z, acel * delta)
	velocity.y = 0.0 if is_on_floor() else velocity.y - GRAVIDADE * delta
	if estado != "morto" or t_estado < 1.5:
		move_and_slide()


func _avistou() -> void:
	_mudar("alerta")
	_som("javali_grunhido_1")


func _comecar_cavar() -> void:
	_mudar("cavar")
	_tocar("Cavar", 1.0, 0.12, true)
	_poeira_pata.emitting = true
	_som("javali_bufar")


func _investir(para_heroi: Vector3) -> void:
	_mudar("investida")
	_poeira_pata.emitting = false
	dir_investida = para_heroi.normalized() if para_heroi.length() > 0.1 else Vector3(sin(rumo), 0.0, cos(rumo))
	rumo = atan2(dir_investida.x, dir_investida.z)
	ja_bateu = false
	ja_viu_esquiva = false
	_som("javali_investida")
	Efeitos.poeira(global_position, 8)


func _derrapar() -> void:
	_mudar("derrapar")
	Efeitos.poeira(global_position + dir_investida * 0.6, 10)


func _cansar() -> void:
	_mudar("cansado")
	_som("javali_grunhido_2")


func _comecar_cabecada() -> void:
	_mudar("cabecada")
	_tocar("Ataque", 0.95, 0.08, true)
	ja_bateu = false
	ja_viu_esquiva = false
	_som("javali_grunhido_0")


func _aparado() -> void:
	_mudar("tonto")
	velocity = -Vector3(sin(rumo), 0.0, cos(rumo)) * 2.0
	_som("javali_guincho_1")


func _morrer() -> void:
	_mudar("morto")
	vida = 0.0
	collision_layer = 0
	_poeira_pata.emitting = false
	_fumaca.emitting = false
	_tocar("Death", 1.0, 0.06, true)
	_som("javali_morte")
	# o cristal de alma se quebra e sobe (a corrupção sai do bicho)
	var p := global_position + Vector3.UP * 0.9
	Efeitos.clarao(p, Color(0.65, 0.35, 1.0), 1.3)
	Efeitos.faiscas(p, Color(0.75, 0.5, 1.0), 18, 1.1)
	get_tree().create_timer(0.25, false).timeout.connect(func():
		if is_inside_tree():
			var v := AudioStreamPlayer3D.new()
			v.stream = _sons.get("cristal_quebra")
			v.unit_size = 7.0
			add_child(v)
			v.play()
			v.finished.connect(v.queue_free))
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
	_fumaca.emitting = true
	anim_atual = ""
	_mudar("pastando")


# ---------------------------------------------------------------- ajudantes
func _brilhar(alvo: float, delta: float) -> void:
	for par in _mats_brilho:
		var m: StandardMaterial3D = par[0]
		m.emission_energy_multiplier = lerpf(m.emission_energy_multiplier, float(par[1]) * alvo, clampf(delta * 8.0, 0.0, 1.0))


func _grunhir(delta: float) -> void:
	_t_grunhido -= delta
	if _t_grunhido <= 0.0:
		_t_grunhido = randf_range(4.0, 9.0)
		if heroi != null and global_position.distance_to(heroi.global_position) < 18.0:
			_som("javali_grunhido_%d" % (randi() % 3))


func _tocar(nome: String, vel := 1.0, mistura := 0.15, do_inicio := false) -> void:
	if anim == null or not anim.has_animation(nome):
		return
	anim.speed_scale = vel
	if anim_atual == nome and not do_inicio:
		return
	anim_atual = nome
	anim.play(nome, mistura)
	if do_inicio:
		anim.seek(0.0, true)


func _dur(nome: String) -> float:
	if anim and anim.has_animation(nome):
		return anim.get_animation(nome).length
	return 1.0


func _som(nome: String) -> void:
	if _sons.has(nome):
		_voz.stream = _sons[nome]
		_voz.pitch_scale = randf_range(0.92, 1.08)
		_voz.play()
