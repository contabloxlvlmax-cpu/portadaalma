extends Node3D
# Soulgate Aventura — SALÃO DO UIVO: arena do chefe Vorhal, o Cavaleiro Uivante.
# Ruína de um coliseu ao entardecer (modelo feito por ferramentas/aventura/salao.py com kits CC0 da Quaternius).
# O herói chega pelo caminho do sul; no portão há uma NÉVOA (como no Dark Souls): dá para entrar,
# mas quando a luta começa ela fecha a saída até alguém cair. Vencendo, a névoa some.
# Saída: voltar pelo caminho (ponta sul) ou pelo menu (aba Opções -> lugares).

const HEROI := preload("res://aventura/heroi.gd")
const CAMERA := preload("res://aventura/camera.gd")
const CHEFE := preload("res://aventura/chefe.gd")

var info: Dictionary
var heroi: CharacterBody3D
var camera: Node3D
var hud: CanvasLayer
var estado: RefCounted
var chefe: CharacterBody3D
var env: Environment
var nevoa: MeshInstance3D
var nevoa_corpo: StaticBody3D
var musica: AudioStreamPlayer
var dados_classes: Dictionary = {}
var classes: Array = []
var classe_i := 0
var piscam: Array = []
var tex_brilho: Texture2D
var saindo := false
var t := 0.0


func _ready() -> void:
	info = JSON.parse_string(FileAccess.get_file_as_string("res://aventura/dados/salao.json"))
	tex_brilho = _textura_brilho()
	for etapa in ["_ambiente", "_arena", "_colisoes", "_tochas", "_nevoa", "_heroi", "_chefe", "_hud", "_sons"]:
		call(etapa)


# ---------------------------------------------------------------- céu do entardecer
func _ambiente() -> void:
	env = Environment.new()
	var ceu_mat := ProceduralSkyMaterial.new()
	ceu_mat.sky_top_color = Color(0.16, 0.13, 0.27)
	ceu_mat.sky_horizon_color = Color(0.95, 0.5, 0.3)
	ceu_mat.sky_curve = 0.12
	ceu_mat.ground_horizon_color = Color(0.55, 0.32, 0.25)
	ceu_mat.ground_bottom_color = Color(0.12, 0.09, 0.1)
	ceu_mat.sun_angle_max = 8.0
	var ceu := Sky.new()
	ceu.sky_material = ceu_mat
	ceu.radiance_size = Sky.RADIANCE_SIZE_32
	env.background_mode = Environment.BG_SKY
	env.sky = ceu
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.55, 0.7)
	env.ambient_light_energy = 0.55
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 5.0
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 1.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.6, 0.38, 0.33)
	env.fog_density = 0.0065
	env.fog_sky_affect = 0.25
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.08
	env.adjustment_contrast = 1.08
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sol := DirectionalLight3D.new()
	sol.light_color = Color(1.0, 0.62, 0.38)
	sol.light_energy = 1.15
	sol.shadow_enabled = true
	sol.shadow_blur = 1.5
	sol.directional_shadow_max_distance = 45.0
	sol.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	add_child(sol)
	# sol baixo, vindo do oeste (sombras longas atravessando a arena)
	sol.look_at_from_position(Vector3.ZERO, Vector3(0.85, -0.32, 0.25), Vector3.UP)


# ---------------------------------------------------------------- o coliseu
func _arena() -> void:
	var cena: Node3D = load("res://aventura/modelos/salao/salao.gltf").instantiate()
	add_child(cena)
	for n in cena.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.name.begins_with("salao_chao"):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# chão de fora: terra com mato seco
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(140, 140)
	mi.mesh = pm
	var m := StandardMaterial3D.new()
	if ResourceLoader.exists("res://aventura/modelos/natureza/tex/Grass.jpg"):
		m.albedo_texture = load("res://aventura/modelos/natureza/tex/Grass.jpg")
		m.uv1_scale = Vector3(40, 40, 1)
	m.albedo_color = Color(0.55, 0.45, 0.32)
	m.roughness = 1.0
	mi.material_override = m
	mi.position.y = -0.03
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _colisoes() -> void:
	var corpo := StaticBody3D.new()
	add_child(corpo)
	var chao := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(140, 1, 140)
	chao.shape = b
	chao.position.y = -0.5
	corpo.add_child(chao)
	for c in info["colisoes"]:
		var f := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = Vector3(float(c[2]), float(c[5]), float(c[3]))
		f.shape = bx
		f.position = Vector3(float(c[0]), float(c[5]) * 0.5, float(c[1]))
		f.rotation.y = deg_to_rad(float(c[4]))
		corpo.add_child(f)
	for c in info["cilindros"]:
		var f := CollisionShape3D.new()
		var cs := CylinderShape3D.new()
		cs.radius = float(c[2])
		cs.height = float(c[3])
		f.shape = cs
		f.position = Vector3(float(c[0]), float(c[3]) * 0.5, float(c[1]))
		corpo.add_child(f)
	# cerca invisível em volta do caminho de fora (o herói não se perde no escuro)
	var r: float = info["raio"]
	for lado in [-1.0, 1.0]:
		var f := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = Vector3(1.0, 6.0, 18.0)
		f.shape = bx
		f.position = Vector3(lado * 4.2, 3.0, r + 8.5)
		corpo.add_child(f)
	var fundo := CollisionShape3D.new()
	var bf := BoxShape3D.new()
	bf.size = Vector3(10.0, 6.0, 1.0)
	fundo.shape = bf
	fundo.position = Vector3(0, 3.0, r + 17.0)
	corpo.add_child(fundo)


