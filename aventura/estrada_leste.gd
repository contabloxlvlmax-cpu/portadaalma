extends "res://aventura/arinar.gd"
# Soulgate Aventura — ESTRADA DO LESTE (15/12/2026): a primeira área do Ato 1, logo depois de Arinar.
# Usa o mesmo motor da vila (arinar.gd): relevo, rio, mata, grama, herói, dia e noite, HUD.
# Os dados vêm de ferramentas/aventura/estrada_plano.py + estrada_vila.py:
#   aventura/dados/estrada_*.bin / estrada_plano.json / estrada.json, aventura/modelos/estrada/estrada.gltf
# O que tem aqui (igual à imagem de referência do usuário): ponte de pedra com musgo, placa de madeira,
# estrada de terra rumo ao nascer do sol, fazenda abandonada com o telhado quebrado, moinho velho, carroça
# quebrada, torre de vigia em ruínas com bandeira vermelha, fogueira com banco de tronco, a carroça do
# mercador com toldo listrado e lanternas, e lá longe a mata gigante de Aurelle (pintada no céu).
# Saídas: oeste (volta para Arinar) e leste (Vau das Garças: fechado por enquanto, Ato 1 em breve).

var fogo_luz: OmniLight3D
var _t_fogo := 0.0
var passaros: Array = []
var _t_volta := 0.0


func _init() -> void:
	AREA = "estrada"
	ETAPAS = ["_terreno", "_vila", "_rio", "_natureza", "_grama", "_heroi", "_inimigos", "_ciclo", "_hud", "_extras"]
	NAT_CENTRO = Vector2(40, 50)
	NAT_LIVRE = 0.0
	NAT_ARVORES = 300
	NAT_DENTRO = 0
	PINHEIRO_ALTURA = 30.0
	PINHEIRO_CHANCE = 0.0
	GRAMA_CENTRO = Vector2(40, 50)
	GRAMA_RAIO = 105.0
	GRAMA_PASSO = 0.78
	LIMITE_CENTRO = Vector2(40, 50)
	LIMITE_RAIO = 140.0
	LIMITE_LIVRE = [Rect2(-140, 40, 40, 24)]     # estrada de volta para Arinar (sai em x -104)


# ---------------------------------------------------------------- construções (sem fachadas nem estilos da vila)
func _vila() -> void:
	for k in ["portas", "casas", "torres", "chamines", "luzes"]:
		if not info.has(k):
			info[k] = []
	info["chamines"] = []        # fazenda abandonada: chaminé sem fumaça
	var cena: Node3D = load("res://aventura/modelos/estrada/estrada.gltf").instantiate()
	add_child(cena)
	var variantes := {}
	for n in cena.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mi.visibility_range_end = 110.0
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s) as StandardMaterial3D
			if mat == null:
				continue
			var nome := mat.resource_name
			if not variantes.has(nome):
				var m2 := mat.duplicate() as StandardMaterial3D
				m2.roughness = 0.92
				m2.metallic = 0.0
				m2.metallic_specular = 0.22
				if nome == "MI_Toldo":
					m2.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
					m2.cull_mode = BaseMaterial3D.CULL_DISABLED
				variantes[nome] = m2
			mi.set_surface_override_material(s, variantes[nome])
	pas_moinho = cena.find_child("moinho_pas", true, false) as Node3D
	for c in info["colisoes"]:
		var f := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(c[3], c[4], c[5])
		f.shape = b
		f.position = Vector3(c[0], c[1], c[2])
		f.rotation.y = deg_to_rad(float(c[6]))
		corpo_estatico.add_child(f)
		if float(c[4]) < 50.0 and float(c[1]) - float(c[4]) * 0.5 < altura(float(c[0]), float(c[2])) + 1.0:
			var g := deg_to_rad(float(c[6]))
			var hx: float = absf(cos(g)) * float(c[3]) * 0.5 + absf(sin(g)) * float(c[5]) * 0.5
			var hz: float = absf(sin(g)) * float(c[3]) * 0.5 + absf(cos(g)) * float(c[5]) * 0.5
			caixas.append([float(c[0]), float(c[2]), hx, hz])
	# em volta da fazenda, do acampamento e da torre: sem árvore no meio
	for k in ["fazenda", "acampamento", "torre", "moinho", "carroca"]:
		var p: Array = plano["platos"][k]
		caixas.append([float(p[0]), float(p[1]), float(p[2]) * 0.8, float(p[2]) * 0.8])


