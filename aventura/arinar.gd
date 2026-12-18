extends Node3D
# Soulgate Aventura — VILA DE ARINAR "no morro" (kits CC0 da Quaternius + chão/água/céu/grama próprios).
# O relevo, as ruas e as casas vêm de ferramentas/aventura/arinar_plano.py e vila_arinar.py:
#   aventura/dados/arinar_plano.json   (mundo, rio, moradores, inimigos, marcas do mapa)
#   aventura/dados/arinar_altura.bin   (altura do chão a cada 0,5 m, float32)
#   aventura/dados/arinar_colisao.bin  (altura a cada 1 m, para a colisão)
#   aventura/dados/arinar_terreno.bin  (malha do chão já pronta, formato Variant do Godot)
#   aventura/dados/arinar.json         (colisões das construções, portas, luzes, chaminés...)
#   aventura/modelos/arinar/arinar.gltf (casas, muros, escadas, pontes, moinho...)

const HEROI := preload("res://aventura/heroi.gd")
const CAMERA := preload("res://aventura/camera.gd")
const CONTROLES := preload("res://aventura/controles.gd")

const CHUNK := 32.0
# 15/12: outras áreas (ex.: aventura/estrada_leste.gd) herdam este script e trocam só os arquivos
var AREA := "arinar"
# plantas e grama (a Estrada do Leste usa outros valores)
var NAT_CENTRO := Vector2(62, 78)      # meio da vila: a mata fica fora deste raio
var NAT_LIVRE := 62.0
var NAT_ARVORES := 430
var NAT_DENTRO := 34                   # árvores (algumas floridas) dentro da vila
var PINHEIRO_ALTURA := 24.0
var PINHEIRO_CHANCE := 0.25
var GRAMA_CENTRO := Vector2(62, 78)
var GRAMA_RAIO := 118.0
var GRAMA_PASSO := 0.7
var ETAPAS := ["_terreno", "_vila", "_agua", "_rio", "_portal", "_natureza", "_grama", "_moradores", "_heroi", "_inimigos", "_ciclo", "_hud", "_guia", "_missoes", "_prologo"]


func _arq(fim: String) -> String:
	return "res://aventura/dados/%s%s" % [AREA, fim]
const SEMENTE := 7

var ORIGEM := -150.0
var TAM := 400.0
var PASSO := 0.5
var NG := 801                   # pontos da grade de alturas em cada eixo
var AGUA := -1.0
var alturas := PackedFloat32Array()
var plano: Dictionary

var info: Dictionary
var mascara: Image
var ruido_tex: ImageTexture
var ruido := FastNoiseLite.new()
var rng := RandomNumberGenerator.new()
var heroi: CharacterBody3D
var camera: Node3D
var hud: CanvasLayer
var sol: DirectionalLight3D
var env: Environment
var corpo_estatico: StaticBody3D
var caixas: Array = []          # [centro x, z, meia largura x, meia z] para não plantar dentro das construções
var dados_classes: Dictionary = {}
var classes: Array = []
var classe_i := 0
var n_grama := 0
var ceu_mat: ShaderMaterial
var vidros: Array = []
var ciclo: Node
var estado: RefCounted
var pontos_moradores: Array = []
var porta_guilda := Vector2.ZERO     # meio da porta da guilda (1 m para fora da parede)
var porta_normal := Vector2(0, 1)    # para onde a porta da guilda olha (para fora)
var porta_y := 0.0
var entrando := false
var pas_moinho: Node3D
var portal: Array = []               # [x, y, z, dx, dz] (dx, dz = sentido para dentro do portal)
var portal_lado := -1.0
var troncos_nav: Array = []          # troncos das árvores (o guia desvia)
var guia: Node3D                     # guia da missão (aventura/guia.gd)
var javalis: Array = []
var npcs: Dictionary = {}             # moradores por nome (missões e conversas)
var papo_fase: Dictionary = {}        # 14/12: falas soltas que trocam com a fase do prólogo (prologo.gd)
var prologo: Node3D                   # 14/12: festa, incêndio e despedida do prólogo (aventura/prologo.gd)
var missoes: Node                    # motor das missões (aventura/missoes.gd)
# Só a descida narrada. O passeio de câmera livre continua com o mapa inteiro.
var voo_abertura := false
var casas_do_voo: PackedScene
const BAIRRO := Rect2(-6, -6, 144, 192)
var cinema := false                  # abertura narrada: só a vila (sem herói, HUD, moradores e inimigos)


var arvores_floridas: Array = []
var brisa: Node3D
var grama_viva: ShaderMaterial
var lotes_capim: Array[MultiMeshInstance3D] = []
var _passo_anterior := Vector3.INF

func ajustar_paisagem(n: int) -> void:
	var on: bool = preload("res://aventura/graficos.gd").shaders()
	if brisa:
		brisa.qualidade(n if on else 2)
	if grama_viva:
		var fim: float = [48.0,36.0,26.0][n]
		grama_viva.set_shader_parameter("sumir_inicio", [34.0,25.0,17.0][n])
		grama_viva.set_shader_parameter("sumir_fim", fim)
		for lote in lotes_capim:
			lote.visibility_range_end = fim + 3.0
	env.glow_enabled = n == 0 and on      # 17/12: brilho (glow) só no Alto: no celular são várias passadas de desfoque
	sol.shadow_blur = 1.25 if n == 0 else 1.15
	# shaders desligados: névoa e cor como eram antes da revisão de Arinar (14/12)
	env.fog_depth_begin = 19.0 if on else 40.0
	env.fog_depth_curve = 1.55 if on else 1.3
	env.fog_aerial_perspective = 0.42 if on else 0.25
	env.adjustment_contrast = 1.025 if on else 1.04

func _ready() -> void:
	rng.seed = SEMENTE
	ruido.seed = SEMENTE
	ruido.frequency = 0.02
	ruido.fractal_octaves = 3
	info = JSON.parse_string(FileAccess.get_file_as_string(_arq(".json")))
	plano = JSON.parse_string(FileAccess.get_file_as_string(_arq("_plano.json")))
	ORIGEM = float(plano["origem"])
	TAM = float(plano["tam"])
	PASSO = float(plano["passo"])
	NG = int(plano["n"])
	AGUA = float(plano["agua"])
	alturas = FileAccess.get_file_as_bytes(_arq("_altura.bin")).to_float32_array()
	if alturas.size() < NG * NG:
		# 15/12: no APK os arquivos .bin só vão junto se o filtro da exportação pedir (senão a vila fica sem chão)
		push_error("Faltam os arquivos .bin no APK. Na exportação, aba Recursos, em 'Filtros para exportar arquivos que não são recursos', escreva: *.bin, *.json, *.txt")
		alturas.resize(NG * NG)
	# troca para versões mais simples das malhas mais cedo (longe da câmera): bem mais leve no celular
	get_viewport().mesh_lod_threshold = 4.0
	if voo_abertura:
		_luz_e_ceu()
		sol.shadow_enabled = false
		env.glow_enabled = false
		_terreno()
		_vila()
		_achar_porta_guilda()
		_ciclo()
		return
	mascara = (load("res://aventura/texturas/%s_mascara.png" % AREA) as Texture2D).get_image()
	if mascara.is_compressed():
		mascara.decompress()
	_criar_ruido()
	_luz_e_ceu()
	corpo_estatico = StaticBody3D.new()
	add_child(corpo_estatico)
	var t := Time.get_ticks_msec()
	GRAMA_BIN = _arq("_grama.bin")
	for etapa in ETAPAS:
		if OS.get_environment("SEM").contains(etapa.substr(1)):
			continue
		if cinema and etapa in ["_moradores", "_heroi", "_inimigos", "_hud", "_guia", "_missoes", "_prologo"]:
			continue
		call(etapa)
		if OS.is_debug_build():
			print("arinar: %s %d ms" % [etapa, Time.get_ticks_msec() - t])
		t = Time.get_ticks_msec()
	if AREA == "arinar" and ResourceLoader.exists("res://aventura/jardins.res"):
		var jardins := preload("res://aventura/jardins.gd").new()
		jardins.name = "Jardins"
		add_child(jardins)
		jardins.montar(self)
	var nivel := preload("res://aventura/graficos.gd").nivel()
	if info.has("fonte") and info.has("cais"):
		brisa = preload("res://aventura/brisa.gd").new()
		brisa.name = "Brisa"
		add_child(brisa)
		brisa.montar(arvores_floridas, info["fonte"], info["cais"], nivel)
	ajustar_paisagem(nivel)
	if cinema:
		_achar_porta_guilda()
	elif hud and hud.pular_letreiro:
		_chegada.call_deferred()
	if not cinema:
		_musica.call_deferred(hud != null and hud.pular_letreiro)


# músicas feitas pelo usuário no Gemini (13/12/2026): "vila" do lado de cá do rio, "campo" depois da Ponte Velha
# (onde ficam os monstros). Trocam com mistura suave ao atravessar o rio; cada uma continua de onde parou e
# recomeça sozinha quando acaba. Na primeira chegada a da vila espera a fanfarra do título "Vila de Arinar".
const MUSICA_VOL := -9.0
var musicas := {}            # zona -> AudioStreamPlayer
var musica: AudioStreamPlayer
var zona := ""
var _t_zona := 0.0
var _pronta := false

func _musica(depois_da_fanfarra: bool) -> void:
	_criar_ambiente()
	for z in ["vila", "campo"]:
		var mp := AudioStreamPlayer.new()
		var st: AudioStream = load("res://aventura/sons/musica_%s.ogg" % z)
		if st is AudioStreamOggVorbis:
			(st as AudioStreamOggVorbis).loop = true
		mp.stream = st
		mp.volume_db = -40.0
		mp.bus = "Musica"
		mp.add_to_group("musica_cena")
		add_child(mp)
		musicas[z] = mp
	if depois_da_fanfarra:
		await get_tree().create_timer(5.5).timeout
	_pronta = true
	_trocar_musica(_zona_aqui(heroi.global_position, ""))


# lado do rio: distância com sinal até a linha do rio (positivo = lado da vila, negativo = depois da ponte)
func _lado_rio(x: float, z: float) -> float:
	var rio: Array = plano["rio"]
	var melhor := 1e9
	var sinal := 1.0
	for i in rio.size() - 1:
		var ax := float(rio[i][0])
		var az := float(rio[i][1])
		var dx := float(rio[i + 1][0]) - ax
		var dz := float(rio[i + 1][1]) - az
		var t := clampf(((x - ax) * dx + (z - az) * dz) / (dx * dx + dz * dz), 0.0, 1.0)
		var d := Vector2(x - (ax + dx * t), z - (az + dz * t)).length()
		if d < melhor:
			melhor = d
			sinal = 1.0 if dx * (z - az) - dz * (x - ax) > 0.0 else -1.0
	return melhor * sinal


func _zona_aqui(h: Vector3, atual: String) -> String:
	var lado := _lado_rio(h.x, h.z)
	if lado < -5.0:
		return "campo"
	if lado > 5.0:
		return "vila"
	return atual if atual != "" else ("vila" if lado >= 0.0 else "campo")   # em cima da ponte: não fica trocando


