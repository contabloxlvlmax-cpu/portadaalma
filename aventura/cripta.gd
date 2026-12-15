extends Node3D
# Soulgate Aventura — A CRIPTA DOS GUARDIÕES (fim do prólogo, 14/12/2026). Cena de cinema, sem controle do herói.
# 1. Porão da Guilda: as prateleiras de queijo do Bóris escondem uma porta que só acende com a mão do Thalion.
# 2. A cripta: paredes com a lenda e um caminho gravado na pedra (a Escada dos Mil Nomes — a Mirtes não explica).
# 3. O cabo partido da Juramento, enrolado numa capa velha: "Estava no seu cesto". Na mão dele, brilha.
# No fim marca "cripta" no save e volta para Arinar ao amanhecer (missão "partida": as despedidas).
# Teste: env CRIPTA_RAPIDA=1 (diálogos passam sozinhos), CRIPTA_FOTOS=/pasta (tira uma foto por cena).

const HEROI := preload("res://aventura/heroi.gd")

var estado: RefCounted
var dialogo: CanvasLayer
var cam: Camera3D
var env: Environment
var heroi: CharacterBody3D
var mirtes: Node3D
var _anim_mirtes: AnimationPlayer
var estante: Node3D
var porta_luz: MeshInstance3D
var cabo: Node3D
var _cabo_luz: OmniLight3D
var _cabo_brilho: CPUParticles3D
var linhas_parede: Array = []           # materiais do caminho gravado (acendem)
var _preto: ColorRect
var _legenda: Label
var _tex_brilho: Texture2D
var _rapida := false
var _tw_cam: Tween
var _fotos := ""
var _n_foto := 0
var _pedra: StandardMaterial3D
var _pedra_escura: StandardMaterial3D
var _madeira: StandardMaterial3D


func _ready() -> void:
	_rapida = OS.get_environment("CRIPTA_RAPIDA") != ""
	_fotos = OS.get_environment("CRIPTA_FOTOS")
	estado = preload("res://aventura/estado.gd").new()
	estado.carregar()
	_tex_brilho = _textura_brilho()
	_materiais()
	_ambiente()
	_porao()
	_cripta()
	_personagens()
	_tela()
	dialogo = preload("res://aventura/dialogo.gd").new()
	add_child(dialogo)
	cam = Camera3D.new()
	cam.fov = 50.0
	add_child(cam)
	cam.current = true
	_roteiro.call_deferred()