# ---------------------------------------------------------------- plantas: as da vila + pedras grandes nas cabeceiras da ponte
func _natureza() -> void:
	super._natureza()
	var listas := {"Rock_Medium_1": [], "Rock_Medium_2": [], "Rock_Medium_3": []}
	var k := 0
	for p in info.get("pedras", []):
		var x := float(p[0])
		var z := float(p[1])
		var esc := float(p[2])
		var b := Basis(Vector3.UP, rng.randf() * TAU).rotated(Vector3(1, 0, 0), rng.randf_range(-0.2, 0.2)).scaled(Vector3.ONE * esc)
		var hmin := altura(x, z)
		for k4 in 6:
			var a4 := TAU * k4 / 6.0
			hmin = minf(hmin, altura(x + cos(a4) * esc * 0.7, z + sin(a4) * esc * 0.7))
		listas[["Rock_Medium_1", "Rock_Medium_2", "Rock_Medium_3"][k % 3]].append(Transform3D(b, Vector3(x, hmin - 0.15 * esc, z)))
		k += 1
		var f := CollisionShape3D.new()
		var cs := CylinderShape3D.new()
		cs.radius = 0.7 * esc
		cs.height = 1.6 * esc
		f.shape = cs
		f.position = Vector3(x, altura(x, z) + 0.4 * esc, z)
		corpo_estatico.add_child(f)
	for nome in listas:
		if not listas[nome].is_empty():
			_espalhar(malhas[nome], listas[nome], 70.0, true)


# ---------------------------------------------------------------- javalis nos campos
func _inimigos() -> void:
	# Clareira na aproximação da torre, fora do acampamento.
	var postos := [Vector2(74, 76), Vector2(70, 74), Vector2(77, 73), Vector2(73, 71)]
	for i in postos.size():
		var inimigo := preload("res://aventura/esqueleto.gd").new()
		var local: Vector2 = postos[i]
		inimigo.posto = i
		inimigo.position = Vector3(local.x, altura(local.x, local.y) + 0.3, local.y)
		add_child(inimigo)
	for p in plano.get("javalis", []):
		var j := preload("res://aventura/javali.gd").new()
		j.position = Vector3(float(p[0]), altura(float(p[0]), float(p[1])) + 0.3, float(p[1]))
		add_child(j)
		javalis.append(j)


func _ciclo() -> void:
	super._ciclo()
	# o sol nasce no fim da estrada (leste); chegando aqui é sempre de manhãzinha
	ciclo.giro_sol = 180.0
	if OS.get_environment("HORA") == "":
		ciclo.hora = 6.35
	ciclo.aplicar()
	ceu_mat.set_shader_parameter("floresta", 1.0)
	ceu_mat.set_shader_parameter("rumo_floresta", Vector2(1.0, 0.22))


func _hud() -> void:
	hud = preload("res://aventura/hud.gd").new()
	hud.lugar_id = "estrada"
	hud.destinos = [["Pista de testes", "res://aventura/prototipo.tscn", "icone_pista"],
		["Rever a abertura", "res://aventura/abertura.tscn", "icone_continuar"]]
	hud.estado = estado
	hud.mapa = "res://aventura/texturas/estrada_mapa.jpg"
	hud.mapa_origem = ORIGEM
	hud.mapa_tam = TAM
	hud.marcas_mapa = plano["marcas"]
	hud.mapa_regiao = [-70.0, -60.0, 290.0]
	hud.mapa_texto = "A seta mostra onde você está.\nA Estrada do Leste sai da Ponte de Pedra e segue para o nascer do sol, entre a fazenda abandonada e a torre em ruínas.\nNo fim dela fica o Vau das Garças (fechado por enquanto). Para voltar a Arinar, atravesse a ponte para o oeste."
	hud.pular_letreiro = estado != null and not bool(estado.marcos.get("viu_estrada", false))
	add_child(hud)
	hud.montar(heroi, camera, ciclo, "Estrada do Leste")


func _chegada() -> void:
	estado.marcos["viu_estrada"] = true
	estado.salvar()
	await get_tree().create_timer(0.9).timeout
	hud.chegada_grande("Estrada do Leste", "o caminho para o nascer do sol")


# névoa mais longe que na vila: a fazenda, o moinho e a torre aparecem já da ponte (como na imagem)
func ajustar_paisagem(n: int) -> void:
	super.ajustar_paisagem(n)
	env.fog_depth_begin = 34.0
	env.fog_depth_end = 98.0
	env.fog_aerial_perspective = 0.3


func _zona_aqui(_h: Vector3, _atual: String) -> String:
	return "campo"


# ---------------------------------------------------------------- fogueira, bandeira, placas, pássaros
func _extras() -> void:
	preload("res://aventura/detalhes_estrada.gd").new().montar(self, info, plano["platos"], pas_moinho)
	_placas()
	_fogueira()
	_bandeira()
	_passaros()


