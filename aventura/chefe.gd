extends CharacterBody3D
# Soulgate Aventura — CHEFE: VORHAL, O CAVALEIRO UIVANTE (desenho e nome próprios do Soulgate).
# A LUTA é inspirada no estilo do Artorias (Dark Souls): muito agressivo e acrobático.
#  - combos de 1 a 3 golpes leves (pode parar a qualquer momento, com pausas diferentes: difícil de ler)
#  - estocada deslizante e corte arrastado de longe; salto com golpe (às vezes depois de um UIVO)
#  - MORTAL para frente (até 3 seguidos, cada um mira de novo onde o herói está)
#  - giro duplo (720°) quando o herói fica colado nele muito tempo
#  - recuo com corte quando o herói fica atrás/colado, e "punhado de brasas" com a mão livre
#  - com 60% da vida: AJOELHA e junta poder (dá para interromper batendo nele!); se completar,
#    explode em volta (derruba) e fica em FÚRIA: bate mais forte e mais rápido por um tempo
# Golpes leves e a estocada podem ser APARADOS (fica tonto -> contra-ataque do herói).
# Golpes pesados (de cima, giro, salto, mortal, explosão) não: role ou defenda (gasta muito fôlego).
#
# Uso: var c := preload("res://aventura/chefe.gd").new(); c.position = ...; add_child(c)
#      (procura o herói no grupo "heroi" e a tela no grupo "recompensa"; começa quando o herói chega perto)

signal comecou
signal morreu(quem: Node3D)

var nome := "Vorhal, o Cavaleiro Uivante"
var nivel := 20
var e_chefe := true
var raio_corpo := 0.45          # o herói alcança um pouco mais longe (o chefe é grande)
var dist_estocada := 1.6        # onde o herói fica no contra-ataque
var vida_max := 1500.0
var dano := 44.0
var xp := 900
var ouro := 400
var raio_despertar := 13.0
const ESCALA := 1.3
const GRAVIDADE := 20.0

var vida := 1500.0
var heroi: CharacterBody3D
var hud: Node
var estado := "dormindo"
var t_estado := 0.0
var rumo := 0.0
var ponto_inicio := Vector3.ZERO
var rumo_inicio := 0.0
var visual: Node3D
var pivo: Node3D                 # gira o corpo nos mortais e giros (em volta da cintura)
var modelo: Node3D
var anim: AnimationPlayer
var anim_atual := ""
var _sk: Skeleton3D
var _osso_mao := -1
var t_mostrar := 0.0
var fase := 1
var poder_usado := 0
var furia := 0.0                # segundos de fúria (depois do poder)
var postura := 0.0              # bate muito num tempo curto: ele cambaleia
var t_postura := 0.0
var golpes_no_poder := 0
var t_perto := 0.0
var t_atras := 0.0
var t_pensar := 0.8
var lado := 1.0
var seq: Array = []             # golpes que ainda vêm no combo
var golpe: Dictionary = {}
var batidas: Array = []         # cada janela do golpe só acerta uma vez
var salto_de := Vector3.ZERO
var salto_para := Vector3.ZERO
var mortais := 0
var t_pausa := 0.0
var derrotado := false
var _sons := {}
var _voz: AudioStreamPlayer3D
var _voz2: AudioStreamPlayer3D
var _rastro: MeshInstance3D
var _rastro_pts: Array = []
var _rastro_ligado := false
var _aura: CPUParticles3D
var _brasas_poder: CPUParticles3D
var _luz: OmniLight3D
var _tex_brilho: Texture2D
var _mat_runas: Array = []
var _passo_t := 0.0
var ultimo_golpe := ""
var _projeteis: Array = []
var t_segura := 0.0             # golpe "segurado" no alto (finta: o herói rola cedo demais)
var heroi_rolou := false
var _chamas: CPUParticles3D     # fogo na lâmina (fase 2)
var base_local := Vector3(-0.04, -0.02, 0.2)
var ponta_local := Vector3(-0.04, -0.02, 1.48)