func _trocar_musica(nova: String) -> void:
	if nova == zona:
		return
	var velha := zona
	zona = nova
	musica = musicas[nova]
	if not musica.playing:
		musica.play()
	musica.stream_paused = false
	# mistura suave: a que estava tocando vai abaixando devagar (4 s) e a nova começa a subir 1,2 s depois (3,5 s)
	var tw := create_tween()
	if velha != "":
		var mv: AudioStreamPlayer = musicas[velha]
		musica.volume_db = -40.0
		tw.tween_property(mv, "volume_db", -40.0, 4.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(musica, "volume_db", MUSICA_VOL, 3.5).set_delay(1.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_callback(func(): if zona != velha: mv.stream_paused = true)
	else:
		tw.tween_property(musica, "volume_db", MUSICA_VOL, 3.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _atualizar_musica(h: Vector3, delta: float) -> void:
	if not _pronta:
		return
	_t_zona -= delta
	if _t_zona > 0.0:
		return
	_t_zona = 0.5
	_trocar_musica(_zona_aqui(h, zona))


# som ambiente (13/12/2026, ElevenLabs): pássaros e galinhas na vila, vento e insetos no campo, grilos e coruja
# à noite, e o rio fica mais alto quando o herói chega perto da água. Tudo sobe/desce devagar (ambiente.gd).
var amb: Node
var _t_amb := 0.0

func _criar_ambiente() -> void:
	amb = preload("res://aventura/ambiente.gd").new()
	amb.add_to_group("ambiente_cena")
	add_child(amb)
	amb.camada("vila", -15.0)
	amb.camada("campo", -14.0)
	amb.camada("noite", -16.0)
	amb.camada("rio", -11.0)
	_atualizar_ambiente(heroi.global_position, 1.0)


func _atualizar_ambiente(h: Vector3, delta: float) -> void:
	if amb == null:
		return
	_t_amb -= delta
	if _t_amb > 0.0:
		return
	_t_amb = 0.25
	var noite: float = ciclo.noite_fator() if ciclo != null else 0.0
	var z := zona if zona != "" else _zona_aqui(h, "")
	var perto_rio := absf(_lado_rio(h.x, h.z))
	amb.alvo("vila", (1.0 - noite) if z == "vila" else 0.0)
	amb.alvo("campo", (1.0 - noite * 0.7) if z == "campo" else 0.0)
	amb.alvo("noite", noite)
	amb.alvo("rio", clampf(1.0 - (perto_rio - 4.0) / 30.0, 0.0, 1.0))


# primeira vez que sai da Guilda: título grande "Vila de Arinar" com fanfarra
func _chegada() -> void:
	estado.marcos["viu_arinar"] = true
	estado.salvar()
	await get_tree().create_timer(0.9).timeout
	hud.chegada_grande("Vila de Arinar", "onde o rio encontra o morro")


# ---------------------------------------------------------------- utilidades
func _criar_ruido() -> void:
	var fn := FastNoiseLite.new()
	fn.seed = 3
	fn.frequency = 0.012
	fn.fractal_octaves = 4
	# gerado aqui mesmo (NoiseTexture2D usa outra thread e travava o carregamento junto com o .gltf)
	var img := fn.get_seamless_image(256, 256)
	img.generate_mipmaps()
	ruido_tex = ImageTexture.create_from_image(img)


var _pontes_ret: Array = []    # [centro, direção, meio comprimento, meia largura]


# em cima das pontes conta como calçada (nada de árvore/grama em cima do tabuleiro)
func _na_ponte(x: float, z: float) -> bool:
	if _pontes_ret.is_empty() and info.has("pontes"):
		for pt in info["pontes"]:
			var g := deg_to_rad(float(pt[5]))
			_pontes_ret.append([Vector2(float(pt[0]), float(pt[1])), Vector2(cos(g), -sin(g)), float(pt[3]) * 0.5 + 1.0, float(pt[4]) * 0.5 + 1.5])
	for r in _pontes_ret:
		var d: Vector2 = Vector2(x, z) - r[0]
		var dir: Vector2 = r[1]
		if absf(d.dot(dir)) <= r[2] and absf(d.dot(Vector2(-dir.y, dir.x))) <= r[3]:
			return true
	return false


func masc(x: float, z: float) -> Color:
	if _na_ponte(x, z):
		return Color(1, 0, 0, 1)
	var px := clampi(int((x - ORIGEM) / TAM * mascara.get_width()), 0, mascara.get_width() - 1)
	var pz := clampi(int((z - ORIGEM) / TAM * mascara.get_height()), 0, mascara.get_height() - 1)
	return mascara.get_pixel(px, pz)


func altura(x: float, z: float) -> float:
	var fx := (x - ORIGEM) / PASSO
	var fz := (z - ORIGEM) / PASSO
	var ix := clampi(floori(fx), 0, NG - 2)
	var iz := clampi(floori(fz), 0, NG - 2)
	var tx := clampf(fx - ix, 0.0, 1.0)
	var tz := clampf(fz - iz, 0.0, 1.0)
	var i := iz * NG + ix
	var a := lerpf(alturas[i], alturas[i + 1], tx)
	var b := lerpf(alturas[i + NG], alturas[i + NG + 1], tx)
	return lerpf(a, b, tz)


func inclinacao(x: float, z: float) -> float:
	# quanto o chão sobe por metro (0 = plano, 1 = 45°)
	var dx := altura(x + 0.5, z) - altura(x - 0.5, z)
	var dz := altura(x, z + 0.5) - altura(x, z - 0.5)
	return Vector2(dx, dz).length()


func _livre(x: float, z: float, folga: float) -> bool:
	if _cel_caixas.is_empty() and not caixas.is_empty():
		_grade_caixas()
	return _livre_rapido(x, z, folga)


# ---------------------------------------------------------------- luz e céu
func _luz_e_ceu() -> void:
	sol = DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-46.0, -38.0, 0.0)
	sol.light_energy = 1.2
	sol.light_color = Color(1.0, 0.95, 0.85)
	sol.shadow_enabled = true
	sol.shadow_blur = 1.5
	# Mais precisão perto dos pés e transição suave na distância da névoa.
	sol.directional_shadow_max_distance = 32.0
	sol.directional_shadow_split_1 = 0.30
	sol.directional_shadow_fade_start = 0.78
	sol.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS   # 2 camadas (eram 4: o celular desenhava a cena 4x)
	sol.directional_shadow_blend_splits = true
	add_child(sol)
	env = Environment.new()
	ceu_mat = ShaderMaterial.new()
	ceu_mat.shader = load("res://aventura/shaders/ceu.gdshader")
	ceu_mat.set_shader_parameter("ruido", ruido_tex)
	var ceu := Sky.new()
	ceu.sky_material = ceu_mat
	ceu.radiance_size = Sky.RADIANCE_SIZE_32
	# o dia/noite muda o céu a cada 0,4 s: INCREMENTAL espalha o recálculo da luz do céu por vários quadros
	# (QUALITY recalculava tudo de uma vez e o celular engasgava)
	ceu.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.background_mode = Environment.BG_SKY
	env.sky = ceu
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.74, 0.8, 0.95)
	env.ambient_light_energy = 0.62
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.42
	env.glow_bloom = 0.018
	env.glow_hdr_threshold = 1.1
	env.fog_enabled = true
	env.fog_light_color = Color(0.72, 0.82, 0.95)
	# névoa por DISTÂNCIA: limpa até 19 m e fecha de vez em 95 m (a câmera não desenha nada além de 100 m)
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 19.0
	env.fog_depth_end = 95.0
	env.fog_depth_curve = 1.55
	env.fog_density = 1.0
	env.fog_sky_affect = 0.0
	env.fog_aerial_perspective = 0.42
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	env.adjustment_contrast = 1.025
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


# ---------------------------------------------------------------- chão
func _terreno() -> void:
	var m := ShaderMaterial.new()
	if voo_abertura:
		# Mantém o calçamento na chegada. Fora do bairro, o último anel de
		# vértices prolonga o chão até a névoa, sem criar blocos distantes.
		m.shader = Shader.new()
		m.shader.code = """
shader_type spatial;
render_mode specular_disabled;
uniform sampler2D mascara : filter_linear, repeat_disable;
uniform sampler2D grama : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D lajota : source_color, filter_linear_mipmap, repeat_enable;
uniform vec2 inicio;
uniform vec2 fim;
uniform vec2 origem;
uniform float tamanho;
varying vec2 pos;
void vertex() {
	pos = VERTEX.xz;
	vec2 borda = step(pos, inicio + vec2(0.01)) - step(fim - vec2(0.01), pos);
	VERTEX.xz -= borda * 380.0;
	if (length(borda) > 0.0) { VERTEX.y = -15.0; }
}
void fragment() {
	vec3 mapa = texture(mascara, (pos - origem) / tamanho).rgb;
	vec3 fundo = mix(texture(grama, pos * 0.25).rgb, vec3(0.24,0.14,0.08), mapa.g);
	ALBEDO = mix(fundo, texture(lajota, pos * 0.34).rgb, smoothstep(0.3,0.55,mapa.r));
	ROUGHNESS = 0.95;
}"""
		m.set_shader_parameter("inicio", BAIRRO.position)
		m.set_shader_parameter("fim", BAIRRO.end)
		m.set_shader_parameter("origem", Vector2(ORIGEM, ORIGEM))
		m.set_shader_parameter("tamanho", TAM)
		m.set_shader_parameter("mascara", load("res://aventura/texturas/arinar_mascara.png"))
		m.set_shader_parameter("grama", load("res://aventura/texturas/chao_grama.png"))
		m.set_shader_parameter("lajota", load("res://aventura/texturas/chao_lajota.png"))
	else:
		_material_terreno(m)
	_montar_blocos(m)


func _material_terreno(m: ShaderMaterial) -> void:
	m.shader = load("res://aventura/shaders/terreno.gdshader")
	m.set_shader_parameter("mascara", load("res://aventura/texturas/%s_mascara.png" % AREA))
	m.set_shader_parameter("tex_pedra", load("res://aventura/modelos/arinar/tex/T_UnevenBrick_BaseColor.jpg"))
	m.set_shader_parameter("normal_pedra", load("res://aventura/modelos/arinar/tex/T_UnevenBrick_Normal.png"))
	m.set_shader_parameter("ruido", ruido_tex)
	m.set_shader_parameter("tex_grama", load("res://aventura/texturas/chao_grama.png"))
	m.set_shader_parameter("tex_lajota", load("res://aventura/texturas/chao_lajota.png"))
	if ResourceLoader.exists("res://aventura/texturas/rosa.png"):
		m.set_shader_parameter("mosaico", load("res://aventura/texturas/rosa.png"))
		m.set_shader_parameter("usar_mosaico",true)
	m.set_shader_parameter("normal_lajota", load("res://aventura/texturas/chao_lajota_n.png"))
	m.set_shader_parameter("origem", Vector2(ORIGEM, ORIGEM))
	m.set_shader_parameter("tamanho", TAM)
	m.set_shader_parameter("agua", AGUA)


func _montar_blocos(m: ShaderMaterial) -> void:
	# malha pronta (feita pelo arinar_plano.py), em blocos de 48 m: o celular só desenha os que aparecem
	var blocos: Array = bytes_to_var(FileAccess.get_file_as_bytes(_arq("_terreno.bin")))
	for bl in blocos:
		if voo_abertura:
			var canto: Vector3 = bl[0][0]
			if not BAIRRO.has_point(Vector2(canto.x,canto.z)):
				continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = bl[0]
		arr[Mesh.ARRAY_NORMAL] = bl[1]
		arr[Mesh.ARRAY_INDEX] = bl[2]
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mi := MeshInstance3D.new()
		mi.mesh = am
		mi.material_override = m
		if voo_abertura:
			mi.name = "ChaoDoVoo_%d_%d" % [int(bl[0][0].x),int(bl[0][0].z)]
			# Só os lados prolongados pelo sombreador precisam de limites extras.
			var limites := am.get_aabb()
			var inicio := limites.position
			var fim := limites.end
			if inicio.x <= BAIRRO.position.x:
				inicio.x -= 380.0
			if inicio.z <= BAIRRO.position.y:
				inicio.z -= 380.0
			if fim.x >= BAIRRO.end.x:
				fim.x += 380.0
			if fim.z >= BAIRRO.end.y:
				fim.z += 380.0
			inicio.y = minf(-15.0,inicio.y)
			mi.custom_aabb = AABB(inicio, fim-inicio)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # chão não projeta sombra (desenhava o chão 2x)
		add_child(mi)
	if voo_abertura:
		return
	# colisão do chão (1 m de resolução)
	var dados := FileAccess.get_file_as_bytes(_arq("_colisao.bin")).to_float32_array()
	var nc := int(sqrt(float(dados.size())) + 0.5)
	var hm := HeightMapShape3D.new()
	hm.map_width = nc
	hm.map_depth = nc
	hm.map_data = dados
	var f := CollisionShape3D.new()
	f.shape = hm
	f.position = Vector3(ORIGEM + (nc - 1) * 0.5, 0.0, ORIGEM + (nc - 1) * 0.5)
	corpo_estatico.add_child(f)


# ---------------------------------------------------------------- casas
# Cada casa tem uma paleta (o nome do nó vem do vila_arinar.py: "parte_012__ardosia").
# Cores em sRGB: telhado, reboco, madeira (vigas), pedra (térreo), detalhe (portas, venezianas, molduras).
# telhado null = mantém a telha de barro original do kit.
const ESTILOS := {
	"terracota": [null, Color("f3e7cf"), Color("5b3a24"), Color("9a948c"), Color("3e6b3a")],
	"ardosia": [Color("3c5fae"), Color("f5f2ea"), Color("2e2622"), Color("6e7688"), Color("a33a2c")],
	"ocre": [Color("b8572f"), Color("e8c178"), Color("5a3820"), Color("a8997f"), Color("2f5d8a")],
	"carvao": [Color("4a423d"), Color("e2d6bd"), Color("6b4a2e"), Color("6f6a64"), Color("7a2e22")],
	"salmao": [Color("6a4a38"), Color("edbba5"), Color("432e22"), Color("958b84"), Color("4f7240")],
	"musgo": [Color("5e7a43"), Color("e4e0d0"), Color("3d2f25"), Color("7e847a"), Color("8b3a26")],
	"vinho": [Color("8a2c2e"), Color("f0ddba"), Color("4a3122"), Color("9c9080"), Color("2e5f55")],
	"celeste": [Color("b5482f"), Color("c9dce8"), Color("3a2d27"), Color("8a9099"), Color("2f4e7a")],
	"creme": [Color("7b5236"), Color("f7ebd3"), Color("7a5232"), Color("a69c8c"), Color("355e3b")],
	"azul_noite": [Color("2c3a66"), Color("e9e4d8"), Color("3b2a20"), Color("5f6470"), Color("c08a2e")],
	"guilda": [Color("34508f"), Color("f2ede2"), Color("3a2a20"), Color("7a7f8a"), Color("8c2a2a")],
	"moinho": [Color("8a2c2e"), Color("f0e6d2"), Color("5b3a24"), Color("9a948c"), Color("5b3a24")],
}
# material do kit -> [índice na paleta, brilho médio da textura (linear), força, contraste]
const PAPEIS := {
	"MI_RoundTiles": [0, 0.192, 1.0, 1.15],
	"MI_Plaster": [1, 0.352, 1.0, 1.0],
	"MI_WoodTrim": [2, 0.193, 0.85, 1.0],
	"MI_WoodTrim_Wear": [2, 0.193, 0.85, 1.0],
	"MI_UnevenBrick": [3, 0.204, 0.75, 1.05],
	"MI_Brick": [3, 0.249, 0.5, 1.0],
	"MI_WoodTrim__det": [4, 0.193, 0.8, 0.9],
	"MI_WoodTrim_Wear__det": [4, 0.193, 0.8, 0.9],
}


func _vila() -> void:
	var modelo := casas_do_voo
	if modelo == null:
		modelo = load("res://aventura/modelos/%s/%s.gltf" % [AREA, AREA])
	var cena: Node3D = modelo.instantiate()
	casas_do_voo = null
	add_child(cena)
	var fachadas := preload("res://aventura/fachadas.gd").new()
	fachadas.name = "Fachadas"
	add_child(fachadas)
	fachadas.montar(info["casas"])
	vidros.append(fachadas.vidro)
	if not voo_abertura:
		_sombras_simples()
	var variantes := {}
	var shader_casa := load("res://aventura/shaders/casa.gdshader")
	for n in cena.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		# a sombra vem das formas simples (_sombras_simples): metade do trabalho para o celular
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# longe (além de 100 m) a peça da vila nem é desenhada
		if voo_abertura:
			var centro := mi.global_transform * mi.get_aabb().get_center()
			if not BAIRRO.has_point(Vector2(centro.x, centro.z)):
				mi.hide()
				continue
			# A câmera começa a 160 m da Guilda. Usa as versões simplificadas
			# mais cedo à distância, mantendo o detalhe da porta no fim.
			mi.visibility_range_end = 0.0
			mi.lod_bias = 1.0 if "__guilda" in str(mi.name) else 0.38
		else:
			mi.visibility_range_end = 100.0
		var nome_no := str(mi.name)
		if nome_no == "" or not nome_no.contains("__"):
			nome_no = str(mi.get_parent().name)
		var estilo := ""
		if nome_no.contains("__"):
			estilo = nome_no.substr(nome_no.find("__") + 2)
		var paleta: Array = ESTILOS.get(estilo, [])
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s) as StandardMaterial3D
			if mat == null:
				continue
			var nome := mat.resource_name
			var papel: Array = PAPEIS.get(nome, [])
			if not paleta.is_empty() and not papel.is_empty() and paleta[papel[0]] != null:
				var chave_c := estilo + "|" + nome
				if not variantes.has(chave_c):
					var sm := ShaderMaterial.new()
					sm.shader = shader_casa
					sm.set_shader_parameter("textura", mat.albedo_texture)
					sm.set_shader_parameter("tem_relevo", (not voo_abertura or estilo == "guilda") and mat.normal_enabled and mat.normal_texture != null)
					if mat.normal_texture:
						sm.set_shader_parameter("relevo", mat.normal_texture)
					sm.set_shader_parameter("cor", paleta[papel[0]])
					sm.set_shader_parameter("lum_ref", papel[1])
					sm.set_shader_parameter("forca", papel[2])
					sm.set_shader_parameter("contraste", papel[3])
					variantes[chave_c] = sm
				mi.set_surface_override_material(s, variantes[chave_c])
				continue
			var chave := nome
			if not variantes.has(chave):
				var m2 := mat.duplicate() as StandardMaterial3D
				m2.roughness = 0.9
				m2.metallic = 0.0
				m2.metallic_specular = 0.25
				if nome.begins_with("MI_WindowGlass"):
					m2.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
					m2.albedo_color = Color(0.17, 0.22, 0.3)
					m2.roughness = 0.2
					m2.metallic_specular = 0.8
					m2.emission_enabled = true
					m2.emission = Color(1.0, 0.68, 0.32)
					m2.emission_energy_multiplier = 0.0
					vidros.append(m2)
				variantes[chave] = m2
			mi.set_surface_override_material(s, variantes[chave])
	pas_moinho = cena.find_child("moinho_pas", true, false) as Node3D
	if voo_abertura:
		return
	# rampas (escadas): a colisão passa na quina dos degraus
	for r in info.get("rampas", []):
		var a := Vector3(r[0], r[1], r[2])
		var b := Vector3(r[3], r[4], r[5])
		var d := b - a
		var bs := BoxShape3D.new()
		bs.size = Vector3(float(r[6]), 0.3, d.length())
		var f := CollisionShape3D.new()
		f.shape = bs
		var base := Basis.looking_at(d.normalized(), Vector3.UP)
		f.transform = Transform3D(base, (a + b) * 0.5 - base.y * 0.19)
		corpo_estatico.add_child(f)
	# colisões (caixas giradas)
	for c in info["colisoes"]:
		var f := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(c[3], c[4], c[5])
		f.shape = b
		f.position = Vector3(c[0], c[1], c[2])
		f.rotation.y = deg_to_rad(float(c[6]))
		corpo_estatico.add_child(f)
		if float(c[1]) - float(c[4]) * 0.5 < altura(float(c[0]), float(c[2])) + 1.0:
			var g := deg_to_rad(float(c[6]))
			var hx: float = absf(cos(g)) * float(c[3]) * 0.5 + absf(sin(g)) * float(c[5]) * 0.5
			var hz: float = absf(sin(g)) * float(c[3]) * 0.5 + absf(cos(g)) * float(c[5]) * 0.5
			caixas.append([float(c[0]), float(c[2]), hx, hz])