# ================================================================ roteiro
func _roteiro() -> void:
	# --- porão
	_mirtes_em(Vector3(1.0, 0, 1.0), Vector3(-0.8, 0, 2.6))
	_heroi_em(Vector3(-0.8, 0, 2.6), Vector3(1.0, 0, 1.0))
	_plano(Vector3(-0.1, 1.7, 4.2), Vector3(1.0, 1.45, 1.0), 48.0)
	await _abrir_tela(1.2)
	_mirtes_fala()
	await _falar([
		{"q": "", "t": "O porão da Guilda. Cheiro de queijo, de vela e de terra molhada."},
		{"q": "Anciã Mirtes", "t": "O Bóris tinha razão, sabia? Tinha mesmo alguém cantando atrás desta parede."},
		{"q": "Thalion", "t": "Era a senhora."},
		{"q": "Anciã Mirtes", "t": "Toda Noite das Lanternas. Há quinze anos."},
	])
	await _foto()
	# a estante do Bóris corre para o lado
	_plano(Vector3(-1.4, 1.5, 2.2), Vector3(0.0, 1.3, -2.8), 50.0)
	var tw := create_tween()
	tw.tween_property(estante, "position:x", estante.position.x + 2.2, 2.0).set_trans(Tween.TRANS_SINE)
	_som("papel", -6.0)
	await tw.finished
	_mirtes_fala()
	await _falar([
		{"q": "Thalion", "t": "Uma porta?! Aqui embaixo, esse tempo todo?"},
		{"q": "Anciã Mirtes", "t": "Ela não abre para qualquer um. Põe a mão aqui, no meio da pedra."},
	])
	_heroi_em(Vector3(0.0, 0, -1.6), Vector3(0.0, 0, -3.5))
	_plano(Vector3(1.6, 1.6, -0.2), Vector3(0.0, 1.4, -3.2), 46.0)
	await _espera(0.6)
	var tw2 := create_tween()
	var mpl := porta_luz.material_override as StandardMaterial3D
	tw2.tween_method(func(v: float):
		mpl.emission_energy_multiplier = v
		mpl.albedo_color.a = clampf(v / 2.0, 0.0, 1.0), 0.0, 3.5, 1.4)
	_som("coracao", -4.0)
	await tw2.finished
	await _foto()
	await _falar([
		{"q": "Thalion", "t": "Ela acendeu... com a minha mão?"},
		{"q": "Anciã Mirtes", "t": "...Vamos descer."},
	])
	await _fechar_tela(0.8)
	# --- cripta
	_mirtes_em(Vector3(1.2, -6.0, -14.0), Vector3(0, -6.0, -19.0))
	_heroi_em(Vector3(-1.0, -6.0, -11.5), Vector3(0, -6.0, -19.0))
	_plano(Vector3(-4.0, -3.4, -6.5), Vector3(0.0, -4.6, -20.0), 58.0)
	await _abrir_tela(1.4)
	_tw_cam = create_tween()
	_tw_cam.tween_property(cam, "position", Vector3(-1.5, -4.2, -9.0), 6.0).set_trans(Tween.TRANS_SINE)
	await _falar([
		{"q": "", "t": "Embaixo da Guilda, um salão de pedra que nenhum mapa mostra."},
		{"q": "Anciã Mirtes", "t": "A Cripta dos Guardiões. Antes de ser Guilda, isto aqui era a Ordem."},
		{"q": "Thalion", "t": "As paredes... é a lenda. A história que a senhora contava para eu dormir."},
	])
	await _foto()
	# a lenda (sem o último verso)
	_plano(Vector3(2.5, -4.4, -15.0), Vector3(-1.0, -3.6, -21.0), 52.0)
	_mirtes_fala()
	await _falar([
		{"q": "Anciã Mirtes", "t": "\"Quando o portão sangrar e os três corações caírem, a terra vai crescer sem parar, esquecer o próprio nome e perder o caminho.\""},
		{"q": "Anciã Mirtes", "t": "\"Então virá quem empunhe o Juramento por alguém, e nunca por si.\""},
		{"q": "Anciã Mirtes", "t": "\"Ele vai buscar a Vida que não morre, o Sono que não acorda e o Caminho que não leva a lugar nenhum.\""},
		{"q": "Anciã Mirtes", "t": "\"E com os três vai fechar a ferida do mundo.\""},
		{"q": "Thalion", "t": "E esse desenho na pedra? Parece uma escada descendo... para onde?"},
		{"q": "Anciã Mirtes", "t": "Um dia eu te conto. Hoje não."},
	])
	# o cabo
	_mirtes_em(Vector3(0.9, -6.0, -16.4), Vector3(0, -6.0, -17.6))
	_heroi_em(Vector3(-0.7, -6.0, -15.6), Vector3(0, -6.0, -17.6))
	_plano(Vector3(-2.4, -4.3, -13.6), Vector3(0.0, -4.9, -17.4), 44.0)
	_mirtes_fala()
	await _falar([
		{"q": "Anciã Mirtes", "t": "Isto estava no seu cesto. Enrolado nesta capa."},
		{"q": "Thalion", "t": "É... o cabo de uma espada. Partido. Só o cabo."},
		{"q": "Anciã Mirtes", "t": "Segura."},
	])
	# ele toca: o cabo sobe e brilha pela primeira vez
	# o cabo sai do pedestal e para na frente das mãos dele (câmera de lado: o rosto dele e o brilho)
	var hp := heroi.global_position
	var para_ped := (cabo.global_position - hp)
	para_ped.y = 0.0
	para_ped = para_ped.normalized()
	var alvo_cabo := hp + para_ped * 0.5 + Vector3(0, 1.12, 0)
	var lado := Vector3(-para_ped.z, 0, para_ped.x)
	_plano(hp + para_ped * 0.9 - lado * 2.2 + Vector3(0, 1.45, 0), hp + para_ped * 0.4 + Vector3(0, 1.3, 0), 40.0)
	var tw4 := create_tween()
	tw4.tween_property(cabo, "global_position", alvo_cabo, 1.6).set_trans(Tween.TRANS_SINE)
	tw4.parallel().tween_property(cabo, "rotation", Vector3(0, 0, 0), 1.6)
	tw4.parallel().tween_property(_cabo_luz, "light_energy", 2.2, 1.6)
	_cabo_brilho.emitting = true
	_som("abertura_selo", -6.0)
	await tw4.finished
	await _foto()
	_clarao(Color(1.0, 0.95, 0.8), 0.9)
	await _falar([
		{"q": "Thalion", "t": "Ele está... brilhando."},
		{"q": "Anciã Mirtes", "t": "(baixinho) ...Ela escolheu."},
		{"q": "Thalion", "t": "De quem era essa espada, Anciã?"},
		{"q": "Anciã Mirtes", "t": "De alguém que lutou por todo mundo. Menos por si mesmo."},
		{"q": "Anciã Mirtes", "t": "Esse cabo já foi a Juramento. Na noite em que você chegou, a lâmina se partiu em três sopros."},
		{"q": "Anciã Mirtes", "t": "Cada sopro voltou para um dos três corações caídos. E enquanto os corações estiverem corrompidos, os Profanados vão voltar. Maiores."},
		{"q": "Thalion", "t": "Então eu vou buscar os três."},
		{"q": "Anciã Mirtes", "t": "Eu sabia que você ia dizer isso. Eu treinei gente teimosa demais nesta vida."},
		{"q": "Anciã Mirtes", "t": "Dorme um pouco. Ao amanhecer, fala com o Tomás. Ele sabe para onde o primeiro coração caiu."},
	])
	_legenda_item("Você recebeu: Cabo da Juramento")
	await _espera(2.0)
	estado.marcos["cripta"] = true
	estado.marcos["cabo_juramento"] = true
	estado.salvar()
	await _fechar_tela(1.6)
	Engine.set_meta("veio_da_cripta", true)
	if OS.get_environment("CRIPTA_SAIR") != "":
		get_tree().quit()
		return
	get_tree().change_scene_to_file("res://aventura/arinar.tscn")