# ---------------------------------------------------------------- os golpes
# anim, prep (fim da preparação, fração), v_prep / v (velocidade da animação), ini/fim (trecho usado),
# janelas (frações em que acerta), alcance, arco (produto escalar mínimo; -1 = em volta toda),
# dano (multiplicador), tipo (para o herói: "derruba", "inaparavel", "pesado"), aparavel,
# avanco [de, até, velocidade], giro [de, até, ângulo], recup (pausa depois), rastreio (vira na preparação)
var G := {
	"corte_diag": {"anim": "ch_corte_diag", "prep": 0.3, "v_prep": 0.75, "v": 1.25, "fim": 0.72,
		"janelas": [[0.34, 0.47]], "alcance": 3.4, "arco": 0.2, "dano": 0.9, "tipo": "", "aparavel": true,
		"avanco": [0.3, 0.46, 4.0], "recup": 0.25, "rastreio": 6.0, "atraso": 0.25},
	"corte_horiz": {"anim": "ch_corte_horiz", "prep": 0.12, "v_prep": 0.6, "v": 1.15, "fim": 0.62,
		"janelas": [[0.15, 0.3]], "alcance": 3.5, "arco": -0.1, "dano": 0.95, "tipo": "", "aparavel": true,
		"avanco": [0.12, 0.28, 4.2], "recup": 0.3, "rastreio": 6.0, "atraso": 0.1},
	"corte_baixo": {"anim": "ch_corte_baixo", "prep": 0.38, "v_prep": 0.85, "v": 1.2, "fim": 0.78,
		"janelas": [[0.47, 0.6]], "alcance": 3.4, "arco": 0.35, "dano": 1.05, "tipo": "", "aparavel": true,
		"avanco": [0.44, 0.56, 3.6], "recup": 0.3, "rastreio": 6.5, "atraso": 0.35},
	"estocada_leve": {"anim": "ch_estocada_leve", "prep": 0.17, "v_prep": 0.7, "v": 1.2, "fim": 0.6,
		"janelas": [[0.19, 0.31]], "alcance": 3.9, "arco": 0.55, "dano": 0.85, "tipo": "", "aparavel": true,
		"avanco": [0.17, 0.3, 7.0], "recup": 0.3, "rastreio": 8.0, "atraso": 0.2},
	"golpe_cima": {"anim": "ch_golpe_cima", "prep": 0.38, "v_prep": 0.72, "v": 1.15, "fim": 0.84,
		"janelas": [[0.44, 0.55]], "alcance": 3.7, "arco": 0.35, "dano": 1.55, "tipo": "derruba pesado inaparavel",
		"aparavel": false, "avanco": [0.42, 0.5, 4.5], "recup": 0.85, "rastreio": 5.0, "tremer": 0.55, "pancada": 0.5,
		"atraso": 0.45, "onda": true},
	"corte_largo": {"anim": "ch_corte_largo", "prep": 0.26, "v_prep": 0.62, "v": 1.1, "fim": 0.74,
		"janelas": [[0.3, 0.44]], "alcance": 4.0, "arco": -0.35, "dano": 1.3, "tipo": "pesado inaparavel",
		"aparavel": false, "avanco": [0.26, 0.42, 5.0], "recup": 0.65, "rastreio": 5.0, "atraso": 0.3},
	"corte_arrastado": {"anim": "ch_corte_largo", "prep": 0.26, "v_prep": 0.5, "v": 1.0, "fim": 0.74,
		"janelas": [[0.3, 0.46]], "alcance": 3.8, "arco": -0.2, "dano": 1.2, "tipo": "pesado inaparavel",
		"aparavel": false, "avanco": [0.04, 0.44, 10.0], "recup": 0.8, "rastreio": 4.0, "ate_heroi": 1.6},
	"giro": {"anim": "ch_giro", "prep": 0.22, "v_prep": 0.9, "v": 1.25, "fim": 0.74,
		"janelas": [[0.28, 0.42], [0.44, 0.58]], "alcance": 3.8, "arco": -1.0, "dano": 1.1, "tipo": "pesado inaparavel",
		"aparavel": false, "giro": [0.26, 0.6, TAU * 2.0], "recup": 0.7, "rastreio": 4.0},
	"estocada_desliza": {"anim": "ch_estocada", "prep": 0.15, "v_prep": 0.45, "v": 0.95, "fim": 0.62,
		"janelas": [[0.18, 0.36]], "alcance": 3.6, "arco": 0.5, "dano": 1.25, "tipo": "pesado", "aparavel": true,
		"avanco": [0.13, 0.37, 16.0], "recup": 0.95, "rastreio": 9.0, "ate_heroi": 0.9, "atraso": 0.3},
	"salto": {"anim": "ch_salto_golpe", "prep": 0.14, "v_prep": 0.95, "v": 1.0, "fim": 0.88,
		"janelas": [[0.55, 0.64]], "alcance": 3.6, "arco": -1.0, "dano": 1.7, "tipo": "derruba pesado inaparavel",
		"aparavel": false, "salto": [0.16, 0.56], "recup": 1.15, "rastreio": 7.0, "tremer": 0.75, "pancada": 0.57,
		"onda": true},
	"mortal": {"anim": "ch_pulo", "ini": 0.05, "prep": 0.12, "v_prep": 1.3, "v": 1.75, "fim": 0.88,
		"janelas": [[0.7, 0.8]], "alcance": 3.2, "arco": -1.0, "dano": 1.25, "tipo": "derruba inaparavel",
		"aparavel": false, "mortal": [0.16, 0.7], "recup": 0.2, "rastreio": 9.0, "tremer": 0.45, "pancada": 0.74},
	"recuo": {"anim": "ch_recuar", "prep": 0.05, "v_prep": 0.7, "v": 0.7, "fim": 0.98,
		"janelas": [[0.06, 0.3]], "alcance": 3.3, "arco": -1.0, "dano": 0.9, "tipo": "inaparavel",
		"aparavel": false, "avanco": [0.05, 0.75, -8.5], "giro": [0.08, 0.55, -TAU], "recup": 0.15, "rastreio": 9.0},
	"brasas": {"anim": "ch_lama", "prep": 0.3, "v_prep": 0.9, "v": 1.2, "fim": 0.8,
		"janelas": [], "alcance": 0.0, "arco": 1.0, "dano": 0.75, "tipo": "derruba", "aparavel": false,
		"recup": 0.35, "rastreio": 9.0, "joga": 0.45},
	"uivo": {"anim": "ch_uivo", "prep": 0.25, "v_prep": 1.0, "v": 1.0, "fim": 0.97,
		"janelas": [], "alcance": 0.0, "arco": 1.0, "dano": 0.0, "tipo": "", "aparavel": false,
		"recup": 0.05, "rastreio": 6.0, "grito": 0.28},
}
const LEVES := ["corte_diag", "corte_horiz", "corte_baixo", "estocada_leve"]


func _ready() -> void:
	add_to_group("inimigos")
	collision_layer = 2
	collision_mask = 1 | 2
	floor_snap_length = 0.5
	vida = vida_max
	ponto_inicio = global_position
	rumo_inicio = rumo
	var forma := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.55
	cap.height = 2.5
	forma.shape = cap
	forma.position.y = 1.25
	add_child(forma)
	visual = Node3D.new()
	add_child(visual)
	pivo = Node3D.new()
	pivo.position.y = 1.15
	visual.add_child(pivo)
	_tex_brilho = _textura_brilho()
	_carregar_modelo()
	_voz = AudioStreamPlayer3D.new()
	_voz.unit_size = 10.0
	_voz.max_db = 4.0
	add_child(_voz)
	_voz2 = AudioStreamPlayer3D.new()
	_voz2.unit_size = 10.0
	_voz2.max_db = 4.0
	add_child(_voz2)
	for s in ["chefe_uivo", "chefe_vuuush", "chefe_pancada", "chefe_explosao", "chefe_poder", "chefe_brasa",
			"chefe_passo", "chefe_morte", "inimigo_golpe", "acerto", "guarda"]:
		if ResourceLoader.exists("res://aventura/sons/%s.wav" % s):
			_sons[s] = load("res://aventura/sons/%s.wav" % s)
	_montar_efeitos()
	_montar_chamas()
	visual.rotation.y = rumo
	_dormir()


func _carregar_modelo() -> void:
	modelo = load("res://aventura/modelos/chefe/vorhal.glb").instantiate()
	modelo.scale = Vector3.ONE * ESCALA
	modelo.position.y = -1.15
	pivo.add_child(modelo)
	for n in modelo.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s)
			if mat is StandardMaterial3D:
				var m := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
				if m.emission_enabled:
					m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
					m.albedo_color = Color(1.0, 0.45, 0.12)
					_mat_runas.append(m)
				else:
					m.vertex_color_use_as_albedo = true
					m.vertex_color_is_srgb = true
					m.metallic = 0.25
					m.roughness = 0.55
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
				mi.set_surface_override_material(s, m)
	var aps := modelo.find_children("*", "AnimationPlayer", true, false)
	if aps.is_empty():
		anim = AnimationPlayer.new()
		modelo.add_child(anim)
	else:
		anim = aps[0] as AnimationPlayer
	var src: Node = load("res://aventura/modelos/anim/chefe.glb").instantiate()
	var ap2 := src.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var lib := AnimationLibrary.new()
	for n in ap2.get_animation_list():
		var a: Animation = ap2.get_animation(n).duplicate()
		a.loop_mode = Animation.LOOP_LINEAR if str(n) in ["ch_parado", "ch_andar", "ch_correr", "ch_lado_e", "ch_lado_d", "ch_canalizar"] else Animation.LOOP_NONE
		lib.add_animation(n, a)
	anim.add_animation_library("ch", lib)
	# a animação anda junto com a física: as janelas dos golpes nunca são "puladas" (mesmo com o jogo lento)
	anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	src.free()
	var sks := modelo.find_children("*", "Skeleton3D", true, false)
	if not sks.is_empty():
		_sk = sks[0] as Skeleton3D
		_osso_mao = _sk.find_bone("RightHand")
		# lâmina do espadão (pontos do modelo no repouso -> espaço do osso da mão)
		var rest: Transform3D = _sk.get_bone_global_rest(_osso_mao)
		base_local = rest.affine_inverse() * Vector3(-0.506, 0.917, 0.223)
		ponta_local = rest.affine_inverse() * Vector3(-0.506, 0.917, 1.643)