func _sombras_simples() -> void:
	# caixas (paredes, muros, barracas) + telhados em prisma + telhados de torre em pirâmide,
	# desenhados só na sombra
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for c in info["colisoes"]:
		var t := Transform3D(Basis(Vector3.UP, deg_to_rad(float(c[6]))), Vector3(c[0], c[1], c[2]))
		var h := Vector3(c[3], c[4], c[5]) * 0.5
		if is_equal_approx(float(c[4]), 2.4):
			continue   # caixa do beiral (o prisma do telhado faz essa sombra)
		var v := []
		for k in 8:
			v.append(t * Vector3(h.x * (1 if k & 1 else -1), h.y * (1 if k & 2 else -1), h.z * (1 if k & 4 else -1)))
		for f in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]:
			for i in [0, 1, 2, 0, 2, 3]:
				st.add_vertex(v[f[i]])
	for c in info["casas"]:
		var t := Transform3D(Basis(Vector3.UP, deg_to_rad(float(c[4]))), Vector3(c[0], 0, c[1]))
		var w: float = float(c[2]) * 0.5 + 0.6
		var d: float = float(c[3]) * 0.5 + 0.5
		var y0: float = float(c[5]) - 0.6
		var y1: float = float(c[5]) + float(c[6])
		var p := [t * Vector3(-w, y0, -d), t * Vector3(w, y0, -d), t * Vector3(0, y1, -d),
				t * Vector3(-w, y0, d), t * Vector3(w, y0, d), t * Vector3(0, y1, d)]
		for tri in [[0, 2, 1], [3, 4, 5], [0, 3, 5], [0, 5, 2], [1, 2, 5], [1, 5, 4]]:
			for i in tri:
				st.add_vertex(p[i])
	for c in info["torres"]:
		var base := Vector3(c[0], float(c[2]) - 0.5, c[1])
		var topo := base + Vector3(0, 7.2, 0)
		var q := [base + Vector3(-2.8, 0, -2.8), base + Vector3(2.8, 0, -2.8), base + Vector3(2.8, 0, 2.8), base + Vector3(-2.8, 0, 2.8)]
		for k in 4:
			st.add_vertex(q[k])
			st.add_vertex(q[(k + 1) % 4])
			st.add_vertex(topo)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	var m := StandardMaterial3D.new()
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	add_child(mi)


