extends Node3D
# Soulgate Aventura — GUILDA DOS AVENTUREIROS por dentro (estilo novo, kits CC0 da Quaternius).
# O prédio vem pronto de aventura/modelos/guilda/guilda.gltf (feito por ferramentas/aventura/guilda.py);
# aqui entram as luzes (lustres, lareira, velas), o fogo, os raios de sol pelas janelas, a poeira no ar,
# os moradores da guilda antiga, o herói, a câmera e a tela.
# A parede que fica entre a câmera e o herói some (cada parede é um nó: parede_n, parede_s, parede_l, parede_o).
# Saída: andar até a porta (meio da parede sul) volta para a Vila de Arinar, na frente da guilda.

const HEROI := preload("res://aventura/heroi.gd")
const CAMERA := preload("res://aventura/camera.gd")
const SOL_DIR := Vector3(0.55, -0.72, -0.5)     # o sol entra pelo sudoeste

var info: Dictionary
var heroi: CharacterBody3D
var camera: Node3D
var hud: CanvasLayer
var estado: RefCounted
var corpo_estatico: StaticBody3D
var corpo_paredes: StaticBody3D
var env: Environment
var paredes := {}            # "n"/"s"/"l"/"o" -> nó do glTF
var sala: Array               # x0, z0, x1, z1, teto
var piscam: Array = []        # [luz ou sprite, energia/escala base, velocidade, fase]
var dados_classes: Dictionary = {}
var classes: Array = []
var classe_i := 0
var pontos_moradores: Array = []
var saindo := false
var t := 0.0
var tex_brilho: Texture2D
var guia: Node3D
var mirtes: Node3D                  # a Anciã Mirtes (fala com o herói, dá o kit e as missões)
var _anim_mirtes: AnimationPlayer
var missoes: Node
var _em_conversa := false
var conversas := preload("res://aventura/conversas.gd").new()
var moradores := {}
var hora_entrada := 8.0
const MIRTES_POS := Vector2(11.75, 4.9)     # ao lado do Quadro de Missões (o quadro fica livre para ler)
const QUADRO_POS := Vector2(13.5, 3.95)     # na frente do quadro
const Quarto := preload("res://aventura/quarto.gd")
const CAMA_POS := Quarto.CAMA
const AO_LADO := Quarto.SUBIDA + Vector3(8.59, 3.09, 5.48)


func _ready() -> void:
	if Engine.has_meta("hora_entrada_guilda"):
		hora_entrada = Engine.get_meta("hora_entrada_guilda")
		Engine.remove_meta("hora_entrada_guilda")
	info = JSON.parse_string(FileAccess.get_file_as_string("res://aventura/dados/guilda.json"))
	sala = info["sala"]
	tex_brilho = _textura_brilho()
	_ambiente()
	corpo_estatico = StaticBody3D.new()
	add_child(corpo_estatico)
	corpo_paredes = StaticBody3D.new()
	corpo_paredes.collision_layer = 4      # o herói bate, a câmera não (a parede da frente some)
	corpo_paredes.collision_mask = 0
	add_child(corpo_paredes)
	var t0 := Time.get_ticks_msec()
	for etapa in ["_sala", "_luzes", "_chamas", "_fogo", "_janelas", "_poeira", "_moradores", "_heroi", "_hud", "_guia", "_missoes", "_som_ambiente"]:
		call(etapa)
		if OS.is_debug_build():
			print("guilda: %s %d ms" % [etapa, Time.get_ticks_msec() - t0])
		t0 = Time.get_ticks_msec()


# ---------------------------------------------------------------- luz geral
func _ambiente() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.035, 0.025)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	# luz de fundo um pouco fria (o dia lá fora) contra as luzes quentes das velas e da lareira
	env.ambient_light_color = Color(0.76, 0.8, 0.88)
	env.ambient_light_energy = 0.46
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 1.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.22, 0.2, 0.2)
	env.fog_density = 0.006
	env.fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.1
	env.adjustment_contrast = 1.06
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	# "sol" fraco vindo das janelas: só para as mesas, os pilares e o herói terem sombra no chão
	# (paredes e teto não fazem sombra, senão ele não entraria)
	var sol := DirectionalLight3D.new()
	sol.light_color = Color(1.0, 0.95, 0.86)
	sol.light_energy = 0.55
	sol.shadow_enabled = true
	sol.shadow_blur = 2.0
	sol.directional_shadow_max_distance = 26.0
	sol.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	add_child(sol)
	sol.look_at_from_position(Vector3.ZERO, SOL_DIR, Vector3.UP)