func _tochas() -> void:
	for p in info["tochas"]:
		var pos := Vector3(float(p[0]), float(p[1]), float(p[2]))
		var luz := OmniLight3D.new()
		luz.light_color = Color(1.0, 0.55, 0.22)
		luz.light_energy = 1.6
		luz.omni_range = 7.0
		luz.omni_attenuation = 1.4
		luz.position = pos + (Vector3(-pos.x, 0, -pos.z).normalized() * 0.4)
		add_child(luz)
		piscam.append([luz, luz.light_energy, 9.0, randf() * 10.0, 0.18])
		var g := Sprite3D.new()
		g.texture = tex_brilho
		g.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		g.shaded = false
		g.pixel_size = 0.022
		g.modulate = Color(1.0, 0.62, 0.3, 0.8)
		g.position = pos + Vector3.UP * 0.05
		add_child(g)
		piscam.append([g, g.pixel_size, 7.0, randf() * 10.0, 0.1])
		_labareda(pos, 0.3, 14)


func _labareda(pos: Vector3, tam: float, n: int) -> CPUParticles3D:
	var f := CPUParticles3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(tam, tam * 1.4)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = tex_brilho
	m.vertex_color_use_as_albedo = true
	qm.material = m
	f.mesh = qm
	f.amount = n
	f.lifetime = 0.6
	f.position = pos
	f.direction = Vector3.UP
	f.spread = 12.0
	f.gravity = Vector3(0, 1.4, 0)
	f.initial_velocity_min = 0.3
	f.initial_velocity_max = 0.6
	f.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	f.emission_sphere_radius = tam * 0.25
	var curva := Curve.new()
	curva.add_point(Vector2(0, 1.0))
	curva.add_point(Vector2(1, 0.2))
	f.scale_amount_curve = curva
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.85, 0.45, 1.0))
	grad.add_point(0.45, Color(1.0, 0.45, 0.1, 0.8))
	grad.set_color(grad.get_point_count() - 1, Color(0.6, 0.1, 0.02, 0.0))
	f.color_ramp = grad
	f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(f)
	return f


# ---------------------------------------------------------------- névoa do portão
func _nevoa() -> void:
	var p: Array = info["portao"]
	nevoa = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(float(p[2]) + 0.6, 3.3)
	nevoa.mesh = q
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
uniform float forca = 1.0;
float ruido(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	float a = fract(sin(dot(i, vec2(127.1, 311.7))) * 43758.5453);
	float b = fract(sin(dot(i + vec2(1.0, 0.0), vec2(127.1, 311.7))) * 43758.5453);
	float c = fract(sin(dot(i + vec2(0.0, 1.0), vec2(127.1, 311.7))) * 43758.5453);
	float d = fract(sin(dot(i + vec2(1.0, 1.0), vec2(127.1, 311.7))) * 43758.5453);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}
