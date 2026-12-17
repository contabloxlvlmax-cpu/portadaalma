extends CharacterBody3D

signal morreu(quem: Node3D)
const GRANDE = preload("res://aventura/modelos/inimigos/esqueleto.glb")
const MENOR = preload("res://aventura/modelos/inimigos/esqueleto_menor.glb")
var posto := 0
var e_chefe := false
var nome := "Esqueleto espadachim"
var nivel := 3
var tipo := "esqueleto"
var vida_max := 250.0
var vida := 0.0
var raio_corpo := 0.36
var t_mostrar := 0.0
var estado := "vigia"
var origem: Vector3
var visual: Node3D
var ossos: Skeleton3D
var juntas := {}
var aviso: MeshInstance3D
var tempo := 0.0
var passo := 0.0
var espera := 0.0
var sequencia := 0
var golpe := ""
var preparo := 0.0
var atingiu := false
var escala := 1.0
var barra := false
# A estocada do herói usa a mesma orientação que a malha.
var rumo: float:
	get:
		return rotation.y
var dist_estocada: float:
	get:
		return 1.48 if e_chefe else 1.05
const Abismo := preload("res://aventura/abismo.gd")
var abismo: Abismo
const Magia := preload("res://aventura/magia_sombria.gd")
var magia: Magia
var usar_espadas := false
var gritou := false
var recarga := 0.0
var reforcos: Array[Node3D] = []
var invocado := false

func _ready() -> void:
	e_chefe = posto == 0
	if e_chefe:
		nome = "Esqueleto Abissal"
		nivel = 6
		vida_max = 1450.0
		raio_corpo = 0.78
	if tipo == "profanado":
		nome = "Profanado Abissal" if e_chefe else "Profanado Espadachim"
	escala = 1.72 if e_chefe else 0.87
	origem = position
	add_to_group("inimigos")
	collision_mask = 3
	var corpo := CollisionShape3D.new()
	var forma := CapsuleShape3D.new()
	forma.radius = raio_corpo
	forma.height = 1.8 * escala
	corpo.shape = forma
	corpo.position.y = forma.height / 2
	add_child(corpo)
	visual = (GRANDE if e_chefe else MENOR).instantiate()
	add_child(visual)
	visual.scale = Vector3.ONE * escala
	ossos = visual.find_children("*", "Skeleton3D", true, false)[0]
	for chave in ["Spine", "Spine2", "Head", "LeftArm", "RightArm", "LeftForeArm", "RightForeArm", "LeftUpLeg", "RightUpLeg", "LeftLeg", "RightLeg"]:
		var i := ossos.find_bone(chave)
		var local := ossos.get_bone_rest(i).basis.get_rotation_quaternion()
		var eixo := ossos.get_bone_global_rest(i).basis.get_rotation_quaternion()
		juntas[chave] = [i, local * eixo.inverse(), eixo]
	if e_chefe:
		abismo = Abismo.new()
		add_child(abismo)
		magia = Magia.new()
		add_child(magia)
		aviso = Magia.selo()
		aviso.rotation.x = -PI/2
		aviso.position.y = 0.12
		add_child(aviso)
	_renascer()

func _renascer() -> void:
	if tipo == "profanado" and estado == "morto":
		return
	if e_chefe:
		_limpar()
		gritou = false
		usar_espadas = false
		recarga = 1.8
	position = origem
	velocity = Vector3.ZERO
	vida = vida_max
	collision_layer = 2
	sequencia = 0
	espera = posto * 0.35
	t_mostrar = 0
	visual.rotation = Vector3.ZERO
	visual.show()
	_mudar("vigia")
	_pose(0.0)

func _mudar(novo: String) -> void:
	estado = novo
	tempo = 0.0
	if aviso:
		aviso.hide()

func vivo() -> bool:
	return vida > 0 and is_inside_tree()

func ponto_mira() -> Vector3:
	return global_position + Vector3.UP * escala * 1.18

func fracao_vida() -> float:
	return vida / vida_max

func pode_estocada() -> bool:
	return estado == "tonto"

func preparar_estocada(_de: Node3D) -> void:
	_mudar("estocado")