func _montar_efeitos() -> void:
	# rastro da lâmina
	_rastro = MeshInstance3D.new()
	_rastro.mesh = ImmediateMesh.new()
	_rastro.top_level = true
	_rastro.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_rastro.material_override = m
	add_child(_rastro)
	# aura da fúria (brasas subindo do corpo)
	_aura = _particulas(48, 1.4, Color(1.0, 0.45, 0.1))
	_aura.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_aura.emission_box_extents = Vector3(0.45, 0.9, 0.45)
	_aura.position.y = 1.2
	_aura.gravity = Vector3(0, 1.8, 0)
	_aura.emitting = false
	visual.add_child(_aura)
	# brasas sendo puxadas para ele quando junta poder
	_brasas_poder = _particulas(90, 1.0, Color(1.0, 0.5, 0.12))
	_brasas_poder.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE_SURFACE
	_brasas_poder.emission_sphere_radius = 4.0
	_brasas_poder.radial_accel_min = -9.0
	_brasas_poder.radial_accel_max = -6.0
	_brasas_poder.gravity = Vector3.ZERO
	_brasas_poder.position.y = 1.2
	_brasas_poder.emitting = false
	visual.add_child(_brasas_poder)
	_luz = OmniLight3D.new()
	_luz.light_color = Color(1.0, 0.5, 0.18)
	_luz.light_energy = 0.0
	_luz.omni_range = 6.0
	_luz.position.y = 1.6
	visual.add_child(_luz)


func _montar_chamas() -> void:
	# fogo ao longo da lâmina (liga na fase 2)
	if _sk == null or _osso_mao < 0:
		return
	var ba := BoneAttachment3D.new()
	ba.bone_name = "RightHand"
	_sk.add_child(ba)
	_chamas = _particulas(90, 0.5, Color(1.0, 0.5, 0.12))
	(_chamas.mesh as QuadMesh).size = Vector2(0.17, 0.22)
	var eixo := (ponta_local - base_local)
	_chamas.position = (base_local + ponta_local) * 0.5
	_chamas.basis = Basis(Quaternion(Vector3.UP, eixo.normalized()))
	_chamas.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_chamas.emission_box_extents = Vector3(0.04, eixo.length() * 0.5, 0.04)
	_chamas.gravity = Vector3(0, 2.5, 0)
	_chamas.scale_amount_min = 1.2
	_chamas.scale_amount_max = 2.6
	_chamas.emitting = false
	ba.add_child(_chamas)


func _particulas(qtd: int, vida_p: float, cor: Color) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = qtd
	p.lifetime = vida_p
	var q := QuadMesh.new()
	q.size = Vector2(0.09, 0.09)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_texture = _tex_brilho
	mat.vertex_color_use_as_albedo = true
	q.material = mat
	p.mesh = q
	p.color = cor
	var rampa := Gradient.new()
	rampa.set_color(0, Color(cor, 0.0))
	rampa.add_point(0.2, Color(cor, 1.0))
	rampa.set_color(rampa.get_point_count() - 1, Color(cor.r, cor.g * 0.4, 0.0, 0.0))
	p.color_ramp = rampa
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.6
	p.local_coords = false
	return p


# ---------------------------------------------------------------- para o herói e a tela
func vivo() -> bool:
	return estado != "morto" and is_inside_tree() and estado != "dormindo"


func fracao_vida() -> float:
	return clampf(vida / vida_max, 0.0, 1.0)


func ponto_mira() -> Vector3:
	return global_position + Vector3.UP * 1.9


func pode_estocada() -> bool:
	return estado == "tonto"


func receber_dano(valor: float, de: Node3D, golpe := -1) -> void:
	if not vivo() or estado in ["caido", "estocado", "transformar"]:
		return
	# pisca em branco (o chefe é grande e firme: não é empurrado; só treme um pouco no último golpe do combo)
	Efeitos.piscar(visual, 0.1, 0.6)
	if golpe == 2:
		Efeitos.esmagar(visual, 0.05)
	if estado == "poder":
		valor *= 0.35                # juntando poder: a armadura de brasa segura quase tudo...
		golpes_no_poder += 1         # ...mas apanhar muito interrompe
	vida -= valor
	t_mostrar = 4.0
	_numero(valor)
	_faiscas_em(ponto_mira() + Vector3(randf_range(-0.2, 0.2), -0.4, 0.0), Color(1.0, 0.6, 0.25), 8)
	if vida <= 0.0:
		_morrer()
		return
	heroi = de as CharacterBody3D
	postura += valor
	t_postura = 3.5
	if estado == "poder" and golpes_no_poder >= 4:
		_interromper_poder()
		return
	# cambaleia se apanhar muito em pouco tempo (fora dos golpes: tem "super armadura" atacando)
	if postura > vida_max * 0.11 and estado in ["andar", "recuperar", "pausa"]:
		postura = 0.0
		_mudar("dor")
		_tocar("ch_dor2", 1.0, 0.05, true)
		return
	# apanhando parado: às vezes revida rápido (recuo com corte ou giro)
	if estado in ["andar", "recuperar"] and randf() < 0.22:
		seq.clear()
		_comecar_golpe("recuo" if randf() < 0.6 else "giro")


func preparar_estocada(de: Node3D) -> void:
	_mudar("estocado")
	rumo = atan2(de.global_position.x - global_position.x, de.global_position.z - global_position.z)
	visual.rotation.y = rumo
	_tocar("av_guarda_quebrada", 0.0, 0.05)


func levar_estocada(valor: float, de: Node3D) -> void:
	vida -= valor
	t_mostrar = 4.0
	_numero(valor, true)
	velocity = (global_position - de.global_position).normalized() * 3.0
	if vida <= 0.0:
		_morrer()
		return
	_mudar("caido")
	_tocar("av_derrubado", 1.0, 0.05, true)


# ---------------------------------------------------------------- cérebro
func _mudar(e: String) -> void:
	estado = e
	t_estado = 0.0


func _dormir() -> void:
	# esperando ajoelhado no meio do salão, espada fincada
	_mudar("dormindo")
	_tocar("ch_ajoelhar", 0.0, 0.0, true)
	if anim:
		anim.seek(_dur("ch_ajoelhar") * 0.45, true)