func _placas() -> void:
	var fv := FontVariation.new()
	fv.base_font = load("res://aventura/interface/fontes/Cinzel.ttf")
	fv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 700}
	for p in info.get("placas", []):
		var l := Label3D.new()
		l.text = str(p[4])
		l.font = fv
		l.font_size = 44
		l.pixel_size = 0.0034 if not str(p[4]).contains("\n") else 0.0028
		l.outline_size = 0
		l.modulate = Color(0.22, 0.12, 0.05)
		l.double_sided = false
		l.no_depth_test = false
		l.position = Vector3(float(p[0]), float(p[1]), float(p[2]) + 0.005)
		l.rotation.z = deg_to_rad(float(p[3]))
		l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		add_child(l)


func _fogueira() -> void:
	if not info.has("fogueira"):
		return
	var f: Array = info["fogueira"]
	var c := Vector3(f[0], f[1], f[2])
	var tex := _textura_brilho()
	# chamas: quadradinhos somando luz, subindo e encolhendo
	var chama := CPUParticles3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.55, 0.75)
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fm.albedo_texture = tex
	fm.vertex_color_use_as_albedo = true
	fm.disable_fog = true
	qm.material = fm
	chama.mesh = qm
	chama.amount = 26
	chama.lifetime = 0.75
	chama.position = c + Vector3(0, 0.15, 0)
	chama.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	chama.emission_sphere_radius = 0.22
	chama.direction = Vector3(0, 1, 0)
	chama.spread = 8.0
	chama.gravity = Vector3(0, 1.6, 0)
	chama.initial_velocity_min = 0.3
	chama.initial_velocity_max = 0.7
	var cur := Curve.new()
	cur.add_point(Vector2(0, 1.0))
	cur.add_point(Vector2(1, 0.15))
	chama.scale_amount_curve = cur
	var gr := Gradient.new()
	gr.set_color(0, Color(1.0, 0.85, 0.4, 0.95))
	gr.add_point(0.4, Color(1.0, 0.45, 0.12, 0.8))
	gr.set_color(gr.get_point_count() - 1, Color(0.6, 0.1, 0.02, 0.0))
	chama.color_ramp = gr
	chama.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(chama)
	# fagulhas
	var fag := CPUParticles3D.new()
	var qf := QuadMesh.new()
	qf.size = Vector2(0.05, 0.05)
	qf.material = fm
	fag.mesh = qf
	fag.amount = 12
	fag.lifetime = 1.8
	fag.position = c + Vector3(0, 0.4, 0)
	fag.direction = Vector3(0, 1, 0)
	fag.spread = 25.0
	fag.gravity = Vector3(0.2, 0.9, 0)
	fag.initial_velocity_min = 0.8
	fag.initial_velocity_max = 1.6
	fag.color = Color(1.0, 0.6, 0.2)
	fag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fag)
	# fumaça fininha subindo (igual à da imagem)
	var fu := CPUParticles3D.new()
	var qs := QuadMesh.new()
	qs.size = Vector2(0.9, 0.9)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_texture = tex
	sm.vertex_color_use_as_albedo = true
	qs.material = sm
	fu.mesh = qs
	fu.amount = 16
	fu.lifetime = 6.0
	fu.position = c + Vector3(0, 0.9, 0)
	fu.direction = Vector3(0.1, 1, 0)
	fu.spread = 6.0
	fu.gravity = Vector3(0.18, 0.25, 0.04)
	fu.initial_velocity_min = 0.45
	fu.initial_velocity_max = 0.7
	var cur2 := Curve.new()
	cur2.add_point(Vector2(0, 0.45))
	cur2.add_point(Vector2(1, 2.6))
	fu.scale_amount_curve = cur2
	var g2 := Gradient.new()
	g2.set_color(0, Color(0.75, 0.74, 0.76, 0.0))
	g2.add_point(0.12, Color(0.72, 0.71, 0.74, 0.42))
	g2.set_color(g2.get_point_count() - 1, Color(0.8, 0.8, 0.84, 0.0))
	fu.color_ramp = g2
	fu.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fu)
	# luz tremida
	fogo_luz = OmniLight3D.new()
	fogo_luz.position = c + Vector3(0, 0.7, 0)
	fogo_luz.light_color = Color(1.0, 0.58, 0.25)
	fogo_luz.light_energy = 1.6
	fogo_luz.omni_range = 7.0
	fogo_luz.distance_fade_enabled = true
	fogo_luz.distance_fade_begin = 45.0
	fogo_luz.distance_fade_length = 15.0
	add_child(fogo_luz)
	# estalo do fogo (som que já existe do incêndio do prólogo, bem baixinho)
	var st: AudioStream = load("res://aventura/sons/amb_fogo.ogg")
	if st:
		if st is AudioStreamOggVorbis:
			(st as AudioStreamOggVorbis).loop = true
		var a := AudioStreamPlayer3D.new()
		a.stream = st
		a.bus = "Ambiente"
		a.volume_db = -14.0
		a.unit_size = 2.0
		a.max_distance = 22.0
		a.position = c + Vector3(0, 0.5, 0)
		a.autoplay = true
		add_child(a)


