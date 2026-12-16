extends Node
# Soulgate Aventura — ABERTURA NARRADA (passa uma vez, no começo do jogo; dá para pular e rever pelo menu).
#
# Parte 1 (Entremundos): o vazio entre os mundos, as almas indo para o Soulgate, os três Antigos virando o
#   portão (os Selos), Azrhael forçando o portão para trazer a filha Lyra, os Selos rachando (Guerra do Véu),
#   os Selos escondidos e o portão afundando.
# Parte 2 (Arinar à noite): a câmera desce do céu até a porta da Guilda, onde está o cesto com o bebê.
# Fim: "Mas alguns segredos não ficam enterrados para sempre." e o título SOULGATE.
#
# Tudo é feito por código (sem modelos novos, a não ser os heróis m e s do jogo para Azrhael e Lyra).
# O tempo da abertura anda pelo relógio de verdade (fica junto com a música mesmo se o celular engasgar).
# Testes: env ABERTURA_PASSO=0.0333 (tempo anda fixo por quadro), ABERTURA_SALTO=60 (começa no segundo 60),
#         ABERTURA_FOTOS="5,20,40" + ABERTURA_SHOTS=/pasta (salva prints e fecha no último).

const CONFIG := "user://config.cfg"
const G := Vector3(0, 8, 0)             # centro do portão
const RAIO := 6.0
const TUBO := 0.7
const ANG_SELOS := [90.0, 210.0, 330.0]
const CORES_SELOS := [Color(1.0, 0.78, 0.35), Color(0.62, 0.48, 1.0), Color(0.35, 1.0, 0.75)]
const NOMES_SELOS := ["AURELLE", "VELKAR", "ITHRA"]
const SUB_SELOS := ["a Vida", "o Esquecimento", "o Caminho"]
const T_VILA := 80.6
const T_FIM := 124.0

# [começa, termina, texto]
const FALAS := [
	[1.5, 8.0, "Entre todos os mundos existe um vazio.\nOs antigos o chamavam de Entremundos."],
	[9.0, 15.5, "Toda alma que morre atravessa esse vazio…\naté chegar ao Soulgate, o Portão das Almas."],
	[16.5, 22.0, "Ninguém construiu o portão.\nEle nasceu de um sacrifício."],
	[23.0, 28.8, "Três Antigos entregaram a própria vida\npara se tornar o portão."],
	[29.5, 35.5, "Aurelle, a Vida.  Velkar, o Esquecimento.  Ithra, o Caminho."],
	[36.5, 44.5, "Seus corações viraram os Selos.\nPor eles, cada alma esquece quem foi… e renasce."],
	[46.0, 51.0, "Por séculos, o portão guardou o equilíbrio.\nAté que um pai se recusou a esquecer."],
	[51.5, 58.5, "Azrhael, um cantor de funerais, perdeu a filha Lyra num incêndio.\nE jurou trazê-la de volta… com todas as lembranças."],
	[59.5, 63.3, "Então ele forçou o portão."],
	[64.5, 71.2, "Os Selos racharam e os três corações caíram sobre Valtheria,\napodrecendo tudo em volta. Era a Guerra do Véu."],
	[72.0, 77.0, "Um Portador, com a espada Juramento, lutou para fechar a ferida…\ne sumiu numa noite de lua azul."],
	[77.5, 80.4, "O portão ficou no fundo do Abismo do Véu… esperando."],
	[88.0, 94.5, "Naquela mesma noite, alguém deixou um bebê na porta\nda Guilda de Arinar… e voltou correndo para a escuridão."],
	[95.5, 100.5, "Quinze anos depois, ninguém sabe de onde aquela criança veio."],
	[102.0, 107.0, "Mas alguns segredos não ficam enterrados para sempre."],
]

var t := 0.0
var _t0 := 0
var _salto := 0.0
var _passo := 0.0
var _fotos: Array = []
var _pasta_fotos := ""
var _fala_i := -1
var _acabando := false
var _feitos := {}                       # eventos que já aconteceram (nome -> true)

var ruido_tex: ImageTexture
var fonte: FontVariation
var fonte_fina: FontVariation
var cam: Camera3D
var parte_a: Node3D
var env_a: Environment
var ceu_a: ShaderMaterial
var portao: Node3D
var mat_anel: ShaderMaterial
var mat_disco: ShaderMaterial
var luz_portao: OmniLight3D
var selos: Array = []                    # [gema MeshInstance3D, material, luz]
var orbes: Array = []                    # [nó, luz, rastro, partida]
var nomes3d: Array = []
var almas_in: ShaderMaterial
var almas_out: ShaderMaterial
var poeira: ShaderMaterial
var morvanth: Node3D
var morv_anim: AnimationPlayer
var luz_morv: OmniLight3D
var lyra: Node3D
var mat_lyra: ShaderMaterial
const CASAS := "res://aventura/modelos/arinar/arinar.gltf"
var casas_carregando := false
var vila: Node3D
var vila_pronta := -1.0
var cesto: Node3D
var luz_bebe: OmniLight3D
var mat_bebe: StandardMaterial3D
var luz_porta: OmniLight3D
var porta := Vector3.ZERO
var n2 := Vector2(0, 1)
var lado2 := Vector2(1, 0)

var ui: CanvasLayer
var preto: ColorRect
var branco: ColorRect
var legenda: Label
var letreiro: Label
var titulo: Label
var subtitulo: Label
var toque: Label
var pular: Button
var musica: AudioStreamPlayer
var sons := {}


func _ready() -> void:
	_salto = float(OS.get_environment("ABERTURA_SALTO")) if OS.get_environment("ABERTURA_SALTO") != "" else 0.0
	_passo = float(OS.get_environment("ABERTURA_PASSO")) if OS.get_environment("ABERTURA_PASSO") != "" else 0.0
	if OS.get_environment("ABERTURA_FOTOS") != "":
		for s in OS.get_environment("ABERTURA_FOTOS").split(","):
			_fotos.append(float(s))
		_pasta_fotos = OS.get_environment("ABERTURA_SHOTS")
	_criar_ruido()
	fonte = FontVariation.new()
	fonte.base_font = load("res://aventura/interface/fontes/Cinzel.ttf")
	fonte.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 700}
	fonte_fina = FontVariation.new()
	fonte_fina.base_font = fonte.base_font
	fonte_fina.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 500}
	cam = Camera3D.new()
	cam.fov = 55.0
	cam.near = 0.1
	cam.far = 900.0
	add_child(cam)
	_montar_ui()
	_montar_sons()
	t = _salto
	if t < T_VILA:
		_montar_entremundos()
	else:
		_carregar_vila()
	_t0 = Time.get_ticks_msec()
	if musica.stream != null:
		musica.play(minf(_salto, musica.stream.get_length() - 0.1))