# ================================================================ cenário
func _materiais() -> void:
	_pedra = StandardMaterial3D.new()
	_pedra.albedo_color = Color(0.42, 0.4, 0.38)
	_pedra.roughness = 0.95
	_pedra_escura = StandardMaterial3D.new()
	_pedra_escura.albedo_color = Color(0.26, 0.25, 0.25)
	_pedra_escura.roughness = 0.95
	_madeira = StandardMaterial3D.new()
	_madeira.albedo_color = Color(0.36, 0.24, 0.14)
	_madeira.roughness = 0.9


func _ambiente() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.01, 0.01, 0.015)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.3, 0.32, 0.42)
	env.ambient_light_energy = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.45
	env.glow_bloom = 0.05
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.05, 0.06, 0.09)
	env.fog_depth_begin = 6.0
	env.fog_depth_end = 30.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


func _caixa(pai: Node3D, tam: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = tam
	mi.mesh = b
	mi.material_override = mat
	mi.position = pos
	pai.add_child(mi)
	return mi


func _porao() -> void:
	var p := Node3D.new()
	p.name = "Porao"
	add_child(p)
	_caixa(p, Vector3(8, 0.2, 9), Vector3(0, -0.1, 0), _pedra_escura)          # chão
	_caixa(p, Vector3(8, 0.2, 9), Vector3(0, 3.3, 0), _madeira)               # teto (tábuas)
	_caixa(p, Vector3(8, 3.4, 0.4), Vector3(0, 1.6, -3.4), _pedra)             # parede do fundo
	_caixa(p, Vector3(0.4, 3.4, 9), Vector3(-4.0, 1.6, 0), _pedra)
	_caixa(p, Vector3(0.4, 3.4, 9), Vector3(4.0, 1.6, 0), _pedra)
	for x in [-3.0, -1.0, 1.0, 3.0]:
		_caixa(p, Vector3(0.25, 0.25, 9), Vector3(x, 3.1, 0), _madeira)        # vigas
	# a porta secreta (pedra com veias que acendem) atrás da estante
	var porta := _caixa(p, Vector3(1.6, 2.4, 0.1), Vector3(0, 1.2, -3.17), _pedra_escura)
	porta.name = "PortaSecreta"
	porta_luz = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.5, 2.3)
	porta_luz.mesh = q
	var ml := StandardMaterial3D.new()
	ml.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ml.albedo_texture = _textura_veias()
	ml.emission_enabled = true
	ml.emission = Color(0.55, 0.75, 1.0)
	ml.emission_texture = ml.albedo_texture
	ml.emission_energy_multiplier = 0.0
	ml.albedo_color = Color(0.55, 0.75, 1.0, 0.0)
	ml.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	porta_luz.material_override = ml
	porta_luz.position = Vector3(0, 1.2, -3.11)
	p.add_child(porta_luz)
	# estante de queijos do Bóris (na frente da porta)
	estante = Node3D.new()
	estante.position = Vector3(0, 0, -2.85)
	p.add_child(estante)
	var queijo := StandardMaterial3D.new()
	queijo.albedo_color = Color(0.95, 0.78, 0.35)
	for k in 4:
		_caixa(estante, Vector3(2.2, 0.08, 0.6), Vector3(0, 0.3 + k * 0.62, 0), _madeira)
		for j in 3:
			var c := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.24
			cm.bottom_radius = 0.24
			cm.height = 0.16
			c.mesh = cm
			c.material_override = queijo
			c.position = Vector3(-0.65 + j * 0.65, 0.42 + k * 0.62, 0)
			estante.add_child(c)
	for x in [-1.08, 1.08]:
		_caixa(estante, Vector3(0.08, 2.6, 0.6), Vector3(x, 1.3, 0), _madeira)
	# barris e uma vela
	for i in 3:
		var b := MeshInstance3D.new()
		var cb := CylinderMesh.new()
		cb.top_radius = 0.38
		cb.bottom_radius = 0.42
		cb.height = 0.95
		b.mesh = cb
		b.material_override = _madeira
		b.position = Vector3(-3.1, 0.48, 1.8 - i * 0.9)
		p.add_child(b)
	var luz := OmniLight3D.new()
	luz.light_color = Color(1.0, 0.7, 0.4)
	luz.light_energy = 1.6
	luz.omni_range = 8.0
	luz.position = Vector3(-2.0, 2.4, 1.5)
	p.add_child(luz)
	_chama_vela(p, Vector3(-3.1, 1.05, 1.8))