void fragment() {
	vec2 uv = UV * vec2(3.0, 2.2);
	float n = ruido(uv + vec2(TIME * 0.25, -TIME * 0.4)) * 0.55 + ruido(uv * 2.3 - vec2(TIME * 0.5, TIME * 0.2)) * 0.45;
	float borda = smoothstep(0.0, 0.12, UV.x) * smoothstep(1.0, 0.88, UV.x) * smoothstep(0.0, 0.1, UV.y) * smoothstep(1.0, 0.75, UV.y);
	ALBEDO = vec3(0.72, 0.74, 0.8);
	ALPHA = clamp((0.12 + n * 0.5) * borda * forca, 0.0, 0.6);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	nevoa.material_override = mat
	nevoa.position = Vector3(float(p[0]), 1.62, float(p[1]))
	nevoa.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(nevoa)
	nevoa_corpo = StaticBody3D.new()
	var f := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(float(p[2]) + 0.8, 6.0, 0.6)
	f.shape = bx
	nevoa_corpo.add_child(f)
	nevoa_corpo.position = Vector3(float(p[0]), 3.0, float(p[1]))
	nevoa_corpo.collision_layer = 0          # aberta até a luta começar
	add_child(nevoa_corpo)


func _fechar_nevoa(fechar: bool) -> void:
	nevoa_corpo.collision_layer = 1 if fechar else 0
	var mat := nevoa.material_override as ShaderMaterial
	mat.set_shader_parameter("forca", 1.6 if fechar else 1.0)


# ---------------------------------------------------------------- herói, chefe, tela
func _heroi() -> void:
	dados_classes = JSON.parse_string(FileAccess.get_file_as_string("res://data/classes.json"))["classes"]
	classes = dados_classes.keys()
	estado = preload("res://aventura/estado.gd").new()
	estado.carregar()
	classe_i = maxi(0, classes.find(estado.classe_id))
	heroi = HEROI.new()
	var h: Array = info["heroi"]
	heroi.position = Vector3(float(h[0]), 0.08, float(h[1]))
	add_child(heroi)
	heroi.ponto_inicio = heroi.position
	heroi.chao_pedra = func(_pos: Vector3) -> bool: return true
	heroi.rumo = PI
	heroi.visual.rotation.y = PI
	var c: Dictionary = dados_classes[classes[classe_i]]
	heroi.trocar_modelo(str(c.get("modelo_heroi", c.get("modelo", "res://modelos/guardiao.glb"))), "res://aventura/modelos/anim/%s.glb" % classes[classe_i])
	heroi.armar(estado == null or estado.tem_kit())
	camera = CAMERA.new()
	camera.alvo = heroi
	add_child(camera)
	camera.atras_do_heroi()


func _chefe() -> void:
	chefe = CHEFE.new()
	var p: Array = info["chefe"]
	chefe.position = Vector3(float(p[0]), 0.05, float(p[1]))
	chefe.rumo = 0.0            # olhando para o portão
	add_child(chefe)
	chefe.comecou.connect(_luta_comecou)
	chefe.morreu.connect(_chefe_morreu)
	# 14/12: pela lore, o Vorhal saiu de Arinar (volta no Ato 2, nas Terras do Sono). O Salão fica vazio,
	# a não ser nos testes da luta (env CHEFE_SALAO) ou depois do prólogo, quando o Ato 2 existir (marco "ato2").
	var liberado: bool = OS.has_environment("CHEFE_SALAO") or OS.has_environment("DEBUG_CHEFE") \
		or (estado != null and bool(estado.marcos.get("ato2", false)))
	if not liberado:
		chefe.visible = false
		chefe.process_mode = Node.PROCESS_MODE_DISABLED
		chefe.collision_layer = 0
		chefe.collision_mask = 0
		chefe.remove_from_group("inimigos")


func _hud() -> void:
	hud = preload("res://aventura/hud.gd").new()
	hud.lugar_id = "salao"
	hud.estado = estado
	hud.destinos = [["Vila de Arinar", "res://aventura/arinar.tscn", "icone_mapa"],
		["Pista de testes", "res://aventura/prototipo.tscn", "icone_pista"]]
	add_child(hud)
	hud.montar(heroi, camera, null, "Salão do Uivo")
	heroi.morreu.connect(_heroi_morreu)


func _sons() -> void:
	musica = AudioStreamPlayer.new()
	musica.volume_db = -6.0
	musica.bus = "Musica"
	if ResourceLoader.exists("res://aventura/sons/musica_chefe.ogg"):
		var o: AudioStreamOggVorbis = load("res://aventura/sons/musica_chefe.ogg")
		o.loop = true
		musica.stream = o
	elif ResourceLoader.exists("res://aventura/sons/musica_chefe.wav"):
		var w: AudioStreamWAV = load("res://aventura/sons/musica_chefe.wav")
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = int(w.get_length() * w.mix_rate)
		musica.stream = w
	add_child(musica)
	# som ambiente (13/12/2026): vento escuro e gotas pingando no salão de pedra (ambiente.gd)
	var amb: Node = preload("res://aventura/ambiente.gd").new()
	amb.add_to_group("ambiente_cena")
	add_child(amb)
	amb.camada("salao", -12.0, 1.0)


func _luta_comecou() -> void:
	if OS.has_environment("DEBUG_CHEFE"):
		print("DBG luta comecou ", Time.get_ticks_msec())
	_fechar_nevoa(true)
	_entrada_do_chefe()
	if musica.stream:
		musica.volume_db = -30.0
		musica.play()
		create_tween().tween_property(musica, "volume_db", -6.0, 1.5)


func _entrada_do_chefe() -> void:
	# câmera de cinema: de baixo, chegando perto enquanto ele levanta e uiva; depois volta para o herói
	var antiga := get_viewport().get_camera_3d()
	var cine := Camera3D.new()
	cine.fov = 50.0
	add_child(cine)
	var frente := Vector3(sin(chefe.rumo), 0.0, cos(chefe.rumo))
	var lado := Vector3(frente.z, 0.0, -frente.x)
	var foco := chefe.global_position + Vector3.UP * 2.0
	var de := chefe.global_position + frente * 6.5 + lado * 2.2 + Vector3.UP * 0.6
	var para := chefe.global_position + frente * 3.6 + lado * 1.0 + Vector3.UP * 1.0
	cine.look_at_from_position(de, foco)
	cine.make_current()
	heroi.set_physics_process(false)
	var tw := create_tween()
	tw.tween_method(func(k: float):
		cine.look_at_from_position(de.lerp(para, k), foco + Vector3.UP * 0.4 * k), 0.0, 1.0, 3.0).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func():
		heroi.set_physics_process(true)
		if is_instance_valid(antiga):
			antiga.make_current()
		cine.queue_free())
	get_tree().create_timer(1.2).timeout.connect(func():
		hud.letreiro_grande("VORHAL, O CAVALEIRO UIVANTE", Color(0.95, 0.78, 0.5)))