func _criar_ruido() -> void:
	var fn := FastNoiseLite.new()
	fn.seed = 11
	fn.frequency = 0.012
	fn.fractal_octaves = 4
	var img := fn.get_seamless_image(256, 256)
	img.generate_mipmaps()
	ruido_tex = ImageTexture.create_from_image(img)


# ======================================================================== PARTE 1: ENTREMUNDOS
func _montar_entremundos() -> void:
	parte_a = Node3D.new()
	add_child(parte_a)
	env_a = Environment.new()
	ceu_a = ShaderMaterial.new()
	ceu_a.shader = load("res://aventura/shaders/espaco.gdshader")
	ceu_a.set_shader_parameter("ruido", ruido_tex)
	var ceu := Sky.new()
	ceu.sky_material = ceu_a
	ceu.radiance_size = Sky.RADIANCE_SIZE_32
	env_a.background_mode = Environment.BG_SKY
	env_a.sky = ceu
	env_a.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env_a.ambient_light_color = Color(0.35, 0.38, 0.6)
	env_a.ambient_light_energy = 0.35
	env_a.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env_a.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env_a.tonemap_white = 5.0
	env_a.glow_enabled = true
	env_a.glow_intensity = 0.9
	env_a.glow_bloom = 0.12
	env_a.glow_hdr_threshold = 0.85
	env_a.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env_a.adjustment_enabled = true
	env_a.adjustment_saturation = 1.15
	var we := WorldEnvironment.new()
	we.environment = env_a
	parte_a.add_child(we)
	var luz := DirectionalLight3D.new()
	luz.rotation_degrees = Vector3(-35, 150, 0)
	luz.light_color = Color(0.6, 0.62, 1.0)
	luz.light_energy = 0.55
	parte_a.add_child(luz)
	var luz2 := DirectionalLight3D.new()
	luz2.rotation_degrees = Vector3(-20, -30, 0)
	luz2.light_color = Color(0.9, 0.7, 0.95)
	luz2.light_energy = 0.25
	parte_a.add_child(luz2)
	_montar_portao()
	_montar_plataforma()
	_montar_almas()
	_montar_figuras()


func _mat_pedra(cor: Color, esc := 0.15) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = cor
	m.albedo_texture = ruido_tex
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * esc
	m.roughness = 0.9
	return m


func _mat_ouro() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.85, 0.62, 0.3)
	m.metallic = 0.85
	m.roughness = 0.35
	m.emission_enabled = true
	m.emission = Color(1.0, 0.7, 0.35)
	m.emission_energy_multiplier = 0.15
	return m


func _montar_portao() -> void:
	portao = Node3D.new()
	portao.position = G
	parte_a.add_child(portao)
	# anel de pedra (TorusMesh fica deitado: gira 90° para ficar em pé, de frente para +z)
	var anel := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = RAIO - TUBO
	tm.outer_radius = RAIO + TUBO
	tm.rings = 96
	tm.ring_segments = 18
	anel.mesh = tm
	mat_anel = ShaderMaterial.new()
	mat_anel.shader = load("res://aventura/shaders/anel.gdshader")
	mat_anel.set_shader_parameter("ruido", ruido_tex)
	mat_anel.set_shader_parameter("raio", RAIO)
	mat_anel.set_shader_parameter("tubo", TUBO)
	anel.material_override = mat_anel
	anel.rotation_degrees.x = 90.0
	portao.add_child(anel)
	# frisos de ouro (fora e dentro)
	var ouro := _mat_ouro()
	for r in [[RAIO + TUBO - 0.08, RAIO + TUBO + 0.16], [RAIO - TUBO - 0.14, RAIO - TUBO + 0.06]]:
		var f := MeshInstance3D.new()
		var fm := TorusMesh.new()
		fm.inner_radius = r[0]
		fm.outer_radius = r[1]
		fm.rings = 96
		fm.ring_segments = 8
		f.mesh = fm
		f.material_override = ouro
		f.rotation_degrees.x = 90.0
		portao.add_child(f)
	# pontas em volta (coroa de pedra), menores perto dos selos
	var pedra := _mat_pedra(Color(0.22, 0.22, 0.27), 0.3)
	for i in 28:
		var a := TAU * float(i) / 28.0
		var grande := i % 2 == 0
		var perto_selo := false
		for s in ANG_SELOS:
			if absf(angle_difference(a, deg_to_rad(s))) < 0.2:
				perto_selo = true
		var h := (2.4 if grande else 1.3) * (0.5 if perto_selo else 1.0)
		if absf(angle_difference(a, PI * 1.5)) < 0.5:
			continue           # embaixo fica na plataforma
		var p := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(0.75 if grande else 0.5, h, 0.55)
		p.mesh = pm
		p.material_override = pedra
		var r := RAIO + TUBO + h * 0.5 - 0.1
		p.position = Vector3(cos(a) * r, sin(a) * r, 0)
		p.rotation.z = a - PI * 0.5
		portao.add_child(p)
		if grande and not perto_selo:
			var ponta := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.11
			sm.height = 0.22
			ponta.mesh = sm
			ponta.material_override = ouro
			var r2 := RAIO + TUBO + h - 0.15
			ponta.position = Vector3(cos(a) * r2, sin(a) * r2, 0)
			portao.add_child(ponta)
	# espelho (redemoinho)
	var disco := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(RAIO - TUBO + 0.25, RAIO - TUBO + 0.25) * 2.0
	disco.mesh = qm
	mat_disco = ShaderMaterial.new()
	mat_disco.shader = load("res://aventura/shaders/portao.gdshader")
	mat_disco.set_shader_parameter("ruido", ruido_tex)
	mat_disco.set_shader_parameter("forca", 0.0)
	disco.material_override = mat_disco
	disco.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	portao.add_child(disco)
	luz_portao = OmniLight3D.new()
	luz_portao.position = Vector3(0, 0, 1.5)
	luz_portao.light_color = Color(0.55, 0.75, 1.0)
	luz_portao.omni_range = 16.0
	luz_portao.light_energy = 0.0
	portao.add_child(luz_portao)
	# os três selos (encaixes na frente do anel)
	for i in 3:
		var a := deg_to_rad(ANG_SELOS[i])
		var pos := Vector3(cos(a) * RAIO, sin(a) * RAIO, TUBO * 0.55)
		var enc := MeshInstance3D.new()
		var em := TorusMesh.new()
		em.inner_radius = 0.5
		em.outer_radius = 0.78
		em.rings = 32
		em.ring_segments = 10
		enc.mesh = em
		enc.material_override = ouro
		enc.rotation_degrees.x = 90.0
		enc.position = pos
		portao.add_child(enc)
		var gema := MeshInstance3D.new()
		var gm := SphereMesh.new()
		gm.radius = 0.46
		gm.height = 0.92
		gema.mesh = gm
		var mg := StandardMaterial3D.new()
		mg.albedo_color = Color(0.08, 0.08, 0.1)
		mg.metallic = 0.3
		mg.roughness = 0.2
		mg.emission_enabled = true
		mg.emission = CORES_SELOS[i]
		mg.emission_energy_multiplier = 0.0
		gema.material_override = mg
		gema.position = pos + Vector3(0, 0, 0.1)
		portao.add_child(gema)
		var l := OmniLight3D.new()
		l.light_color = CORES_SELOS[i]
		l.omni_range = 7.0
		l.light_energy = 0.0
		l.position = pos + Vector3(0, 0, 0.9)
		portao.add_child(l)
		selos.append([gema, mg, l, pos])
		# nome do Antigo
		var nome := Label3D.new()
		nome.text = "%s\n%s" % [NOMES_SELOS[i], tr(SUB_SELOS[i])]
		nome.font = fonte
		nome.font_size = 64
		nome.pixel_size = 0.0075
		nome.outline_size = 10
		nome.modulate = Color(CORES_SELOS[i].r, CORES_SELOS[i].g, CORES_SELOS[i].b, 0.0)
		nome.outline_modulate = Color(0, 0, 0, 0.0)
		nome.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		nome.no_depth_test = true
		var fora := Vector3(cos(a), sin(a), 0) * 2.4
		if i == 0:
			fora = Vector3(2.9, 0.3, 0)
		nome.position = pos + fora + Vector3(0, 0, 0.8)
		portao.add_child(nome)
		nomes3d.append(nome)
		# o Antigo chegando (bola de luz com rastro)
		var orbe := Node3D.new()
		var bola := MeshInstance3D.new()
		var bm := SphereMesh.new()
		bm.radius = 0.32
		bm.height = 0.64
		bola.mesh = bm
		var mb := StandardMaterial3D.new()
		mb.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mb.albedo_color = CORES_SELOS[i] * 3.0
		bola.material_override = mb
		orbe.add_child(bola)
		var ol := OmniLight3D.new()
		ol.light_color = CORES_SELOS[i]
		ol.omni_range = 9.0
		ol.light_energy = 2.5
		orbe.add_child(ol)
		var rastro := _rastro(CORES_SELOS[i])
		orbe.add_child(rastro)
		orbe.visible = false
		parte_a.add_child(orbe)
		var partida: Vector3 = [Vector3(4, 46, 14), Vector3(-42, -6, 18), Vector3(42, -4, 16)][i]
		orbes.append([orbe, ol, rastro, partida])