func _cripta() -> void:
	var c := Node3D.new()
	c.name = "Cripta"
	c.position = Vector3(0, -6.0, -16.0)
	add_child(c)
	_caixa(c, Vector3(12, 0.2, 16), Vector3(0, -0.1, 0), _pedra_escura)
	_caixa(c, Vector3(12, 0.3, 16), Vector3(0, 6.2, 0), _pedra_escura)
	_caixa(c, Vector3(0.5, 6.4, 16), Vector3(-6.0, 3.0, 0), _pedra)
	_caixa(c, Vector3(0.5, 6.4, 16), Vector3(6.0, 3.0, 0), _pedra)
	_caixa(c, Vector3(12, 6.4, 0.5), Vector3(0, 3.0, -5.6), _pedra)
	# colunas
	for x in [-4.0, 4.0]:
		for z in [-3.5, 0.0, 3.5]:
			var col := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.38
			cm.bottom_radius = 0.45
			cm.height = 6.2
			cm.radial_segments = 10
			col.mesh = cm
			col.material_override = _pedra
			col.position = Vector3(x, 3.1, z)
			c.add_child(col)
	# a parede da lenda: três círculos (os Antigos) e um caminho que desce em zigue-zague (a Escada dos Mil Nomes)
	var cores := [Color(1.0, 0.78, 0.35), Color(0.62, 0.48, 1.0), Color(0.35, 1.0, 0.75)]
	for i in 3:
		var anel := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.55
		tm.outer_radius = 0.66
		anel.mesh = tm
		var m := _mat_gravado(cores[i])
		anel.material_override = m
		anel.position = Vector3(-3.2 + i * 3.2, 4.4, -5.3)
		anel.rotation.x = PI * 0.5
		c.add_child(anel)
	var pts := [Vector2(-4.2, 3.2), Vector2(3.6, 2.7), Vector2(-3.0, 2.1), Vector2(3.0, 1.5), Vector2(-2.2, 0.9), Vector2(0.0, 0.35)]
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var seg := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(a.distance_to(b), 0.06, 0.04)
		seg.mesh = bm
		seg.material_override = _mat_gravado(Color(0.55, 0.75, 1.0))
		seg.position = Vector3((a.x + b.x) * 0.5, (a.y + b.y) * 0.5, -5.32)
		seg.rotation.z = atan2(b.y - a.y, b.x - a.x)
		c.add_child(seg)
	var escrito := Label3D.new()
	escrito.text = "QUEM EMPUNHA O JURAMENTO POR ALGUÉM, E NUNCA POR SI"
	escrito.font_size = 46
	escrito.pixel_size = 0.005
	escrito.modulate = Color(0.75, 0.8, 0.95, 0.8)
	escrito.outline_size = 0
	escrito.position = Vector3(0, 5.45, -5.32)
	c.add_child(escrito)
	# pedestal com o cabo enrolado na capa
	var ped := MeshInstance3D.new()
	var pc := CylinderMesh.new()
	pc.top_radius = 0.55
	pc.bottom_radius = 0.7
	pc.height = 1.0
	ped.mesh = pc
	ped.material_override = _pedra
	ped.position = Vector3(0, 0.5, -1.6)
	c.add_child(ped)
	var capa := MeshInstance3D.new()
	var bc := BoxMesh.new()
	bc.size = Vector3(0.8, 0.08, 0.55)
	capa.mesh = bc
	var mc := StandardMaterial3D.new()
	mc.albedo_color = Color(0.22, 0.25, 0.42)
	capa.material_override = mc
	capa.position = Vector3(0, 1.04, -1.6)
	c.add_child(capa)
	cabo = _modelo_cabo()
	cabo.position = Vector3(0, 1.14, -1.6)
	cabo.rotation = Vector3(0, 0.5, PI * 0.5)
	c.add_child(cabo)
	_cabo_luz = OmniLight3D.new()
	_cabo_luz.light_color = Color(1.0, 0.9, 0.65)
	_cabo_luz.light_energy = 0.0
	_cabo_luz.omni_range = 7.0
	cabo.add_child(_cabo_luz)
	_cabo_brilho = CPUParticles3D.new()
	_cabo_brilho.emitting = false
	_cabo_brilho.amount = 30
	_cabo_brilho.lifetime = 1.4
	_cabo_brilho.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_cabo_brilho.emission_sphere_radius = 0.3
	_cabo_brilho.gravity = Vector3(0, 0.4, 0)
	_cabo_brilho.scale_amount_min = 0.04
	_cabo_brilho.scale_amount_max = 0.1
	_cabo_brilho.mesh = _quad_brilho(Color(1.0, 0.9, 0.6))
	cabo.add_child(_cabo_brilho)
	# tochas azuladas
	for x in [-5.4, 5.4]:
		for z in [-3.0, 3.0]:
			var l := OmniLight3D.new()
			l.light_color = Color(0.55, 0.65, 1.0)
			l.light_energy = 2.0
			l.omni_range = 9.0
			l.position = Vector3(x, 3.2, z)
			c.add_child(l)
			_chama_vela(c, Vector3(x * 0.98, 3.0, z), Color(0.6, 0.75, 1.0))
	# luz fria na parede da lenda e uma luz quente no pedestal
	var lp := OmniLight3D.new()
	lp.light_color = Color(0.6, 0.7, 1.0)
	lp.light_energy = 1.6
	lp.omni_range = 9.0
	lp.position = Vector3(0, 3.5, -3.0)
	c.add_child(lp)
	var lq := OmniLight3D.new()
	lq.light_color = Color(1.0, 0.75, 0.45)
	lq.light_energy = 0.9
	lq.omni_range = 5.0
	lq.position = Vector3(0, 2.6, -0.4)
	c.add_child(lq)