func _agua() -> void:
	var praca := preload("res://aventura/praca_arinar.gd").new()
	praca.name = "PracaArinar"
	add_child(praca)
	praca.montar(info)
	var f: Array = info["fonte"]
	var centro := Vector2(f[0], f[1])
	var y0 := float(f[2])
	for p in [[2.95, 0.62, 2.9], [1.22, 1.82, 1.2]]:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = p[0]
		cm.bottom_radius = p[0]
		cm.height = 0.04
		cm.radial_segments = 24
		cm.rings = 1
		mi.mesh = cm
		var m := ShaderMaterial.new()
		m.shader = load("res://aventura/shaders/agua.gdshader")
		m.set_shader_parameter("ruido", ruido_tex)
		m.set_shader_parameter("centro", centro)
		m.set_shader_parameter("raio", p[2])
		mi.material_override = m
		mi.position = Vector3(centro.x, y0 + p[1], centro.y)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	# jato d'água caindo da bacia de cima
	var gotas := CPUParticles3D.new()
	gotas.amount = 70
	gotas.lifetime = 0.9
	gotas.position = Vector3(centro.x, y0 + 2.75, centro.y)
	gotas.direction = Vector3(0, 1, 0)
	gotas.spread = 35.0
	gotas.initial_velocity_min = 1.2
	gotas.initial_velocity_max = 2.0
	gotas.gravity = Vector3(0, -9.0, 0)
	gotas.scale_amount_min = 0.5
	gotas.scale_amount_max = 1.0
	var qm := QuadMesh.new()
	qm.size = Vector2(0.07, 0.12)
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	gm.albedo_color = Color(0.85, 0.95, 1.0, 0.8)
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.material = gm
	gotas.mesh = qm
	add_child(gotas)


# ---------------------------------------------------------------- portal do Salão do Uivo (névoa entre duas torres)
func _portal() -> void:
	portal = info.get("portal", [])
	if portal.is_empty():
		return
	var c := Vector3(portal[0], portal[1], portal[2])
	var d := Vector3(portal[3], 0, portal[4])
	var nevoa := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(4.6, 5.6)
	nevoa.mesh = q
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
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
	vec2 uv = UV * vec2(3.0, 3.4);
	float n = ruido(uv + vec2(TIME * 0.25, -TIME * 0.4)) * 0.55 + ruido(uv * 2.3 - vec2(TIME * 0.5, TIME * 0.2)) * 0.45;
	float borda = smoothstep(0.0, 0.1, UV.x) * smoothstep(1.0, 0.9, UV.x) * smoothstep(0.0, 0.06, UV.y) * smoothstep(1.0, 0.85, UV.y);
	ALBEDO = mix(vec3(0.7, 0.72, 0.8), vec3(1.0, 0.62, 0.4), n * 0.35);
	ALPHA = clamp((0.18 + n * 0.55) * borda, 0.0, 0.72);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	nevoa.material_override = mat
	nevoa.position = c + Vector3(0, 2.8, 0)
	nevoa.rotation.y = atan2(d.x, d.z)
	nevoa.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(nevoa)
	var placa := Label3D.new()
	placa.text = "Salão do Uivo"
	var fv := FontVariation.new()
	fv.base_font = load("res://aventura/interface/fontes/Cinzel.ttf")
	fv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 700}
	placa.font = fv
	placa.font_size = 64
	placa.pixel_size = 0.006
	placa.outline_size = 10
	placa.modulate = Color(1.0, 0.72, 0.5)
	placa.outline_modulate = Color(0.1, 0.04, 0.02)
	placa.position = c + Vector3(0, 6.2, 0) - d * 0.56
	placa.rotation.y = atan2(-d.x, -d.z)
	add_child(placa)


# ---------------------------------------------------------------- rio
func _rio() -> void:
	# fita de água ao longo do rio (mais larga que o leito: as beiradas somem embaixo do barranco)
	var pts: Array = plano["rio"]
	var meia := float(plano["rio_larg"]) * 0.5 + 4.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ao_longo := 0.0
	var ant := Vector2(pts[0][0], pts[0][1])
	var lados: Array = []
	for i in pts.size():
		var p := Vector2(pts[i][0], pts[i][1])
		var a := Vector2(pts[maxi(i - 1, 0)][0], pts[maxi(i - 1, 0)][1])
		var b := Vector2(pts[mini(i + 1, pts.size() - 1)][0], pts[mini(i + 1, pts.size() - 1)][1])
		var dir := (b - a).normalized()
		var lado := Vector2(-dir.y, dir.x)
		ao_longo += p.distance_to(ant)
		ant = p
		lados.append([p, lado, ao_longo])
	for i in lados.size() - 1:
		var q0: Array = lados[i]
		var q1: Array = lados[i + 1]
		var v := []
		for q in [q0, q1]:
			for sg in [-1.0, 1.0]:
				var w: Vector2 = q[0] + q[1] * meia * sg
				v.append([Vector3(w.x, AGUA, w.y), Vector2(q[2], meia * sg)])
		for k in [0, 2, 1, 1, 2, 3]:
			st.set_uv(v[k][1])
			st.set_normal(Vector3.UP)
			st.add_vertex(v[k][0])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = load("res://aventura/shaders/rio.gdshader")
	m.set_shader_parameter("ruido", ruido_tex)
	m.set_shader_parameter("meia_largura", meia)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


# ---------------------------------------------------------------- plantas e pedras
var malhas := {}


func _natureza() -> void:
	var cena: Node3D = load("res://aventura/modelos/natureza/natureza.gltf").instantiate()
	for n in cena.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var mesh := mi.mesh.duplicate() as ArrayMesh
		for s in mesh.get_surface_count():
			var mat := mesh.surface_get_material(s) as StandardMaterial3D
			if mat == null:
				continue
			var nome := mat.resource_name
			if OS.get_environment("FOLHA_PADRAO") == "" and (nome.contains("Leaves") or nome.contains("Leaf") or nome.contains("Flowers") or nome.contains("Grass")):
				var sm := ShaderMaterial.new()
				sm.shader = load("res://aventura/shaders/folhagem.gdshader")
				sm.set_shader_parameter("textura", mat.albedo_texture)
				sm.set_shader_parameter("cor", mat.albedo_color)
				sm.set_shader_parameter("altura_ref", 6.0 if str(mi.name).contains("Tree") or str(mi.name).contains("Pine") else 1.2)
				mesh.surface_set_material(s, sm)
			else:
				var m2 := mat.duplicate() as StandardMaterial3D
				m2.roughness = 1.0
				m2.metallic_specular = 0.2
				mesh.surface_set_material(s, m2)
		malhas[str(mi.name)] = mesh
	cena.free()

	# variantes floridas (rosa e lilás) para dentro da vila
	for v in [["CommonTree_3", "Cerejeira", Color(1.0, 0.48, 0.46, 0.94)], ["CommonTree_2", "Lilas", Color(0.8, 0.62, 1.0, 0.8)]]:
		var orig: ArrayMesh = malhas[v[0]]
		var nova := orig.duplicate() as ArrayMesh
		for s2 in nova.get_surface_count():
			var mt := nova.surface_get_material(s2)
			if mt is ShaderMaterial:
				var m3 := (mt as ShaderMaterial).duplicate() as ShaderMaterial
				m3.set_shader_parameter("tinta", v[2])
				nova.surface_set_material(s2, m3)
		malhas[v[1]] = nova
	_grade_caixas()

	var comuns := ["CommonTree_1", "CommonTree_2", "CommonTree_3", "CommonTree_4", "CommonTree_5"]
	var pinheiros := ["Pine_1", "Pine_2", "Pine_3"]
	var listas := {}
	for k in malhas.keys():
		listas[k] = []
	var troncos: Array = []
	var centro := NAT_CENTRO
	# bosques em volta (manchas de mata pelo ruído); pinheiros no alto
	var tentativas := 0
	var n_arv := 0
	while n_arv < NAT_ARVORES and tentativas < 9000:
		tentativas += 1
		var x := rng.randf_range(ORIGEM + 15.0, ORIGEM + TAM - 15.0)
		var z := rng.randf_range(ORIGEM + 15.0, ORIGEM + TAM - 15.0)
		var dv := Vector2(x, z).distance_to(centro)
		if dv < NAT_LIVRE:
			continue
		var mata := ruido.get_noise_2d(x * 0.6, z * 0.6)
		if mata < -0.12 + 0.1 * smoothstep(60.0, 160.0, dv) * -1.0:
			continue
		var h := altura(x, z)
		if h > 62.0 or not _pode_plantar(x, z, 3.0, 0.85):
			continue
		var k: String = pinheiros[rng.randi() % 3] if (h > PINHEIRO_ALTURA or rng.randf() < PINHEIRO_CHANCE) else comuns[rng.randi() % 5]
		_add(listas[k], x, z, rng.randf_range(0.9, 1.45))
		troncos.append(Vector2(x, z))
		n_arv += 1
	# árvores dentro da vila (algumas floridas), em cantos gramados
	tentativas = 0
	var dentro := 0
	while dentro < NAT_DENTRO and tentativas < 4000:
		tentativas += 1
		var x := rng.randf_range(centro.x - 62.0, centro.x + 62.0)
		var z := rng.randf_range(centro.y - 68.0, centro.y + 62.0)
		if Vector2(x, z).distance_to(centro) > 64.0:
			continue
		var m := masc(x, z)
		if m.r > 0.05 or m.g > 0.05 or m.b > 0.05 or not _pode_plantar(x, z, 3.2, 0.6):
			continue
		var r := rng.randf()
		var k: String = "Cerejeira" if r < 0.3 else ("Lilas" if r < 0.42 else comuns[rng.randi() % 5])
		_add(listas[k], x, z, rng.randf_range(0.75, 1.05))
		troncos.append(Vector2(x, z))
		if k == "Cerejeira" or k == "Lilas":
			arvores_floridas.append([listas[k].back(), k == "Lilas"])
		dentro += 1
	# arbustos e flores encostados nas casas
	for c in info["casas"]:
		var g := deg_to_rad(float(c[4]))
		for k2 in 5:
			var lx := rng.randf_range(-1.0, 1.0) * (float(c[2]) * 0.5 + 0.8)
			var lz := rng.randf_range(-1.0, 1.0) * (float(c[3]) * 0.5 + 0.8)
			if rng.randf() < 0.5:
				lx = signf(lx) * (float(c[2]) * 0.5 + 0.8)
			else:
				lz = signf(lz) * (float(c[3]) * 0.5 + 0.8)
			if lz > float(c[3]) * 0.5:
				continue      # não na frente da porta
			var x: float = float(c[0]) + lx * cos(g) + lz * sin(g)
			var z: float = float(c[1]) - lx * sin(g) + lz * cos(g)
			var m := masc(x, z)
			if m.r > 0.2 or m.g > 0.35 or absf(altura(x, z) - float(c[7])) > 0.3:
				continue
			var tipo: String = ["Bush_Common", "Bush_Common_Flowers", "Flower_3_Group", "Flower_4_Group", "Fern_1"][rng.randi() % 5]
			_add(listas[tipo], x, z, rng.randf_range(0.7, 1.0))
	# flores, trevos e plantinhas soltas na grama; pedrinhas nas estradas de terra
	for k3 in 2600:
		var x := centro.x + rng.randf_range(-125.0, 125.0)
		var z := centro.y + rng.randf_range(-125.0, 125.0)
		var m := masc(x, z)
		if m.r > 0.1 or m.b > 0.1 or altura(x, z) < AGUA + 0.9 or inclinacao(x, z) > 0.7 or not _livre(x, z, 0.6):
			continue
		var tipo: String
		var esc := 1.0
		if m.g > 0.3:
			tipo = ["Pebble_Round_1", "Pebble_Round_2", "Pebble_Square_1"][rng.randi() % 3]
			esc = rng.randf_range(0.8, 1.6)
		else:
			var r := rng.randf()
			if r < 0.25:
				tipo = "Flower_3_Single"
			elif r < 0.4:
				tipo = "Clover_1"
			elif r < 0.55:
				tipo = "Plant_1"
			elif r < 0.65:
				tipo = "Plant_7"
			elif r < 0.75:
				tipo = "Fern_1"
			elif r < 0.88:
				tipo = "Grass_Wispy_Short"
			elif r < 0.93:
				tipo = "Mushroom_Common"
			else:
				tipo = ["Bush_Common", "Bush_Common_Flowers"][rng.randi() % 2]
		_add(listas[tipo], x, z, esc * rng.randf_range(0.8, 1.15))
	# capim alto na beira do rio
	for q in plano["rio"]:
		for k4 in 3:
			var ang := rng.randf() * TAU
			var dd := float(plano["rio_larg"]) * 0.5 + rng.randf_range(0.8, 4.0)
			var x: float = float(q[0]) + cos(ang) * dd
			var z: float = float(q[1]) + sin(ang) * dd
			var h := altura(x, z)
			if h < AGUA + 0.15 or h > AGUA + 2.5 or not _livre(x, z, 0.5):
				continue
			_add(listas[["Grass_Wispy_Short", "Fern_1", "Plant_7"][rng.randi() % 3]], x, z, rng.randf_range(1.0, 1.6))
	# pedras nos barrancos (deixam o morro rochoso) e soltas no campo
	tentativas = 0
	var n_ped := 0
	while n_ped < 170 and tentativas < 12000:   # 13/12: eram 260 (o usuário achou pedra demais)
		tentativas += 1
		var x := rng.randf_range(ORIGEM + 20.0, ORIGEM + TAM - 20.0)
		var z := rng.randf_range(ORIGEM + 20.0, ORIGEM + TAM - 20.0)
		var inc := inclinacao(x, z)
		var m := masc(x, z)
		if m.r > 0.1 or m.g > 0.2 or m.b > 0.05 or not _livre(x, z, 1.5):
			continue
		var esc := 0.0
		if inc > 0.62 and altura(x, z) > AGUA + 0.5:
			esc = rng.randf_range(1.0, 1.8)      # 13/12: eram até 3,2x ("pedras gigantes em lugares aleatórios")
		elif rng.randf() < 0.06 and Vector2(x, z).distance_to(centro) > 50.0:
			esc = rng.randf_range(0.5, 1.2)
		else:
			continue
		# pedra no barranco: assenta pelo ponto mais baixo em volta (senão fica flutuando no lado de baixo)
		var hmin := altura(x, z)
		var na_agua := false
		for k4 in 6:
			var a4 := TAU * k4 / 6.0
			var h4 := altura(x + cos(a4) * esc * 0.7, z + sin(a4) * esc * 0.7)
			hmin = minf(hmin, h4)
			if h4 < AGUA + 0.3:
				na_agua = true
		if na_agua:
			continue
		var b := Basis(Vector3.UP, rng.randf() * TAU).rotated(Vector3(1, 0, 0), rng.randf_range(-0.3, 0.3)).scaled(Vector3.ONE * esc)
		listas[["Rock_Medium_1", "Rock_Medium_2", "Rock_Medium_3"][rng.randi() % 3]].append(Transform3D(b, Vector3(x, minf(altura(x, z) - 0.25 * esc, hmin - 0.1 * esc), z)))
		n_ped += 1
	for k in listas.keys():
		if listas[k].size() > 0:
			var grande: bool = k.contains("Tree") or k.contains("Pine") or k.contains("Bush") or k.contains("Rock_") or k == "Cerejeira" or k == "Lilas"
			var arvore: bool = k.contains("Tree") or k.contains("Pine") or k == "Cerejeira" or k == "Lilas"
			_espalhar(malhas[k], listas[k], 95.0 if arvore else (60.0 if grande else 40.0), grande)
	# troncos das árvores bloqueiam o herói
	troncos_nav = troncos
	for t in troncos:
		var f := CollisionShape3D.new()
		var cs := CylinderShape3D.new()
		cs.radius = 0.45
		cs.height = 4.0
		f.shape = cs
		f.position = Vector3(t.x, altura(t.x, t.y) + 2.0, t.y)
		corpo_estatico.add_child(f)