# ---------------------------------------------------------------- o prédio
func _sala() -> void:
	var cena: Node3D = load("res://aventura/modelos/guilda/guilda.gltf").instantiate()
	add_child(cena)
	Quarto.new().montar(cena.find_child("mezanino", true, false), info)
	var feitos := {}
	for n in cena.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var nome := str(mi.name)
		var chave_extra := "_chao" if nome == "chao" else ""
		if nome.begins_with("parede_"):
			paredes[nome.substr(7, 1)] = mi
		if nome.begins_with("parede_") or nome == "teto" or nome == "chao" or nome == "tapetes":
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s) as StandardMaterial3D
			if mat == null:
				continue
			var mn := mat.resource_name + chave_extra
			if not feitos.has(mn):
				var m2 := mat.duplicate() as StandardMaterial3D
				m2.roughness = 0.88
				m2.metallic = 0.0
				m2.metallic_specular = 0.3
				if mn.begins_with("MI_WindowGlass"):
					# janela de dia: vidro claro que brilha (a luz de fora)
					m2.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
					m2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
					m2.albedo_color = Color(1.0, 0.93, 0.78)
					m2.albedo_texture = null
				elif mn.begins_with("Guilda_Brasa") or mn.begins_with("Guilda_Runa"):
					m2.emission_energy_multiplier = 3.0 if mn.begins_with("Guilda_Brasa") else 2.2
				elif mn.begins_with("Guilda_Tapete") or mn.begins_with("Guilda_Papel"):
					m2.roughness = 1.0
					m2.metallic_specular = 0.1
				elif mn.begins_with("MI_Trim_Metal") or mn.begins_with("Guilda_Ferro") or mn.begins_with("MI_MetalOrnaments"):
					m2.metallic = 0.5
					m2.roughness = 0.5
				if chave_extra == "_chao":
					m2.albedo_color = Color(0.86, 0.84, 0.86)     # assoalho menos avermelhado
				feitos[mn] = m2
			mi.set_surface_override_material(s, feitos[mn])
	# colisões: caixas (giro em y e, na rampa da escada, em x) e cilindros (palco)
	for c in info["colisoes"]:
		var f := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(c[3], c[4], c[5])
		f.shape = b
		f.position = Vector3(c[0], c[1], c[2])
		f.rotation = Vector3(deg_to_rad(float(c[7])), deg_to_rad(float(c[6])), 0.0)
		(corpo_paredes if c.size() > 8 and int(c[8]) == 1 else corpo_estatico).add_child(f)
	for c in info["cilindros"]:
		var f := CollisionShape3D.new()
		var cs := CylinderShape3D.new()
		cs.radius = c[3]
		cs.height = c[4]
		f.shape = cs
		f.position = Vector3(c[0], c[1], c[2])
		corpo_estatico.add_child(f)


# ---------------------------------------------------------------- lustres, lareira, velas
func _luzes() -> void:
	for p in info["luzes"]:
		var l := OmniLight3D.new()
		l.position = Vector3(p[0], p[1], p[2])
		l.light_color = Color.html(str(p[3]))
		l.light_energy = float(p[4]) * 1.6
		l.omni_range = float(p[5])
		l.omni_attenuation = 1.15
		l.shadow_enabled = false
		add_child(l)
		var tipo := str(p[6])
		var forte := 0.16 if tipo == "fogo" else (0.06 if tipo == "palco" else 0.08)
		piscam.append([l, l.light_energy, 9.0 if tipo == "fogo" else 5.0, randf() * 10.0, forte])


func _chamas() -> void:
	# brilho em volta de cada chama (velas, tochas, lampiões e o anel de velas dos lustres)
	for p in info["chamas"]:
		var g := Sprite3D.new()
		g.texture = tex_brilho
		g.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		g.shaded = false
		g.no_depth_test = false
		g.pixel_size = 0.004 * float(p[3]) * 4.0
		g.modulate = Color(1.0, 0.7, 0.36, 0.85)
		g.position = Vector3(p[0], p[1], p[2])
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# chama presa numa parede (tocha, lampião) some junto com a parede
		var pai: Node = self
		if p.size() > 4 and paredes.has(str(p[4]).substr(7, 1)):
			pai = paredes[str(p[4]).substr(7, 1)]
		pai.add_child(g)
		piscam.append([g, g.pixel_size, 7.0, randf() * 10.0, 0.1])
		if float(p[3]) >= 0.42 and float(p[3]) < 1.0:
			var f := _labareda(Vector3(p[0], p[1] - 0.08, p[2]), 0.12, 10)
			if pai != self:
				f.reparent(pai)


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
	f.lifetime = 0.55
	f.position = pos
	f.direction = Vector3.UP
	f.spread = 12.0
	f.gravity = Vector3(0, 1.2, 0)
	f.initial_velocity_min = 0.2
	f.initial_velocity_max = 0.45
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


func _fogo() -> void:
	# fogo da lareira: labaredas grandes + fagulhas
	for p in info["luzes"]:
		if str(p[6]) != "fogo":
			continue
		var base := Vector3(28.4, 0.2, 13.5)
		for dz in [-0.3, 0.0, 0.3]:
			var f := _labareda(base + Vector3(0, 0, dz), 0.5, 16)
			f.lifetime = 0.8
			f.initial_velocity_max = 0.8
			f.emission_sphere_radius = 0.18
		var fag := _labareda(base + Vector3(0, 0.3, 0), 0.05, 12)
		fag.lifetime = 1.6
		fag.initial_velocity_min = 0.6
		fag.initial_velocity_max = 1.4
		fag.spread = 30.0
		var g := Sprite3D.new()
		g.texture = tex_brilho
		g.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		g.shaded = false
		g.pixel_size = 0.045
		g.modulate = Color(1.0, 0.5, 0.15, 0.7)
		g.position = base + Vector3(-0.2, 0.5, 0)
		add_child(g)
		piscam.append([g, g.pixel_size, 9.0, 1.0, 0.12])