func _textura_brilho() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 64
	gt.height = 64
	return gt


func _rastro(cor: Color) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.7, 0.7)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = _textura_brilho()
	m.vertex_color_use_as_albedo = true
	qm.material = m
	p.mesh = qm
	p.amount = 60
	p.lifetime = 1.1
	p.local_coords = false
	p.spread = 180.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.1
	p.initial_velocity_max = 0.5
	var curva := Curve.new()
	curva.add_point(Vector2(0, 1))
	curva.add_point(Vector2(1, 0))
	p.scale_amount_curve = curva
	var grad := Gradient.new()
	grad.set_color(0, Color(cor.r * 2.0, cor.g * 2.0, cor.b * 2.0, 1.0))
	grad.set_color(1, Color(cor.r, cor.g, cor.b, 0.0))
	p.color_ramp = grad
	return p


func _montar_plataforma() -> void:
	# ilha de pedra flutuando embaixo do portão
	var base_y := G.y - RAIO - TUBO + 0.15
	var ilha := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 7.5
	cm.bottom_radius = 1.2
	cm.height = 7.0
	cm.radial_segments = 28
	cm.rings = 4
	ilha.mesh = cm
	ilha.material_override = _mat_pedra(Color(0.28, 0.25, 0.27), 0.12)
	ilha.position = Vector3(0, base_y - 3.6, 2.0)
	parte_a.add_child(ilha)
	var piso := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 7.2
	pm.bottom_radius = 7.5
	pm.height = 0.25
	pm.radial_segments = 40
	piso.mesh = pm
	piso.material_override = _mat_pedra(Color(0.45, 0.43, 0.48), 0.5)
	piso.position = Vector3(0, base_y - 0.12, 2.0)
	parte_a.add_child(piso)
	# anel de ouro no piso
	var faixa := MeshInstance3D.new()
	var fm := TorusMesh.new()
	fm.inner_radius = 6.7
	fm.outer_radius = 6.95
	fm.rings = 64
	fm.ring_segments = 6
	faixa.mesh = fm
	faixa.material_override = _mat_ouro()
	faixa.scale = Vector3(1, 0.15, 1)
	faixa.position = Vector3(0, base_y + 0.01, 2.0)
	parte_a.add_child(faixa)
	# pedrinhas flutuando em volta
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var pedra := _mat_pedra(Color(0.3, 0.27, 0.3), 0.3)
	for i in 22:
		var r := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radial_segments = 7
		sm.rings = 4
		var tam := rng.randf_range(0.3, 1.3)
		sm.radius = tam
		sm.height = tam * 1.4
		r.mesh = sm
		r.material_override = pedra
		var a := rng.randf() * TAU
		var d := rng.randf_range(10.0, 22.0)
		r.position = Vector3(cos(a) * d, base_y + rng.randf_range(-8.0, 6.0), 2.0 + sin(a) * d)
		if r.position.z > 3.0 and absf(r.position.x) < 12.0:
			r.free()
			continue            # nada na frente do portão (caminho da câmera)
		r.rotation = Vector3(rng.randf() * 3.0, rng.randf() * 3.0, rng.randf() * 3.0)
		r.scale = Vector3(1.0, 0.7, 1.2)
		parte_a.add_child(r)