func _mat_gravado(cor: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = cor * 0.4
	m.emission_enabled = true
	m.emission = cor
	m.emission_energy_multiplier = 1.4
	linhas_parede.append(m)
	return m


func _modelo_cabo() -> Node3D:
	var r := Node3D.new()
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.75, 0.72, 0.62)
	metal.metallic = 0.8
	metal.roughness = 0.35
	var couro := StandardMaterial3D.new()
	couro.albedo_color = Color(0.3, 0.18, 0.1)
	var punho := MeshInstance3D.new()
	var cp := CylinderMesh.new()
	cp.top_radius = 0.035
	cp.bottom_radius = 0.035
	cp.height = 0.26
	punho.mesh = cp
	punho.material_override = couro
	r.add_child(punho)
	var guarda := MeshInstance3D.new()
	var bg := BoxMesh.new()
	bg.size = Vector3(0.36, 0.05, 0.07)
	guarda.mesh = bg
	guarda.material_override = metal
	guarda.position.y = 0.15
	r.add_child(guarda)
	var pomo := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.05
	sp.height = 0.1
	pomo.mesh = sp
	pomo.material_override = metal
	pomo.position.y = -0.15
	r.add_child(pomo)
	# toco da lâmina quebrada
	var toco := MeshInstance3D.new()
	var bt := PrismMesh.new()
	bt.size = Vector3(0.09, 0.12, 0.02)
	toco.mesh = bt
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color(0.85, 0.88, 0.95)
	mt.emission_enabled = true
	mt.emission = Color(1.0, 0.92, 0.7)
	mt.emission_energy_multiplier = 0.6
	toco.material_override = mt
	toco.position.y = 0.23
	r.add_child(toco)
	return r