# ---------------------------------------------------------------- raios de sol nas janelas
func _janelas() -> void:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec4 cor : source_color = vec4(1.0, 0.86, 0.6, 1.0);
uniform float forca = 0.16;
void fragment() {
	float ao_longo = UV.y;                       // 0 na janela, 1 no fim do raio
	float lado = 1.0 - abs(UV.x * 2.0 - 1.0);    // some nas beiras
	float a = forca * pow(1.0 - ao_longo, 1.6) * smoothstep(0.0, 0.5, lado) * smoothstep(0.0, 0.08, ao_longo);
	// fica mais fraco quando a câmera olha de frente para o plano (evita a "folha" visível)
	a *= clamp(1.0 - abs(dot(NORMAL, VIEW)) * 0.6, 0.0, 1.0);
	// perto da câmera some (senão vira uma mancha branca quando a câmera passa dentro do raio)
	a *= smoothstep(1.0, 4.0, length(VERTEX));
	ALBEDO = cor.rgb * a;
}"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n_raios := 0
	for j in info["janelas"]:
		if int(j[5]) == 0:
			continue
		n_raios += 1
		var d := SOL_DIR.normalized()
		var s1 := d.cross(Vector3.UP).normalized()
		var s2 := d.cross(s1).normalized()
		var comp := 7.5
		var ini := Vector3(j[0], j[1], j[2])
		var fim := ini + d * comp
		# dois planos cruzados ao longo do raio (UV.x de lado a lado, UV.y da janela até o fim)
		for lado in [s1, s2]:
			var w0: Vector3 = lado * 0.65
			var w1: Vector3 = lado * 0.95
			var pts := [ini - w0, ini + w0, fim + w1, fim - w1]
			var uvs := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
			for k in [0, 1, 2, 0, 2, 3]:
				st.set_uv(uvs[k])
				st.set_normal(lado.cross(d).normalized())
				st.add_vertex(pts[k])
	if n_raios > 0:
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


func _poeira() -> void:
	var f := CPUParticles3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.03, 0.03)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = tex_brilho
	m.albedo_color = Color(1.0, 0.85, 0.6, 0.5)
	qm.material = m
	f.mesh = qm
	f.amount = 90
	f.lifetime = 9.0
	f.preprocess = 9.0
	f.position = Vector3((sala[0] + sala[2]) * 0.5, 2.6, (sala[1] + sala[3]) * 0.5)
	f.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	f.emission_box_extents = Vector3((sala[2] - sala[0]) * 0.5, 2.4, (sala[3] - sala[1]) * 0.5)
	f.direction = Vector3(0.3, 0.2, -0.2)
	f.spread = 180.0
	f.gravity = Vector3.ZERO
	f.initial_velocity_min = 0.03
	f.initial_velocity_max = 0.1
	f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(f)


# ---------------------------------------------------------------- moradores
func _moradores() -> void:
	var fonte := load("res://aventura/interface/fontes/AlegreyaSans-ExtraBold.ttf")
	for d in info["moradores"]:
		var cena: PackedScene = load(str(d["modelo"]))
		if cena == null:
			continue
		var no: Node3D = cena.instantiate()
		add_child(no)
		no.add_to_group("olhavel")
		_cores_vertice(no)
		var x := float(d["x"])
		var z := float(d["z"])
		var olha: Array = d["olha"]
		if str(d["id"]) == "mirtes":
			x = MIRTES_POS.x
			z = MIRTES_POS.y
			olha = [15.5, 12.0]
			mirtes = no
		no.position = Vector3(x, float(d.get("y", 0.0)), z)
		no.rotation.y = atan2(float(olha[0]) - x, float(olha[1]) - z)
		var aps := no.find_children("*", "AnimationPlayer", true, false)
		if aps.size() > 0:
			var ap := aps[0] as AnimationPlayer
			if ap.has_animation("idle"):
				ap.get_animation("idle").loop_mode = Animation.LOOP_LINEAR
				ap.play("idle")
				ap.seek(randf() * ap.get_animation("idle").length, true)
			if no == mirtes:
				_anim_mirtes = ap
				if ap.has_animation("talk"):
					ap.get_animation("talk").loop_mode = Animation.LOOP_LINEAR
		var rotulo := Label3D.new()
		# A família real morreu na guerra. Os dois figurantes são visitantes.
		var titulos := {"rei": "Viajante", "rainha": "Visitante", "dutra": "Dutra"}
		rotulo.text = titulos.get(d["id"], d["nome"])
		if no != mirtes:
			moradores[rotulo.text] = no
		rotulo.font = fonte
		rotulo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		rotulo.pixel_size = 0.004
		rotulo.font_size = 40
		rotulo.outline_size = 10
		rotulo.modulate = Color(1.0, 0.93, 0.6)
		rotulo.outline_modulate = Color(0.1, 0.06, 0.02)
		rotulo.position = Vector3(0, 2.3, 0)
		no.add_child(rotulo)
		var f := CollisionShape3D.new()
		var cs := CylinderShape3D.new()
		cs.radius = 0.35
		cs.height = 1.8
		f.shape = cs
		f.position = no.position + Vector3(0, 0.9, 0)
		corpo_estatico.add_child(f)
		pontos_moradores.append([Vector2(x, z), Color(1.0, 0.86, 0.35)])


