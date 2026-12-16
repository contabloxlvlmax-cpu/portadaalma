extends Node3D
const AJ := preload("res://aventura/ajustes_combate.gd")
# Soulgate Aventura — câmera atrás das costas do herói.
# Arrastar o dedo no lado direito gira a câmera; depois de um tempo sem mexer,
# ela volta sozinha para trás do herói enquanto ele anda.
# FOCO (como no Dark Souls): com um inimigo focado, a câmera fica atrás do herói olhando para o
# inimigo, e um círculo marca o alvo. A câmera também treme nos impactos (escudo, golpes).

const DIST := 3.7
const DIST_MIN := 1.65
const DIST_MAX := 6.2
var limite_ambiente := INF
const ALTURA_FOCO := 1.45
const VOLTA_DEPOIS := 1.6     # segundos sem mexer até a câmera voltar para trás

var alvo: CharacterBody3D
var yaw := 0.0
var pitch := -0.24
var braco: SpringArm3D
var cam: Camera3D
var t_sem_mexer := 9.0
var _primeiro := true
var marca: Sprite3D
var _tremor := 0.0
var _empurro := Vector2.ZERO      # tranco da câmera para o lado do golpe (some rápido)
var _soco := 0.0                  # "soco" de zoom (golpe pesado)
const FOV := 62.0
var _foco_antes: Node3D
var _lado := 0.0
var _adiante := Vector3.ZERO
var _fov_extra := 0.0
# distância da câmera suavizada: encolhe rápido quando bate em algo, volta devagar (antes o SpringArm
# pulava de perto para longe várias vezes por segundo nas grades/vigas do mezanino da Guilda)
var _dist := DIST
var foco_extra := Vector3.ZERO
var giro_extra := 0.0          # aquecimento: a câmera dá uma volta escondida enquanto a tela está carregando   # cenas: mudar para onde a câmera mira (ex.: herói deitado na cama)
const ENCOLHE := 22.0
const VOLTA := 2.6


func _ready() -> void:
	braco = SpringArm3D.new()
	braco.spring_length = DIST
	braco.margin = 0.15
	var esf := SphereShape3D.new()
	esf.radius = 0.22
	braco.shape = esf
	add_child(braco)
	cam = Camera3D.new()
	cam.fov = FOV
	Efeitos.camera = self
	cam.near = 0.1
	cam.far = 100.0          # NÃO desenha nada além de 100 m (era 300: via até as montanhas do fim do mapa); a névoa esconde o corte
	add_child(cam)           # a câmera NÃO é filha do braço: a distância é suavizada aqui (_ajustar_distancia)
	cam.position = Vector3(0, 0, DIST)
	if alvo:
		braco.add_excluded_object(alvo.get_rid())
		if alvo.has_signal("impacto"):
			alvo.impacto.connect(tremer)
	# círculo do alvo focado
	marca = Sprite3D.new()
	marca.texture = _textura_marca()
	marca.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	marca.no_depth_test = true
	marca.shaded = false
	marca.pixel_size = 0.0042
	marca.render_priority = 10
	marca.modulate = Color(1.0, 0.95, 0.85, 0.95)
	marca.top_level = true
	marca.visible = false
	add_child(marca)


# A pinça e a opção Câmera do menu usam a mesma distância.
func ajustar_zoom(fator: float) -> void:
	braco.spring_length = clampf(braco.spring_length * fator, DIST_MIN, DIST_MAX)
	t_sem_mexer = 0.0


func girar(dx: float, dy: float) -> void:
	yaw -= dx * 0.0065
	pitch = clampf(pitch - dy * 0.0045, -1.15, 0.3)
	t_sem_mexer = 0.0


func atras_do_heroi() -> void:
	yaw = alvo.rumo + PI
	t_sem_mexer = 9.0


func tremer(forca: float) -> void:
	if not Efeitos.tremor_ligado:
		return
	_tremor = maxf(_tremor, forca)


# tremor com direção (vem do Efeitos): a câmera dá um tranco para o lado do golpe e treme;
# soco > 0 aperta o zoom um instante (golpe pesado, como no God of War)
func tremer_dir(forca: float, dir: Vector3, soco := 0.0) -> void:
	tremer(forca)
	if dir.length() > 0.01:
		var direita := Vector3(cos(yaw), 0.0, -sin(yaw))
		_empurro += Vector2(dir.normalized().dot(direita), -0.35) * forca * 0.16
	_soco = maxf(_soco, soco)


func _focado() -> Node3D:
	if alvo == null or not ("foco" in alvo):
		return null
	var f = alvo.foco
	if f != null and is_instance_valid(f) and f.vivo():
		return f
	return null