func _chefe_morreu(c: Node3D) -> void:
	# Dá tempo para a queda de Vorhal e o letreiro de vitória.
	var cristal := preload("res://aventura/cristal_corrupcao.gd").new()
	cristal.soltar(c, heroi, hud, 3.8)
	_ultimas_palavras()
	var tw := create_tween()
	tw.tween_interval(1.0)
	tw.tween_property(musica, "volume_db", -40.0, 4.0)
	tw.tween_callback(musica.stop)
	# a névoa se desfaz
	var mat := nevoa.material_override as ShaderMaterial
	var tw2 := create_tween()
	tw2.tween_interval(1.2)
	tw2.tween_method(func(v: float): mat.set_shader_parameter("forca", v), 1.6, 0.0, 2.5)
	tw2.tween_callback(func():
		nevoa.visible = false
		nevoa_corpo.collision_layer = 0)


# missão "O Uivo do Salão": conta o chefe e mostra as últimas palavras do Vorhal
func _ultimas_palavras() -> void:
	if estado == null or estado.precisa_quadro():
		return
	var p: Dictionary = estado.passo_atual()
	var vale: bool = str(p.get("tipo", "")) == "caca" and str(p.get("alvo_tipo", "")) == "chefe"
	var fala: Array = p.get("fala_fim", [])
	hud.abateu("chefe")
	if vale and not fala.is_empty():
		await get_tree().create_timer(3.0).timeout
		await hud.conversa(fala)
		hud.faixa_grande("Volte para Arinar", "Conte tudo à Anciã Mirtes, na Guilda", "missao")


func _heroi_morreu() -> void:
	# o hud mostra "VOCÊ MORREU" e faz o herói e o chefe voltarem; aqui a névoa abre e a música para
	var tw := create_tween()
	tw.tween_property(musica, "volume_db", -40.0, 2.5)
	tw.tween_callback(musica.stop)
	tw.tween_interval(1.0)
	tw.tween_callback(func(): _fechar_nevoa(false))


func _process(delta: float) -> void:
	t += delta
	for p in piscam:
		var n := sin(t * p[2] + p[3]) * 0.6 + sin(t * p[2] * 2.3 + p[3] * 1.7) * 0.4
		if p[0] is Light3D:
			p[0].light_energy = p[1] * (1.0 + n * p[4])
		else:
			p[0].pixel_size = p[1] * (1.0 + n * p[4])
	# voltar pelo caminho
	if not saindo and heroi and heroi.global_position.z > float(info["raio"]) + 15.2:
		saindo = true
		hud.ir_para("res://aventura/arinar.tscn")


func _textura_brilho() -> Texture2D:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var d := Vector2(x - 31.5, y - 31.5).length() / 32.0
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a))
	return ImageTexture.create_from_image(img)
