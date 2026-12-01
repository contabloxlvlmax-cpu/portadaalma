extends Node3D
# Soulgate Aventura — FASE 1: pista de testes de movimento (estilo "caixa de areia").
# Não usa nada do main.gd: só lê os modelos e data/classes.json. O jogo antigo fica intacto.

const HEROI := preload("res://aventura/heroi.gd")
const CAMERA := preload("res://aventura/camera.gd")
const CONTROLES := preload("res://aventura/controles.gd")

const LILAS := Color(0.78, 0.78, 0.92)
const ROSA := Color(0.86, 0.45, 0.5)
const MADEIRA := Color(0.58, 0.4, 0.26)
const PEDRA := Color(0.7, 0.7, 0.74)
const AREIA := Color(0.93, 0.84, 0.62)

var heroi: CharacterBody3D
var camera: Node3D
var controles: Control
var hud: CanvasLayer
var classes: Array = []
var dados_classes: Dictionary = {}
var classe_i := 0
var materiais := {}


func _ready() -> void:
	dados_classes = JSON.parse_string(FileAccess.get_file_as_string("res://data/classes.json"))["classes"]
	classes = dados_classes.keys()
	_luz_e_ceu()
	_chao()
	_pista()
	heroi = HEROI.new()
	heroi.position = Vector3(0, 0.05, 9)
	add_child(heroi)
	heroi.ponto_inicio = heroi.position
	heroi.rumo = PI
	heroi.visual.rotation.y = PI
	_trocar_classe(0)
	camera = CAMERA.new()
	camera.alvo = heroi
	add_child(camera)
	camera.atras_do_heroi()
	_arena()
	_hud()


# ---------------------------------------------------------------- cenário
func _luz_e_ceu() -> void:
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-50.0, -32.0, 0.0)
	sol.light_energy = 1.2  # calibrado no celular (2,6 estourava)
	sol.light_color = Color(1.0, 0.95, 0.86)
	sol.shadow_enabled = true
	sol.directional_shadow_max_distance = 55.0
	add_child(sol)
	var env := Environment.new()
	var ceu_mat := ProceduralSkyMaterial.new()
	ceu_mat.sky_top_color = Color(0.32, 0.55, 0.9)
	ceu_mat.sky_horizon_color = Color(0.78, 0.86, 0.95)
	ceu_mat.ground_horizon_color = Color(0.78, 0.86, 0.95)
	ceu_mat.ground_bottom_color = Color(0.45, 0.55, 0.5)
	var ceu := Sky.new()
	ceu.sky_material = ceu_mat
	ceu.radiance_size = Sky.RADIANCE_SIZE_32
	env.background_mode = Environment.BG_SKY
	env.sky = ceu
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.74, 0.8, 0.95)
	env.ambient_light_energy = 0.62
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.3
	env.fog_enabled = true
	env.fog_light_color = Color(0.78, 0.86, 0.95)
	env.fog_density = 0.0025
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


func _material(cor: Color) -> StandardMaterial3D:
	var chave := cor.to_html()
	if materiais.has(chave):
		return materiais[chave]
	var m := StandardMaterial3D.new()
	m.albedo_color = cor
	m.roughness = 0.9
	materiais[chave] = m
	return m


func _chao() -> void:
	# xadrez verde-menta, igual às pistas de teste
	var img := Image.create(2, 2, false, Image.FORMAT_RGB8)
	img.set_pixel(0, 0, Color(0.55, 0.8, 0.62))
	img.set_pixel(1, 1, Color(0.55, 0.8, 0.62))
	img.set_pixel(1, 0, Color(0.64, 0.87, 0.7))
	img.set_pixel(0, 1, Color(0.64, 0.87, 0.7))
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.uv1_scale = Vector3(60, 60, 1)
	m.roughness = 1.0
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(120, 120)
	mi.mesh = pm
	mi.material_override = m
	add_child(mi)
	var corpo := StaticBody3D.new()
	var f := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(120, 1, 120)
	f.shape = b
	f.position.y = -0.5
	corpo.add_child(f)
	add_child(corpo)


# caixa com colisão: pos = centro da base
func _caixa(pos: Vector3, tam: Vector3, cor: Color, rot_y := 0.0) -> void:
	var corpo := StaticBody3D.new()
	corpo.position = pos + Vector3(0, tam.y * 0.5, 0)
	corpo.rotation.y = rot_y
	var f := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = tam
	f.shape = b
	corpo.add_child(f)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = tam
	mi.mesh = bm
	mi.material_override = _material(cor)
	corpo.add_child(mi)
	add_child(corpo)


func _placa(pos: Vector3, texto: String) -> void:
	var l := Label3D.new()
	l.text = texto
	l.position = pos
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 46
	l.pixel_size = 0.0065
	l.outline_size = 12
	l.modulate = Color(1, 1, 1)
	l.outline_modulate = Color(0.1, 0.1, 0.18)
	l.no_depth_test = false
	add_child(l)