func levar_estocada(valor: float, de: Node3D) -> void:
	_mudar("recuo")
	receber_dano(valor, de, 2)

func receber_dano(valor: float, _de: Node3D, indice := -1) -> void:
	if not vivo():
		return
	t_mostrar = 4.0
	vida = maxf(0, vida - valor)
	Efeitos.numero_dano(self, valor, indice == 2, 1.65 * escala)
	if vida <= 0:
		_mudar("morto")
		collision_layer = 0
		Efeitos.faiscas(ponto_mira(), Color.ORANGE_RED, 18, 1.4)
		if e_chefe:
			_limpar()
		morreu.emit(self)
		if invocado:
			return
		if tipo == "profanado":
			get_tree().call_group("recompensa", "ganhar", 120, 12)
		else:
			get_tree().call_group("recompensa", "ganhar", 420 if e_chefe else 55, 65 if e_chefe else 8)
		get_tree().call_group("recompensa", "abateu", tipo)
	elif not e_chefe and estado != "tonto":
		_mudar("recuo")
	elif estado == "vigia":
		_mudar("caça")

func _armar() -> void:
	if e_chefe:
		golpe = ["garra", "retorno", "abalo", "salto", "abalo"][sequencia % 5]
		preparo = {"garra": 0.76, "retorno": 0.46, "abalo": 1.32, "salto": 1.05}[golpe]
		if fracao_vida() < 0.45:
			preparo *= 0.86
	else:
		golpe = "corte" if (sequencia + posto) % 2 else "retorno"
		preparo = 0.58
	sequencia += 1
	atingiu = false
	_mudar("ataque")

func _impacto(h: Node3D, v: Vector3) -> void:
	var area := golpe == "abalo"
	var alcance := 4.1 if area else (3.0 if e_chefe else 1.85)
	if area:
		abismo.espinhos()
		Efeitos.tremer(0.28, Vector3.UP, 0.06)
		Efeitos.faiscas(global_position + Vector3.UP * 0.2, Abismo.VIOLETA, 28, 2.5)
	if absf(v.y) > 1.6:
		return
	v.y = 0
	if v.length() > alcance or (not area and basis.z.dot(v.normalized()) < 0.28):
		return
	var resultado: String = h.receber_golpe(145.0 if area else (102.0 if e_chefe else 62.0), self, "derruba" if area else "")
	if resultado == "aparado":
		_mudar("tonto")