func _physics_process(delta: float) -> void:
	t_estado += delta
	t_mostrar = maxf(t_mostrar - delta, 0.0)
	t_postura -= delta
	if t_postura <= 0.0:
		postura = move_toward(postura, 0.0, vida_max * 0.05 * delta)
	if heroi == null or not is_instance_valid(heroi):
		var hs := get_tree().get_nodes_in_group("heroi")
		heroi = hs[0] if not hs.is_empty() else null
	if hud == null:
		hud = get_tree().get_first_node_in_group("recompensa")
	var para_heroi := Vector3.ZERO
	var d_heroi := 99.0
	var heroi_ok: bool = heroi != null and heroi.estado != "morto"
	if heroi != null:
		para_heroi = heroi.global_position - global_position
		para_heroi.y = 0.0
		d_heroi = para_heroi.length()
	var frente := Vector3(sin(rumo), 0.0, cos(rumo))
	var quer := Vector3.ZERO
	var mult := _mult_vel()
	if furia > 0.0 and estado != "morto":
		furia -= delta
		if furia <= 0.0:
			_fim_furia()
	if heroi_ok and heroi.estado == "rolando" and estado in ["golpe", "pausa"]:
		heroi_rolou = true
	match estado:
		"transformar":
			_virar_para(para_heroi, 3.0, delta)
			if t_estado > 0.55 and not batidas.has("chamas"):
				batidas.append("chamas")
				_explosao_fase2()
			if t_estado > _dur("ch_uivo") / 0.75:
				_mudar("andar")
				t_pensar = 0.1
		"dormindo":
			if heroi_ok and d_heroi < raio_despertar:
				_mudar("despertar")
				comecou.emit()
				_tocar("ch_ajoelhar", 1.4, 0.1)
				anim.seek(_dur("ch_ajoelhar") * 0.82, true)
		"despertar":
			_virar_para(para_heroi, 2.0, delta)
			if t_estado > 0.9 and anim_atual != "ch/ch_uivo":
				_tocar("ch_uivo", 0.9, 0.15, true)
				_som("chefe_uivo", 2.0)
				_tremer(0.6)
			if t_estado > 0.9 + _dur("ch_uivo") / 0.9:
				_mudar("andar")
				t_pensar = 0.4
			if hud and hud.has_method("mostrar_chefe") and t_estado > 0.4:
				hud.mostrar_chefe(nome, fracao_vida())
		"andar":
			if not heroi_ok:
				_mudar("vitoria")
			else:
				quer = _andar(para_heroi, d_heroi, frente, delta)
		"pausa":
			# entre um golpe e outro do combo (pausa variável: difícil de ler)
			_tocar("ch_parado", 1.0, 0.12)
			_virar_para(para_heroi, 4.0, delta)
			t_pausa -= delta
			if t_pausa <= 0.0:
				if not seq.is_empty():
					_comecar_golpe(seq.pop_front())
				else:
					_mudar("andar")
		"golpe":
			quer = _executar_golpe(para_heroi, d_heroi, frente, delta, mult)
		"recuperar":
			_tocar("ch_parado", 1.0, 0.25)
			if t_estado > float(golpe.get("recup", 0.5)) / mult:
				_mudar("andar")
				t_pensar = randf_range(0.1, 0.5) / mult
		"dor":
			if t_estado > 0.75:
				_mudar("andar")
				t_pensar = 0.15
		"tonto":
			# aparado: aberto para o contra-ataque
			if t_estado > 1.9:
				_mudar("andar")
				t_pensar = 0.2
		"estocado":
			if t_estado > 1.2:
				_mudar("caido")
				_tocar("av_derrubado", 1.0, 0.05, true)
		"caido":
			if t_estado > 1.5 and anim_atual != "ch/av_levantar":
				_tocar("av_levantar", 1.2, 0.1, true)
			if t_estado > 1.5 + _dur("av_levantar") / 1.2:
				_mudar("andar")
				t_pensar = 0.1
				# levantou bravo
				if randf() < 0.5:
					_comecar_golpe("recuo")
		"poder":
			_fisica_poder(delta)
		"explodir":
			if t_estado > 0.55 and not batidas.has("explodiu"):
				batidas.append("explodiu")
				_explosao()
			if t_estado > 1.6:
				_mudar("recuperar")
				golpe = {"recup": 0.3}
		"vitoria":
			_tocar("ch_parado", 0.8, 0.3)
		"morto":
			pivo.rotation = pivo.rotation.lerp(Vector3.ZERO, clampf(delta * 6.0, 0.0, 1.0))
			if t_estado > 2.4:
				var k := clampf((t_estado - 2.4) / 2.5, 0.0, 1.0)
				visual.scale = Vector3.ONE * (1.0 - k * 0.15)
				for m in _mat_runas:
					m.albedo_color.a = 1.0 - k
				if k >= 1.0 and visual.visible:
					visual.visible = false
					_aura.emitting = false
	visual.rotation.y = rumo
	# movimento
	var acel := 14.0 if is_on_floor() else 4.0
	if estado == "golpe" and golpe.has("avanco"):
		acel = 60.0
	velocity.x = move_toward(velocity.x, quer.x, acel * delta)
	velocity.z = move_toward(velocity.z, quer.z, acel * delta)
	velocity.y = -0.5 if is_on_floor() else velocity.y - GRAVIDADE * delta
	if estado != "morto":
		move_and_slide()
	# passos pesados
	if estado == "andar" and Vector2(velocity.x, velocity.z).length() > 1.0:
		_passo_t -= delta * Vector2(velocity.x, velocity.z).length()
		if _passo_t <= 0.0:
			_passo_t = 2.3
			_som2("chefe_passo", -8.0)
	_mover_projeteis(delta)
	_atualizar_rastro()
	_atualizar_tela()


func _mult_vel() -> float:
	var m := 1.0
	if furia > 0.0:
		m *= 1.12
	if fase == 2:
		m *= 1.14
	return m


func _mult_dano() -> float:
	return (1.35 if furia > 0.0 else 1.0) * (1.2 if fase == 2 else 1.0)


func _virar_para(v: Vector3, vel: float, delta: float) -> void:
	if v.length() < 0.05:
		return
	var alvo := atan2(v.x, v.z)
	rumo = rotate_toward(rumo, alvo, vel * delta)