func _pista() -> void:
	# fileira A (z = 0): alturas que dá para passar
	_caixa(Vector3(-15, 0, 0), Vector3(2.4, 0.3, 2.4), AREIA)
	_placa(Vector3(-15, 1.4, 0), "Degrau 0,3 m\nsobe andando")
	_caixa(Vector3(-10, 0, 0), Vector3(2.4, 0.6, 0.25), PEDRA)
	_placa(Vector3(-10, 1.6, 0), "Mureta 0,6 m\npula por cima")
	_caixa(Vector3(-5, 0, 0), Vector3(2.4, 1.1, 0.25), PEDRA)
	_placa(Vector3(-5, 2.1, 0), "Mureta 1,1 m\npula por cima")
	_caixa(Vector3(0, 0, 0), Vector3(2.4, 1.1, 2.4), LILAS)
	_placa(Vector3(0, 2.1, 0), "Bloco 1,1 m\nsobe")
	_caixa(Vector3(5, 0, 0), Vector3(2.4, 1.8, 2.4), LILAS)
	_placa(Vector3(5, 2.8, 0), "Muro 1,8 m\nescala")
	_caixa(Vector3(10, 0, 0), Vector3(2.4, 2.2, 2.4), ROSA)
	_placa(Vector3(10, 3.2, 0), "Muro 2,2 m\nescala")
	_caixa(Vector3(15, 0, 0), Vector3(2.4, 2.6, 2.4), ROSA)
	_placa(Vector3(15, 3.6, 0), "Muro 2,6 m\nescala")
	# fileira B (z = -14): o que o herói recusa ou faz diferente
	_caixa(Vector3(-15, 0, -14), Vector3(2.4, 3.1, 2.4), ROSA)
	_placa(Vector3(-15, 4.1, -14), "Muro 3,1 m\nalto demais")
	_caixa(Vector3(-10, 0, -14), Vector3(0.25, 2.4, 0.25), MADEIRA)
	_placa(Vector3(-10, 3.3, -14), "Poste 2,4 m\nrecusa")
	_caixa(Vector3(-5, 0, -14), Vector3(2.4, 2.4, 2.4), LILAS)
	_caixa(Vector3(-5, 3.0, -14.6), Vector3(2.8, 0.3, 3.6), MADEIRA)
	_caixa(Vector3(-5, 0, -16.2), Vector3(0.3, 3.0, 0.3), MADEIRA)
	_placa(Vector3(-5, 4.0, -14), "Muro 2,4 m + laje\nsem espaço")
	_caixa(Vector3(-1.4, 0, -14), Vector3(0.4, 2.2, 1.6), PEDRA)
	_caixa(Vector3(1.4, 0, -14), Vector3(0.4, 2.2, 1.6), PEDRA)
	_caixa(Vector3(0, 1.25, -14), Vector3(3.2, 0.35, 1.6), MADEIRA)
	_placa(Vector3(0, 2.5, -14), "Passagem baixa 1,25 m\nabaixa")
	# escada até uma plataforma de 2,4 m e um vão para pular
	for i in 8:
		_caixa(Vector3(9, 0, -10.5 - i * 0.45), Vector3(2.0, 0.3 * (i + 1), 0.45), AREIA)
	_caixa(Vector3(9, 0, -15.6), Vector3(3.0, 2.4, 3.0), LILAS)
	_caixa(Vector3(9, 0, -19.6), Vector3(3.0, 2.4, 3.0), LILAS)
	_placa(Vector3(9, 3.6, -12), "Escada e vão de 1 m\npule")
	# trave de 0,2 m entre duas plataformas de 1 m
	_caixa(Vector3(22, 0, 4), Vector3(2.4, 1.0, 2.4), PEDRA)
	_caixa(Vector3(22, 0, -1.6), Vector3(0.2, 1.0, 8.8), MADEIRA)
	_caixa(Vector3(22, 0, -7.2), Vector3(2.4, 1.0, 2.4), PEDRA)
	_placa(Vector3(22, 2.2, -1.6), "Trave 0,2 m\nequilibra")
	# rampa
	var rampa_alt := 2.0
	var rampa_comp := 7.0
	var ang := atan2(rampa_alt, rampa_comp)
	var c := StaticBody3D.new()
	c.position = Vector3(-23, rampa_alt * 0.5 - 0.15, -2)
	c.rotation.x = ang
	var f := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(3.0, 0.3, sqrt(rampa_alt * rampa_alt + rampa_comp * rampa_comp))
	f.shape = b
	c.add_child(f)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = b.size
	mi.mesh = bm
	mi.material_override = _material(AREIA)
	c.add_child(mi)
	add_child(c)
	_caixa(Vector3(-23, 0, -7.0), Vector3(3.0, 2.0, 3.0), LILAS)
	_placa(Vector3(-23, 3.2, -2), "Rampa")


# arena de treino atrás do começo: dois Cavaleiros Sombrios
func _arena() -> void:
	_placa(Vector3(0, 3.2, 33), "Arena de treino\nescudo, aparar e foco")
	for p in [[-3.0, 25.0], [4.0, 28.0]]:
		var e := preload("res://aventura/inimigo.gd").new()
		e.position = Vector3(p[0], 0.1, p[1])
		add_child(e)


# ---------------------------------------------------------------- tela
func _hud() -> void:
	hud = preload("res://aventura/hud.gd").new()
	hud.lugar_id = "pista"
	hud.destinos = [["Vila de Arinar", "res://aventura/arinar.tscn", "icone_mapa"],
		["Salão do Uivo (chefe)", "res://aventura/salao.tscn", "icone_trofeu"]]
	add_child(hud)
	hud.montar(heroi, camera, null, "Pista de testes")
	hud.botao.connect(_botao)
	controles = hud.controles


func _mostrar_aviso(t: String) -> void:
	hud.mostrar_aviso(t)


func _botao(nome: String) -> void:
	match nome:
		"heroi":
			_trocar_classe(classe_i + 1)


func _trocar_classe(i: int) -> void:
	classe_i = posmod(i, classes.size())
	var c: Dictionary = dados_classes[classes[classe_i]]
	heroi.trocar_modelo(str(c.get("modelo", "res://modelos/guardiao.glb")), "res://aventura/modelos/anim/%s.glb" % classes[classe_i])
	if hud:
		_mostrar_aviso(str(c["nome"]))