func _process(delta: float) -> void:
	if alvo == null:
		return
	t_sem_mexer += delta
	var f := _focado()
	var foco := alvo.global_position + Vector3(0.0, ALTURA_FOCO, 0.0) + foco_extra
	var vel_h := Vector3(alvo.velocity.x, 0.0, alvo.velocity.z)
	var correndo: bool = vel_h.length() > 4.4 and f == null and alvo.estado == "livre"
	_adiante = _adiante.lerp(vel_h.limit_length(5.2) / 5.2 * AJ.CAMERA_ADIANTE if f == null else Vector3.ZERO, clampf(delta * 2.5, 0.0, 1.0))
	foco += _adiante
	_fov_extra = lerpf(_fov_extra, AJ.FOV_CORRIDA if correndo else 0.0, clampf(delta * 3.0, 0.0, 1.0))
	if f != null:
		# olha um pouco para o lado do inimigo, para os dois caberem na tela
		var para := f.global_position - alvo.global_position
		para.y = 0.0
		foco += para.limit_length(3.0) * 0.18
	if _primeiro:
		global_position = foco
		_primeiro = false
	else:
		global_position = global_position.lerp(foco, clampf(delta * 12.0, 0.0, 1.0))
	if f != null:
		var para2: Vector3 = f.ponto_mira() - global_position
		var yaw_alvo := atan2(-para2.x, -para2.z)
		yaw = lerp_angle(yaw, yaw_alvo, clampf(delta * 7.0, 0.0, 1.0))
		var plano := Vector2(para2.x, para2.z).length()
		# um pouco de cima, para o inimigo aparecer por cima do ombro do herói
		var pitch_alvo := clampf(atan2(para2.y, plano) - 0.34, -0.8, 0.1)
		pitch = lerpf(pitch, pitch_alvo, clampf(delta * 4.0, 0.0, 1.0))
		t_sem_mexer = 0.0
	else:
		var v := Vector3(alvo.velocity.x, 0.0, alvo.velocity.z)
		if t_sem_mexer > VOLTA_DEPOIS and v.length() > 1.0 and alvo.estado == "livre":
			var d := v.normalized()
			var frente := Vector3(-sin(yaw), 0.0, -cos(yaw))
			if d.dot(frente) > -0.25:
				yaw = lerp_angle(yaw, atan2(-d.x, -d.z), clampf(delta * 1.2, 0.0, 1.0))
	rotation = Vector3(pitch, yaw + giro_extra, 0.0)
	_ajustar_distancia(delta)
	alvo.cam_yaw = yaw
	# focado: herói um pouco para a esquerda da tela (o inimigo fica no meio)
	_lado = lerpf(_lado, 0.6 if f != null else 0.0, clampf(delta * 4.0, 0.0, 1.0))
	cam.h_offset = _lado
	cam.v_offset = 0.0
	# tremor (some rápido): mais forte no começo (forca²), e o tranco para o lado do golpe
	# usa o tempo REAL: no hit stop o jogo congela mas a câmera continua tremendo (sente o impacto)
	var dt_real := 1.0 / maxf(Engine.get_frames_per_second(), 20.0)
	if _tremor > 0.001:
		var t := Time.get_ticks_msec() * 0.06
		var k := _tremor * _tremor
		cam.h_offset += sin(t * 1.7) * k * 0.2
		cam.v_offset = cos(t * 2.3) * k * 0.15
		_tremor = move_toward(_tremor, 0.0, dt_real * 2.4)
	if _empurro.length() > 0.0005:
		cam.h_offset += _empurro.x
		cam.v_offset += _empurro.y
		_empurro = _empurro.move_toward(Vector2.ZERO, dt_real * 1.6)
	if _soco > 0.001:
		cam.fov = FOV * (1.0 - 0.09 * sin(minf(_soco, 1.0) * PI * 0.5))
		_soco = move_toward(_soco, 0.0, dt_real * 4.5)
	else:
		cam.fov = FOV + _fov_extra
	# marca do alvo
	marca.visible = f != null
	if f != null:
		marca.global_position = f.ponto_mira()
		if f != _foco_antes:
			marca.scale = Vector3.ONE * 2.2
		marca.scale = marca.scale.lerp(Vector3.ONE, clampf(delta * 9.0, 0.0, 1.0))
	_foco_antes = f


func _ajustar_distancia(delta: float) -> void:
	var quer := braco.spring_length
	var bateu := minf(braco.get_hit_length(), limite_ambiente)
	# raio fino de confirmação (pega parede fina que a esfera às vezes atravessa quando começa encostada)
	var espaco := get_world_3d().direct_space_state
	if espaco:
		var de := global_position
		var ate := global_transform * Vector3(0, 0, quer + 0.3)
		var q := PhysicsRayQueryParameters3D.create(de, ate, braco.collision_mask, [alvo.get_rid()])
		q.hit_back_faces = true
		var r := espaco.intersect_ray(q)
		if not r.is_empty():
			bateu = minf(bateu, maxf(de.distance_to(r["position"]) - 0.3, 0.25))
	if bateu < _dist:
		_dist = lerpf(_dist, bateu, clampf(delta * ENCOLHE, 0.0, 1.0))
		_dist = minf(_dist, bateu + 0.15)      # nunca fica muito atrás da parede
	else:
		_dist = lerpf(_dist, bateu, clampf(delta * VOLTA, 0.0, 1.0))
	cam.position = Vector3(0, 0, _dist)
	# câmera colada no herói (encostado na parede): esconde ele para não tapar a tela com a cabeça
	if "visual" in alvo and alvo.visual:
		alvo.visual.visible = _dist > 1.0


# círculo branco com contorno escuro e um ponto no meio (a marca do Dark Souls)
func _textura_marca() -> Texture2D:
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var d := Vector2(x - 31.5, y - 31.5).length()
			var a := 0.0
			var c := Color(1, 1, 1)
			var anel := absf(d - 22.0)
			if anel < 3.0:
				a = 1.0
			elif anel < 5.0:
				a = 0.8
				c = Color(0.05, 0.03, 0.02)
			if d < 4.5:
				a = 1.0
			elif d < 6.5:
				a = 0.8
				c = Color(0.05, 0.03, 0.02)
			img.set_pixel(x, y, Color(c, a))
	return ImageTexture.create_from_image(img)
