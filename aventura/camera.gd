extends Node3D
# Soulgate Aventura — câmera atrás das costas do herói.
# Arrastar o dedo no lado direito gira a câmera; depois de um tempo sem mexer,
# ela volta sozinha para trás do herói enquanto ele anda.
# FOCO (como no Dark Souls): com um inimigo focado, a câmera fica atrás do herói olhando para o
# inimigo, e um círculo marca o alvo. A câmera também treme nos impactos (escudo, golpes).

const DIST := 3.7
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
var _foco_antes: Node3D
var _lado := 0.0


func _ready() -> void:
	braco = SpringArm3D.new()
	braco.spring_length = DIST
	braco.margin = 0.15
	var esf := SphereShape3D.new()
	esf.radius = 0.22
	braco.shape = esf
	add_child(braco)
	cam = Camera3D.new()
	cam.fov = 62.0
	cam.near = 0.1
	cam.far = 100.0          # NÃO desenha nada além de 100 m (era 300: via até as montanhas do fim do mapa); a névoa esconde o corte
	braco.add_child(cam)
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


func girar(dx: float, dy: float) -> void:
	yaw -= dx * 0.0065
	pitch = clampf(pitch - dy * 0.0045, -1.15, 0.3)
	t_sem_mexer = 0.0


func atras_do_heroi() -> void:
	yaw = alvo.rumo + PI
	t_sem_mexer = 9.0


func tremer(forca: float) -> void:
	_tremor = maxf(_tremor, forca)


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
	var foco := alvo.global_position + Vector3(0.0, ALTURA_FOCO, 0.0)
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
	rotation = Vector3(pitch, yaw, 0.0)
	alvo.cam_yaw = yaw
	# focado: herói um pouco para a esquerda da tela (o inimigo fica no meio)
	_lado = lerpf(_lado, 0.6 if f != null else 0.0, clampf(delta * 4.0, 0.0, 1.0))
	cam.h_offset = _lado
	cam.v_offset = 0.0
	# tremor (some rápido)
	if _tremor > 0.001:
		var t := Time.get_ticks_msec() * 0.06
		cam.h_offset += sin(t * 1.7) * _tremor * 0.12
		cam.v_offset = cos(t * 2.3) * _tremor * 0.09
		_tremor = move_toward(_tremor, 0.0, delta * 2.2)
	# marca do alvo
	marca.visible = f != null
	if f != null:
		marca.global_position = f.ponto_mira()
		if f != _foco_antes:
			marca.scale = Vector3.ONE * 2.2
		marca.scale = marca.scale.lerp(Vector3.ONE, clampf(delta * 9.0, 0.0, 1.0))
	_foco_antes = f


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