func _multi(qtd: int, sementes: RandomNumberGenerator, ponto: Callable, vel: Vector2, tam: Vector2, mat: ShaderMaterial) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var qm := QuadMesh.new()
	qm.size = Vector2(1, 1)
	mm.mesh = qm
	mm.instance_count = qtd
	for i in qtd:
		mm.set_instance_transform(i, Transform3D(Basis(), ponto.call(sementes)))
		mm.set_instance_custom_data(i, Color(sementes.randf(), sementes.randf_range(vel.x, vel.y), sementes.randf_range(tam.x, tam.y), 0))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.custom_aabb = AABB(Vector3(-200, -200, -200), Vector3(400, 400, 400))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parte_a.add_child(mi)


func _mat_almas(modo: float, cor: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://aventura/shaders/almas.gdshader")
	m.set_shader_parameter("modo", modo)
	m.set_shader_parameter("cor", cor)
	m.set_shader_parameter("alvo", G)
	m.set_shader_parameter("forca", 0.0)
	return m


func _montar_almas() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	almas_in = _mat_almas(0.0, Color(0.55, 0.8, 1.0))
	_multi(380, rng, func(r: RandomNumberGenerator) -> Vector3:
		var d := Vector3(r.randf_range(-1, 1), r.randf_range(-0.7, 0.9), r.randf_range(0.1, 1.0)).normalized()
		return G + d * r.randf_range(22.0, 75.0), Vector2(0.035, 0.075), Vector2(0.25, 0.5), almas_in)
	almas_out = _mat_almas(1.0, Color(1.0, 0.8, 0.45))
	_multi(170, rng, func(r: RandomNumberGenerator) -> Vector3:
		var d := Vector3(r.randf_range(-1, 1), r.randf_range(-0.6, 0.8), r.randf_range(-1.0, -0.25)).normalized()
		return G + d * r.randf_range(25.0, 60.0), Vector2(0.05, 0.09), Vector2(0.15, 0.32), almas_out)
	poeira = _mat_almas(2.0, Color(0.6, 0.65, 1.0))
	_multi(260, rng, func(r: RandomNumberGenerator) -> Vector3:
		return Vector3(r.randf_range(-45, 45), r.randf_range(-12, 30), r.randf_range(-35, 65)), Vector2(0, 0), Vector2(0.03, 0.08), poeira)


func _carregar_heroi(id: String, tinta := Color.WHITE) -> Node3D:
	var n: Node3D = load("res://modelos/herois/%s.glb" % id).instantiate()
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		if m3.mesh == null:
			continue
		for s in m3.mesh.get_surface_count():
			var mat := m3.mesh.surface_get_material(s)
			if mat is StandardMaterial3D:
				var c := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
				c.cull_mode = BaseMaterial3D.CULL_DISABLED
				if c.albedo_texture == null:
					c.vertex_color_use_as_albedo = true
					c.vertex_color_is_srgb = true
				c.metallic = 0.0
				c.albedo_color *= tinta
				m3.set_surface_override_material(s, c)
	return n


func _anim_de(n: Node) -> AnimationPlayer:
	var aps := n.find_children("*", "AnimationPlayer", true, false)
	return aps[0] as AnimationPlayer if aps.size() > 0 else null


func _montar_figuras() -> void:
	var base_y := G.y - RAIO - TUBO + 0.15
	# Azrhael: de costas para a câmera, olhando o portão (contraluz)
	morvanth = _carregar_heroi("m", Color(0.32, 0.22, 0.26))
	morvanth.position = Vector3(0, base_y, 6.2)
	morvanth.rotation.y = PI
	morvanth.scale = Vector3.ONE * 1.05
	morvanth.visible = false
	parte_a.add_child(morvanth)
	morv_anim = _anim_de(morvanth)
	if morv_anim:
		morv_anim.get_animation("idle").loop_mode = Animation.LOOP_LINEAR
		morv_anim.play("idle")
	luz_morv = OmniLight3D.new()
	luz_morv.light_color = Color(1.0, 0.25, 0.15)
	luz_morv.omni_range = 5.0
	luz_morv.light_energy = 0.0
	luz_morv.position = Vector3(0.4, base_y + 2.2, 5.6)
	parte_a.add_child(luz_morv)
	# Lyra: alma da filha aparecendo dentro do portão
	lyra = _carregar_heroi("s")
	mat_lyra = ShaderMaterial.new()
	mat_lyra.shader = load("res://aventura/shaders/fantasma.gdshader")
	mat_lyra.set_shader_parameter("forca", 0.0)
	for mi in lyra.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = mat_lyra
	lyra.position = Vector3(0, base_y + 0.4, 2.6)
	lyra.rotation.y = 0.0
	lyra.scale = Vector3.ONE * 0.85
	lyra.visible = false
	parte_a.add_child(lyra)
	var la := _anim_de(lyra)
	if la:
		la.get_animation("idle").loop_mode = Animation.LOOP_LINEAR
		la.play("idle")


# câmera da parte 1: pontos-chave [tempo, posição, para onde olha]
const CAM_A := [
	[0.0, Vector3(16, 13, 62), Vector3(7, 10, 0)],
	[9.0, Vector3(11, 10.5, 46), Vector3(3, 8.5, 0)],
	[16.0, Vector3(4.5, 9.2, 31), Vector3(0, 8.2, 0)],
	[22.5, Vector3(0, 8.6, 24.5), Vector3(0, 8.3, 0)],
	[30.0, Vector3(-2.5, 9.0, 23.5), Vector3(0, 8.4, 0)],
	[36.5, Vector3(-21, 10, 13), Vector3(0, 8, 0)],
	[43.0, Vector3(-19, 9.5, -15), Vector3(1, 8, -1)],
	[46.5, Vector3(2.8, 2.5, 11.2), Vector3(0, 3.7, 3)],
	[52.0, Vector3(3.0, 2.2, 9.4), Vector3(0, 3.3, 2)],
	[59.0, Vector3(1.9, 1.95, 8.7), Vector3(0, 3.3, 1)],
	[61.0, Vector3(1.5, 2.1, 8.4), Vector3(0, 3.9, 0.5)],
	[63.0, Vector3(0.5, 6.0, 19.0), Vector3(0, 7.6, 0)],
	[71.0, Vector3(0, 9.5, 27.0), Vector3(0, 8, 0)],
	[80.6, Vector3(0, 15, 34), Vector3(0, 2, 0)],
]


func _catmull(keys: Array, tt: float, idx: int) -> Vector3:
	var n := keys.size()
	if tt <= float(keys[0][0]):
		return keys[0][idx]
	if tt >= float(keys[n - 1][0]):
		return keys[n - 1][idx]
	var i := 0
	while i < n - 2 and tt > float(keys[i + 1][0]):
		i += 1
	var t0 := float(keys[i][0])
	var t1 := float(keys[i + 1][0])
	var u := (tt - t0) / (t1 - t0)
	u = u * u * (3.0 - 2.0 * u) * 0.35 + u * 0.65     # um pouco de suavidade em cada trecho
	var p0: Vector3 = keys[maxi(i - 1, 0)][idx]
	var p1: Vector3 = keys[i][idx]
	var p2: Vector3 = keys[i + 1][idx]
	var p3: Vector3 = keys[mini(i + 2, n - 1)][idx]
	var u2 := u * u
	var u3 := u2 * u
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * u + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * u2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * u3)