func _cores_vertice(raiz: Node) -> void:
	# os modelos do jogo antigo pintam com a cor dos vértices (sem isso ficam brancos)
	for n in raiz.find_children("*", "MeshInstance3D", true, false):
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
				m.metallic = 0.0
				mi.set_surface_override_material(s, m)


# ---------------------------------------------------------------- herói, câmera e tela
func _heroi() -> void:
	dados_classes = JSON.parse_string(FileAccess.get_file_as_string("res://data/classes.json"))["classes"]
	classes = dados_classes.keys()
	estado = preload("res://aventura/estado.gd").new()
	estado.carregar()
	classe_i = maxi(0, classes.find(estado.classe_id))
	heroi = HEROI.new()
	var e: Array = info["entrada"]
	heroi.position = Vector3(e[0], 0.05, e[1])
	add_child(heroi)
	heroi.ponto_inicio = heroi.position
	heroi.chao_pedra = func(_pos: Vector3) -> bool: return true
	heroi.chao_madeira = func(_pos: Vector3) -> bool: return true    # assoalho e mezanino
	heroi.rumo = PI
	heroi.visual.rotation.y = PI
	var c: Dictionary = dados_classes[classes[classe_i]]
	heroi.trocar_modelo(str(c.get("modelo_heroi", c.get("modelo", "res://modelos/guardiao.glb"))), "res://aventura/modelos/anim/%s.glb" % classes[classe_i])
	heroi.armar(estado == null or estado.tem_kit())
	camera = CAMERA.new()
	camera.alvo = heroi
	add_child(camera)
	camera.atras_do_heroi()
	# 13/12: a câmera bate também nas paredes (camada 4): antes ela atravessava e ficava do lado de fora (tela preta
	# no mezanino). A distância é suavizada na câmera (encolhe rápido, volta devagar), então não fica pulando.
	camera.braco.collision_mask = 1 | 4
	# A esfera cabe na folga entre o herói e a parede ao girar no canto.
	camera.braco.shape.radius = 0.12
	heroi.collision_mask = 1 | 2 | 4


func _hud() -> void:
	hud = preload("res://aventura/hud.gd").new()
	hud.lugar_id = "guilda"
	hud.estado = estado
	hud.destinos = [["Vila de Arinar", "res://aventura/arinar.tscn", "icone_mapa"]]
	hud.mapa = "res://aventura/texturas/guilda_mapa.jpg"
	hud.mapa_origem = -4.0
	hud.mapa_tam = 40.0
	hud.mapa_raio = 9.0
	hud.mapa_regiao = [2.0, -2.0, 28.0]
	hud.mapa_titulo = "Guilda dos Aventureiros"
	hud.mapa_texto = "A seta mostra onde você está.\nNo fundo ficam o quadro de missões e o balcão; a lareira e a tesouraria à direita; o palco do Mago Orlan à esquerda.\nA saída é a porta no meio da parede de baixo."
	hud.marcas_mapa = [["Quadro de Missões", 13.5, 4.9], ["Bar", 19.5, 9.4], ["Tesouraria", 26.4, 11.4],
		["Lareira", 26.0, 16.6], ["Palco", 8.2, 18.2], ["Mezanino", 7.0, 6.2], ["Saída", 16.0, 23.2]]
	add_child(hud)
	hud.montar(heroi, camera, null, "Guilda dos Aventureiros")
	hud.pontos_minimapa(pontos_moradores)


# ---------------------------------------------------------------- guia da missão (tocar no quadro da missão)
func _missoes() -> void:
	missoes = preload("res://aventura/missoes.gd").new()
	missoes.hud = hud
	missoes.estado = estado
	missoes.heroi = heroi
	missoes.camera = camera
	if mirtes:
		missoes.npcs = {"Anciã Mirtes": mirtes}
	# um ponto no Quadro de Missões para a "?" amarela quando a próxima missão é de lá
	var q := Node3D.new()
	add_child(q)
	q.global_position = Vector3(QUADRO_POS.x, 0.1, QUADRO_POS.y)
	missoes.npcs["quadro"] = q
	add_child(missoes)