func _andar(para_heroi: Vector3, d: float, frente: Vector3, delta: float) -> Vector3:
	var quer := Vector3.ZERO
	var dir := para_heroi.normalized() if d > 0.01 else frente
	var lado_v := Vector3(dir.z, 0.0, -dir.x) * lado
	# herói colado ou atrás: conta o tempo (vira giro / recuo / brasas)
	t_perto = t_perto + delta if d < 2.6 else maxf(t_perto - delta * 2.0, 0.0)
	var atras := frente.dot(dir) < -0.2 and d < 4.0
	t_atras = t_atras + delta if atras else 0.0
	_virar_para(para_heroi, 4.5 if d > 3.0 else 3.2, delta)
	if d > 10.0:
		quer = dir * 5.6
		_tocar("ch_correr", 1.1)
	elif d > 3.3:
		# rodeia chegando perto (de lado, sempre olhando para o herói)
		quer = lado_v * 2.2 + dir * clampf(d - 3.0, 0.0, 2.0) * 1.1
		var a_lado := quer.normalized().dot(Vector3(frente.z, 0.0, -frente.x))
		if quer.normalized().dot(frente) > 0.6:
			_tocar("ch_andar", 1.25)
		else:
			_tocar("ch_lado_e" if a_lado > 0.0 else "ch_lado_d", 0.8)
	else:
		quer = lado_v * 1.0 - dir * 0.4
		_tocar("ch_lado_e" if lado > 0.0 else "ch_lado_d", 0.6)
	t_pensar -= delta * _mult_vel()
	# fase 2 com 40%: acende o espadão (uma vez só)
	if fase == 1 and fracao_vida() <= 0.4:
		_comecar_fase2()
		return Vector3.ZERO
	# poder: com 70% de vida (e de novo com 20%, depois que a fúria acabar)
	if (poder_usado == 0 and fracao_vida() <= 0.7) or (fase == 2 and fracao_vida() <= 0.2 and poder_usado == 1 and furia <= 0.0):
		_comecar_poder()
		return Vector3.ZERO
	if t_atras > 0.7:
		t_atras = 0.0
		var esquerda := Vector3(frente.z, 0.0, -frente.x).dot(dir) > 0.0
		_comecar_golpe("brasas" if esquerda and randf() < 0.6 else ("recuo" if randf() < 0.55 else "giro"))
		return Vector3.ZERO
	if t_pensar > 0.0:
		return quer
	t_pensar = randf_range(0.35, 1.0) * (0.6 if fase == 2 else 1.0)
	lado = -lado if randf() < 0.4 else lado
	_escolher_golpe(d)
	return quer


func _escolher_golpe(d: float) -> void:
	var r := randf()
	seq.clear()
	if d > 12.0:
		return    # corre até chegar mais perto
	if d > 5.5:
		if r < 0.3:
			_comecar_golpe("estocada_desliza")
		elif r < 0.55:
			if randf() < 0.4:
				seq = ["salto"]           # uiva e depois salta (o uivo é uma abertura!)
				_comecar_golpe("uivo")
			else:
				_comecar_golpe("salto")
		elif r < 0.82:
			mortais = randi_range(1, 3) if fase == 1 else randi_range(2, 3)
			_comecar_golpe("mortal")
		elif d < 8.5:
			_comecar_golpe("corte_arrastado")
		return
	if d > 3.4:
		if r < 0.25:
			_comecar_golpe("corte_arrastado")
		elif r < 0.45:
			_comecar_golpe("estocada_desliza")
		elif r < 0.62:
			mortais = randi_range(1, 2)
			_comecar_golpe("mortal")
		return    # senão: chega mais perto
	# perto
	if t_perto > 3.0 and r < 0.45:
		t_perto = 0.0
		_comecar_golpe("giro")
		return
	if r < 0.52:
		# combo de 1 a 3 golpes leves (às vezes termina com um pesado ou recua)
		var n := randi_range(1, 3) if fase == 1 else randi_range(2, 4)
		for i in n:
			seq.append(LEVES[randi() % LEVES.size()])
		var fim := randf() * (0.8 if fase == 2 else 1.0)
		if fim < 0.2:
			seq.append("golpe_cima")
		elif fim < 0.34:
			seq.append("giro")
		elif fim < 0.44:
			seq.append("corte_largo")
		elif fim < 0.52:
			seq.append("recuo")
		_comecar_golpe(seq.pop_front())
	elif r < 0.67:
		_comecar_golpe("golpe_cima")
	elif r < 0.82:
		_comecar_golpe("corte_largo")
	elif r < 0.9:
		_comecar_golpe("giro")
	else:
		seq = ["estocada_desliza"] if randf() < 0.5 else ["salto"]
		_comecar_golpe("recuo")


func _comecar_golpe(qual: String) -> void:
	heroi_rolou = false
	t_segura = 0.0
	golpe = G[qual].duplicate()
	golpe["nome"] = qual
	ultimo_golpe = qual
	batidas.clear()
	_mudar("golpe")
	_tocar(golpe["anim"], float(golpe["v_prep"]) * _mult_vel(), 0.08, true)
	if golpe.has("ini"):
		anim.seek(_dur(golpe["anim"]) * float(golpe["ini"]), true)
	pivo.rotation = Vector3.ZERO
	if golpe.has("salto") or golpe.has("mortal"):
		salto_de = global_position