func _chama_vela(pai: Node3D, pos: Vector3, cor := Color(1.0, 0.72, 0.35)) -> void:
	var s := Sprite3D.new()
	s.texture = _tex_brilho
	s.pixel_size = 0.004
	s.modulate = cor
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.shaded = false
	s.position = pos
	pai.add_child(s)


func _personagens() -> void:
	heroi = HEROI.new()
	add_child(heroi)
	heroi.set_physics_process(false)
	heroi.set_process(false)
	var dados: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/classes.json"))["classes"]
	var c: Dictionary = dados["guerreiro"] if dados.has("guerreiro") else dados.values()[0]
	heroi.trocar_modelo(str(c.get("modelo_heroi", c["modelo"])), "res://aventura/modelos/anim/g.glb")
	heroi.armar(false)
	if heroi.anim and heroi.anim.has_animation("av/av_parado"):
		heroi.anim.play("av/av_parado")
	mirtes = load("res://modelos/moradores/npc_mirtes.glb").instantiate()
	add_child(mirtes)
	for n in mirtes.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s)
			if mat is StandardMaterial3D and (mat as StandardMaterial3D).albedo_texture == null:
				var m := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
				m.vertex_color_use_as_albedo = true
				m.vertex_color_is_srgb = true
				mi.set_surface_override_material(s, m)
	var aps := mirtes.find_children("*", "AnimationPlayer", true, false)
	if not aps.is_empty():
		_anim_mirtes = aps[0]
		for a in ["idle", "talk"]:
			if _anim_mirtes.has_animation(a):
				_anim_mirtes.get_animation(a).loop_mode = Animation.LOOP_LINEAR
		_anim_mirtes.play("idle")


func _heroi_em(p: Vector3, olha: Vector3) -> void:
	heroi.global_position = p
	heroi.rumo = atan2(olha.x - p.x, olha.z - p.z)
	if heroi.visual:
		heroi.visual.rotation.y = heroi.rumo


func _mirtes_em(p: Vector3, olha: Vector3) -> void:
	mirtes.position = p
	mirtes.rotation.y = atan2(olha.x - p.x, olha.z - p.z)


func _mirtes_fala() -> void:
	if _anim_mirtes and _anim_mirtes.has_animation("talk"):
		_anim_mirtes.play("talk", 0.3)


# ================================================================ câmera, tela e falas
func _plano(pos: Vector3, olha: Vector3, fov: float) -> void:
	if _tw_cam and _tw_cam.is_valid():
		_tw_cam.kill()
	cam.position = pos
	cam.look_at(olha)
	cam.fov = fov