# A grade do salão representa só o térreo. Conduz até o pé da escada antes de usá-la.
func _descer_mezanino(pos: Vector3) -> PackedVector3Array:
	var trecho := PackedVector3Array()
	if pos.y < 0.15 or pos.x > 19.1 or pos.z > 11.6 or (pos.x > 5 and pos.y < 2.9):
		return trecho
	var pontos := [pos]
	if pos.y > 5.9 and (pos.x >= 11 or absf(pos.z-6) > 0.9):
		if pos.x < 11.65:
			# Contorna o guarda-corpo antes de entrar na escada.
			pontos.append(Vector3(12,6.3,pos.z))
		if pos.x > 15.2:
			pontos.append(Vector3(14.6,6.3,6.02))
		pontos.append(Vector3(12,6.3,6))
		pontos.append(Vector3(11,6.3,6))
	if pos.x > 5 or pos.z < 7:
		if pos.x > 5:
			pontos.append(Vector3(5,3,6))
		pontos.append(Vector3(4,3,6))
		pontos.append(Vector3(4,3,7))
	pontos.append(Vector3(4.05, 0, 12.35))
	for i in range(1, pontos.size()):
		var inicio: Vector3 = pontos[i-1]
		var fim: Vector3 = pontos[i]
		var n := ceili(inicio.distance_to(fim) / 0.48)
		for j in n:
			trecho.append(inicio.lerp(fim, float(j)/n))
	trecho.append(pontos.back())
	return trecho


func _guia() -> void:
	guia = preload("res://aventura/guia.gd").new()
	guia.heroi = heroi
	guia.acesso_ao_terreo = _descer_mezanino
	guia.raio_de = 1.6
	add_child(guia)
	var cel := 0.5
	var org := Vector2(float(sala[0]) - 1.0, float(sala[1]) - 1.0)
	var nn := Vector2i(int((float(sala[2]) - float(sala[0]) + 2.0) / cel) + 1, int((float(sala[3]) - float(sala[1]) + 2.0) / cel) + 1)
	var custos := PackedByteArray()
	custos.resize(nn.x * nn.y)
	custos.fill(1)
	var folga := 0.4
	for z in nn.y:
		for x in nn.x:
			var p := org + Vector2(x, z) * cel
			var livre := p.x > float(sala[0]) + 0.3 and p.x < float(sala[2]) - 0.3 and p.y > float(sala[1]) + 0.3 and p.y < float(sala[3]) - 0.3
			if livre:
				for c in info["colisoes"]:
					var ymin := float(c[1]) - float(c[4]) * 0.5
					var ymax := float(c[1]) + float(c[4]) * 0.5
					if ymax < 0.35 or ymin > 1.7:
						continue
					var g := deg_to_rad(float(c[6]))
					var d := p - Vector2(float(c[0]), float(c[2]))
					var lx := d.x * cos(g) - d.y * sin(g)
					var lz := d.x * sin(g) + d.y * cos(g)
					if absf(lx) <= float(c[3]) * 0.5 + folga and absf(lz) <= float(c[5]) * 0.5 + folga:
						livre = false
						break
			if livre:
				for c in info["cilindros"]:
					if p.distance_to(Vector2(float(c[0]), float(c[2]))) < float(c[3]) + folga:
						livre = false
						break
			custos[z * nn.x + x] = 1 if livre else 0
	guia.montar(org, nn, cel, custos)
	for v in pontos_moradores:
		guia.bloquear_circulo(v[0], 0.55)
	guia.terminou.connect(func(ok: bool):
		if not saindo:
			hud.mostrar_aviso("Você chegou!" if ok else "O caminho travou: mexa um pouco e toque de novo"))
	hud.ao_tocar_missao = guiar_missao
	hud.destino_missao = _destino_missao
	if _prologo_precisa_acordar():
		_prologo_acordar.call_deferred()
		return
	if Engine.has_meta("guia_continuar"):
		Engine.remove_meta("guia_continuar")
		get_tree().create_timer(0.5).timeout.connect(guiar_missao)


func guiar_missao() -> void:
	if guia == null or saindo:
		return
	if guia.ativo:
		guia.parar()
		hud.mostrar_aviso("Guia parado")
		return
	var alvo := _destino_missao()
	if alvo.is_empty():
		hud.abrir_menu("missao")
	elif guia.ir(alvo.para, alvo.nome, alvo.get("reto")):
		hud.mostrar_aviso(alvo.aviso)
	else:
		hud.mostrar_aviso("Não achei um caminho daqui")


func _destino_missao() -> Dictionary:
	match estado.objetivo():
		"":
			return {}
		"mirtes", "guilda":
			return {"para": Vector3(MIRTES_POS.x + 0.6, 0.0, MIRTES_POS.y + 1.3),
				"ponto": Vector3(MIRTES_POS.x, 0, MIRTES_POS.y),
				"nome": "Anciã Mirtes", "aviso": "Indo até: Anciã Mirtes"}
		"quadro":
			return {"para": Vector3(QUADRO_POS.x, 0, QUADRO_POS.y + 0.4),
				"ponto": Vector3(QUADRO_POS.x, 0, QUADRO_POS.y),
				"nome": "Quadro de Missões", "aviso": "Indo até: Quadro de Missões"}
	var porta: Array = info["porta"]
	var ponto := Vector3(float(porta[0]), 0, float(porta[1]))
	return {"para": ponto + Vector3.FORWARD * 1.4, "reto": ponto + Vector3.BACK * 0.2,
		"ponto": ponto, "nome": "Saída", "aviso": "Indo para a vila"}