var _cel_caixas := {}


func _grade_caixas() -> void:
	_cel_caixas.clear()
	for c in caixas:
		for cx in range(floori((c[0] - c[2]) / 8.0), floori((c[0] + c[2]) / 8.0) + 1):
			for cz in range(floori((c[1] - c[3]) / 8.0), floori((c[1] + c[3]) / 8.0) + 1):
				var k := Vector2i(cx, cz)
				if not _cel_caixas.has(k):
					_cel_caixas[k] = []
				_cel_caixas[k].append(c)


func _livre_rapido(x: float, z: float, folga: float) -> bool:
	for cx in range(floori((x - folga) / 8.0), floori((x + folga) / 8.0) + 1):
		for cz in range(floori((z - folga) / 8.0), floori((z + folga) / 8.0) + 1):
			for c in _cel_caixas.get(Vector2i(cx, cz), []):
				if absf(x - c[0]) < c[2] + folga and absf(z - c[1]) < c[3] + folga:
					return false
	return true


func _pode_plantar(x: float, z: float, folga: float, max_incl: float) -> bool:
	var m := masc(x, z)
	if m.r > 0.1 or m.g > 0.15 or m.b > 0.1:
		return false
	if altura(x, z) < AGUA + 1.0 or inclinacao(x, z) > max_incl:
		return false
	return _livre_rapido(x, z, folga)


func _add(lista: Array, x: float, z: float, esc: float) -> void:
	var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * esc)
	lista.append(Transform3D(b, Vector3(x, altura(x, z) - 0.05, z)))


# monta o buffer do MultiMesh de uma vez (12 floats por planta + 4 de cor): muito mais rápido no celular
func _buffer(itens: Array, com_cor: bool) -> PackedFloat32Array:
	var passo := 16 if com_cor else 12
	var b := PackedFloat32Array()
	b.resize(itens.size() * passo)
	var i := 0
	for it in itens:
		var t: Transform3D = it[0] if com_cor else it
		var bs := t.basis
		b[i] = bs.x.x; b[i + 1] = bs.y.x; b[i + 2] = bs.z.x; b[i + 3] = t.origin.x
		b[i + 4] = bs.x.y; b[i + 5] = bs.y.y; b[i + 6] = bs.z.y; b[i + 7] = t.origin.y
		b[i + 8] = bs.x.z; b[i + 9] = bs.y.z; b[i + 10] = bs.z.z; b[i + 11] = t.origin.z
		if com_cor:
			var c: Color = it[1]
			b[i + 12] = c.r; b[i + 13] = c.g; b[i + 14] = c.b; b[i + 15] = c.a
		i += passo
	return b


func _espalhar(mesh: Mesh, lista: Array, alcance: float, sombra := true) -> void:
	# 17/12: distância de desenho conforme os gráficos (Médio 80%, Leve 62%); no Leve as plantas não fazem sombra
	var gq: int = preload("res://aventura/graficos.gd").nivel()
	alcance *= preload("res://aventura/graficos.gd").ALCANCE[gq]
	if gq == 2:
		sombra = false
	# separa por pedaços do mapa: o celular só desenha os pedaços que aparecem na tela
	var grupos := {}
	for t in lista:
		var k := Vector2i(floori(t.origin.x / CHUNK), floori(t.origin.z / CHUNK))
		if not grupos.has(k):
			grupos[k] = []
		grupos[k].append(t)
	for k in grupos.keys():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = grupos[k].size()
		mm.buffer = _buffer(grupos[k], false)
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.visibility_range_end = alcance
		mmi.visibility_range_end_margin = 6.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		if not sombra:
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)


# ---------------------------------------------------------------- grama com vento
func _tufo() -> ArrayMesh:
	# tufo com 6 folhas curvas (2 segmentos cada) = 24 triângulos (eram 9 x 3 = 54: pesava demais no celular)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := RandomNumberGenerator.new()
	r.seed = 11
	for i in 6:
		var ang := r.randf() * TAU
		var raio_b := r.randf_range(0.0, 0.2)
		var off := Vector3(cos(ang * 1.7) * raio_b, 0, sin(ang * 1.7) * raio_b)
		var h := r.randf_range(0.3, 0.72) * (1.0 - raio_b * 1.2)
		var w := r.randf_range(0.06, 0.095)
		var lado := Vector3(cos(ang), 0, sin(ang)) * w
		var frente := Vector3(-sin(ang), 0, cos(ang)) * r.randf_range(0.08, 0.22)
		var pts := []
		for k in 3:
			var f := float(k) / 2.0
			var c := off + Vector3(0, h * f, 0) + frente * f * f
			var lw := lado * (1.0 - f * 0.95)
			pts.append([c - lw, c + lw, f])
		for k in 2:
			var a0: Array = pts[k]
			var a1: Array = pts[k + 1]
			for v in [[a0[0], a0[2]], [a0[1], a0[2]], [a1[1], a1[2]], [a0[0], a0[2]], [a1[1], a1[2]], [a1[0], a1[2]]]:
				st.set_color(Color(v[1], 0, 0))
				st.set_normal(Vector3.UP)
				st.add_vertex(v[0])
	return st.commit()


func _flor() -> ArrayMesh:
	# florzinha: caule fino + 5 pétalas (UV.x = 1 nas pétalas: a cor vem da instância)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := 0.42
	for v in [Vector3(-0.012, 0, 0), Vector3(0.012, 0, 0), Vector3(0, h, 0.02)]:
		st.set_uv(Vector2(0, v.y / h))
		st.set_normal(Vector3.UP)
		st.add_vertex(v)
	var topo := Vector3(0, h, 0.02)
	for k in 5:
		var a0 := TAU * k / 5.0
		var a1 := a0 + TAU / 10.0
		var a2 := a0 - TAU / 10.0
		var pe := topo + Vector3(cos(a0), 0.25, sin(a0)) * 0.075
		for v in [topo, topo + Vector3(cos(a1), 0.1, sin(a1)) * 0.035, pe, topo, pe, topo + Vector3(cos(a2), 0.1, sin(a2)) * 0.035]:
			st.set_uv(Vector2(1, 1))
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
	return st.commit()


func _grama() -> void:
	var mesh := _tufo()
	var m := ShaderMaterial.new()
	grama_viva = m
	m.shader = load("res://aventura/shaders/grama.gdshader")
	m.set_shader_parameter("ruido", ruido_tex)
	# 13/12: a grama surgia a 18-27 m (via ela "brotando" perto do herói). Agora bem mais longe, conforme os gráficos.
	var gq: int = preload("res://aventura/graficos.gd").nivel()
	var g_ini: float = [34.0, 25.0, 17.0][gq]
	var g_fim: float = [48.0, 36.0, 26.0][gq]
	m.set_shader_parameter("sumir_inicio", g_ini)
	m.set_shader_parameter("sumir_fim", g_fim)
	mesh.surface_set_material(0, m)
	var flor := _flor()
	var mf := ShaderMaterial.new()
	mf.shader = load("res://aventura/shaders/flor.gdshader")
	mf.set_shader_parameter("ruido", ruido_tex)
	flor.surface_set_material(0, mf)
	# 13/12: a grama é sempre igual (semente fixa): vem pronta de dados/arinar_grama.bin (gerado aqui com
	# GERAR_GRAMA=1). Antes o celular calculava 43 mil tufos toda vez que entrava na vila.
	var cache := _ler_grama()
	if not cache.is_empty():
		n_grama = int(cache["n"])
		_instalar(mesh, cache["grama"], g_fim + 3.0, false, false)
		_instalar(flor, cache["flores"], g_fim - 4.0, true, false)
		rng.state = int(cache["rng"])
		return
	var lista: Array = []
	var flores: Array = []
	var cores_flor := [Color(0.86, 0.16, 0.14), Color(0.42, 0.36, 0.95), Color(0.97, 0.95, 0.9), Color(0.98, 0.8, 0.2), Color(0.9, 0.45, 0.75)]
	var passo := GRAMA_PASSO          # era 0.6 (grama densa demais pesava no celular)
	var centro := GRAMA_CENTRO
	var raio := GRAMA_RAIO
	var x := centro.x - raio
	while x < centro.x + raio:
		var z := centro.y - raio
		while z < centro.y + raio:
			var px := x + rng.randf_range(-0.28, 0.28)
			var pz := z + rng.randf_range(-0.28, 0.28)
			var dv := Vector2(px, pz).distance_to(centro)
			var ok := dv < raio
			if ok and dv > 72.0 and rng.randf() < 0.5:
				ok = false
			if ok:
				var mk := masc(px, pz)
				var lim := rng.randf_range(0.15, 0.45)
				if mk.r > lim * 0.6 or mk.g > lim or mk.b > 0.05:
					ok = false
			if ok:
				var h := altura(px, pz)
				if h < AGUA + 0.7 or inclinacao(px, pz) > 0.75:
					ok = false
				else:
					var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1, rng.randf_range(0.75, 1.35), 1))
					lista.append(Transform3D(b, Vector3(px, h - 0.02, pz)))
					# canteiros de flores (manchas pelo ruído), algumas soltas
					var mancha := ruido.get_noise_2d(px * 2.2, pz * 2.2)
					if (mancha > 0.32 and rng.randf() < 0.55) or rng.randf() < 0.025:
						var k := int(absf(ruido.get_noise_2d(px * 0.7 + 50.0, pz * 0.7)) * 13.0) % cores_flor.size()
						if rng.randf() < 0.25:
							k = rng.randi() % cores_flor.size()
						var fx := px + rng.randf_range(-0.2, 0.2)
						var fz := pz + rng.randf_range(-0.2, 0.2)
						var bf := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.8, 1.3))
						flores.append([Transform3D(bf, Vector3(fx, altura(fx, fz) - 0.02, fz)), cores_flor[k]])
			z += passo
		x += passo
	n_grama = lista.size()
	var gg := _grupos(lista, false)
	var gf := _grupos(flores, true)
	_instalar(mesh, gg, g_fim + 3.0, false, false)
	_instalar(flor, gf, g_fim - 4.0, true, false)
	if OS.get_environment("GERAR_GRAMA") != "":
		_gravar_grama(gg, gf, n_grama)