func _f(a: float, b: float) -> float:
	# 0 antes de a, 1 depois de b (suave)
	return smoothstep(a, b, t)


func _quadro_a() -> void:
	var p := _catmull(CAM_A, t, 1)
	var alvo := _catmull(CAM_A, t, 2)
	var tremor := 0.0
	if t > 60.4 and t < 67.0:
		tremor = (1.0 - _f(60.4, 67.0)) * 0.22 + (0.25 if t > 64.0 and t < 64.6 else 0.0)
	if tremor > 0.0:
		p += Vector3(sin(t * 53.0), sin(t * 41.0 + 1.0), 0) * tremor
	cam.look_at_from_position(p, alvo, Vector3.UP)
	# portão acordando
	var acende := _f(10.5, 15.0)
	mat_disco.set_shader_parameter("forca", acende * (1.0 + 0.4 * _f(30.0, 31.5)) * (1.0 - 0.45 * _f(45.0, 47.0) * (1.0 - _f(60.5, 61.5))) * (1.0 - 0.75 * _f(72.0, 79.0)))
	luz_portao.light_energy = acende * 2.0 * (1.0 - _f(74.0, 79.0))
	almas_in.set_shader_parameter("forca", _f(2.0, 9.0) * (1.0 - _f(76.0, 80.0)))
	poeira.set_shader_parameter("forca", 0.35 * _f(0.0, 4.0))
	almas_out.set_shader_parameter("forca", _f(37.0, 40.0) * (1.0 - _f(59.0, 61.0)))
	mat_anel.set_shader_parameter("runas", _f(27.0, 31.5) * (1.0 - _f(73.0, 77.0)))
	# os três Antigos chegando e virando os Selos
	for i in 3:
		var chega: float = [27.0, 28.5, 30.0][i]
		var sai := chega - 4.0
		var o: Array = orbes[i]
		var orbe: Node3D = o[0]
		var destino: Vector3 = G + selos[i][3]
		if t >= sai and t < chega:
			orbe.visible = true
			var u := (t - sai) / (chega - sai)
			var e := 1.0 - pow(1.0 - u, 2.2)
			var meio: Vector3 = (o[3] + destino) * 0.5 + Vector3(0, 6, 8)
			orbe.position = (o[3].lerp(meio, e)).lerp(meio.lerp(destino, e), e)
		elif t >= chega and orbe.visible:
			orbe.visible = false
			_som("selo")
		var mg: StandardMaterial3D = selos[i][1]
		var l: OmniLight3D = selos[i][2]
		var aceso := smoothstep(chega, chega + 0.6, t)
		var flash := exp(-maxf(t - chega, 0.0) * 3.0) * aceso
		var pisca := 1.0 + 0.12 * sin(t * 2.0 + i * 2.0)
		var vermelho := _f(60.4, 61.2) * (1.0 - _f(71.5, 73.0))
		var cor: Color = CORES_SELOS[i].lerp(Color(1.0, 0.12, 0.05), vermelho)
		if vermelho > 0.0 and t < 66.0:
			pisca *= 0.6 + 0.8 * absf(sin(t * 23.0 + i))
		mg.emission = cor
		l.light_color = cor
		mg.emission_energy_multiplier = (aceso * 2.5 + flash * 6.0) * pisca
		l.light_energy = (aceso * 1.6 + flash * 4.0) * pisca
		var nome: Label3D = nomes3d[i]
		var na := _f(29.5 + i * 0.6, 30.5 + i * 0.6) * (1.0 - _f(35.0, 36.5))
		nome.modulate.a = na
		nome.outline_modulate.a = na * 0.8
	# Azrhael e Lyra
	morvanth.visible = t > 44.0 and t < 64.05
	if t > 59.4 and not _feitos.has("forcar"):
		_feitos["forcar"] = true
		if morv_anim and morv_anim.has_animation("attack"):
			morv_anim.play("attack")
	if _feitos.has("forcar") and morv_anim and morv_anim.current_animation == "attack" and morv_anim.current_animation_position > 0.32:
		morv_anim.pause()
	luz_morv.light_energy = _f(59.6, 60.4) * 3.0 * (1.0 - _f(63.6, 64.0)) * (0.8 + 0.4 * sin(t * 17.0))
	lyra.visible = t > 52.0 and t < 64.0
	var lf := _f(52.0, 55.0) * (1.0 - _f(61.5, 63.5))
	if t > 60.5:
		lf *= 0.5 + 0.5 * absf(sin(t * 19.0))
	mat_lyra.set_shader_parameter("forca", lf * 1.6)
	lyra.position.y = G.y - RAIO - TUBO + 0.55 + sin(t * 1.1) * 0.12
	# racha
	mat_anel.set_shader_parameter("rachado", _f(60.5, 64.0))
	var mal := _f(60.5, 62.5)
	mat_disco.set_shader_parameter("cor1", Color(0.35, 0.65, 1.0).lerp(Color(1.0, 0.18, 0.08), mal))
	mat_disco.set_shader_parameter("cor2", Color(0.85, 0.55, 1.0).lerp(Color(0.5, 0.02, 0.1), mal))
	mat_disco.set_shader_parameter("cor_centro", Color(1.0, 0.95, 0.85).lerp(Color(1.0, 0.45, 0.25), mal))
	mat_disco.set_shader_parameter("velocidade", 1.0 + mal * 4.0)
	luz_portao.light_color = Color(0.55, 0.75, 1.0).lerp(Color(1.0, 0.25, 0.1), mal)
	if t > 60.5 and not _feitos.has("racha"):
		_feitos["racha"] = true
		_som("racha")
	if t > 64.0 and not _feitos.has("flash"):
		_feitos["flash"] = true
		_som("estouro")
		branco.color.a = 0.85
		create_tween().tween_property(branco, "color:a", 0.0, 0.9)
		# as almas agora vazam do portão para fora, vermelhas
		almas_in.set_shader_parameter("modo", 1.0)
		almas_in.set_shader_parameter("cor", Color(1.0, 0.22, 0.12))
	ceu_a.set_shader_parameter("vermelho", _f(64.0, 70.0) * (1.0 - _f(74.0, 79.0) * 0.6))
	ceu_a.set_shader_parameter("brilho", 1.0 - _f(77.0, 80.0) * 0.7)
	# os Selos fogem para longe (escondidos) e o portão afunda
	for i in 3:
		var sai2: float = 73.0 + i * 0.7
		var gema: MeshInstance3D = selos[i][0]
		var l2: OmniLight3D = selos[i][2]
		if t > sai2:
			var u := minf((t - sai2) / 2.2, 1.0)
			var dir: Vector3 = [Vector3(-0.4, 1.0, 0.6), Vector3(-1.0, -0.2, 0.7), Vector3(1.0, -0.1, 0.8)][i]
			var p0: Vector3 = selos[i][3] + Vector3(0, 0, 0.1)
			gema.position = p0 + dir.normalized() * pow(u, 1.7) * 60.0
			l2.position = gema.position
			gema.scale = Vector3.ONE * (1.0 - u * 0.6)
			if not _feitos.has("voa%d" % i):
				_feitos["voa%d" % i] = true
				_som("voa")
				gema.add_child(_rastro(CORES_SELOS[i]))
	portao.position.y = G.y - pow(_f(75.5, 80.6), 1.6) * 22.0