# ================================================================ PRÓLOGO
func _prologo_precisa_acordar() -> bool:
	return estado != null and estado.missao == 0 and not bool(estado.marcos.get("acordou", false))


# "ATRASADO DE NOVO": Thalion dormindo na cama acorda com o grito da Dutra, no dia em que faz 15 anos
const DEITADO_OFS := Vector3(0.0, 0.765, -0.025)   # em cima do colchão; deitado de costas, a cabeça vai para o travesseiro
const DEITADO_RUMO := 0.0
func _prologo_acordar() -> void:
	hud.cena_iniciar()
	hud.tela_preta(true)
	# A pose já inclui a altura das costas. A gravidade encostaria a origem no colchão.
	heroi.set_physics_process(false)
	heroi.global_position = CAMA_POS + DEITADO_OFS
	heroi.ponto_inicio = AO_LADO
	heroi.rumo = DEITADO_RUMO
	heroi.visual.rotation.y = heroi.rumo
	heroi.tocar_cena("av_derrubado", 1.0, true)
	# A câmera da abertura acompanha a cama, sem esbarrar na grade.
	var abertura := Camera3D.new()
	add_child(abertura)
	abertura.fov = 52
	abertura.global_position = Quarto.SUBIDA + Vector3(7.52, 5.51, 7.75)
	abertura.look_at(Quarto.SUBIDA + Vector3(10.72, 4.06, 4.74))
	abertura.current = true
	var aproximar := abertura.create_tween()
	aproximar.tween_property(abertura, "position", Quarto.SUBIDA + Vector3(8.47, 5.12, 6.67), 8.5).set_trans(Tween.TRANS_SINE)
	var zzz := Label3D.new()
	zzz.text = "z z Z"
	zzz.font_size = 64
	zzz.outline_size = 12
	zzz.pixel_size = 0.004
	zzz.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	zzz.modulate = Color(0.85, 0.9, 1.0)
	zzz.position = heroi.global_position + Vector3(0.0, 0.75, -0.55)
	add_child(zzz)
	var tz := zzz.create_tween().set_loops()
	tz.tween_property(zzz, "position:y", zzz.position.y + 0.25, 1.2).set_trans(Tween.TRANS_SINE)
	tz.tween_property(zzz, "position:y", zzz.position.y, 1.2).set_trans(Tween.TRANS_SINE)
	await hud.cartao_titulo("Quinze anos depois...", "Guilda dos Aventureiros de Arinar — a manhã do alistamento")
	await hud.tela_preta(false, 1.4)
	await get_tree().create_timer(0.5).timeout
	hud._tocar_som_ui("sino", -8.0)
	await get_tree().create_timer(1.0).timeout
	await hud.dialogo.falar([
		{"q": "Dutra (lá embaixo)", "t": "THALION!!! O sol já está lá no alto!"},
		{"q": "Dutra (lá embaixo)", "t": "Hoje você faz quinze anos, menino... é o dia do alistamento! E você aí, roncando!"},
	])
	tz.kill()
	zzz.queue_free()
	heroi.tocar_cena("av_levantar", 1.0)
	await get_tree().create_timer(0.49).timeout
	# desce da cama: um piscar de tela e ele já está de pé do lado dela
	await hud.tela_preta(true, 0.25)
	abertura.queue_free()
	camera.cam.current = true
	camera.yaw = -0.57
	camera.pitch = -0.32
	camera.foco_extra = Vector3.ZERO
	camera.braco.spring_length = camera.DIST
	heroi.global_position = AO_LADO
	heroi.set_physics_process(true)
	heroi.velocity = Vector3.ZERO
	heroi.anim_cena = ""
	heroi.rumo = -PI * 0.5 + 0.3          # de pé, vira para a câmera
	heroi.visual.rotation.y = heroi.rumo
	await hud.tela_preta(false, 0.35)
	var r: int = await hud.dialogo.falar([
		{"q": "Thalion", "t": "Hã...? Ai, ai... já é de manhã?"},
		{"q": "Thalion", "t": "Espera... quinze anos. Hoje eu posso me alistar na Guilda!"},
		{"q": "Dutra (lá embaixo)", "t": "A Anciã Mirtes já perguntou de você três vezes! Desce logo, antes que ela mude de ideia!"},
		{"q": "Thalion", "t": "...", "op": ["Já tô descendo!", "Só mais cinco minutinhos..."]},
	])
	if r == 1:
		await hud.dialogo.falar([
			{"q": "Dutra (lá embaixo)", "t": "THALION!!!"},
			{"q": "Thalion", "t": "Tá bom, tá bom! Já vou!"},
		])
	hud.cena_terminar()
	estado.marcos["acordou"] = true
	estado.salvar()
	hud.faixa_grande("Atrasado de Novo", "Desça do mezanino e fale com a Anciã Mirtes", "")
	get_tree().create_timer(3.6).timeout.connect(func(): hud.mostrar_aviso("Dica: toque no quadro da missão (canto de cima) e o herói vai sozinho"))