func _bandeira() -> void:
	if not info.has("bandeira"):
		return
	var b: Array = info["bandeira"]
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2.3, 1.25)
	pm.subdivide_width = 14
	pm.subdivide_depth = 6
	pm.orientation = PlaneMesh.FACE_Z
	mi.mesh = pm
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_disabled;
uniform vec3 cor : source_color = vec3(0.72, 0.1, 0.08);
void vertex() {
	float u = UV.x;             // 0 no mastro, 1 na ponta
	float onda = sin(u * 7.0 - TIME * 4.2) * 0.16 + sin(u * 13.0 - TIME * 6.3 + UV.y * 3.0) * 0.05;
	VERTEX.z += onda * u;
	VERTEX.y -= u * u * 0.22;   // a ponta cai um pouco
}
float h(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
void fragment() {
	// ponta rasgada: dentes irregulares perto do fim
	float dente = h(vec2(floor(UV.y * 9.0), 3.0));
	if (UV.x > 0.86 + dente * 0.12 - abs(fract(UV.y * 9.0) - 0.5) * 0.18) { discard; }
	if (UV.x > 0.45 && h(floor(UV * vec2(14.0, 7.0))) > 0.965) { discard; }   // furinhos
	float dobra = 0.85 + 0.15 * sin(UV.x * 7.0 - TIME * 4.2);
	// Bordado de sol em losango, aproveitando o tecido da bandeira.
	vec2 centro = abs((UV - vec2(0.35, 0.5)) * vec2(1.84, 1.0));
	float losango = centro.x + centro.y;
	float bordado = step(abs(losango - 0.25), 0.028) + step(losango, 0.1);
	bordado = max(bordado, step(abs(centro.y - 0.43), 0.014));
	ALBEDO = mix(cor, vec3(1.0, 0.62, 0.19), bordado) * dobra * (0.9 + 0.1 * h(floor(UV * 40.0)));
	ROUGHNESS = 0.95;
	BACKLIGHT = vec3(0.35, 0.05, 0.03);
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	mi.material_override = m
	mi.position = Vector3(float(b[0]) + 1.15, float(b[1]) - 0.6, float(b[2]))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mi)


# pássaros: Vs escuros planando em círculos lá no alto, a leste (como na imagem)
func _passaros() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sg in [-1.0, 1.0]:
		st.add_vertex(Vector3(0, 0, 0.12))
		st.add_vertex(Vector3(sg * 0.75, 0.22, -0.05))
		st.add_vertex(Vector3(0, 0.0, -0.18))
	var mesh := st.commit()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.2, 0.13, 0.15)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	for k in 7:
		var p := MeshInstance3D.new()
		p.mesh = mesh
		p.material_override = m
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(p)
		passaros.append([p, Vector3(40.0 + rng.randf_range(-20, 30), 30.0 + rng.randf_range(-4, 8), 30.0 + rng.randf_range(-25, 25)),
			rng.randf_range(8.0, 22.0), rng.randf_range(0.08, 0.16) * (1.0 if rng.randf() < 0.7 else -1.0), rng.randf() * TAU, rng.randf_range(0.8, 1.3)])


func _process(delta: float) -> void:
	super._process(delta)
	_t_fogo += delta
	if fogo_luz:
		fogo_luz.light_energy = 1.4 + sin(_t_fogo * 13.0) * 0.18 + sin(_t_fogo * 31.0 + 1.3) * 0.12
	for pp in passaros:
		var no: MeshInstance3D = pp[0]
		pp[4] += pp[3] * delta
		var a: float = pp[4]
		var r: float = pp[2]
		no.position = pp[1] + Vector3(cos(a) * r, sin(_t_fogo * 0.7 + r) * 0.8, sin(a) * r)
		var dir := Vector3(-sin(a), 0, cos(a)) * signf(pp[3])
		no.rotation.y = atan2(dir.x, dir.z)
		var bate := sin(_t_fogo * 7.0 * pp[5] + r) * 0.5 + 0.5
		no.scale = Vector3(1.0, 0.4 + bate * 0.9, 1.0) * 1.6
	# voltar para Arinar: andar para o oeste pela estrada, depois da ponte
	if entrando or heroi == null or hud == null:
		return
	var h := heroi.global_position
	if h.x < -104.0:
		entrando = true
		Engine.set_meta("aventura_chegada", "estrada")
		hud.ir_para("res://aventura/arinar.tscn")