# ======================================================================== PARTE 2: ARINAR À NOITE
func _carregar_vila() -> void:
	# APK incompleto não pode deixar a transição presa na cortina preta.
	if not FileAccess.file_exists("res://aventura/dados/arinar_terreno.bin") or not FileAccess.file_exists("res://aventura/dados/arinar_altura.bin"):
		push_error("Faltam dados de Arinar no APK. Reexporte incluindo *.bin, *.json, *.txt.")
		_terminar()
		return
	if parte_a:
		parte_a.queue_free()
		parte_a = null
	vila = preload("res://aventura/arinar.gd").new()
	if casas_carregando:
		vila.casas_do_voo = ResourceLoader.load_threaded_get(CASAS)
		casas_carregando = false
	vila.cinema = true
	vila.voo_abertura = true
	vila.ruido_tex = ruido_tex
	add_child(vila)
	move_child(cam, -1)
	vila.ciclo.hora = 22.6
	vila.ciclo.set_process(false)
	vila.ciclo.atualizar_agora()
	vila.env.fog_mode = Environment.FOG_MODE_EXPONENTIAL   # a abertura mostra a vila de longe (no jogo é névoa por distância)
	vila.env.fog_density = 0.004
	porta = Vector3(vila.porta_guilda.x, vila.porta_y, vila.porta_guilda.y)
	n2 = vila.porta_normal
	lado2 = Vector2(-n2.y, n2.x)
	_montar_cesto()
	cam.make_current()
	vila_pronta = t
	_quadro_b()


func _ponto(frente: float, lado: float, alto: float) -> Vector3:
	var p := Vector2(porta.x, porta.z) + n2 * frente + lado2 * lado
	return Vector3(p.x, porta.y + alto, p.y)


func _montar_cesto() -> void:
	cesto = Node3D.new()
	var pos := _ponto(0.75, 0.35, 0.0)
	cesto.position = Vector3(pos.x, vila.altura(pos.x, pos.z) if absf(vila.altura(pos.x, pos.z) - porta.y) < 0.6 else porta.y, pos.z)
	cesto.rotation.y = atan2(n2.x, n2.y) + 0.35
	vila.add_child(cesto)
	# cesto de vime
	var palha := StandardMaterial3D.new()
	palha.albedo_color = Color(0.62, 0.45, 0.24)
	palha.albedo_texture = ruido_tex
	palha.uv1_scale = Vector3(6, 3, 1)
	palha.roughness = 0.95
	var corpo := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.34
	cm.bottom_radius = 0.26
	cm.height = 0.24
	cm.radial_segments = 20
	corpo.mesh = cm
	corpo.material_override = palha
	corpo.position.y = 0.12
	corpo.scale = Vector3(1.35, 1, 0.85)
	cesto.add_child(corpo)
	var borda := MeshInstance3D.new()
	var bm := TorusMesh.new()
	bm.inner_radius = 0.31
	bm.outer_radius = 0.37
	borda.mesh = bm
	borda.material_override = palha
	borda.position.y = 0.24
	borda.scale = Vector3(1.35, 1, 0.85)
	cesto.add_child(borda)
	var alca := MeshInstance3D.new()
	var am := TorusMesh.new()
	am.inner_radius = 0.3
	am.outer_radius = 0.34
	alca.mesh = am
	alca.material_override = palha
	alca.rotation_degrees.x = 90.0
	alca.position.y = 0.24
	alca.scale = Vector3(1.3, 1, 1)
	cesto.add_child(alca)
	# manta e o bebê enrolado
	var manta := MeshInstance3D.new()
	var mm := SphereMesh.new()
	mm.radius = 0.3
	mm.height = 0.22
	manta.mesh = mm
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color(0.82, 0.78, 0.68)
	mt.roughness = 1.0
	manta.material_override = mt
	manta.position.y = 0.25
	manta.scale = Vector3(1.3, 1, 0.8)
	cesto.add_child(manta)
	var bebe := MeshInstance3D.new()
	var be := CapsuleMesh.new()
	be.radius = 0.09
	be.height = 0.36
	bebe.mesh = be
	mat_bebe = StandardMaterial3D.new()
	mat_bebe.albedo_color = Color(0.55, 0.62, 0.78)
	mat_bebe.roughness = 1.0
	mat_bebe.emission_enabled = true
	mat_bebe.emission = Color(0.55, 0.8, 1.0)
	mat_bebe.emission_energy_multiplier = 0.0
	bebe.material_override = mat_bebe
	bebe.rotation_degrees.z = 90.0
	bebe.position = Vector3(0.02, 0.33, 0)
	cesto.add_child(bebe)
	var rosto := MeshInstance3D.new()
	var rm := SphereMesh.new()
	rm.radius = 0.065
	rm.height = 0.13
	rosto.mesh = rm
	var pele := StandardMaterial3D.new()
	pele.albedo_color = Color(0.93, 0.74, 0.62)
	rosto.material_override = pele
	rosto.position = Vector3(0.2, 0.36, 0)
	cesto.add_child(rosto)
	# a luzinha da alma (a mesma cor do portão)
	luz_bebe = OmniLight3D.new()
	luz_bebe.light_color = Color(0.55, 0.78, 1.0)
	luz_bebe.omni_range = 2.5
	luz_bebe.light_energy = 0.0
	luz_bebe.position.y = 0.55
	cesto.add_child(luz_bebe)
	# lampião no chão ao lado
	var lamp := Node3D.new()
	var lp := _ponto(0.9, -0.45, 0.0)
	lamp.position = Vector3(lp.x, cesto.position.y, lp.z)
	vila.add_child(lamp)
	var caixa := MeshInstance3D.new()
	var cx := BoxMesh.new()
	cx.size = Vector3(0.16, 0.24, 0.16)
	caixa.mesh = cx
	var vidro := StandardMaterial3D.new()
	vidro.albedo_color = Color(1.0, 0.75, 0.4)
	vidro.emission_enabled = true
	vidro.emission = Color(1.0, 0.65, 0.3)
	vidro.emission_energy_multiplier = 2.5
	caixa.material_override = vidro
	caixa.position.y = 0.14
	lamp.add_child(caixa)
	var tampa := MeshInstance3D.new()
	var tp := PrismMesh.new()
	tp.size = Vector3(0.22, 0.1, 0.22)
	tampa.mesh = tp
	var ferro := StandardMaterial3D.new()
	ferro.albedo_color = Color(0.12, 0.11, 0.1)
	tampa.material_override = ferro
	tampa.position.y = 0.31
	lamp.add_child(tampa)
	var ll := OmniLight3D.new()
	ll.light_color = Color(1.0, 0.68, 0.36)
	ll.omni_range = 3.5
	ll.light_energy = 1.4
	ll.shadow_enabled = true
	ll.position.y = 0.2
	lamp.add_child(ll)
	# luz de dentro da guilda (alguém abre a porta)
	luz_porta = OmniLight3D.new()
	var dp := _ponto(-0.4, 0.0, 1.3)
	luz_porta.position = dp
	luz_porta.light_color = Color(1.0, 0.7, 0.4)
	luz_porta.omni_range = 6.0
	luz_porta.light_energy = 0.0
	vila.add_child(luz_porta)