# conversa com a Mirtes: depende de em que parte do prólogo o herói está
func _falar_mirtes() -> void:
	if _em_conversa:
		return
	_em_conversa = true
	guia.parar()
	# os dois se olham; ela "fala" (animação talk)
	var para_ela := mirtes.global_position - heroi.global_position
	heroi.rumo = atan2(para_ela.x, para_ela.z)
	mirtes.rotation.y = atan2(-para_ela.x, -para_ela.z)
	# câmera atrás do ombro do Thalion: a Mirtes aparece de frente
	camera.yaw = heroi.rumo + PI + 0.45
	camera.pitch = -0.2
	if _anim_mirtes and _anim_mirtes.has_animation("talk"):
		_anim_mirtes.play("talk", 0.3)
	var m: Dictionary = estado.missao_atual()
	var id := str(m.get("id", ""))
	if id == "acordar":
		await _mirtes_alistamento()
	elif estado.precisa_quadro() and estado.quem_da() == "quadro":
		await hud.conversa([{"q": "Anciã Mirtes", "t": "O Quadro de Missões fica bem aqui do meu lado. Tem trabalho novo pregado nele."}])
	elif not await missoes.conversar_com("Anciã Mirtes"):
		var fala := conversas.fala("Anciã Mirtes", _hora_local())
		if not m.is_empty():
			fala += " " + estado.texto_objetivo()
		await hud.conversa([{"q": "Anciã Mirtes", "t": fala}])
	if _anim_mirtes and _anim_mirtes.has_animation("idle"):
		_anim_mirtes.play("idle", 0.4)
	mirtes.rotation.y = atan2(15.5 - MIRTES_POS.x, 12.0 - MIRTES_POS.y)
	_em_conversa = false


func _mirtes_alistamento() -> void:
	hud.cena_iniciar()
	var r: int = await hud.dialogo.falar([
		{"q": "Anciã Mirtes", "t": "Até que enfim, dorminhoco. Achei que você ia se alistar só no ano que vem."},
		{"q": "Thalion", "t": "Desculpa, Anciã... sonhei de novo com aquela noite. Uma lua azul, e alguém correndo comigo no colo."},
		{"q": "Anciã Mirtes", "t": "...Sonhos são só sonhos, menino."},
		{"q": "Anciã Mirtes", "t": "Quinze anos atrás, numa noite de lua azul, alguém deixou um cesto na porta desta Guilda. Dentro dele estava você."},
		{"q": "Anciã Mirtes", "t": "Hoje, pela lei da Guilda, você pode fazer o juramento e virar aventureiro. Mas antes, escute bem."},
		{"q": "Anciã Mirtes", "t": "Desde a Queda, os três corações dos Antigos estão caídos e podres pelos cantos de Valtheria. E os cristais deles corrompem tudo o que tocam."},
		{"q": "Anciã Mirtes", "t": "Bichos mansos viram feras... e a cada lua elas chegam mais perto da vila."},
		{"q": "Thalion", "t": "Igual na lenda do Portador! \"Quando o portão sangrar e os três corações caírem...\""},
		{"q": "Anciã Mirtes", "t": "...Você ainda lembra da história que eu contava para você dormir."},
		{"q": "Thalion", "t": "Lembro do final também: o Portador fugiu. Eu nunca vou fugir igual o Portador fugiu, Anciã."},
		{"q": "Anciã Mirtes", "t": "..."},
		{"q": "Anciã Mirtes", "t": "Ainda quer isso? Depois do juramento, não tem volta.", "op": ["Eu nasci pra isso!", "E se eu não for bom o bastante?"]},
	])
	var resposta := "Hah! Essa coragem toda ainda vai te meter em encrenca. Ótimo." if r == 0 \
		else "Ninguém é, no primeiro dia. O que importa é voltar inteiro para tentar de novo."
	await hud.dialogo.falar([
		{"q": "Anciã Mirtes", "t": resposta},
		{"q": "Anciã Mirtes", "t": "Então repita comigo: \"Juro proteger Arinar e quem não pode se proteger.\""},
		{"q": "Thalion", "t": "Juro proteger Arinar e quem não pode se proteger!"},
		{"q": "Anciã Mirtes", "t": "Bem-vindo à Guilda dos Aventureiros, Thalion."},
	])
	# Ao repetir o alistamento pelo ADM, preserve o equipamento atual.
	if not estado.tem_kit():
		var itens: Array = estado.receber_kit()
		hud.receber_itens("Kit de Aventureiro", itens)
	# a espada e o escudo aparecem na mão dele, com brilho
	heroi.armar(true)
	Efeitos.faiscas(heroi.global_position + Vector3(0, 1.1, 0), Color(1.0, 0.85, 0.45), 30, 1.0)
	await get_tree().create_timer(1.2).timeout
	await hud.dialogo.falar([
		{"q": "Anciã Mirtes", "t": "É o kit de todo novato: uma espada, um escudo, a túnica da Guilda e três poções. Cuide bem deles."},
		{"q": "Anciã Mirtes", "t": "Agora vá até o Quadro de Missões, aqui do meu lado, e escolha seu primeiro trabalho."},
	])
	estado.concluir_missao()
	hud.cena_terminar()
	hud._atualizar_textos()
	hud.faixa_grande("Você agora é um Aventureiro!", "Escolha uma missão no Quadro de Missões", "missao")