var GRAMA_BIN := "res://aventura/dados/arinar_grama.bin"   # a área nova troca no _ready
const GRAMA_VERSAO := 1

func _gravar_grama(gg: Dictionary, gf: Dictionary, n: int) -> void:
	var f := FileAccess.open_compressed(ProjectSettings.globalize_path(GRAMA_BIN), FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	f.store_32(GRAMA_VERSAO)
	f.store_32(n)
	f.store_64(rng.state)
	for g in [gg, gf]:
		f.store_32(g.size())
		for k in g:
			f.store_32(k.x + 1000)
			f.store_32(k.y + 1000)
			f.store_32(int(g[k][0]))
			var bytes: PackedByteArray = (g[k][1] as PackedFloat32Array).to_byte_array()
			f.store_32(bytes.size())
			f.store_buffer(bytes)
	f.close()
	print("arinar: grama gravada em ", GRAMA_BIN)


func _ler_grama() -> Dictionary:
	if OS.get_environment("GERAR_GRAMA") != "" or not FileAccess.file_exists(GRAMA_BIN):
		return {}
	var f := FileAccess.open_compressed(GRAMA_BIN, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f == null or f.get_32() != GRAMA_VERSAO:
		return {}
	var r := {"n": f.get_32(), "rng": f.get_64()}
	for nome in ["grama", "flores"]:
		var g := {}
		var ng := f.get_32()
		for i in ng:
			var k := Vector2i(int(f.get_32()) - 1000, int(f.get_32()) - 1000)
			var cnt := f.get_32()
			var tam := f.get_32()
			g[k] = [cnt, f.get_buffer(tam).to_float32_array()]
		r[nome] = g
	f.close()
	return r


# separa por pedaços do mapa (o celular só desenha os pedaços que aparecem na tela) e já monta os buffers
func _grupos(lista: Array, com_cor: bool) -> Dictionary:
	var por := {}
	for t in lista:
		var o: Vector3 = (t[0] as Transform3D).origin if com_cor else (t as Transform3D).origin
		var k := Vector2i(floori(o.x / CHUNK), floori(o.z / CHUNK))
		if not por.has(k):
			por[k] = []
		por[k].append(t)
	var g := {}
	for k in por:
		g[k] = [por[k].size(), _buffer(por[k], com_cor)]
	return g


func _instalar(mesh: Mesh, grupos: Dictionary, alcance: float, com_cor: bool, sombra: bool) -> void:
	for k in grupos:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = com_cor
		mm.mesh = mesh
		var qtd := int(grupos[k][0])
		var buf: PackedFloat32Array = grupos[k][1]
		if preload("res://aventura/graficos.gd").nivel() == 2 and qtd > 8:
			# 17/12: Leve = metade dos tufos (pula um sim, um não)
			var tam := 16 if com_cor else 12
			var novo := PackedFloat32Array()
			novo.resize((qtd + 1) / 2 * tam)
			var j := 0
			for i in range(0, qtd, 2):
				for c in tam:
					novo[j * tam + c] = buf[i * tam + c]
				j += 1
			qtd = j
			novo.resize(qtd * tam)
			buf = novo
		mm.instance_count = qtd
		mm.buffer = buf
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		if not com_cor:
			lotes_capim.append(mmi)
		mmi.visibility_range_end = alcance
		mmi.visibility_range_end_margin = 6.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		if not sombra:
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)


func _espalhar_cor(mesh: Mesh, lista: Array, alcance: float) -> void:
	var grupos := {}
	for t in lista:
		var k := Vector2i(floori(t[0].origin.x / CHUNK), floori(t[0].origin.z / CHUNK))
		if not grupos.has(k):
			grupos[k] = []
		grupos[k].append(t)
	for k in grupos.keys():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = grupos[k].size()
		mm.buffer = _buffer(grupos[k], true)
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.visibility_range_end = alcance
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)


# ---------------------------------------------------------------- moradores
func _moradores() -> void:
	var dm: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/moradores.json"))
	for d in dm["moradores"]:
		var traje := "res://aventura/modelos/trajes/" + str(d["modelo"]).get_file()
		var cena: PackedScene = load(traje if ResourceLoader.exists(traje) else str(d["modelo"]))
		if cena == null:
			continue
		var no: Node3D = cena.instantiate()
		add_child(no)
		# morador longe (além de 60 m) não é desenhado
		for mm in no.find_children("*", "GeometryInstance3D", true, false):
			(mm as GeometryInstance3D).visibility_range_end = 60.0
		_cores_vertice(no)
		var lugar: Array = plano["moradores"].get(str(d["nome"]), [])
		if lugar.is_empty():
			lugar = [float(plano["praca"][0]) + rng.randf_range(-6, 6), float(plano["praca"][1]) + 9.0, 0.0, float(plano["praca"][0]), float(plano["praca"][1])]
		var x := float(lugar[0])
		var z := float(lugar[1])
		npcs[str(d["nome"])] = no
		no.add_to_group("olhavel")          # o herói vira a cabeça para quem está perto
		no.position = Vector3(x, altura(x, z), z)
		no.rotation.y = atan2(float(lugar[3]) - x, float(lugar[4]) - z)
		pontos_moradores.append([Vector2(x, z), Color(1.0, 0.86, 0.35)])
		var aps := no.find_children("*", "AnimationPlayer", true, false)
		if aps.size() > 0:
			var ap := aps[0] as AnimationPlayer
			if ap.has_animation("idle"):
				ap.get_animation("idle").loop_mode = Animation.LOOP_LINEAR
				ap.play("idle")
				ap.seek(rng.randf() * ap.get_animation("idle").length, true)
		var rotulo := Label3D.new()
		rotulo.text = str(d["nome"])
		rotulo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		rotulo.pixel_size = 0.0036
		rotulo.font_size = 34
		rotulo.visibility_range_end = 10.0
		rotulo.visibility_range_end_margin = 0.8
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
		no.set_meta("colisor", f)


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


# ---------------------------------------------------------------- dia e noite
func _ciclo() -> void:
	ciclo = preload("res://aventura/dia_noite.gd").new()
	ciclo.sol = sol
	ciclo.env = env
	ciclo.ceu = ceu_mat
	ciclo.vidro = vidros
	if OS.get_environment("HORA") != "":
		ciclo.hora = float(OS.get_environment("HORA"))
	# lampiões: luz de verdade + um brilho em volta
	var tex_brilho := _textura_brilho()
	for p in info["luzes"]:
		if voo_abertura and Vector2(p[0], p[2]).distance_to(porta_guilda) > 16.0:
			continue
		var l := OmniLight3D.new()
		l.position = Vector3(p[0], p[1], p[2])
		l.light_color = Color(1.0, 0.72, 0.4)
		l.omni_range = 7.5
		l.omni_attenuation = 1.4
		l.shadow_enabled = false
		# lampião longe não acende (o celular não calcula a luz dele)
		l.distance_fade_enabled = true
		l.distance_fade_begin = 40.0
		l.distance_fade_length = 15.0
		add_child(l)
		ciclo.luzes.append(l)
		var g := Sprite3D.new()
		g.texture = tex_brilho
		g.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		g.shaded = false
		g.pixel_size = 0.012
		g.modulate = Color(1.0, 0.75, 0.42)
		g.position = Vector3(p[0], p[1] - 0.45, p[2])
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(g)
		g.visibility_range_end = 60.0
		ciclo.brilhos.append(g)
	if voo_abertura:
		add_child(ciclo)
		return
	# fumaça nas chaminés
	var qm := QuadMesh.new()
	qm.size = Vector2(0.9, 0.9)
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.albedo_texture = tex_brilho
	fm.vertex_color_use_as_albedo = true
	qm.material = fm
	var grad := Gradient.new()
	grad.set_color(0, Color(0.92, 0.92, 0.95, 0.0))
	grad.add_point(0.15, Color(0.9, 0.9, 0.93, 0.55))
	grad.set_color(grad.get_point_count() - 1, Color(0.85, 0.86, 0.9, 0.0))
	for p in info["chamines"]:
		var f := CPUParticles3D.new()
		f.mesh = qm
		f.amount = 7
		f.lifetime = 4.5
		f.position = Vector3(p[0], p[1], p[2])
		f.direction = Vector3(0.25, 1, 0.1)
		f.spread = 12.0
		f.gravity = Vector3(0.25, 0.35, 0.05)
		f.initial_velocity_min = 0.5
		f.initial_velocity_max = 0.8
		f.scale_amount_min = 0.8
		f.scale_amount_max = 1.4
		var curva := Curve.new()
		curva.add_point(Vector2(0, 0.5))
		curva.add_point(Vector2(1, 2.2))
		f.scale_amount_curve = curva
		f.color_ramp = grad
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(f)
		ciclo.fumacas.append(f)
	add_child(ciclo)
	ciclo.aplicar()


func _textura_brilho() -> Texture2D:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var d := Vector2(x - 31.5, y - 31.5).length() / 32.0
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a))
	return ImageTexture.create_from_image(img)