# câmera da parte 2: [tempo, frente, lado, altura] em volta da porta, e para onde olha
const CAM_B := [
	[80.6, Vector3(135, -60, 62), Vector3(10, 0, 4)],
	[90.0, Vector3(62, -20, 27), Vector3(3, 0, 3)],
	[97.0, Vector3(13, 3.5, 5.0), Vector3(0.5, 0.3, 1.2)],
	[103.0, Vector3(3.1, 0.25, 1.75), Vector3(0.7, 0.3, 0.3)],
	[110.0, Vector3(2.4, 0.3, 1.4), Vector3(0.75, 0.3, 0.3)],
]


func _quadro_b() -> void:
	var a := _catmull(CAM_B, t, 1)
	var b := _catmull(CAM_B, t, 2)
	var p := _ponto(a.x, a.y, a.z)
	var alvo := _ponto(b.x, b.y, b.z)
	cam.look_at_from_position(p, alvo, Vector3.UP)
	luz_porta.light_energy = _f(100.5, 102.0) * 2.4
	var pulso := 0.5 + 0.5 * sin(t * 2.2)
	var alma := _f(96.0, 99.0) * (0.35 + 0.3 * pulso) + _f(102.5, 103.5) * (1.0 - _f(106.0, 107.0)) * 1.4
	luz_bebe.light_energy = alma * 1.6
	mat_bebe.emission_energy_multiplier = alma * 0.8
	if t > 102.6 and not _feitos.has("alma"):
		_feitos["alma"] = true
		_som("selo")


# ======================================================================== INTERFACE
func _montar_ui() -> void:
	ui = CanvasLayer.new()
	ui.layer = 20
	add_child(ui)
	for cima in [true, false]:
		var barra := ColorRect.new()
		barra.color = Color.BLACK
		barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if cima:
			barra.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		else:
			barra.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		barra.anchor_top = 0.0 if cima else 0.9
		barra.anchor_bottom = 0.1 if cima else 1.0
		barra.offset_top = 0
		barra.offset_bottom = 0
		ui.add_child(barra)
	legenda = Label.new()
	legenda.add_theme_font_override("font", fonte_fina)
	legenda.add_theme_font_size_override("font_size", 27)
	legenda.add_theme_color_override("font_color", Color(0.96, 0.92, 0.84))
	legenda.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	legenda.add_theme_constant_override("outline_size", 8)
	legenda.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	legenda.add_theme_constant_override("shadow_offset_y", 2)
	legenda.add_theme_constant_override("line_spacing", 4)
	legenda.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	legenda.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	legenda.set_anchors_preset(Control.PRESET_FULL_RECT)
	legenda.anchor_top = 0.62
	legenda.anchor_bottom = 0.87
	legenda.modulate.a = 0.0
	legenda.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(legenda)
	letreiro = _texto_grande(64, Color(1.0, 0.88, 0.62), 0.38, 0.55)
	letreiro.text = "A R I N A R"
	titulo = _texto_grande(112, Color(1.0, 0.86, 0.55), 0.3, 0.56)
	titulo.text = "SOULGATE"
	titulo.add_theme_color_override("font_shadow_color", Color(1.0, 0.55, 0.2, 0.55))
	titulo.add_theme_constant_override("shadow_outline_size", 28)
	titulo.add_theme_constant_override("shadow_offset_y", 0)
	subtitulo = _texto_grande(26, Color(0.9, 0.86, 0.8), 0.57, 0.65)
	subtitulo.add_theme_font_override("font", fonte_fina)
	subtitulo.text = "Prólogo  ·  O Dia do Juramento"
	toque = _texto_grande(22, Color(1, 1, 1, 0.85), 0.76, 0.84)
	toque.add_theme_font_override("font", fonte_fina)
	toque.text = "toque para começar"
	branco = ColorRect.new()
	branco.color = Color(1, 1, 1, 0)
	branco.set_anchors_preset(Control.PRESET_FULL_RECT)
	branco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(branco)
	preto = ColorRect.new()
	preto.color = Color(0, 0, 0, 1)
	preto.set_anchors_preset(Control.PRESET_FULL_RECT)
	preto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(preto)
	pular = Button.new()
	pular.text = "Pular  ›"
	pular.add_theme_font_override("font", fonte_fina)
	pular.add_theme_font_size_override("font_size", 20)
	pular.flat = true
	pular.add_theme_color_override("font_color", Color(1, 1, 1, 0.55))
	pular.add_theme_color_override("font_hover_color", Color(1, 0.9, 0.6, 0.9))
	pular.add_theme_color_override("font_pressed_color", Color(1, 0.9, 0.6, 1))
	pular.focus_mode = Control.FOCUS_NONE
	pular.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	pular.offset_left = -170
	pular.offset_right = -16
	pular.offset_top = 8
	pular.offset_bottom = 60
	pular.pressed.connect(_terminar)
	ui.add_child(pular)
	# o título fica por cima do escuro
	for l in [titulo, subtitulo, toque]:
		ui.move_child(l, -1)