func _physics_process(dt: float) -> void:
	tempo += dt
	t_mostrar = maxf(0, t_mostrar - dt)
	var h := get_tree().get_first_node_in_group("heroi") as Node3D
	var ativo: bool = h != null and h.estado != "morto" and not h.get("em_cena")
	var v := h.global_position - global_position if ativo else Vector3.ZERO
	var perto := ativo and v.length() < 13.0
	var hud = get_parent().get("hud") if e_chefe else null
	if hud and hud.has_method("mostrar_chefe"):
		if vivo() and ativo and estado not in ["vigia", "volta"]:
			hud.mostrar_chefe(nome, fracao_vida())
			barra = true
		elif barra:
			hud.esconder_chefe()
			barra = false
	if not vivo():
		visual.rotation.x = smoothstep(0, 0.68, tempo) * 1.53
		visual.visible = tempo < 2.0
		return
	if e_chefe:
		recarga -= dt
		if not ativo:
			abismo.cancelar()
			magia.cancelar()
		elif magia.voar(dt,h):
			recarga = 7.0
			usar_espadas = false
			_mudar("tonto")
		elif abismo.voar(dt, h) and h.receber_golpe(88, self) == "aparado":
			_mudar("tonto")
	var mover := Vector3.ZERO
	if estado == "vigia" and perto:
		_mudar("caça")
	# Depois de provocado, o Abissal continua a luta mesmo longe do posto.
	var saiu_da_guarda := not e_chefe and estado != "vigia" and (v.length() > 24 or position.distance_to(origem) > 23)
	if estado in ["caça", "ataque", "grito", "magia", "espadas"] and (not ativo or saiu_da_guarda):
		if e_chefe:
			abismo.cancelar()
			magia.cancelar()
		_mudar("volta")
	match estado:
		"volta":
			var casa := origem - position
			casa.y = 0
			if casa.length() < 0.55:
				_mudar("vigia")
			else:
				rotation.y = atan2(casa.x, casa.z)
				mover = casa.normalized() * 3.2
		"caça":
			espera -= dt
			rotation.y = lerp_angle(rotation.y, atan2(v.x, v.z), minf(1, dt * 9))
			var limite := 2.5 if e_chefe else 1.58
			if e_chefe and sequencia % 5 == 3:
				limite = 4.6
			if e_chefe and not gritou and fracao_vida() <= 0.5 and abismo.restante <= 0:
				_mudar("grito")
				abismo.som.stream = preload("res://aventura/sons/chefe_uivo.wav")
				abismo.som.play()
			elif e_chefe and (usar_espadas or (sequencia >= 4 and v.length() <= 5)) and recarga <= 0 and espera <= 0 and v.length() < 16:
				rotation.y = atan2(v.x,v.z)
				magia.iniciar()
				_mudar("espadas")
			elif e_chefe and v.length() > 5 and v.length() < 16 and recarga <= 0 and espera <= 0:
				_mudar("magia")
			elif v.length() > limite:
				var velocidade := 3.65
				if e_chefe:
					velocidade = 4.8 if v.length() > 16 else 2.35
				mover = basis.z * velocidade
			elif espera <= 0:
				_armar()
		"espadas":
			magia.invocar(tempo,h.global_position)
			if tempo >= Magia.FIM:
				recarga = 7.0
				espera = 0.65
				usar_espadas = false
				_mudar("caça")
		"magia":
			abismo.carregar(tempo / 1.15)
			if tempo >= 1.15:
				abismo.lancar(h.global_position)
				usar_espadas = true
				recarga = 5.5
				espera = 0.7
				_mudar("caça")
		"grito":
			if tempo >= 0.88 and not gritou:
				_gritar(h, v)
			if tempo >= 1.65:
				espera = 0.55
				_mudar("caça")
		"ataque":
			var fase := tempo / preparo
			if golpe == "abalo":
				aviso.visible = fase < 1.1
				var raio := 4.1 * smoothstep(0, 1, fase)
				aviso.scale = Vector3.ONE * maxf(0.01, raio)
				aviso.rotation.z = -fase * 1.4
			elif fase > 0.65 and fase < 1 and v.length() > raio_corpo + 0.65:
				mover = basis.z * (6.2 if golpe == "salto" else 1.7)
			if fase >= 1 and not atingiu:
				atingiu = true
				_impacto(h, v)
			if estado == "ataque" and tempo > preparo + (1.18 if golpe == "abalo" else 0.43):
				espera = 0.04 if golpe == "garra" else (0.48 if e_chefe else 0.52 + posto * 0.12)
				_mudar("caça")
		"recuo", "tonto", "estocado":
			if tempo > (0.4 if estado == "recuo" else 2.1):
				_mudar("caça")
	velocity = mover + Vector3.UP * maxf(-26, velocity.y - dt * 24)
	move_and_slide()
	if estado != "vigia" or perto:
		_pose(mover.length() * dt)

# Rotações no espaço do modelo convertidas para os eixos próprios de cada osso.
func _girar(chave: String, x: float, y := 0.0, z := 0.0) -> void:
	var j: Array = juntas[chave]
	ossos.set_bone_pose_rotation(j[0], (j[1] * Quaternion.from_euler(Vector3(x,y,z)) * j[2]).normalized())