# ---------------------------------------------------------------- herói, câmera e tela
func _heroi() -> void:
	dados_classes = JSON.parse_string(FileAccess.get_file_as_string("res://data/classes.json"))["classes"]
	classes = dados_classes.keys()
	estado = preload("res://aventura/estado.gd").new()
	estado.carregar()
	classe_i = maxi(0, classes.find(estado.classe_id))
	heroi = HEROI.new()
	heroi.set_meta("luz_arinar", true)
	var ini: Array = plano["inicio"]
	heroi.position = Vector3(float(ini[0]), float(ini[2]) + 0.1, float(ini[1]))
	heroi.rumo = deg_to_rad(float(ini[3]))
	# voltando da guilda: aparece na frente da porta dela, de costas para a porta
	var veio := str(Engine.get_meta("aventura_chegada", "")) if Engine.has_meta("aventura_chegada") else ""
	if Engine.has_meta("aventura_chegada"):
		Engine.remove_meta("aventura_chegada")
	_achar_porta_guilda()
	if veio == "salao" and not portal.is_empty():
		var dp := Vector3(portal[3], 0, portal[4])
		var pos := Vector3(portal[0], 0, portal[2]) - dp * 4.0
		heroi.position = Vector3(pos.x, altura(pos.x, pos.z) + 0.1, pos.z)
		heroi.rumo = atan2(-dp.x, -dp.z)
	elif veio == "estrada":
		# 15/12: voltando da Estrada do Leste: aparece no fim da estrada do leste, olhando para a vila
		var pe := Vector2(212.0, 85.2)
		heroi.position = Vector3(pe.x, altura(pe.x, pe.y) + 0.1, pe.y)
		heroi.rumo = deg_to_rad(-90.0)
	elif veio == "guilda" and porta_guilda != Vector2.ZERO:
		var fora := porta_guilda + porta_normal * 1.6
		heroi.position = Vector3(fora.x, porta_y + 0.1, fora.y)
		heroi.rumo = atan2(porta_normal.x, porta_normal.y)
	add_child(heroi)
	heroi.ponto_inicio = heroi.position
	heroi.chao_pedra = func(pos: Vector3) -> bool: return masc(pos.x, pos.z).r > 0.4
	heroi.chao_madeira = func(pos: Vector3) -> bool: return pos.y > altura(pos.x, pos.z) + 0.35 or _na_ponte(pos.x, pos.z)
	heroi.visual.rotation.y = heroi.rumo
	var c: Dictionary = dados_classes[classes[classe_i]]
	heroi.trocar_modelo(str(c.get("modelo_heroi", c.get("modelo", "res://modelos/guardiao.glb"))), "res://aventura/modelos/anim/%s.glb" % classes[classe_i])
	heroi.armar(estado == null or estado.tem_kit())
	camera = CAMERA.new()
	camera.alvo = heroi
	add_child(camera)
	camera.atras_do_heroi()


func _achar_porta_guilda() -> void:
	# a "porta" do json fica 1 m para fora da parede, olhando para fora (nx, nz)
	for p in info["portas"]:
		if str(p["casa"]) == "guilda":
			porta_normal = Vector2(float(p["nx"]), float(p["nz"]))
			porta_guilda = Vector2(float(p["x"]), float(p["z"])) - porta_normal
			porta_y = float(p["y"])
	if porta_guilda == Vector2.ZERO:
		return
	var g := atan2(porta_normal.x, porta_normal.y)
	# placa de madeira em cima da porta
	var tabua := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(2.5, 0.42, 0.06)
	tabua.mesh = bm
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color(0.36, 0.22, 0.12)
	mt.roughness = 0.9
	tabua.material_override = mt
	var pt := porta_guilda + porta_normal * 0.16
	tabua.position = Vector3(pt.x, porta_y + 2.78, pt.y)
	tabua.rotation.y = g
	add_child(tabua)
	var placa := Label3D.new()
	placa.text = "Guilda dos Aventureiros"
	var fv := FontVariation.new()
	fv.base_font = load("res://aventura/interface/fontes/Cinzel.ttf")
	fv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 700}
	placa.font = fv
	placa.font_size = 48
	placa.pixel_size = 0.003
	placa.outline_size = 8
	placa.modulate = Color(1.0, 0.86, 0.5)
	placa.outline_modulate = Color(0.12, 0.07, 0.03)
	var pp := porta_guilda + porta_normal * 0.2
	placa.position = Vector3(pp.x, porta_y + 2.78, pp.y)
	placa.rotation.y = g
	add_child(placa)


# 17/12: partículas longe do herói (fumaça das chaminés, fonte, fogos...) param de ser calculadas e somem.
# CPUParticles roda no processador do celular todo quadro, mesmo longe e escondida na névoa.
var _t_parts := 0.0
var _lista_parts: Array = []
var _n_parts := 0

func _particulas_perto(delta: float) -> void:
	_t_parts -= delta
	if _t_parts > 0.0 or heroi == null:
		return
	_t_parts = 0.5
	_n_parts -= 1
	if _n_parts <= 0:
		_n_parts = 10          # procura partículas novas a cada 5 s (as do prólogo nascem e somem)
		_lista_parts = find_children("*", "CPUParticles3D", true, false)
	var h := heroi.global_position
	for p in _lista_parts:
		if not is_instance_valid(p):
			continue
		var cp := p as CPUParticles3D
		if cp.visibility_range_end == 0.0:
			cp.visibility_range_end = 62.0
		var perto := cp.global_position.distance_squared_to(h) < 3600.0     # 60 m
		if heroi.is_ancestor_of(cp):
			perto = true
		var modo := Node.PROCESS_MODE_INHERIT if perto else Node.PROCESS_MODE_DISABLED
		if cp.process_mode != modo:
			cp.process_mode = modo


# 18/12: parede invisível. O mapa tem montanhas até a borda e a borda é vazia: o herói não passa do pé das
# montanhas (borda "quadrada arredondada", igual à do relevo). LIMITE_LIVRE = retângulos onde pode ir além
# (estradas que levam a outro lugar, como a saída leste).
var LIMITE_CENTRO := Vector2(50, 50)
var LIMITE_RAIO := 145.0
var LIMITE_LIVRE: Array = [Rect2(140, 68, 95, 34)]      # estrada do leste até a saída (x 222)

func _dist_limite(x: float, z: float) -> float:
	var ex := absf(x - LIMITE_CENTRO.x) / LIMITE_RAIO
	var ez := absf(z - LIMITE_CENTRO.y) / LIMITE_RAIO
	return pow(pow(ex, 6.0) + pow(ez, 6.0), 1.0 / 6.0) * LIMITE_RAIO

func _parede_invisivel() -> void:
	if heroi == null or cinema:
		return
	var p := heroi.global_position
	var d := _dist_limite(p.x, p.z)
	if d <= LIMITE_RAIO:
		return
	for r in LIMITE_LIVRE:
		if (r as Rect2).has_point(Vector2(p.x, p.z)):
			return
	var k := LIMITE_RAIO / d
	heroi.global_position.x = LIMITE_CENTRO.x + (p.x - LIMITE_CENTRO.x) * k
	heroi.global_position.z = LIMITE_CENTRO.y + (p.z - LIMITE_CENTRO.y) * k
	var fora := Vector3(p.x - LIMITE_CENTRO.x, 0, p.z - LIMITE_CENTRO.y).normalized()
	var v: Vector3 = heroi.velocity
	var sai := v.dot(fora)
	if sai > 0.0:
		heroi.velocity = v - fora * sai


func _process(delta: float) -> void:
	_particulas_perto(delta)
	_parede_invisivel()
	if brisa and ciclo:
		brisa.atualizar(ciclo.noite_fator())
	if grama_viva and heroi and heroi.global_position.distance_squared_to(_passo_anterior) > 0.0025:
		_passo_anterior = heroi.global_position
		grama_viva.set_shader_parameter("passo", _passo_anterior)
	if pas_moinho:
		pas_moinho.rotate_object_local(Vector3(0, 0, 1), -0.45 * delta)
	if entrando or heroi == null or hud == null:
		return
	var h := heroi.global_position
	_conversas(h)
	_tutorial_javali(h)
	_atualizar_musica(h, delta)
	_atualizar_ambiente(h, delta)
	_atualizar_cavaleiros(delta)
	if AREA == "arinar" and _saida_leste(h):
		return
	# atravessar a névoa do portal: vai para o Salão do Uivo
	if not portal.is_empty():
		var rp := h - Vector3(portal[0], portal[1], portal[2])
		var dp := Vector3(portal[3], 0, portal[4])
		var frente_p := rp.x * dp.x + rp.z * dp.z
		var lado_p := absf(rp.x * dp.z - rp.z * dp.x)
		if lado_p < 2.4 and absf(rp.y) < 3.0:
			if portal_lado < 0.0 and frente_p > 0.1:
				entrando = true
				if guia:
					guia.parar(true)
				hud.ir_para("res://aventura/salao.tscn")
				return
			portal_lado = signf(frente_p) if absf(frente_p) > 0.05 else portal_lado
		else:
			portal_lado = -1.0
	# entrar na guilda: andar até a porta
	if porta_guilda == Vector2.ZERO:
		return
	if prologo and prologo.fase == "lanternas" and estado.missao_estado in [4, 5]:
		return # a entrada é controlada pela cena da Mirtes
	var rel := Vector2(h.x, h.z) - porta_guilda
	var ao_longo := rel.dot(porta_normal)          # + = fora da casa
	var lado := absf(rel.dot(Vector2(-porta_normal.y, porta_normal.x)))
	var indo := Vector2(heroi.velocity.x, heroi.velocity.z).dot(-porta_normal)
	if guia and guia.ativo and heroi.dir_auto != null:
		indo = maxf(indo, Vector2(heroi.dir_auto.x, heroi.dir_auto.z).dot(-porta_normal))
	if lado < 0.8 and ao_longo < 0.85 and ao_longo > -0.5 and indo > 0.1 and absf(h.y - porta_y) < 1.2:
		entrando = true
		Engine.set_meta("hora_entrada_guilda", ciclo.hora)
		if guia and guia.ativo:
			Engine.set_meta("guia_continuar", true)    # lá dentro ele segue até a Anciã Mirtes
			guia.parar(true)
		hud.ir_para("res://aventura/guilda.tscn")


# 15/12: fim da estrada do leste (depois da ponte do leste): leva para a Estrada do Leste (Ato 1).
# Durante o prólogo o caminho fica fechado (o herói volta uns passos e aparece um aviso).
var _aviso_leste := 0.0

func _saida_leste(h: Vector3) -> bool:
	_aviso_leste = maxf(0.0, _aviso_leste - get_process_delta_time())
	if h.x < 222.0 or absf(h.z - 86.0) > 14.0:
		return false
	var pronto: bool = estado != null and estado.missao_atual().is_empty()
	if pronto or OS.get_environment("ESTRADA_LIVRE") != "":
		entrando = true
		if guia:
			guia.parar(true)
		hud.ir_para("res://aventura/estrada_leste.tscn")
		return true
	heroi.global_position.x = 220.5
	heroi.velocity = Vector3.ZERO
	if _aviso_leste <= 0.0:
		_aviso_leste = 3.0
		hud.mostrar_aviso("A estrada do leste ainda não... Primeiro termine o que começou em Arinar.")
	return false


const PASTO := Vector2(110.0, 178.0)     # Pasto da Ribeira: javalis corrompidos (missão do prólogo)
const JAVALIS := [[100.0, 172.0], [108.0, 167.0], [119.0, 174.0], [103.0, 185.0], [115.0, 187.0], [124.0, 181.0]]

# 13/12: os Cavaleiros Sombrios eram "NPCs de teste" fixos no campo de treino. Agora só aparecem nas missões
# que precisam deles ("Lição do Guarda" e "Sombras no Campo de Treino") e somem depois.
const MISSOES_CAVALEIROS := ["cavaleiros"]   # (13/12) o aparo agora é treinado com o próprio Roderic
var cavaleiros: Array = []
var _t_cav := 0.0

func _inimigos() -> void:
	_atualizar_cavaleiros(1.0)
	# javalis corrompidos no Pasto da Ribeira (do outro lado da Ponte Velha, a leste)
	for p in JAVALIS:
		var j := preload("res://aventura/javali.gd").new()
		j.position = Vector3(float(p[0]), altura(float(p[0]), float(p[1])) + 0.3, float(p[1]))
		add_child(j)
		javalis.append(j)