func _falar(linhas: Array) -> void:
	if _rapida:
		for l in linhas:
			await _espera(0.05)
		return
	await dialogo.falar(linhas)
	if _anim_mirtes and _anim_mirtes.current_animation == "talk":
		_anim_mirtes.play("idle", 0.4)


func _espera(s: float) -> void:
	await get_tree().create_timer(s * (0.2 if _rapida else 1.0)).timeout


func _tela() -> void:
	var cl := CanvasLayer.new()
	cl.layer = 60
	add_child(cl)
	_preto = ColorRect.new()
	_preto.color = Color.BLACK
	_preto.set_anchors_preset(Control.PRESET_FULL_RECT)
	_preto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(_preto)
	_legenda = Label.new()
	_legenda.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_legenda.offset_top = 60
	_legenda.offset_left = -400
	_legenda.offset_right = 400
	_legenda.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_legenda.add_theme_font_size_override("font_size", 34)
	_legenda.add_theme_color_override("font_color", Color(1.0, 0.85, 0.5))
	_legenda.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_legenda.add_theme_constant_override("outline_size", 8)
	_legenda.modulate.a = 0.0
	cl.add_child(_legenda)


func _abrir_tela(dur: float) -> void:
	var tw := create_tween()
	tw.tween_property(_preto, "modulate:a", 0.0, dur * (0.2 if _rapida else 1.0))
	await tw.finished


func _fechar_tela(dur: float) -> void:
	var tw := create_tween()
	tw.tween_property(_preto, "modulate:a", 1.0, dur * (0.2 if _rapida else 1.0))
	await tw.finished


func _clarao(cor: Color, forca: float) -> void:
	var f := ColorRect.new()
	f.color = Color(cor.r, cor.g, cor.b, forca)
	f.set_anchors_preset(Control.PRESET_FULL_RECT)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preto.get_parent().add_child(f)
	var tw := create_tween()
	tw.tween_property(f, "modulate:a", 0.0, 0.9)
	tw.tween_callback(f.queue_free)


func _legenda_item(t: String) -> void:
	_legenda.text = t
	var tw := create_tween()
	tw.tween_property(_legenda, "modulate:a", 1.0, 0.4)
	tw.tween_interval(1.8)
	tw.tween_property(_legenda, "modulate:a", 0.0, 0.6)
	_som("item", -4.0)


func _som(nome: String, db: float) -> void:
	var caminho := "res://aventura/sons/%s.wav" % nome
	if not ResourceLoader.exists(caminho):
		return
	var s := AudioStreamPlayer.new()
	s.stream = load(caminho)
	s.volume_db = db
	s.bus = "Efeitos"
	add_child(s)
	s.play()
	s.finished.connect(s.queue_free)


func _foto() -> void:
	if _fotos == "":
		return
	await get_tree().process_frame
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(_fotos + "/cripta_%d.png" % _n_foto)
	_n_foto += 1


# ================================================================ texturas
func _textura_brilho() -> Texture2D:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var d := Vector2(x - 31.5, y - 31.5).length() / 32.0
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a))
	return ImageTexture.create_from_image(img)


func _textura_veias() -> Texture2D:
	# veias de luz numa pedra (linhas ramificadas desenhadas por código)
	var w := 96
	var h := 144
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for k in 9:
		var p := Vector2(w * 0.5, h * 0.55)
		var ang := rng.randf() * TAU
		for passo in 70:
			ang += rng.randf_range(-0.45, 0.45)
			p += Vector2(cos(ang), sin(ang)) * 1.2
			if p.x < 1 or p.y < 1 or p.x >= w - 1 or p.y >= h - 1:
				break
			for oy in [-1, 0, 1]:
				for ox in [-1, 0, 1]:
					var a: float = 1.0 if ox == 0 and oy == 0 else 0.35
					var cx: int = int(p.x) + int(ox)
					var cy: int = int(p.y) + int(oy)
					var old := img.get_pixel(cx, cy)
					img.set_pixel(cx, cy, Color(1, 1, 1, maxf(old.a, a * (1.0 - passo / 80.0))))
	return ImageTexture.create_from_image(img)


func _quad_brilho(cor: Color) -> QuadMesh:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true
	m.albedo_color = cor
	m.albedo_texture = _tex_brilho
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var q := QuadMesh.new()
	q.material = m
	return q