func _executar_golpe(para_heroi: Vector3, d: float, frente: Vector3, delta: float, mult: float) -> Vector3:
	var quer := Vector3.ZERO
	var dur := _dur(golpe["anim"])
	var f: float = anim.current_animation_position / dur if anim and anim.current_animation != "" else 1.0
	var prep: float = golpe["prep"]
	var nome_g: String = golpe["nome"]
	# finta: às vezes ele SEGURA o golpe lá em cima antes de soltar (quem rolou cedo apanha)
	if f >= prep and golpe.has("atraso") and not batidas.has("atraso"):
		batidas.append("atraso")
		if randf() < float(golpe["atraso"]) * (1.5 if fase == 2 else 1.0):
			t_segura = randf_range(0.18, 0.5)
	if t_segura > 0.0:
		t_segura -= delta
		anim.speed_scale = 0.02
		_virar_para(para_heroi, float(golpe["rastreio"]), delta)
		return Vector3.ZERO
	if f < prep:
		anim.speed_scale = float(golpe["v_prep"]) * mult
		_virar_para(para_heroi, float(golpe["rastreio"]), delta)
		# brilho de aviso na lâmina antes dos pesados
		if not golpe["aparavel"] and golpe["janelas"].size() > 0:
			for m in _mat_runas:
				m.albedo_color = Color(1.0, 0.45 + 0.4 * sin(t_estado * 20.0) * 0.5, 0.12)
	else:
		if not batidas.has("vuuush") and golpe["janelas"].size() > 0:
			batidas.append("vuuush")
			_som("chefe_vuuush" if not golpe["aparavel"] else "inimigo_golpe", 0.0, randf_range(0.85, 1.0))
		anim.speed_scale = float(golpe["v"]) * mult
		_virar_para(para_heroi, 0.8, delta)
	# avanço (passo, estocada deslizante, recuo para trás)
	if golpe.has("avanco"):
		var av: Array = golpe["avanco"]
		if f >= float(av[0]) and f <= float(av[1]):
			var v: float = av[2]
			if golpe.has("ate_heroi") and v > 0.0 and d < float(golpe["ate_heroi"]) + 0.6:
				v = 0.0
			quer = frente * v
	# giro do corpo inteiro (giro duplo, recuo com mortal para trás)
	if golpe.has("giro"):
		var gi: Array = golpe["giro"]
		var k := clampf((f - float(gi[0])) / (float(gi[1]) - float(gi[0])), 0.0, 1.0)
		k = k * k * (3.0 - 2.0 * k)
		if nome_g == "recuo":
			pivo.rotation.x = float(gi[2]) * k        # mortal para trás
		else:
			pivo.rotation.y = float(gi[2]) * k
	# salto com golpe: voa até onde o herói estava (com um pouco de antecipação)
	if golpe.has("salto"):
		var sj: Array = golpe["salto"]
		if f < float(sj[0]):
			salto_para = _alvo_pulo(para_heroi, d, 1.4)
		elif f <= float(sj[1]):
			var k := (f - float(sj[0])) / (float(sj[1]) - float(sj[0]))
			var p := salto_de.lerp(salto_para, k)
			global_position.x = p.x
			global_position.z = p.z
	# mortal para frente: o corpo dá uma volta inteira no ar e cai com a espada
	if golpe.has("mortal"):
		var mj: Array = golpe["mortal"]
		if f < float(mj[0]):
			salto_para = _alvo_pulo(para_heroi, d, 1.2)
			salto_de = global_position
		elif f <= float(mj[1]):
			var k := (f - float(mj[0])) / (float(mj[1]) - float(mj[0]))
			var p := salto_de.lerp(salto_para, k)
			global_position.x = p.x
			global_position.z = p.z
			pivo.position.y = 1.15 + sin(k * PI) * 2.1
			pivo.rotation.x = TAU * clampf(k * 1.08, 0.0, 1.0)
		else:
			pivo.position.y = lerpf(pivo.position.y, 1.15, clampf(delta * 20.0, 0.0, 1.0))
			pivo.rotation.x = 0.0
	# golpes que acertam
	var js: Array = golpe["janelas"]
	_rastro_ligado = false
	for i in js.size():
		var j: Array = js[i]
		if f >= float(j[0]) - 0.04 and f <= float(j[1]) + 0.03:
			_rastro_ligado = true
		if f >= float(j[0]) and f <= float(j[1]) and not batidas.has(i):
			if OS.has_environment("DEBUG_CHEFE"):
				print("DBG %s f=%.2f d=%.2f dot=%.2f h=%s" % [nome_g, f, d, frente.dot(para_heroi.normalized()), heroi.estado])
			if _acerta(para_heroi, d, frente):
				batidas.append(i)
				var r: String = heroi.receber_golpe(dano * float(golpe["dano"]) * _mult_dano(), self, str(golpe["tipo"]))
				if r == "acertou" and ("pesado" in str(golpe["tipo"]) or "derruba" in str(golpe["tipo"])) and heroi.has_method("camera_lenta"):
					heroi.camera_lenta(0.05, 0.09)       # "trava" no impacto: o golpe pesa
				if r == "aparado" and golpe["aparavel"]:
					_ser_aparado()
					return Vector3.ZERO
	# pancada no chão (pedras, tremor)
	if golpe.has("pancada") and f >= float(golpe["pancada"]) and not batidas.has("pancada"):
		batidas.append("pancada")
		var ponto := global_position + frente * 2.0
		if golpe.has("mortal") or golpe.has("salto"):
			ponto = global_position + frente * 1.2
		_pancada(ponto)
		if golpe.get("onda", false) and (fase == 2 or furia > 0.0):
			_onda_de_fogo(frente)
	# brasas jogadas com a mão livre
	if golpe.has("joga") and f >= float(golpe["joga"]) and not batidas.has("joga"):
		batidas.append("joga")
		_jogar_brasas()
	# grito (uivo)
	if golpe.has("grito") and f >= float(golpe["grito"]) and not batidas.has("grito"):
		batidas.append("grito")
		_som("chefe_uivo", 2.0, randf_range(0.95, 1.05))
		_tremer(0.45)
	if f >= float(golpe.get("fim", 0.97)) or not anim.is_playing():
		pivo.rotation = Vector3.ZERO
		pivo.position.y = 1.15
		for m in _mat_runas:
			m.albedo_color = Color(1.0, 0.45, 0.12) if furia <= 0.0 else Color(1.0, 0.6, 0.2)
		if nome_g == "mortal":
			mortais -= 1
			if mortais > 0 and heroi != null and heroi.estado != "morto":
				_comecar_golpe("mortal")
				return Vector3.ZERO
			golpe["recup"] = 1.1
		# o herói rolou durante o golpe: muitas vezes ele emenda outro na hora (pune a rolada)
		if seq.is_empty() and heroi_rolou and d < 6.5 and randf() < (0.72 if fase == 2 else 0.45):
			seq.append("estocada_leve" if d > 3.0 else ("corte_horiz" if randf() < 0.6 else "giro"))
			t_pausa = 0.02
			_mudar("pausa")
			return Vector3.ZERO
		if not seq.is_empty():
			_mudar("pausa")
			t_pausa = randf_range(0.0, 0.32 if fase == 1 else 0.16) / mult
		else:
			_mudar("recuperar")
	return quer


func _alvo_pulo(para_heroi: Vector3, d: float, parar: float) -> Vector3:
	# cai um pouco antes do herói (de frente para ele), mirando onde ele está indo
	var dir := para_heroi.normalized() if d > 0.01 else Vector3(sin(rumo), 0.0, cos(rumo))
	var futuro := heroi.global_position + heroi.velocity * Vector3(1, 0, 1) * 0.25 if heroi else global_position
	var alvo: Vector3 = futuro - dir * parar
	if alvo.distance_to(global_position) > 11.0:
		alvo = global_position + (alvo - global_position).normalized() * 11.0
	alvo.y = global_position.y
	return alvo


func _acerta(para_heroi: Vector3, d: float, frente: Vector3) -> bool:
	if heroi == null or heroi.estado == "morto":
		return false
	if absf(heroi.global_position.y - global_position.y) > 1.8:
		return false
	if d > float(golpe["alcance"]):
		return false
	if float(golpe["arco"]) <= -0.99 or d < 0.8:
		return true
	return frente.dot(para_heroi.normalized()) >= float(golpe["arco"])


func _ser_aparado() -> void:
	seq.clear()
	mortais = 0
	_mudar("tonto")
	pivo.rotation = Vector3.ZERO
	pivo.position.y = 1.15
	velocity = -Vector3(sin(rumo), 0.0, cos(rumo)) * 1.5
	_tocar("av_guarda_quebrada", 0.65, 0.04, true)


# ---------------------------------------------------------------- poder e fúria
func _comecar_poder() -> void:
	seq.clear()
	poder_usado += 1
	golpes_no_poder = 0
	_mudar("poder")
	_tocar("ch_ajoelhar", 1.0, 0.15, true)
	_som("chefe_poder", 0.0)
	_brasas_poder.emitting = true
	if hud and hud.has_method("mostrar_aviso"):
		hud.mostrar_aviso("Ele está juntando poder! Bata para interromper!")


func _fisica_poder(delta: float) -> void:
	# ajoelha (a animação para no meio) e a luz cresce; no fim, levanta e explode
	if anim.current_animation_position >= _dur("ch_ajoelhar") * 0.45:
		anim.speed_scale = 0.0
	_luz.light_energy = minf(t_estado * 1.2, 4.0)
	for m in _mat_runas:
		m.albedo_color = Color(1.0, 0.5 + 0.3 * sin(t_estado * 9.0), 0.15)
	if t_estado > 3.2:
		_brasas_poder.emitting = false
		_mudar("explodir")
		batidas.clear()
		_tocar("ch_explodir", 2.2, 0.08, true)
		anim.seek(_dur("ch_explodir") * 0.55, true)