func _ler_quadro() -> void:
	guia.parar()
	hud.abrir_quadro()


func _hora_local() -> float:
	return fmod(hora_entrada + t * 24.0 / preload("res://aventura/dia_noite.gd").DURACAO, 24.0)


func _conversar(nome: String) -> void:
	if _em_conversa or heroi.em_cena or hud.dialogo.ativo:
		return
	_em_conversa = true
	guia.parar()
	var pessoa: Node3D = moradores[nome]
	var direcao := pessoa.rotation.y
	missoes._encarar(pessoa)
	await hud.conversa([{"q": nome, "t": conversas.fala(nome, _hora_local())}])
	pessoa.rotation.y = direcao
	_em_conversa = false


# mostra o botão "Falar"/"Ler o quadro" quando o herói chega perto
func _interacoes() -> void:
	if hud == null or heroi == null or _em_conversa or hud.dialogo.ativo or heroi.em_cena:
		return
	var h := Vector2(heroi.global_position.x, heroi.global_position.z)
	var dm := h.distance_to(MIRTES_POS) if mirtes else 99.0
	var dq := h.distance_to(QUADRO_POS)
	var distancia := 2.3
	var perto := ""
	if heroi.global_position.y < 1.0:
		if dm < distancia:
			distancia = dm
			perto = "Anciã Mirtes"
		if dq < 1.9 and dq < distancia:
			distancia = dq
			perto = "quadro"
	for nome in moradores:
		var pessoa: Node3D = moradores[nome]
		var d := heroi.global_position.distance_to(pessoa.global_position)
		if pessoa.visible and d < distancia:
			distancia = d
			perto = nome
	match perto:
		"quadro":
			hud.mostrar_interacao("Ler o quadro", _ler_quadro)
		"Anciã Mirtes":
			hud.mostrar_interacao(tr("Falar com ") + tr("Anciã Mirtes") if hud.teclado.pc else "Falar", _falar_mirtes)
		"":
			hud.esconder_interacao()
		_:
			hud.mostrar_interacao(tr("Falar com ") + tr(perto.split(",")[0]), _conversar.bind(perto))


func _process(delta: float) -> void:
	_interacoes()
	t += delta
	# chamas tremendo
	for p in piscam:
		var n := sin(t * p[2] + p[3]) * 0.6 + sin(t * p[2] * 2.3 + p[3] * 1.7) * 0.4
		if p[0] is Light3D:
			p[0].light_energy = p[1] * (1.0 + n * p[4])
		else:
			p[0].pixel_size = p[1] * (1.0 + n * p[4])
	# parede entre a câmera e o herói some
	if camera and camera.cam:
		# Aproxima aos poucos junto à parede do quarto, antes de girar contra a alvenaria.
		var pos := heroi.global_position
		var perto := smoothstep(2.2, 3.0, pos.y) * (1.0 - smoothstep(3.7, 5.3, pos.z))
		camera.limite_ambiente = lerpf(maxf(camera.DIST, camera.braco.spring_length), 2.15, perto)
		var c: Vector3 = camera.cam.global_position
		var m := 0.3
		if paredes.has("n"):
			paredes["n"].visible = c.z > sala[1] + m
		if paredes.has("s"):
			paredes["s"].visible = c.z < sala[3] - m
		if paredes.has("o"):
			paredes["o"].visible = c.x > sala[0] + m
		if paredes.has("l"):
			paredes["l"].visible = c.x < sala[2] - m
	# saída pela porta
	if not saindo and heroi:
		var porta: Array = info["porta"]
		var h := heroi.global_position
		if h.z > float(porta[1]) - 0.6 and absf(h.x - float(porta[0])) < 0.95 and h.y < 0.5:
			saindo = true
			if guia and guia.ativo:
				Engine.set_meta("guia_continuar", true)    # lá fora ele segue até o objetivo
				guia.parar(true)
			hud.ir_para("res://aventura/arinar.tscn")


func _textura_brilho() -> Texture2D:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var d := Vector2(x - 31.5, y - 31.5).length() / 32.0
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a))
	return ImageTexture.create_from_image(img)


# som ambiente (13/12/2026): lareira estalando e madeira rangendo (ambiente.gd)
func _som_ambiente() -> void:
	var amb: Node = preload("res://aventura/ambiente.gd").new()
	amb.add_to_group("ambiente_cena")
	add_child(amb)
	amb.camada("guilda", -13.0, 1.0)