func _texto_grande(tam: int, cor: Color, topo: float, fim: float) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", fonte)
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", cor)
	l.add_theme_color_override("font_outline_color", Color(0.06, 0.03, 0.02, 0.9))
	l.add_theme_constant_override("outline_size", maxi(6, tam / 9))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.anchor_top = topo
	l.anchor_bottom = fim
	l.modulate.a = 0.0
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(l)
	return l


func _montar_sons() -> void:
	# se o som ainda não foi importado no celular, a abertura segue sem ele (não pode travar)
	musica = AudioStreamPlayer.new()
	if ResourceLoader.exists("res://aventura/sons/musica_abertura.ogg"):
		musica.stream = load("res://aventura/sons/musica_abertura.ogg")
	musica.volume_db = -2.0
	musica.bus = "Musica"
	add_child(musica)
	for nome in ["selo", "racha", "estouro", "voa", "titulo"]:
		var cam_som := "res://aventura/sons/abertura_%s.wav" % nome
		if not ResourceLoader.exists(cam_som):
			continue
		var p := AudioStreamPlayer.new()
		p.stream = load(cam_som)
		p.volume_db = -4.0
		add_child(p)
		sons[nome] = p


func _som(nome: String) -> void:
	if sons.has(nome) and _passo == 0.0:
		sons[nome].play()


func _legendas() -> void:
	var achou := -1
	for i in FALAS.size():
		if t >= float(FALAS[i][0]) - 0.1 and t < float(FALAS[i][1]):
			achou = i
	if achou >= 0:
		if achou != _fala_i:
			_fala_i = achou
			legenda.text = FALAS[achou][2]
		var f: Array = FALAS[achou]
		legenda.modulate.a = smoothstep(float(f[0]), float(f[0]) + 0.6, t) * (1.0 - smoothstep(float(f[1]) - 0.6, float(f[1]), t))
	else:
		legenda.modulate.a = 0.0


# ======================================================================== RELÓGIO
func _process(delta: float) -> void:
	if _acabando:
		return
	if _passo > 0.0:
		t += _passo
	else:
		t = _salto + (Time.get_ticks_msec() - _t0) / 1000.0
	# Lê o modelo durante a narração sem desenhar duas cenas ao mesmo tempo.
	if t >= 50.0 and t < T_VILA and not casas_carregando and vila == null:
		casas_carregando = ResourceLoader.load_threaded_request(CASAS) == OK
	# escuro no começo, entre as partes e no fim
	var esc := 1.0 - _f(_salto, _salto + 1.5)
	if t > 79.6 and t < T_VILA + 0.5:
		esc = maxf(esc, _f(79.6, 80.5))
	if t >= T_VILA and vila == null:
		preto.color.a = 1.0
		_carregar_vila()
		return
	if vila != null:
		var desde := maxf(vila_pronta, T_VILA) + 0.4
		esc = maxf(1.0 - smoothstep(desde, desde + 1.6, t), _f(106.2, 107.4))
	preto.color.a = esc
	if parte_a != null:
		_quadro_a()
	elif vila != null:
		_quadro_b()
	_legendas()
	letreiro.modulate.a = _f(84.0, 85.5) * (1.0 - _f(87.2, 88.0))
	letreiro.add_theme_constant_override("outline_size", 10)
	titulo.modulate.a = _f(108.0, 110.0)
	var esc_t := 1.0 + 0.12 * (1.0 - _f(108.0, 113.0))
	titulo.pivot_offset = titulo.size * 0.5
	titulo.scale = Vector2(esc_t, esc_t)
	subtitulo.modulate.a = _f(111.0, 112.5)
	toque.modulate.a = _f(114.0, 115.0) * (0.45 + 0.55 * absf(sin(t * 1.6)))
	pular.visible = t < 107.0
	if t > 107.8 and not _feitos.has("titulo"):
		_feitos["titulo"] = true
		_som("titulo")
	if t > T_FIM:
		_terminar()
	_tirar_fotos()


func _unhandled_input(ev: InputEvent) -> void:
	if t > 114.0 and (ev is InputEventScreenTouch or ev is InputEventMouseButton or ev is InputEventKey or ev is InputEventJoypadButton) and ev.is_pressed():
		_terminar()


func _tirar_fotos() -> void:
	if _fotos.is_empty() or t < float(_fotos[0]):
		return
	var tf: float = _fotos.pop_front()
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/abertura_%05.1f.png" % [_pasta_fotos, tf])
	print("foto ", tf)
	if _fotos.is_empty():
		get_tree().quit()


func _exit_tree() -> void:
	if casas_carregando:
		_liberar_leitura(get_tree())


# Ao pular durante a leitura, recolhe o recurso sem bloquear a troca de cena.
static func _liberar_leitura(arvore: SceneTree) -> void:
	while ResourceLoader.load_threaded_get_status(CASAS) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await arvore.process_frame
	ResourceLoader.load_threaded_get(CASAS)


func _terminar() -> void:
	if _acabando:
		return
	_acabando = true
	var conf := ConfigFile.new()
	conf.load(CONFIG)
	conf.set_value("aventura", "abertura_vista", true)
	conf.save(CONFIG)
	var tw := create_tween()
	tw.tween_property(preto, "color:a", 1.0, 0.6)
	tw.parallel().tween_property(musica, "volume_db", -40.0, 0.6)
	tw.tween_callback(func(): get_tree().change_scene_to_file(preload("res://aventura/save.gd").cena_de_jogo()))