func _interromper_poder() -> void:
	_brasas_poder.emitting = false
	_luz.light_energy = 0.0
	_mudar("tonto")
	t_estado = -0.6                 # fica aberto mais tempo: hora do contra-ataque!
	_tocar("av_guarda_quebrada", 0.6, 0.05, true)
	_som("guarda", 0.0)
	if hud and hud.has_method("mostrar_aviso"):
		hud.mostrar_aviso("Interrompido! Contra-ataque!")


func _explosao() -> void:
	_som("chefe_explosao", 4.0)
	_tremer(1.0)
	_luz.light_energy = 9.0
	create_tween().tween_property(_luz, "light_energy", 0.0, 1.2)
	_onda(global_position + Vector3.UP * 0.15, 5.5, Color(1.0, 0.45, 0.1))
	_faiscas_em(global_position + Vector3.UP * 1.2, Color(1.0, 0.55, 0.15), 70)
	if heroi != null and heroi.estado != "morto":
		var v := heroi.global_position - global_position
		v.y = 0.0
		if v.length() < 5.5:
			heroi.receber_golpe(dano * 1.6 * _mult_dano(), self, "derruba pesado inaparavel")
	furia = 40.0
	_aura.emitting = true
	for m in _mat_runas:
		m.albedo_color = Color(1.0, 0.6, 0.2)
	if hud and hud.has_method("mostrar_aviso"):
		hud.mostrar_aviso("Vorhal está em FÚRIA!")


func _comecar_fase2() -> void:
	seq.clear()
	mortais = 0
	fase = 2
	batidas.clear()
	_mudar("transformar")
	pivo.rotation = Vector3.ZERO
	pivo.position.y = 1.15
	_tocar("ch_uivo", 0.75, 0.15, true)
	_som("chefe_uivo", 4.0, 0.85)
	_brasas_poder.emitting = true
	if hud and hud.has_method("mostrar_aviso"):
		hud.mostrar_aviso("Vorhal acende o espadão!")


func _explosao_fase2() -> void:
	_brasas_poder.emitting = false
	_som2("chefe_explosao", 4.0)
	_tremer(1.0)
	_luz.light_energy = 10.0
	create_tween().tween_property(_luz, "light_energy", 2.2, 1.0)
	_onda(global_position + Vector3.UP * 0.15, 4.5, Color(1.0, 0.45, 0.1))
	_faiscas_em(global_position + Vector3.UP * 1.5, Color(1.0, 0.55, 0.15), 80)
	if heroi != null and heroi.estado != "morto":
		var v := heroi.global_position - global_position
		v.y = 0.0
		if v.length() < 4.5:
			heroi.receber_golpe(dano * 1.1, self, "derruba pesado inaparavel")
	if _chamas:
		_chamas.emitting = true
	_aura.emitting = true
	for m in _mat_runas:
		m.albedo_color = Color(1.0, 0.65, 0.25)


func _onda_de_fogo(frente: Vector3) -> void:
	# linha de explosões de fogo correndo pelo chão a partir da pancada
	var de := global_position
	for i in 7:
		var ponto := de + frente * (2.0 + i * 1.15)
		get_tree().create_timer(0.06 + i * 0.075, false).timeout.connect(_estouro_fogo.bind(ponto))


func _estouro_fogo(ponto: Vector3) -> void:
	if estado == "morto" or not is_inside_tree():
		return
	ponto.y = global_position.y + 0.1
	var p := _particulas(26, 0.6, Color(1.0, 0.5, 0.12))
	p.one_shot = true
	p.explosiveness = 0.85
	p.direction = Vector3.UP
	p.spread = 18.0
	p.initial_velocity_min = 3.5
	p.initial_velocity_max = 7.0
	p.gravity = Vector3(0, -3.0, 0)
	p.scale_amount_min = 2.0
	p.scale_amount_max = 4.0
	p.top_level = true
	add_child(p)
	p.global_position = ponto
	p.emitting = true
	get_tree().create_timer(1.2).timeout.connect(p.queue_free)
	_onda(ponto + Vector3.UP * 0.05, 1.2, Color(1.0, 0.5, 0.15))
	_som2("chefe_brasa", -4.0)
	if heroi != null and heroi.estado != "morto":
		var v := heroi.global_position - ponto
		v.y = 0.0
		if v.length() < 1.15:
			heroi.receber_golpe(dano * 0.8 * _mult_dano(), self, "derruba inaparavel")


func _fim_furia() -> void:
	furia = 0.0
	_aura.emitting = fase == 2
	for m in _mat_runas:
		m.albedo_color = Color(1.0, 0.45, 0.12)


# ---------------------------------------------------------------- efeitos
func _pancada(ponto: Vector3) -> void:
	_som2("chefe_pancada", 2.0)
	_tremer(float(golpe.get("tremer", 0.4)))
	_onda(ponto + Vector3.UP * 0.08, 2.4, Color(1.0, 0.7, 0.4))
	_faiscas_em(ponto + Vector3.UP * 0.2, Color(0.75, 0.68, 0.6), 26)


func _tremer(forca: float) -> void:
	if heroi != null and heroi.global_position.distance_to(global_position) < 18.0 and heroi.has_signal("impacto"):
		heroi.impacto.emit(forca * clampf(1.4 - heroi.global_position.distance_to(global_position) / 14.0, 0.3, 1.0))


func _onda(ponto: Vector3, raio: float, cor: Color) -> void:
	# anel no chão que cresce e some
	var mi := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.85
	tor.outer_radius = 1.0
	tor.rings = 32
	tor.ring_segments = 6
	mi.mesh = tor
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = cor
	mi.material_override = m
	mi.top_level = true
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = ponto
	mi.scale = Vector3(0.3, 0.05, 0.3)
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3(raio, 0.12, raio), 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.parallel().tween_property(m, "albedo_color:a", 0.0, 0.5)
	tw.tween_callback(mi.queue_free)


func _faiscas_em(ponto: Vector3, cor: Color, qtd: int) -> void:
	var p := _particulas(qtd, 0.7, cor)
	p.one_shot = true
	p.explosiveness = 0.95
	p.direction = Vector3.UP
	p.spread = 80.0
	p.initial_velocity_min = 2.5
	p.initial_velocity_max = 6.0
	p.gravity = Vector3(0, -9.0, 0)
	p.top_level = true
	add_child(p)
	p.global_position = ponto
	p.emitting = true
	get_tree().create_timer(1.5).timeout.connect(p.queue_free)