func _pose(distancia: float) -> void:
	passo += distancia * 4.4 / escala
	var andar := sin(passo) if distancia > 0 and estado != "ataque" else 0.0
	var curvar := 0.045 * sin(tempo * 3.2 + posto)
	var giro := andar * 0.14
	var levantar := 0.0
	var arco := 0.0
	var lado := -1.0 if golpe == "retorno" else 1.0
	var altura := 0.0
	if estado == "espadas":
		var carga := smoothstep(0,0.74,tempo) * (1.0-smoothstep(2.1,Magia.FIM,tempo))
		var pulso := 0.0
		for i in 3:
			pulso += 1.0 - smoothstep(0,0.19,absf(tempo-Magia.DISPARO-i*Magia.INTERVALO))
		levantar = 2.2*carga - 0.65*pulso
		curvar = -0.38*carga + 0.6*pulso
		arco = 1.25*carga - 0.5*pulso
	elif estado in ["magia", "grito"]:
		var carga := smoothstep(0, 0.72, tempo)
		var explosao := smoothstep(0.72, 0.92, tempo)
		var peso := 1.0 - smoothstep(1.0, 1.65, tempo)
		curvar = (0.48 * carga - 0.92 * explosao) * peso
		levantar = carga * peso * 1.4
		arco = carga * peso * (1.1 if estado == "grito" else -0.48)
	elif estado == "ataque":
		var f := tempo / preparo
		var soltar := smoothstep(0.71, 1.24, f)
		var voltar := smoothstep(0.10, 1.15 if golpe == "abalo" else 0.42, tempo - preparo)
		var peso := smoothstep(0, 0.64, f) * (1 - voltar)
		var duplo := golpe in ["abalo", "salto"]
		giro = lado * lerpf(0.62, -0.74, soltar) * peso * (0.15 if duplo else 1.0)
		curvar = lerpf(-0.35, 0.81 if duplo else 0.34, soltar) * peso
		levantar = lerpf(2.72 if duplo else 1.56, 0.16 if duplo else 0.82, soltar) * peso
		arco = lerpf(0.87, -0.69, soltar) * peso
		if golpe == "salto":
			altura = sin(PI * smoothstep(0.42, 1.0, f)) * 0.66
	elif estado in ["tonto", "estocado", "recuo"]:
		curvar = -0.45 * sin(PI * clampf(tempo / 0.4, 0, 1)) if estado == "recuo" else 0.52
	visual.position.y = altura + absf(andar) * 0.045 * escala
	_girar("Spine", curvar * 0.55, giro * 0.6)
	_girar("Spine2", curvar * 0.45, giro * 0.4)
	_girar("Head", -curvar * 0.36, -giro * 0.42, sin(tempo * 5) * 0.06)
	for sinal in [-1, 1]:
		var prefixo := "Left" if sinal == 1 else "Right"
		var uso := 1.0 if estado in ["magia", "grito", "espadas"] or sinal == lado or golpe in ["abalo", "salto"] else 0.18
		_girar(prefixo + "Arm", -levantar * uso - andar * sinal * 0.35, arco * sinal * uso, sinal * levantar * 0.11)
		_girar(prefixo + "ForeArm", -0.21 * levantar * uso)
		_girar(prefixo + "UpLeg", andar * sinal * 0.52)
		_girar(prefixo + "Leg", maxf(0, -andar * sinal) * 0.56)

func _limpar() -> void:
	magia.cancelar()
	abismo.cancelar()
	for soldado in reforcos:
		if is_instance_valid(soldado):
			soldado.remove_from_group("inimigos")
			soldado.set_physics_process(false)
			soldado.queue_free()
	reforcos.clear()


func _gritar(h: Node3D, v: Vector3) -> void:
	gritou = true
	abismo.onda(7, 1.0)
	Efeitos.tremer(0.24, Vector3.UP)
	Efeitos.faiscas(ponto_mira(), Abismo.VIOLETA, 26, 2.0)
	v.y = 0
	if v.length() <= 7:
		h.empurrao = (v.normalized() if v.length() > 0.01 else basis.z) * 11.5
	# Não contam para os quatro abates do portão nem dão recompensa repetida.
	for lado in [-1, 1]:
		var soldado = get_script().new()
		soldado.posto = 1 if lado < 0 else 2
		soldado.invocado = true
		soldado.tipo = "invocado"
		var p := position + basis.x * float(lado) * 2.2
		p.y = get_parent().altura(p.x, p.z) + 0.25
		soldado.position = p
		get_parent().add_child(soldado)
		soldado.espera = 1.4
		reforcos.append(soldado)
		Efeitos.faiscas(p, Abismo.VIOLETA, 12, 1.2)