func _atualizar_cavaleiros(delta: float) -> void:
	_t_cav -= delta
	if _t_cav > 0.0:
		return
	_t_cav = 1.0
	var precisa: bool = estado != null and str(estado.missao_atual().get("id", "")) in MISSOES_CAVALEIROS
	if precisa and cavaleiros.is_empty():
		for p in plano["inimigos"]:
			var e := preload("res://aventura/inimigo.gd").new()
			e.position = Vector3(float(p[0]), altura(float(p[0]), float(p[1])) + 0.3, float(p[1]))
			add_child(e)
			cavaleiros.append(e)
	elif not precisa and not cavaleiros.is_empty():
		# só some longe do herói (não desaparece na cara dele)
		var h := heroi.global_position if heroi else Vector3.ZERO
		for e in cavaleiros:
			if is_instance_valid(e) and h.distance_to(e.global_position) < 45.0:
				return
		for e in cavaleiros:
			if is_instance_valid(e):
				e.queue_free()
		cavaleiros.clear()


func _hud() -> void:
	hud = preload("res://aventura/hud.gd").new()
	hud.lugar_id = "arinar"
	hud.destinos = [["Pista de testes", "res://aventura/prototipo.tscn", "icone_pista"],
		["Salão do Uivo (chefe)", "res://aventura/salao.tscn", "icone_trofeu"],
		["Rever a abertura", "res://aventura/abertura.tscn", "icone_continuar"]]
	hud.estado = estado
	hud.mapa = "res://aventura/texturas/arinar_mapa.jpg"
	hud.mapa_origem = ORIGEM
	hud.mapa_tam = TAM
	hud.marcas_mapa = plano["marcas"] + [["Pasto da Ribeira", PASTO.x, PASTO.y]]
	hud.mapa_regiao = [-50.0, -92.0, 285.0]
	hud.mapa_texto = "A seta mostra onde você está.\nA vila fica no morro: a Guilda lá no alto, a praça da fonte no meio e o rio lá embaixo, com a Ponte Velha e o campo de treino do outro lado.\nO portal do Salão do Uivo fica no fim da trilha do norte, depois do Mirante."
	hud.pular_letreiro = estado != null and not bool(estado.marcos.get("viu_arinar", false))
	add_child(hud)
	hud.montar(heroi, camera, ciclo, "Vila de Arinar")
	hud.pontos_minimapa(pontos_moradores)


# ---------------------------------------------------------------- guia da missão (tocar no quadro da missão)
func _guia() -> void:
	guia = preload("res://aventura/guia.gd").new()
	guia.heroi = heroi
	add_child(guia)
	var nav := FileAccess.get_file_as_bytes(_arq("_nav.bin"))
	var nn := int(sqrt(float(nav.size())) + 0.5)
	guia.montar(Vector2(ORIGEM, ORIGEM), Vector2i(nn, nn), 1.0, nav)
	for t in troncos_nav:
		guia.bloquear_circulo(t, 0.75)
	for v in pontos_moradores:
		guia.bloquear_circulo(v[0], 0.6)
	guia.terminou.connect(func(ok: bool):
		if entrando:
			return
		_mostrar_aviso("Você chegou!" if ok else "O caminho travou: mexa um pouco e toque de novo"))
	hud.ao_tocar_missao = guiar_missao
	hud.destino_missao = _destino_missao
	if Engine.has_meta("guia_continuar"):
		Engine.remove_meta("guia_continuar")
		get_tree().create_timer(0.5).timeout.connect(guiar_missao)


func guiar_missao() -> void:
	if guia == null or entrando:
		return
	if guia.ativo:
		guia.parar()
		_mostrar_aviso("Guia parado")
		return
	var alvo := _destino_missao()
	if alvo.is_empty():
		hud.abrir_menu("missao")
	elif alvo.has("erro"):
		_mostrar_aviso(alvo.erro)
	elif guia.ir(alvo.para, alvo.nome, alvo.reto):
		_mostrar_aviso(tr("Indo até: ") + tr(alvo.nome))
	else:
		_mostrar_aviso("Não achei um caminho daqui")


func _destino_missao() -> Dictionary:
	var obj: String = estado.objetivo()
	var para := Vector3.ZERO
	var reto = null
	var nome := ""
	var ponto = null
	match obj:
		"":
			return {}
		"guilda", "ferraria", "mirtes", "quadro":
			if obj in ["mirtes", "quadro"]:
				obj = "guilda"
			for p in info["portas"]:
				if str(p["casa"]) == obj:
					var ac: Array = p.get("acesso", [float(p["x"]) + float(p["nx"]) * 4.0, float(p["z"]) + float(p["nz"]) * 4.0])
					para = Vector3(float(ac[0]), 0.0, float(ac[1]))
					# a porta do json fica 1 m para fora da parede: entra um pouco além
					reto = Vector3(float(p["x"]) - float(p["nx"]) * 0.9, float(p["y"]), float(p["z"]) - float(p["nz"]) * 0.9)
					if obj == "ferraria":
						reto = Vector3(float(p["x"]), float(p["y"]), float(p["z"]))
			nome = "Guilda dos Aventureiros" if obj == "guilda" else "Ferraria do Tomás"
		"pasto":
			para = Vector3(PASTO.x - 8.0, 0.0, PASTO.y - 8.0)
			nome = "Pasto da Ribeira"
		_ when obj.begins_with("npc:"):
			nome = obj.substr(4)
			var no: Node3D = npcs.get(nome)
			if no == null:
				return {"erro": tr("%s não está por aqui") % nome}
			ponto = no.global_position
			var frente := Vector3(sin(no.rotation.y), 0, cos(no.rotation.y))
			para = no.global_position + frente * 1.6
		_ when obj.begins_with("lugar:"):
			nome = obj.substr(6)
			var lp = _lugar_pos(nome)
			if lp == null:
				return {"erro": tr("Não sei onde fica: ") + nome}
			para = lp
			if nome == "Pasto da Ribeira":
				para = Vector3(PASTO.x - 8.0, 0.0, PASTO.y - 8.0)
			elif nome == "Campo de treino":
				para = lp + Vector3(0, 0, -12.0)
		"salao":
			var dp := Vector3(portal[3], 0, portal[4])
			para = Vector3(portal[0], 0, portal[2]) - dp * 4.0
			reto = Vector3(portal[0], portal[1], portal[2]) + dp * 1.5
			nome = "Salão do Uivo"
		_:
			for mk in plano["marcas"]:
				if str(mk[0]) == "Campo de treino":
					para = Vector3(float(mk[1]), 0.0, float(mk[2]) - 12.0)
			nome = "Campo de treino"
	if ponto == null:
		ponto = reto if reto != null else Vector3(para.x, altura(para.x, para.z), para.z)
	return {"para": para, "nome": nome, "reto": reto, "ponto": ponto}


func _lugar_pos(nome: String):
	if prologo and nome in ["Preparativos da festa", "Banco da praça"]:
		return prologo.destino_festa()
	if prologo and prologo.lugares.has(nome):
		return prologo.lugares[nome]
	if nome == "Pasto da Ribeira":
		return Vector3(PASTO.x, altura(PASTO.x, PASTO.y), PASTO.y)
	if nome == "Ferraria":
		for p in info["portas"]:
			if str(p["casa"]) == "ferraria":
				return Vector3(float(p["x"]), float(p["y"]), float(p["z"]))
	for mk in plano["marcas"]:
		if str(mk[0]) == nome:
			return Vector3(float(mk[1]), altura(float(mk[1]), float(mk[2])), float(mk[2]))
	return null


func _missoes() -> void:
	missoes = preload("res://aventura/missoes.gd").new()
	missoes.hud = hud
	missoes.estado = estado
	missoes.heroi = heroi
	missoes.camera = camera
	missoes.npcs = npcs
	missoes.pos_lugar = _lugar_pos
	missoes.altura = altura
	add_child(missoes)


func _prologo() -> void:
	prologo = preload("res://aventura/prologo.gd").new()
	prologo.name = "Prologo"
	add_child(prologo)
	if porta_guilda == Vector2.ZERO:
		_achar_porta_guilda()
	prologo.montar(self)


# primeira vez perto de um javali na missão dos javalis: congela e mostra o que cada botão faz
func _tutorial_javali(h: Vector3) -> void:
	if estado == null or bool(estado.marcos.get("tutorial_luta", false)) or heroi.em_cena:
		return
	if str(estado.missao_atual().get("id", "")) != "javalis" or estado.precisa_quadro():
		return
	for j in javalis:
		if is_instance_valid(j) and j.vivo() and h.distance_to(j.global_position) < 16.0:
			estado.marcos["tutorial_luta"] = true
			estado.salvar()
			hud.tutorial_luta()
			return


# o que cada morador diz quando não tem missão com ele
var conversas := preload("res://aventura/conversas.gd").new()

func _papo(nome: String) -> String:
	return conversas.fala(nome, ciclo.hora, papo_fase.get(nome, ""))


var _falando_com := ""

func _conversas(h: Vector3) -> void:
	if missoes == null or missoes.ocupado or hud.dialogo.ativo or heroi.em_cena:
		return
	if prologo and prologo.interagir_festa(h):
		_falando_com = "preparativos"
		return
	var perto := ""
	var dist := 2.4
	for nome in npcs:
		if not npcs[nome].visible:
			continue
		var d: float = Vector2(h.x, h.z).distance_to(Vector2(npcs[nome].global_position.x, npcs[nome].global_position.z))
		if d < dist:
			dist = d
			perto = nome
	if perto == "":
		if _falando_com != "":
			hud.esconder_interacao()
			_falando_com = ""
		return
	_falando_com = perto
	var curto: String = perto.split(",")[0]
	if missoes.quer_falar(perto):
		hud.mostrar_interacao(tr("Falar com ") + tr(curto), func(): missoes.conversar_com(perto))
	else:
		hud.mostrar_interacao(tr("Falar com ") + tr(curto) if hud.teclado.pc else "Falar", func():
			missoes.ocupado = true
			missoes._encarar(npcs[perto])
			if perto in LOJAS:
				await _loja(perto)
			else:
				await hud.conversa([{"q": perto, "t": _papo(perto)}])
			missoes.ocupado = false)


# ---------------------------------------------------------------- lojinhas (13/12/2026): o Doutor Cardo vende poção de vida
const LOJAS := ["Doutor Cardo"]

func _loja(quem: String) -> void:
	hud.cena_iniciar()
	var primeira := true
	while true:
		var preco: int = estado.PRECO_POCAO
		var t := tr("Poção de vida fresquinha. %d de ouro cada. Quer quantas?") % preco if primeira else "Mais alguma coisa?"
		primeira = false
		var r: int = await hud.dialogo.falar([{"q": quem, "t": t,
			"op": [tr("Comprar 1 poção (%d ouro)  ·  você tem %d de ouro") % [preco, estado.ouro], "Só vim conversar", "Até mais"]}])
		if r == 0:
			if estado.comprar_pocao():
				hud._tocar_som_ui("item", -4.0)
				hud.mostrar_aviso(tr("+1 Poção de Vida  (agora: %d)") % int(estado.pocoes[0]))
				hud._atualizar_textos()
			else:
				await hud.dialogo.falar([{"q": quem, "t": "Hm. Faltou ouro, rapaz. Remédio bom não é de graça. Volte depois de caçar uns javalis."}])
				break
		elif r == 1:
			await hud.dialogo.falar([{"q": quem, "t": _papo(quem)}])
			break
		else:
			break
	hud.cena_terminar()


func _mostrar_aviso(t: String) -> void:
	hud.mostrar_aviso(t)


func _exit_tree() -> void:
	get_viewport().mesh_lod_threshold = 1.0