func _jogar_brasas() -> void:
	# bola de brasas da mão esquerda, em arco, na direção do herói
	if heroi == null:
		return
	_som2("chefe_brasa", 0.0)
	var b := Node3D.new()
	b.top_level = true
	add_child(b)
	var mao := global_position + Vector3.UP * 1.6 + Vector3(sin(rumo), 0.0, cos(rumo)) * 0.6
	if _sk and _sk.find_bone("LeftHand") >= 0:
		mao = _sk.global_transform * _sk.get_bone_global_pose(_sk.find_bone("LeftHand")).origin
	b.global_position = mao
	var bola := MeshInstance3D.new()
	var esf := SphereMesh.new()
	esf.radius = 0.22
	esf.height = 0.44
	bola.mesh = esf
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.55, 0.15)
	bola.material_override = m
	b.add_child(bola)
	var cauda := _particulas(40, 0.5, Color(1.0, 0.45, 0.1))
	cauda.gravity = Vector3(0, 1.0, 0)
	b.add_child(cauda)
	cauda.emitting = true
	var alvo := heroi.global_position + Vector3.UP * 0.9
	_projeteis.append({"no": b, "de": b.global_position, "alvo": alvo, "t": 0.0,
		"dur": clampf(b.global_position.distance_to(alvo) / 13.0, 0.25, 0.8)})


func _mover_projeteis(delta: float) -> void:
	for pj in _projeteis.duplicate():
		var b: Node3D = pj["no"]
		pj["t"] += delta
		var k: float = clampf(pj["t"] / pj["dur"], 0.0, 1.3)
		var dir: Vector3 = pj["alvo"] - pj["de"]
		b.global_position = pj["de"] + dir * k + Vector3.UP * sin(clampf(k, 0.0, 1.0) * PI) * 0.8
		var acertou: bool = heroi != null and heroi.estado != "morto" and b.global_position.distance_to(heroi.global_position + Vector3.UP * 0.9) < 0.8
		if acertou:
			heroi.receber_golpe(dano * float(G["brasas"]["dano"]) * _mult_dano(), self, "derruba")
		if acertou or k >= 1.3:
			_faiscas_em(b.global_position, Color(1.0, 0.5, 0.12), 24)
			b.queue_free()
			_projeteis.erase(pj)


func _atualizar_rastro() -> void:
	var im := _rastro.mesh as ImmediateMesh
	im.clear_surfaces()
	if _sk == null or _osso_mao < 0:
		return
	var t: Transform3D = _sk.global_transform * _sk.get_bone_global_pose(_osso_mao)
	if _rastro_ligado:
		_rastro_pts.push_front([t * base_local.lerp(ponta_local, 0.4), t * ponta_local])
	elif not _rastro_pts.is_empty():
		_rastro_pts.pop_back()
	while _rastro_pts.size() > 7:
		_rastro_pts.pop_back()
	if _rastro_pts.size() < 2:
		return
	var cor := Color(1.0, 0.55, 0.2) if (furia > 0.0 or not golpe.get("aparavel", true)) else Color(0.85, 0.9, 1.0)
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in _rastro_pts.size():
		var a := 0.32 * (1.0 - float(i) / _rastro_pts.size())
		im.surface_set_color(Color(cor, 0.0))
		im.surface_add_vertex(_rastro_pts[i][0])
		im.surface_set_color(Color(cor, a))
		im.surface_add_vertex(_rastro_pts[i][1])
	im.surface_end()


func _atualizar_tela() -> void:
	if hud == null or not hud.has_method("mostrar_chefe"):
		return
	if estado in ["dormindo"] or derrotado:
		return
	if estado == "morto":
		if t_estado > 3.0:
			hud.esconder_chefe()
		else:
			hud.mostrar_chefe(nome, 0.0)
		return
	hud.mostrar_chefe(nome, fracao_vida())


func _morrer() -> void:
	_mudar("morto")
	vida = 0.0
	seq.clear()
	_rastro_ligado = false
	_brasas_poder.emitting = false
	collision_layer = 0
	pivo.position.y = 1.15
	_tocar("ch_morrer", 0.7, 0.08, true)
	_som("chefe_morte", 3.0)
	_tremer(0.6)
	_faiscas_em(global_position + Vector3.UP * 1.4, Color(1.0, 0.5, 0.15), 60)
	_aura.emitting = true
	_aura.amount = 80
	morreu.emit(self)
	get_tree().call_group("recompensa", "ganhar", xp, ouro)
	if hud and hud.has_method("letreiro_grande"):
		hud.letreiro_grande("CHEFE DERROTADO")
	get_tree().create_timer(3.2).timeout.connect(func(): derrotado = true)


func _renascer() -> void:
	# o herói morreu: o chefe volta ao começo (se ainda não foi derrotado)
	if estado == "morto":
		return
	global_position = ponto_inicio
	velocity = Vector3.ZERO
	vida = vida_max
	rumo = rumo_inicio
	fase = 1
	poder_usado = 0
	_fim_furia()
	if _chamas:
		_chamas.emitting = false
	seq.clear()
	mortais = 0
	pivo.rotation = Vector3.ZERO
	pivo.position.y = 1.15
	_brasas_poder.emitting = false
	_luz.light_energy = 0.0
	anim_atual = ""
	if hud and hud.has_method("esconder_chefe"):
		hud.esconder_chefe()
	_dormir()


# ---------------------------------------------------------------- ajudantes
func _tocar(nome_a: String, vel := 1.0, mistura := 0.15, do_inicio := false) -> void:
	if anim == null:
		return
	anim.speed_scale = vel
	var n := "ch/" + nome_a
	if not anim.has_animation(n):
		return
	if anim_atual == n and not do_inicio:
		return
	anim_atual = n
	anim.play(n, mistura)
	if do_inicio:
		anim.seek(0.0, true)


func _dur(nome_a: String) -> float:
	if anim and anim.has_animation("ch/" + nome_a):
		return anim.get_animation("ch/" + nome_a).length
	return 1.0


func _som(nome_s: String, db := 0.0, tom := 1.0) -> void:
	if _sons.has(nome_s):
		_voz.stream = _sons[nome_s]
		_voz.volume_db = db
		_voz.pitch_scale = tom
		_voz.play()


func _som2(nome_s: String, db := 0.0) -> void:
	if _sons.has(nome_s):
		_voz2.stream = _sons[nome_s]
		_voz2.volume_db = db
		_voz2.pitch_scale = randf_range(0.92, 1.05)
		_voz2.play()


func _numero(valor: float, forte := false) -> void:
	var l := Label3D.new()
	l.text = str(roundi(valor))
	l.font = load("res://aventura/interface/fontes/AlegreyaSans-ExtraBold.ttf")
	l.font_size = 64 if forte else 44
	l.pixel_size = 0.005
	l.outline_size = 12
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.modulate = Color(1.0, 0.85, 0.35) if forte else Color(1.0, 0.97, 0.9)
	l.outline_modulate = Color(0.15, 0.04, 0.02)
	l.top_level = true
	add_child(l)
	l.global_position = global_position + Vector3(randf_range(-0.4, 0.4), 2.9, randf_range(-0.4, 0.4))
	var tw := l.create_tween()
	tw.tween_property(l, "global_position:y", l.global_position.y + 0.8, 0.9).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.9).set_delay(0.4)
	tw.tween_callback(l.queue_free)


func _textura_brilho() -> Texture2D:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var d := Vector2(x - 15.5, y - 15.5).length() / 16.0
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a))
	return ImageTexture.create_from_image(img)
