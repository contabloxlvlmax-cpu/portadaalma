extends CharacterBody3D
# Soulgate Aventura — o herói controlado na mão: andar, pular, rolar, parkour automático e LUTA
# (golpes em combo, escudo, aparar e contra-ataque, focar no inimigo — como no Dark Souls).
# O parkour é automático, como no Valdora: anda contra o obstáculo e o herói decide pela altura.
#   até 0,45 m  -> sobe o degrau andando
#   até 1,25 m  -> sobe na hora (fino = pula por cima)
#   até 2,7 m   -> escala (precisa empurrar um instante)
#   mais alto, fino demais (poste) ou sem espaço em cima (laje) -> recusa e avisa

signal aviso(texto: String)
signal morreu
signal impacto(forca: float)      # a câmera treme
signal bebeu                       # terminou o gole da poção (o hud cura e gasta a poção)
signal quer_beber                  # apertou o botão de poção (o hud diz se pode)

const VEL := 5.2
const VEL_AGACHADO := 2.2
const VEL_TRAVE := 2.0
const ACEL_CHAO := 30.0
const ACEL_AR := 10.0
const GRAVIDADE := 20.0
const PULO := 6.6            # pulo de ~1,1 m
const ROLAR_VEL := 9.0
const ROLAR_TEMPO := 0.5
const ALTURA := 1.7
const ALTURA_BAIXA := 1.0
const RAIO := 0.3
const PIVO := 0.85           # altura do meio do corpo (eixo da cambalhota)
const DEGRAU := 0.45
const SUBIR := 1.25
const ESCALAR := 2.7

var entrada := Vector2.ZERO      # joystick: x = direita, y = frente (comprimento 0..1)
var dir_teste = null             # usado pelos testes: direção direto no mundo
var dir_auto = null              # guia da missão: anda sozinho (o joystick tem prioridade)
var furia := false                # 14/12: fúria da Noite em Chamas (prologo.gd liga): bate mais forte, apanha menos
var em_cena := false             # diálogo/cena: parado, não obedece aos botões (cena() liga/desliga)
var anim_cena := ""              # animação que a cena mandou tocar ("" = parado)
var cam_yaw := 0.0
var estado := "livre"            # livre, rolando, parkour
var agachado := false
var equilibrando := false
var ultima_acao := ""            # para os testes e o aviso
var _movimento_parkour: Tween
var _inicio_parkour := Vector3.ZERO
var t_estado := 0.0
var empurrando := 0.0
var pedir_pulo := false
var ponto_inicio := Vector3.ZERO
var rumo := 0.0
var dir_rolar := Vector3.FORWARD

var visual: Node3D
var corpo: Node3D
var modelo: Node3D
var anim: AnimationPlayer
var anim_atual := ""
var forma: CollisionShape3D
var chao_pedra: Callable           # o mundo diz se o chão é de pedra (som do passo)
var chao_madeira: Callable         # ... ou de madeira (assoalho, ponte, cais)
var _lean := Vector2.ZERO          # inclinação do corpo (x = frente, z = lado nas curvas)
var _plano_antes := 0.0
var _t_derrapar := 0.0
var _sons := {}
var _vozes: Array = []
var _t_passo := 0.0
var poeira: CPUParticles3D
# ataque: cada ARMA tem seus golpes (animação + fases de tempo) no painel AJ.ARMAS
var arma: String = AJ.ARMA_PADRAO
var golpes: Array = AJ.ARMAS[AJ.ARMA_PADRAO]["golpes"]
var g_atual: Dictionary = {}               # golpe em andamento (um item de golpes)
var _passo_vel := 0.0                      # velocidade do passo à frente do golpe atual
var _passo_janela := Vector2.ZERO          # de onde até onde (posição da animação) o herói anda
var combo := -1
var dur_golpe := 0.6
var pedir_golpe := false
var t_ultimo_golpe := 9.0
var capsula: CapsuleShape3D
var golpe_acertou := false
var bonus_esquiva := 0.0                 # depois da esquiva perfeita: o próximo golpe sai mais forte (segundos)
var _recarga_esquiva := 0.0

# ---------------------------------------------------------------- luta: escudo, aparar, foco
const AJ := preload("res://aventura/ajustes_combate.gd")   # painel de ajustes do combate (game feel)
var VIGOR_MAX: float = AJ.VIGOR_MAX      # fôlego máximo: vem do atributo Fôlego da ficha (Dark Souls)
const CUSTO_GOLPE := AJ.CUSTO_GOLPE
const CUSTO_ROLAR := AJ.CUSTO_ROLAR
const CUSTO_APARAR := AJ.CUSTO_APARAR
const JANELA_APARAR := [0.05, 0.27]      # segundos depois de apertar em que a aparada pega
const DUR_APARAR := 0.55
const ALCANCE_GOLPE := 2.4
const VEL_FOCADO := 3.2                  # andando focado no inimigo
const VEL_ESCUDO := 2.2                  # andando com o escudo levantado
var ficha: RefCounted                    # estado do jogo (vida e força); sem ficha usa vida própria
var vida_propria := 300.0
var vigor := VIGOR_MAX
var t_sem_gastar := 9.0
var defendendo := false                  # dedo no botão do escudo
var segurando_escudo := false            # escudo levantado de verdade (pode estar defendendo)
var foco: Node3D = null                  # inimigo focado
var encaixe_escudo := Transform3D.IDENTITY
var escudo: Node3D
var espada_kit: Node3D
var armado := true                       # 13/12: antes de receber o kit da Mirtes ele não tem espada nem escudo
var camada: SkeletonModifier3D
var andar_tras := false
var alvo_estocada: Node3D
var estocada_feita := false
var empurrao := Vector3.ZERO
var t_lento := 0.0
var aparou_agora := false
var rastro: MeshInstance3D               # rastro de luz da espada (aventura/rastro_espada.gd)
var _buffer := ""                        # comando guardado (golpe/rolar/aparar) apertado um pouco antes da hora
var _t_buffer := 0.0


func _ready() -> void:
	add_to_group("heroi")
	capsula = CapsuleShape3D.new()
	capsula.radius = RAIO
	capsula.height = ALTURA
	forma = CollisionShape3D.new()
	forma.shape = capsula
	forma.position.y = ALTURA * 0.5
	add_child(forma)
	floor_snap_length = 0.3
	floor_max_angle = deg_to_rad(46.0)
	collision_mask = 1 | 2          # camada 2 = inimigos (o herói esbarra neles)
	visual = Node3D.new()
	add_child(visual)
	corpo = Node3D.new()
	corpo.position.y = PIVO
	visual.add_child(corpo)
	ponto_inicio = global_position
	if ResourceLoader.exists("res://sons/golpe.wav"):
		_sons["golpe"] = load("res://sons/golpe.wav")
	for nome in ["passo_terra_0", "passo_terra_1", "passo_terra_2", "passo_terra_3", "passo_pedra_0",
			"passo_pedra_1", "passo_pedra_2", "passo_pedra_3", "pulo", "pouso", "rolar",
			"aparar", "bloqueio", "acerto", "estocada", "guarda", "foco",
			"corte_0", "corte_1", "corte_2", "corte_pesado", "carne_0", "carne_1", "carne_2", "final_impacto",
			"apanhou_0", "apanhou_1", "apanhou_2", "metal_0", "metal_1", "metal_2", "vazio", "esquiva_perfeita",
			"passo_madeira_0", "passo_madeira_1", "passo_madeira_2", "passo_madeira_3", "derrapar"]:
		var cam := "res://aventura/sons/%s.wav" % nome
		if ResourceLoader.exists(cam):
			_sons[nome] = load(cam)
	for i in 7:
		var a := AudioStreamPlayer.new()
		a.volume_db = -10.0
		add_child(a)
		_vozes.append(a)
	poeira = CPUParticles3D.new()
	poeira.emitting = false
	poeira.one_shot = true
	poeira.amount = 14
	poeira.lifetime = 0.7
	poeira.explosiveness = 0.9
	poeira.direction = Vector3(0, 1, 0)
	poeira.spread = 80.0
	poeira.initial_velocity_min = 0.6
	poeira.initial_velocity_max = 1.6
	poeira.gravity = Vector3(0, -0.6, 0)
	poeira.damping_min = 2.0
	poeira.damping_max = 3.0
	poeira.scale_amount_min = 0.5
	poeira.scale_amount_max = 1.0
	var qm := QuadMesh.new()
	qm.size = Vector2(0.32, 0.32)
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.vertex_color_use_as_albedo = true
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var d := Vector2(x - 15.5, y - 15.5).length() / 16.0
			img.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - d, 0.0, 1.0)))
	pm.albedo_texture = ImageTexture.create_from_image(img)
	qm.material = pm
	poeira.mesh = qm
	var g := Gradient.new()
	g.set_color(0, Color(0.85, 0.78, 0.65, 0.55))
	g.set_color(1, Color(0.85, 0.8, 0.7, 0.0))
	poeira.color_ramp = g
	poeira.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	poeira.position = Vector3(0, 0.08, 0)
	add_child(poeira)
	rastro = preload("res://aventura/rastro_espada.gd").new()
	add_child(rastro)

const LOOPS := ["av_parado", "av_trote", "av_correr", "av_andar", "av_pulo_ar", "av_agachado", "av_agachado_andar",
		"av_salto_ar", "av_defender", "av_deslizar", "av_empurrar", "av_escudo"]
var tem_av := false          # tem as animações novas (Universal Animation Library, passadas para o herói)
var reencaixe: RefCounted = null   # quando o modelo tem esqueleto próprio: converte as animações (aventura/reencaixe.gd)
const ESPADA_SOLTA := "res://modelos/espada.glb"
var t_ar := 0.0
var t_pouso := 0.0
var vel_queda := 0.0


func trocar_modelo(caminho: String, anims := "") -> void:
	set_meta("mats_desenho", [])
	if modelo != null:
		modelo.queue_free()
	espada_kit = null
	modelo = load(caminho).instantiate()
	corpo.add_child(modelo)
	modelo.position.y = -PIVO
	for n in modelo.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		if caminho == "res://modelos/heroi.glb":
			preload("res://aventura/cintura.gd").ajustar(mi)
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s)
			if mat is StandardMaterial3D:
				var m := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
				if m.albedo_texture == null:
					m.vertex_color_use_as_albedo = true
					m.vertex_color_is_srgb = true
				m.metallic = 0.0
				if has_meta("luz_arinar"):
					var on: bool = preload("res://aventura/graficos.gd").shaders()
					m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON if on else BaseMaterial3D.DIFFUSE_BURLEY
					m.roughness = 0.74
					m.metallic_specular = 0.16
					m.rim_enabled = on
					m.rim = 0.21
					m.rim_tint = 0.45
					var lista: Array = get_meta("mats_desenho", [])
					lista.append(m)
					set_meta("mats_desenho", lista)
					add_to_group("mats_desenho_heroi")
				mi.set_surface_override_material(s, m)
	anim = null
	var aps := modelo.find_children("*", "AnimationPlayer", true, false)
	if aps.size() > 0:
		anim = aps[0] as AnimationPlayer
		for nome in ["idle", "run"]:
			if anim.has_animation(nome):
				anim.get_animation(nome).loop_mode = Animation.LOOP_LINEAR
	tem_av = false
	reencaixe = null
	if anims != "" and ResourceLoader.exists(anims) and anim == null:
		# modelo sem animação própria (só malha + esqueleto): ganha um AnimationPlayer na raiz
		anim = AnimationPlayer.new()
		anim.name = "AnimationPlayer"
		modelo.add_child(anim)
	if anim != null and anims != "" and ResourceLoader.exists(anims):
		var src: Node = load(anims).instantiate()
		var aps2 := src.find_children("*", "AnimationPlayer", true, false)
		var sk_m := modelo.find_children("*", "Skeleton3D", true, false)
		var sk_s := src.find_children("*", "Skeleton3D", true, false)
		if sk_m.size() > 0 and sk_s.size() > 0 and not preload("res://aventura/reencaixe.gd").iguais(sk_m[0], sk_s[0]):
			reencaixe = preload("res://aventura/reencaixe.gd").new()
			reencaixe.preparar(sk_m[0], sk_s[0])
			_fechar_maos(sk_m[0])
			_montar_espada_solta(sk_m[0])
		if aps2.size() > 0:
			var ap2 := aps2[0] as AnimationPlayer
			var lib := AnimationLibrary.new()
			for n in ap2.get_animation_list():
				var a: Animation = ap2.get_animation(n).duplicate()
				if reencaixe != null:
					a = reencaixe.converter(a)
				a.loop_mode = Animation.LOOP_LINEAR if LOOPS.has(str(n)) else Animation.LOOP_NONE
				lib.add_animation(n, a)
			if anim.has_animation_library("av"):
				anim.remove_animation_library("av")
			anim.add_animation_library("av", lib)
			tem_av = true
		if reencaixe != null:
			reencaixe.velho = null      # o esqueleto da biblioteca vai ser apagado; o que importa já foi lido
		src.free()
	anim_atual = ""
	_montar_escudo()
	_montar_rastro()
	armar(armado)
	if tem_av:
		_tocar_av("av_parado")
	else:
		_tocar("idle")


# BoneAttachment3D no osso; com esqueleto próprio põe um nó que reproduz o eixo do osso antigo,
# para escudo, espada e garrafa ficarem onde ficavam. Devolve o nó onde pendurar as coisas.
func _anexo(sk: Skeleton3D, osso: String) -> Node3D:
	var ba := BoneAttachment3D.new()
	ba.bone_name = osso
	sk.add_child(ba)
	if reencaixe == null:
		return ba
	var q := Node3D.new()
	q.name = "eixo_" + osso
	q.basis = reencaixe.quadro(osso)
	ba.add_child(q)
	return q


# o modelo novo vem com a mão aberta e os dedos não têm animação: fecha a direita em punho (espada)
# e a esquerda numa pegada (alça do escudo), mexendo no descanso dos dedos
func _fechar_maos(sk: Skeleton3D) -> void:
	for lado in ["Right", "Left"]:
		var forca := 1.0 if lado == "Right" else 0.7
		var mao := sk.find_bone(lado + "Hand")
		var i1 := sk.find_bone(lado + "HandIndex1")
		var p1 := sk.find_bone(lado + "HandPinky1")
		var m1 := sk.find_bone(lado + "HandMiddle1")
		if mao < 0 or i1 < 0 or p1 < 0 or m1 < 0:
			continue
		var o := sk.get_bone_global_rest(mao).origin
		var dmao := (sk.get_bone_global_rest(m1).origin - o).normalized()
		var palma := (sk.get_bone_global_rest(i1).origin - sk.get_bone_global_rest(p1).origin).cross(dmao).normalized()
		if palma.y > 0.0:
			palma = -palma
		for dedo in ["Index", "Middle", "Ring", "Pinky", "Thumb"]:
			for j in [1, 2, 3]:
				var i := sk.find_bone(lado + "Hand" + dedo + str(j))
				var f := sk.find_bone(lado + "Hand" + dedo + str(j + 1))
				if i < 0 or f < 0:
					continue
				var g := sk.get_bone_global_rest(i)
				var d := (sk.get_bone_global_rest(f).origin - g.origin).normalized()
				var eixo := d.cross(palma)
				if eixo.length() < 0.01:
					continue
				var ang: float = ([1.05, 1.25, 0.9] if dedo != "Thumb" else [0.25, 0.45, 0.35])[j - 1] * forca
				var nova := Basis(Quaternion(eixo.normalized(), ang)) * g.basis
				var pai := sk.get_bone_parent(i)
				var local := sk.get_bone_global_rest(pai).basis.inverse() * nova if pai >= 0 else nova
				var q := local.get_rotation_quaternion()
				sk.set_bone_rest(i, Transform3D(Basis(q), sk.get_bone_rest(i).origin))
				sk.set_bone_pose_rotation(i, q)


# modelo sem espada própria: pendura a espada do guardião (modelos/espada.glb) na mão direita
func _montar_espada_solta(sk: Skeleton3D) -> void:
	if not ResourceLoader.exists(ESPADA_SOLTA) or sk.find_bone("RightHand") < 0:
		return
	var e: Node3D = load(ESPADA_SOLTA).instantiate()
	var no := _anexo(sk, "RightHand")
	no.add_child(e)
	e.transform = reencaixe.descanso_velho("RightHand").affine_inverse()
	e.set_meta("solta", true)
	# Pivô medido no espaço local do GLB. O encaixe do eixo sozinho deixava
	# a mão deslizar ao longo do objeto e cobrir a guarda.
	var mi: MeshInstance3D = null
	for n in e.find_children("*", "MeshInstance3D", true, false):
		mi = n
	var dedos := ["RightHandIndex1", "RightHandPinky1", "RightHandIndex3", "RightHandPinky3"]
	if mi == null or mi.mesh == null:
		return
	espada_kit = e
	# Mantém a malha, a escala e as cores originais. O polimento só vale para Thalion.
	if modelo.scene_file_path == "res://modelos/heroi.glb":
		var original := mi.mesh.surface_get_material(0) as StandardMaterial3D
		if original:
			var polido := original.duplicate() as StandardMaterial3D
			polido.vertex_color_use_as_albedo = true
			polido.metallic = 0.16
			polido.roughness = 0.43
			polido.metallic_specular = 0.52
			mi.set_surface_override_material(0, polido)
	var punho := Vector3.ZERO
	for d in dedos:
		var i := sk.find_bone(d)
		if i < 0:
			return
		punho += sk.get_bone_global_rest(i).origin / 4.0
	var quadro_rest := sk.get_bone_global_rest(sk.find_bone("RightHand")) * Transform3D(no.basis, Vector3.ZERO)
	punho = quadro_rest.affine_inverse() * punho
	var centro_local := Vector3(-0.2902,0.7678,-0.1230)
	var eixo := Vector3(-0.44504,0.51846,0.73017).normalized()
	var linha := sk.get_bone_global_rest(sk.find_bone("RightHandIndex1")).origin - sk.get_bone_global_rest(sk.find_bone("RightHandPinky1")).origin
	linha = (quadro_rest.basis.inverse()*linha).normalized()
	var atual := (e.basis*mi.basis*eixo).normalized()
	if linha.dot(atual)<0:
		linha = -linha
	e.basis = Basis(Quaternion(atual,atual.slerp(linha,0.42))) * e.basis
	e.position += punho - e.transform * (mi.transform * centro_local)
	mi.set_meta("centro_local",centro_local)


# rastro da espada: acha a ponta da lâmina (o vértice da malha "espada" mais longe da mão) e prende
# dois marcadores (base e ponta) no osso da mão direita; o rastro segue esses dois pontos
func _montar_rastro() -> void:
	if rastro == null:
		return
	rastro.base = null
	rastro.ponta = null
	var sks := modelo.find_children("*", "Skeleton3D", true, false)
	if sks.is_empty():
		return
	var sk := sks[0] as Skeleton3D
	var osso := sk.find_bone("RightHand")
	if osso < 0:
		return
	var mao: Transform3D = sk.get_bone_global_rest(osso)
	var ponta_rest := Vector3.ZERO
	var achou := false
	if reencaixe != null:
		# espada solta: os vértices estão no espaço do esqueleto antigo; os marcadores ficam presos na própria malha
		for n in modelo.find_children("*", "MeshInstance3D", true, false):
			if str(n.name).to_lower().contains("espada") and (n as MeshInstance3D).mesh != null:
				var mi := n as MeshInstance3D
				var tm := mi.transform
				var no: Node3D = mi.get_parent() as Node3D
				while no != null and not no.has_meta("solta"):
					tm = no.transform * tm
					no = no.get_parent() as Node3D
				# tm: malha -> espaço da mão antiga deslocada; a origem da mão antiga, no espaço da malha:
				var mao_local: Vector3 = mi.get_meta("centro_local",Vector3.ZERO)
				var vs: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
				var melhor := -1.0
				for v in vs:
					var d := v.distance_to(mao_local)
					if d > melhor:
						melhor = d
						ponta_rest = v
				var b0 := Node3D.new()
				b0.position = mao_local.lerp(ponta_rest, 0.22)
				mi.add_child(b0)
				var p0 := Node3D.new()
				p0.position = ponta_rest
				mi.add_child(p0)
				rastro.base = b0
				rastro.ponta = p0
				return
	for n in modelo.find_children("*", "MeshInstance3D", true, false):
		if str(n.name).to_lower().contains("espada") and (n as MeshInstance3D).mesh != null:
			var vs: PackedVector3Array = (n as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			var melhor := -1.0
			for v in vs:
				var d := v.distance_to(mao.origin)
				if d > melhor:
					melhor = d
					ponta_rest = v
			achou = melhor > 0.2
	if not achou:
		ponta_rest = mao * Vector3(0.0, 0.8, 0.0)        # sem malha de espada: 80 cm na direção do osso
	var ba := BoneAttachment3D.new()
	ba.bone_name = "RightHand"
	sk.add_child(ba)
	var inv := mao.affine_inverse()
	var base := Node3D.new()
	base.position = inv * mao.origin.lerp(ponta_rest, 0.22)
	ba.add_child(base)
	var ponta := Node3D.new()
	ponta.position = inv * ponta_rest
	ba.add_child(ponta)
	rastro.base = base
	rastro.ponta = ponta


# escudo redondo no antebraço esquerdo + camada do tronco (torção e pose de defesa)
func _montar_escudo() -> void:
	escudo = null
	camada = null
	var sks := modelo.find_children("*", "Skeleton3D", true, false)
	if sks.is_empty():
		return
	var sk := sks[0] as Skeleton3D
	if sk.find_bone("LeftForeArm") < 0:
		return
	var ba := _anexo(sk, "LeftForeArm")
	escudo = load("res://aventura/modelos/escudo/escudo.gltf").instantiate()
	ba.add_child(escudo)
	encaixe_escudo = Transform3D(Basis(Vector3.UP,PI*0.5),Vector3(0.07,-0.13,0.0))
	if reencaixe != null and sk.find_bone("LeftHand") >= 0:
		# O eixo local Y segue o antebraço real, inclusive durante a defesa.
		var ref := sk.get_bone_global_rest(sk.find_bone("LeftForeArm")) * Transform3D(ba.basis,Vector3.ZERO)
		var pulso := ref.affine_inverse()*sk.get_bone_global_rest(sk.find_bone("LeftHand")).origin
		var y := -pulso.normalized()
		var x := y.cross(Vector3.RIGHT).normalized()
		var z := x.cross(y).normalized()
		encaixe_escudo = Transform3D(Basis(x,y,z),pulso*0.68+z*0.054)
	encaixe_escudo.basis = encaixe_escudo.basis.scaled(Vector3.ONE*0.92)
	escudo.transform = encaixe_escudo
	camada = preload("res://aventura/camada_corpo.gd").new()
	sk.add_child(camada)
	if reencaixe != null:
		for i in sk.get_bone_count():
			var p := sk.get_bone_parent(i)
			if p >= 0:
				camada.eixos[i] = Quaternion(reencaixe.quadro(sk.get_bone_name(p)))
	if tem_av and anim.has_animation("av/av_escudo"):
		camada.preparar(anim.get_animation("av/av_escudo"), 0.6)


# ---------------------------------------------------------------- comandos
func pular() -> void:
	if em_cena:
		return
	pedir_pulo = true


func rolar(guardar := true) -> bool:
	# Toques durante o rolamento não vão para a fila do próximo movimento.
	if em_cena or estado == "rolando":
		return false
	# rolar também cancela um golpe (para desviar no meio da luta) e a recuperação da aparada
	# como no Dark Souls o golpe NÃO se cancela: só dá para rolar depois que a lâmina acertou
	if (estado != "livre" and not (estado == "atacando" and _golpe_depois_do_impacto()) and not (estado == "aparando" and t_estado > JANELA_APARAR[1])) or not is_on_floor():
		if guardar:
			_guardar("rolar")
		return false
	if vigor <= 0.0:
		_avisar("Sem fôlego")
		return false
	if _buffer == "rolar":
		_buffer = ""
	_gastar(CUSTO_ROLAR)
	estado = "rolando"
	t_estado = 0.0
	var d := _direcao()
	dir_rolar = d.normalized() if d.length() > 0.2 else Vector3(sin(rumo), 0.0, cos(rumo))
	rumo = atan2(dir_rolar.x, dir_rolar.z)
	visual.rotation.y = rumo
	_capsula(ALTURA_BAIXA)
	_acao("Rolou")
	tocar_som("rolar", -6.0)
	_soltar_poeira(AJ.POEIRA_ROLAR)
	if tem_av:
		# Outro giro pode começar antes de a pose de caminhada voltar.
		anim_atual = ""
		_tocar_av("av_rolar", _dur("av_rolar") / ROLAR_TEMPO, 0.06)
		if anim and anim.current_animation == "av/av_rolar":
			anim.seek(0.0, true)
		return true
	var tw := create_tween()
	corpo.scale = Vector3.ONE * 0.8
	tw.tween_property(corpo, "rotation:x", TAU, ROLAR_TEMPO)
	tw.tween_callback(func():
		corpo.rotation.x = 0.0
		corpo.scale = Vector3.ONE)
	return true


# mostra/esconde espada e escudo (antes do kit da Guilda o Thalion está desarmado)
func armar(sim: bool) -> void:
	armado = sim
	if espada_kit:
		espada_kit.visible = sim
	if modelo:
		for n in modelo.find_children("*", "MeshInstance3D", true, false):
			if str(n.name).to_lower().contains("espada"):
				(n as MeshInstance3D).visible = sim
	if escudo:
		escudo.visible = sim
	if not sim:
		defendendo = false


func atacar(guardar := true) -> bool:
	if em_cena or not armado:
		return false
	if estado == "atacando":
		if _pos_golpe() > AJ.COMBO_ENCADEAR_A_PARTIR:
			pedir_golpe = true
			return true
		if guardar:
			_guardar("golpe")
		return false
	# logo depois de uma aparada certa já dá para contra-atacar (corta a volta do escudo)
	if estado == "aparando" and aparou_agora:
		var t0 := _inimigo_para_estocada()
		if t0 != null:
			_estocada(t0)
			return true
		return false
	if estado != "livre" or not is_on_floor() or agachado:
		if guardar and estado in ["rolando", "aparando", "atingido", "guarda_quebrada", "estocada"]:
			_guardar("golpe")
		return false
	# inimigo tonto (aparado) bem na frente: contra-ataque
	var tonto := _inimigo_para_estocada()
	if tonto != null:
		_estocada(tonto)
		return true
	if vigor <= 0.0:
		_avisar("Sem fôlego")
		return false
	_golpe()
	return true


# BUFFER (como no Hades): apertou um pouco antes da hora -> o comando sai assim que der (até AJ.BUFFER s)
func _guardar(acao: String) -> void:
	_buffer = acao
	_t_buffer = 0.0


func _rodar_buffer(delta: float) -> void:
	if _buffer == "":
		return
	_t_buffer += delta
	if _t_buffer > AJ.BUFFER:
		_buffer = ""
		return
	var ok := false
	match _buffer:
		"golpe":
			ok = atacar(false)
		"rolar":
			ok = rolar(false)
		"aparar":
			ok = aparar(false)
	if ok:
		_buffer = ""


func _golpe() -> void:
	pedir_golpe = false
	estado = "atacando"
	t_estado = 0.0
	combo = (combo + 1) % golpes.size() if t_ultimo_golpe < AJ.COMBO_ESQUECE else 0
	g_atual = golpes[combo]
	t_ultimo_golpe = 0.0
	golpe_acertou = false
	_gastar(CUSTO_GOLPE)
	var d := _direcao()
	if _focado():
		rumo = _yaw_para(foco.global_position)
		visual.rotation.y = rumo
	elif d.length() > 0.2:
		rumo = atan2(d.x, d.z)
		visual.rotation.y = rumo
	var nome: String = g_atual["anim"]
	if tem_av and anim.has_animation("av/" + nome):
		var fases: Array = g_atual["fases"]
		dur_golpe = _tempo_real(0.0, float(g_atual["fim"]))
		_tocar_av(nome, float(fases[0][1]), 0.06)
		anim.seek(0.0, true)
	else:
		dur_golpe = 0.55
		_tocar("attack", 1.3)
	# passo à frente: começa no fim do preparo e vai até a lâmina acertar
	var ini := maxf(float(g_atual["fases"][0][0]) - 0.08, 0.0)
	_passo_janela = Vector2(ini, float(g_atual["impacto"]))
	_passo_vel = minf(float(g_atual["passo"]) / maxf(_tempo_real(_passo_janela.x, _passo_janela.y), 0.05), 6.0)
	if _inimigo_colado():
		_passo_vel = 0.0
	# espada cortando o ar: o último golpe do combo tem som próprio, mais pesado
	if combo == golpes.size() - 1:
		tocar_som("corte_pesado", -5.0)
	else:
		tocar_som("corte_%d" % (combo % 3), -8.0)
	_acao("Golpe %d" % (combo + 1))


# ---------------------------------------------------------------- fases do golpe (por arma)
func trocar_arma(nome: String) -> void:
	if not AJ.ARMAS.has(nome):
		return
	arma = nome
	golpes = AJ.ARMAS[nome]["golpes"]
	combo = -1


# posição do golpe atual: 0 = começo da animação, 1 = fim
func _pos_golpe() -> float:
	if estado != "atacando":
		return 1.0
	if tem_av and anim and anim.current_animation == "av/" + str(g_atual.get("anim", "")):
		var L := anim.current_animation_length
		return anim.current_animation_position / L if L > 0.0 else 1.0
	return t_estado / maxf(dur_golpe, 0.05)


func _vel_fase(p: float) -> float:
	for f in g_atual.get("fases", []):
		if p < float(f[0]):
			return float(f[1])
	return float(g_atual["fases"].back()[1]) if g_atual.has("fases") else 1.3


# quanto tempo de verdade (s) a animação leva para ir de p0 até p1, com as velocidades das fases
func _tempo_real(p0: float, p1: float) -> float:
	var L := _dur(str(g_atual.get("anim", "")))
	var t := 0.0
	var de := 0.0
	for f in g_atual.get("fases", []):
		var ate := float(f[0])
		var a := maxf(de, p0)
		var b := minf(ate, p1)
		if b > a:
			t += (b - a) * L / maxf(float(f[1]), 0.05)
		de = ate
	return t


# começo do corte = fim da última fase antes do impacto (pula o preparo e a pausa no alto)
func _inicio_corte() -> float:
	var ini := 0.0
	for f in g_atual.get("fases", []):
		if float(f[0]) < float(g_atual.get("impacto", 0.4)):
			ini = float(f[0])
	return ini


func _golpe_depois_do_impacto() -> bool:
	return golpe_acertou and _pos_golpe() >= float(g_atual.get("impacto", 0.4)) + AJ.ROLAR_DEPOIS_DO_IMPACTO


# inimigo já colado na frente: não dá o passo (não empurra nem atravessa)
func _inimigo_colado() -> bool:
	var frente := Vector3(sin(rumo), 0.0, cos(rumo))
	for e in get_tree().get_nodes_in_group("inimigos"):
		if not e.vivo():
			continue
		var v: Vector3 = e.global_position - global_position
		v.y = 0.0
		var raio_e: float = e.get("raio_corpo") if e.get("raio_corpo") != null else 0.0
		if v.length() < raio_e + 1.0 and (v.length() < 0.3 or frente.dot(v.normalized()) > 0.3):
			return true
	return false


func _direcao() -> Vector3:
	if dir_teste != null:
		return dir_teste
	if dir_auto != null and entrada.length() < 0.2:
		return dir_auto
	var e := entrada.limit_length(1.0)
	var frente := Vector3(-sin(cam_yaw), 0.0, -cos(cam_yaw))
	var direita := Vector3(cos(cam_yaw), 0.0, -sin(cam_yaw))
	return direita * e.x + frente * e.y


# ---------------------------------------------------------------- física
func _physics_process(delta: float) -> void:
	t_estado += delta
	if em_cena:
		# cena/diálogo: fica onde está (só a gravidade), tocando a animação que a cena pediu
		velocity.x = move_toward(velocity.x, 0.0, 30.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 30.0 * delta)
		velocity.y = 0.0 if is_on_floor() else velocity.y - GRAVIDADE * delta
		move_and_slide()
		if tem_av and anim_cena == "":
			_tocar_av("av_parado", 1.0, 0.25)
		visual.rotation.y = lerp_angle(visual.rotation.y, rumo, clampf(delta * 8.0, 0.0, 1.0))
		return
	_atualizar_vigor(delta)
	_atualizar_camada(delta)
	_rodar_buffer(delta)
	_atualizar_rastro()
	if estado == "parkour":
		# Um movimento interrompido não pode desativar a física para sempre.
		if _movimento_parkour and _movimento_parkour.is_running() and t_estado < 1.6:
			return
		if _movimento_parkour:
			_movimento_parkour.kill()
		global_position = _inicio_parkour
		_fim_parkour()
	if estado != "livre" and _lean.length() > 0.001:
		_lean = _lean.lerp(Vector2.ZERO, clampf(delta * 12.0, 0.0, 1.0))
		visual.rotation.x = _lean.x
		visual.rotation.z = _lean.y
	if estado != "bebendo" and _garrafa and _garrafa.visible:
		_mostrar_garrafa(false)          # apanhou no meio do gole: guarda a garrafa
	if estado in ["aparando", "atingido", "guarda_quebrada", "estocada", "derrubado", "morto"]:
		_fisica_luta(delta)
		return
	if estado == "bebendo":
		_fisica_beber(delta)
		return
	if foco != null and not _focado():
		_perdeu_foco()
	t_ultimo_golpe += delta
	if ficha != null and "folego_max" in ficha and VIGOR_MAX != float(ficha.folego_max):
		VIGOR_MAX = float(ficha.folego_max)
		vigor = minf(vigor, VIGOR_MAX)
	bonus_esquiva = maxf(bonus_esquiva - delta, 0.0)
	_recarga_esquiva = maxf(_recarga_esquiva - delta, 0.0)
	if estado == "atacando":
		# fases do golpe (painel AJ.ARMAS): preparo lento -> corte rápido -> recuperação
		var p := _pos_golpe()
		if tem_av and anim:
			anim.speed_scale = _vel_fase(p)
		# a arma "leva" o corpo: um passo para a frente junto com o corte; no preparo fica plantado
		var f := Vector3(sin(rumo), 0.0, cos(rumo))
		var passo := _passo_vel if p >= _passo_janela.x and p < _passo_janela.y else 0.0
		if passo > 0.0 and _inimigo_colado():
			_passo_vel = 0.0
			passo = 0.0
		velocity.x = move_toward(velocity.x, f.x * passo, 60.0 * delta)
		velocity.z = move_toward(velocity.z, f.z * passo, 60.0 * delta)
		velocity.y -= GRAVIDADE * delta
		move_and_slide()
		if not golpe_acertou and p >= float(g_atual.get("impacto", 0.4)):
			golpe_acertou = true
			_acertar_golpe()
		if p >= float(g_atual.get("encadeia", 0.8)) and pedir_golpe:
			_golpe()
		elif p >= float(g_atual.get("fim", 1.0)):
			estado = "livre"
		return
	if estado == "rolando":
		var k := 1.0 - 0.45 * (t_estado / ROLAR_TEMPO)
		velocity.x = dir_rolar.x * ROLAR_VEL * k
		velocity.z = dir_rolar.z * ROLAR_VEL * k
		velocity.y -= GRAVIDADE * delta
		move_and_slide()
		if t_estado >= ROLAR_TEMPO:
			estado = "livre"
			Efeitos.poeira(global_position + dir_rolar * 0.4, AJ.POEIRA_ROLAR)
			# rolou para baixo de algo baixo: continua agachado
			_agachar(not _raio(global_position + Vector3.UP * 0.5, global_position + Vector3.UP * (ALTURA + 0.05)).is_empty())
		return

	var d := _direcao()
	_checar_agachar(d)
	equilibrando = is_on_floor() and _chao_estreito()
	segurando_escudo = defendendo and escudo != null and is_on_floor()
	var vmax := VEL_AGACHADO if agachado else (VEL_TRAVE if equilibrando else VEL)
	if segurando_escudo:
		vmax = minf(vmax, VEL_ESCUDO)
	elif _focado():
		vmax = minf(vmax, VEL_FOCADO)
	# arranque um pouco mais macio que a freada (responde rápido ao soltar); virada brusca correndo = derrapa
	var acel := ACEL_AR
	var plano0 := Vector2(velocity.x, velocity.z).length()
	_t_derrapar = maxf(_t_derrapar - delta, 0.0)
	if is_on_floor():
		acel = AJ.ACEL_ARRANQUE if d.length() > 0.1 else AJ.FREIO
		var vdir := Vector2(velocity.x, velocity.z) / maxf(plano0, 0.01)
		var virada := plano0 > 3.6 and d.length() > 0.3 and vdir.dot(Vector2(d.x, d.z).normalized()) < -0.2
		var parou := plano0 > 4.2 and d.length() < 0.1
		if virada:
			acel = AJ.FREIO * 1.4
		if (virada or parou) and _t_derrapar <= 0.0 and not agachado:
			_t_derrapar = 0.6
			Efeitos.poeira(global_position + Vector3(velocity.x, 0, velocity.z).normalized() * 0.3, 8)
			tocar_som("derrapar", -12.0)
	velocity.x = move_toward(velocity.x, d.x * vmax, acel * delta)
	velocity.z = move_toward(velocity.z, d.z * vmax, acel * delta)
	if is_on_floor():
		if pedir_pulo and not agachado:
			velocity.y = PULO
			_acao("Pulou")
			tocar_som("pulo", -6.0)
			Efeitos.esmagar(visual, -0.07)                                        # estica ao sair do chão
	else:
		velocity.y -= GRAVIDADE * delta
	pedir_pulo = false

	if d.length() > 0.3 and not _focado():      # lutando (com foco) não tenta escalar
		if _tentar_parkour(d.normalized(), delta):
			return
	else:
		empurrando = 0.0

	if empurrao.length() > 0.05:
		velocity += empurrao
	move_and_slide()
	if empurrao.length() > 0.05:
		velocity -= empurrao
		empurrao = empurrao.move_toward(Vector3.ZERO, 14.0 * delta)
	andar_tras = false
	if _focado():
		_virar_focado(d, delta)
	var rumo_antes := rumo
	if not _focado() and d.length() > 0.1:
		rumo = lerp_angle(rumo, atan2(d.x, d.z), clampf(delta * 12.0, 0.0, 1.0))
	visual.rotation.y = rumo
	# o corpo inclina para dentro da curva e um pouco para a frente ao acelerar (some quando para)
	var plano_l := Vector2(velocity.x, velocity.z).length()
	var giro := wrapf(rumo - rumo_antes, -PI, PI) / maxf(delta, 0.001)
	var alvo_lado := clampf(-giro * plano_l * AJ.INCLINA_CURVA, -AJ.INCLINA_MAX, AJ.INCLINA_MAX) if is_on_floor() else 0.0
	var alvo_frente := clampf((plano_l - _plano_antes) / maxf(delta, 0.001) * AJ.INCLINA_ACEL, -0.06, 0.1)
	_plano_antes = plano_l
	_lean = _lean.lerp(Vector2(alvo_frente, alvo_lado), clampf(delta * 8.0, 0.0, 1.0))
	visual.rotation.x = _lean.x
	visual.rotation.z = _lean.y

	var plano := Vector2(velocity.x, velocity.z).length()
	if is_on_floor():
		if t_ar > 0.35 and vel_queda < -5.0:
			t_pouso = 0.28
			tocar_som("pouso", -4.0)
			_soltar_poeira(14)
			Efeitos.esmagar(visual, clampf(-vel_queda * 0.012, 0.06, 0.14))      # amassa ao cair (peso)
		elif t_ar > 0.25:
			tocar_som(_som_passo(), -11.0)
		t_ar = 0.0
		if plano > 1.0:
			_t_passo -= delta
			if _t_passo <= 0.0:
				_t_passo = clampf(1.25 / plano, 0.24, 0.55)
				# passos baixinhos (13/12: estavam irritantes); correndo um pouco mais alto que andando
				tocar_som(_som_passo(), -19.0 if agachado else (-13.0 if plano > 5.0 else -15.0))
	else:
		t_ar += delta
		vel_queda = velocity.y
	t_pouso = maxf(t_pouso - delta, 0.0)
	if tem_av:
		_animar_av(plano)
	elif not is_on_floor():
		_tocar("run", 0.5)
	elif plano > 0.4:
		_tocar("run", clampf(plano / VEL, 0.45, 1.25))
	else:
		_tocar("idle")
	if global_position.y < -25.0:
		global_position = ponto_inicio
		velocity = Vector3.ZERO


func _animar_av(plano: float) -> void:
	if not is_on_floor() and t_ar > 0.08:
		if velocity.y > 1.5 and t_ar < 0.3:
			_tocar_av("av_pulo_ini", 2.2, 0.1)
		else:
			_tocar_av("av_pulo_ar", 1.0, 0.2)
	elif t_pouso > 0.0 and plano < 2.0:
		_tocar_av("av_pulo_fim", 2.6, 0.08)
	elif agachado:
		if plano > 0.3:
			_tocar_av("av_agachado_andar", clampf(plano / 1.6, 0.6, 1.6))
		else:
			_tocar_av("av_agachado", 1.0)
	elif plano > 0.4:
		if _focado() or segurando_escudo:
			# focado: sempre andando (para trás, a animação toca ao contrário)
			var v := clampf(plano / 1.5, 0.6, 1.9)
			_tocar_av("av_andar", -v if andar_tras else v)
		elif equilibrando or plano < 2.6:
			_tocar_av("av_andar", clampf(plano / 1.5, 0.6, 1.5))
		else:
			_tocar_av("av_trote", clampf(plano / 4.3, 0.8, 1.35))
	else:
		_tocar_av("av_parado", 1.0, 0.25)


func _dur(nome: String) -> float:
	if anim and anim.has_animation("av/" + nome):
		return anim.get_animation("av/" + nome).length
	return 1.0


func _tocar_av(nome: String, vel := 1.0, mistura := 0.15) -> void:
	if anim == null:
		return
	anim.speed_scale = vel
	var n := "av/" + nome
	if anim_atual == n or not anim.has_animation(n):
		return
	anim_atual = n
	anim.play(n, mistura)


# ---------------------------------------------------------------- parkour
# A quina pode caber no raio central sem haver espaço para o corpo inteiro.
func _cabe_no_destino(pes: Vector3) -> bool:
	var consulta := PhysicsShapeQueryParameters3D.new()
	consulta.shape = capsula
	consulta.transform = Transform3D(Basis.IDENTITY, pes + forma.position)
	consulta.exclude = [get_rid()]
	consulta.collision_mask = collision_mask
	return get_world_3d().direct_space_state.intersect_shape(consulta, 1).is_empty()


func _tentar_parkour(frente: Vector3, delta: float) -> bool:
	var base := global_position
	var r := _raio(base + Vector3.UP * 0.15, base + Vector3.UP * 0.15 + frente * 0.7)
	if r.is_empty():
		empurrando = 0.0
		return false
	var n: Vector3 = r.normal
	n.y = 0.0
	if n.length() < 0.6:     # rampa: deixa a física cuidar
		return false
	n = n.normalized()
	if frente.dot(-n) < 0.55:
		empurrando = 0.0
		return false
	var ponto: Vector3 = r.position
	var perto := Vector2(ponto.x - base.x, ponto.z - base.z).length()
	# topo do obstáculo: raio de cima para baixo, um pouco para dentro dele
	var dentro := ponto - n * 0.25
	var cima := _raio(Vector3(dentro.x, base.y + ESCALAR + 0.2, dentro.z), Vector3(dentro.x, base.y + 0.02, dentro.z))
	var h := 99.0
	if not cima.is_empty():
		h = cima.position.y - base.y
	if h < 0.08:
		return false
	var topo := base.y + h
	# degrau: sobe andando
	if h <= DEGRAU:
		if perto < RAIO + 0.2 and is_on_floor():
			global_position.y = topo + 0.02
		return false
	if not is_on_floor() and h > SUBIR + 0.6:
		return false
	empurrando += delta
	if h > ESCALAR:
		if empurrando > 0.35:
			_avisar("Alto demais para escalar" if h > 50.0 else tr("Alto demais para escalar (%s m)") % _m(h))
		return false
	# é fino? (poste, mureta) — olha mais para dentro
	var longe := ponto - n * 0.7
	var cima2 := _raio(Vector3(longe.x, topo + 0.3, longe.z), Vector3(longe.x, base.y + 0.02, longe.z))
	var fino := cima2.is_empty() or absf(cima2.position.y - topo) > 0.2
	var sem_espaco := not _raio(Vector3(dentro.x, topo + 0.05, dentro.z), Vector3(dentro.x, topo + 1.55, dentro.z)).is_empty()
	if h <= SUBIR:
		if fino:
			# pula por cima: precisa de chão do outro lado
			var la := ponto - n * 1.05
			var chao := _raio(Vector3(la.x, topo + 0.3, la.z), Vector3(la.x, base.y - 3.0, la.z))
			if not chao.is_empty() and chao.position.y < topo - 0.3 and _cabe_no_destino(chao.position + Vector3.UP * 0.02):
				_pular_por_cima(ponto, n, topo, chao.position, h)
				return true
		if sem_espaco or not _cabe_no_destino(Vector3(ponto.x, topo + 0.02, ponto.z) - n * 0.45):
			_avisar("Não tem espaço em cima")
			return false
		_subir(ponto, n, topo, h, "Subiu", 0.22 + h * 0.14)
		return true
	if empurrando < 0.15:
		return false
	if fino:
		_avisar(tr("Estreito demais para subir (%s m)") % _m(h))
		return false
	if sem_espaco or not _cabe_no_destino(Vector3(ponto.x, topo + 0.02, ponto.z) - n * 0.45):
		_avisar(tr("Sem espaço em cima: só dá para se pendurar (%s m)") % _m(h))
		return false
	_subir(ponto, n, topo, h, "Escalou", 0.25 + h * 0.24)
	return true


func _subir(ponto: Vector3, n: Vector3, topo: float, h: float, nome: String, tempo: float) -> void:
	_comecar_parkour(n)
	if tem_av:
		_tocar_av("av_escalar", _dur("av_escalar") / (tempo + 0.16), 0.08)
	if h >= 1.0:   # degrau de escada não precisa de aviso
		_acao("%s %s m" % [nome, _m(h)])
	var rente := ponto + n * (RAIO + 0.05)
	var em_cima := ponto - n * 0.45
	var tw := create_tween()
	_movimento_parkour = tw
	tw.tween_property(self, "global_position", Vector3(rente.x, topo + 0.05, rente.z), tempo).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if not tem_av:
		tw.parallel().tween_property(corpo, "rotation:x", 0.35, tempo * 0.5)
	tw.tween_property(self, "global_position", Vector3(em_cima.x, topo + 0.02, em_cima.z), 0.16)
	if not tem_av:
		tw.parallel().tween_property(corpo, "rotation:x", 0.0, 0.16)
	tw.tween_callback(_fim_parkour)


func _pular_por_cima(ponto: Vector3, n: Vector3, topo: float, chao: Vector3, h: float) -> void:
	_comecar_parkour(n)
	_acao(tr("Pulou por cima %s m") % _m(h))
	if tem_av:
		_tocar_av("av_salto_ini", 2.4, 0.06)
	var sobre := ponto - n * 0.15
	var tw := create_tween()
	_movimento_parkour = tw
	tw.tween_property(self, "global_position", Vector3(sobre.x, topo + 0.25, sobre.z), 0.18 + h * 0.08).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if not tem_av:
		tw.parallel().tween_property(corpo, "rotation:z", 0.5, 0.18)
	tw.tween_property(self, "global_position", Vector3(chao.x, chao.y + 0.02, chao.z), 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if not tem_av:
		tw.parallel().tween_property(corpo, "rotation:z", 0.0, 0.24)
	tw.tween_callback(_fim_parkour)


func _comecar_parkour(n: Vector3) -> void:
	_inicio_parkour = global_position
	t_estado = 0.0
	estado = "parkour"
	empurrando = 0.0
	velocity = Vector3.ZERO
	rumo = atan2(-n.x, -n.z)
	visual.rotation.y = rumo
	if not tem_av:
		_tocar("run", 1.6)


func _fim_parkour() -> void:
	_movimento_parkour = null
	if estado != "parkour":
		return
	estado = "livre"
	corpo.rotation = Vector3.ZERO


# ---------------------------------------------------------------- agachar e trave
func _checar_agachar(d: Vector3) -> void:
	var b := global_position
	var f := d.normalized() if d.length() > 0.3 else Vector3(sin(rumo), 0.0, cos(rumo))
	var cabeca := _raio(b + Vector3.UP * 1.45, b + Vector3.UP * 1.45 + f * 0.8)
	var cintura := _raio(b + Vector3.UP * 0.7, b + Vector3.UP * 0.7 + f * 0.8)
	var passagem_baixa := not cabeca.is_empty() and cintura.is_empty()
	if agachado:
		# só levanta quando não tem nada em cima nem uma passagem baixa logo à frente
		var teto := _raio(b + Vector3.UP * 0.5, b + Vector3.UP * (ALTURA + 0.05))
		if teto.is_empty() and not (passagem_baixa and d.length() > 0.3):
			_agachar(false)
		return
	if d.length() < 0.3 or not is_on_floor():
		return
	if passagem_baixa:
		_agachar(true)


func _agachar(sim: bool) -> void:
	if sim == agachado:
		return
	agachado = sim
	_capsula(ALTURA_BAIXA if sim else ALTURA)
	var k := 0.66 if sim else 1.0
	if tem_av:
		k = 1.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(corpo, "scale", Vector3(1.0, k, 1.0), 0.15)
	tw.tween_property(corpo, "position:y", PIVO * k, 0.15)
	if sim:
		_acao("Abaixou")


func _capsula(alt: float) -> void:
	capsula.height = alt
	forma.position.y = alt * 0.5


func _chao_estreito() -> bool:
	var lado := Vector3(cos(rumo), 0.0, -sin(rumo))
	var b := global_position + Vector3.UP * 0.2
	var meio := _raio(b, b + Vector3.DOWN * 0.5)
	if meio.is_empty():       # na beirada de algo, não numa trave
		return false
	var e := _raio(b + lado * 0.32, b + lado * 0.32 + Vector3.DOWN * 0.6)
	var d := _raio(b - lado * 0.32, b - lado * 0.32 + Vector3.DOWN * 0.6)
	var sim := e.is_empty() and d.is_empty()
	if sim and not equilibrando:
		_acao("Equilibrando")
	return sim


# ---------------------------------------------------------------- sons e poeira
# liga/desliga o modo cena (diálogos, acordar...). Ao ligar, solta tudo que estava apertado.
func cena(ligar: bool) -> void:
	em_cena = ligar
	anim_cena = ""
	entrada = Vector2.ZERO
	dir_auto = null
	segurando_escudo = false
	pedir_golpe = false
	if ligar and estado in ["atacando", "rolando", "aparando"]:
		estado = "livre"


# a cena manda tocar uma animação do herói (ex.: "av_levantar"); vel 0 = congela no primeiro quadro
func tocar_cena(nome: String, vel := 1.0, ir_para_fim := false) -> void:
	anim_cena = nome
	if not tem_av or anim == null:
		return
	_tocar_av(nome, vel, 0.05)
	anim.seek(anim.current_animation_length * 0.999 if ir_para_fim else 0.0, true)


func tocar_som(nome: String, vol := -10.0) -> void:
	if not _sons.has(nome):
		return
	for a in _vozes:
		if not a.playing:
			a.stream = _sons[nome]
			a.volume_db = vol
			a.pitch_scale = randf_range(0.92, 1.08)
			a.play()
			return


var _ultimo_passo := -1

func _som_passo() -> String:
	# nunca repete o mesmo som duas vezes seguidas (repetição é o que mais irrita)
	var i := randi() % 3
	if i >= _ultimo_passo and _ultimo_passo >= 0:
		i += 1
	i = i % 4
	_ultimo_passo = i
	if chao_madeira.is_valid() and bool(chao_madeira.call(global_position)):
		return "passo_madeira_%d" % i
	var pedra := chao_pedra.is_valid() and bool(chao_pedra.call(global_position))
	return ("passo_pedra_%d" if pedra else "passo_terra_%d") % i


func _soltar_poeira(n: int) -> void:
	poeira.amount = n
	poeira.restart()
	poeira.emitting = true


# ---------------------------------------------------------------- ajudantes
func _raio(de: Vector3, ate: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(de, ate)
	q.exclude = [get_rid()]
	q.collision_mask = 0xFFFFFFFF & ~2       # sem os inimigos
	return get_world_3d().direct_space_state.intersect_ray(q)


func _tocar(nome: String, vel := 1.0) -> void:
	if anim == null:
		return
	anim.speed_scale = vel
	if anim_atual == nome or not anim.has_animation(nome):
		return
	anim_atual = nome
	anim.play(nome, 0.15)


func _acao(t: String) -> void:
	ultima_acao = t
	aviso.emit(t)


var _ultimo_aviso := ""
var _t_aviso := 0


func _avisar(t: String) -> void:
	ultima_acao = t
	var agora := Time.get_ticks_msec()
	var chave := t.get_slice(" (", 0)
	if chave == _ultimo_aviso and agora - _t_aviso < 1500:
		return
	_ultimo_aviso = chave
	_t_aviso = agora
	aviso.emit(t)


func _m(h: float) -> String:
	return ("%.1f" % h).replace(".", ",")


# ================================================================ LUTA
# ---------------------------------------------------------------- comandos
func defender(sim: bool) -> void:
	if em_cena or not armado:
		defendendo = false
		return
	defendendo = sim


func aparar(guardar := true) -> bool:
	if em_cena or not armado:
		return false
	if not is_on_floor() or escudo == null:
		return false
	if estado != "livre" and not (estado == "atacando" and _golpe_depois_do_impacto()):
		if guardar and estado in ["atacando", "rolando", "atingido"]:
			_guardar("aparar")
		return false
	_gastar(CUSTO_APARAR)
	estado = "aparando"
	aparou_agora = false
	t_estado = 0.0
	if _focado():
		rumo = _yaw_para(foco.global_position)
		visual.rotation.y = rumo
	if tem_av:
		_tocar_av("av_aparar", _dur("av_aparar") / DUR_APARAR, 0.04)
		anim.seek(0.0, true)
	_acao("Aparar")
	return true


# POÇÃO (13/12): como o Estus do Dark Souls. Leva a garrafa à boca, anda devagar, e só cura no gole
# (0,55 s). Apanhar antes do gole interrompe e a poção NÃO é gasta.
const BEBER_GOLE := 0.55
const BEBER_FIM := 1.05
var pode_beber: Callable          # o hud diz se tem poção e se a vida não está cheia (devolve "" ou o motivo)
var _gole_feito := false
var _garrafa: Node3D

func beber() -> bool:
	if em_cena or estado != "livre" or not is_on_floor():
		return false
	if pode_beber.is_valid():
		var motivo: String = pode_beber.call()
		if motivo != "":
			_avisar(motivo)
			return false
	estado = "bebendo"
	t_estado = 0.0
	_gole_feito = false
	defendendo = false
	segurando_escudo = false
	if tem_av:
		_tocar_av("av_parado", 1.0, 0.15)
	_mostrar_garrafa(true)
	tocar_som("papel", -14.0)
	return true


func _mostrar_garrafa(sim: bool) -> void:
	if _garrafa == null and sim and modelo:
		var sks := modelo.find_children("*", "Skeleton3D", true, false)
		if sks.is_empty():
			return
		var ba := _anexo(sks[0] as Skeleton3D, "LeftHand")
		_garrafa = Node3D.new()
		ba.add_child(_garrafa)
		var vidro := MeshInstance3D.new()
		var esf := SphereMesh.new()
		esf.radius = 0.055
		esf.height = 0.11
		vidro.mesh = esf
		var mv := StandardMaterial3D.new()
		mv.albedo_color = Color(0.95, 0.25, 0.22)
		mv.emission_enabled = true
		mv.emission = Color(1.0, 0.25, 0.2)
		mv.emission_energy_multiplier = 0.8
		mv.roughness = 0.15
		vidro.material_override = mv
		_garrafa.add_child(vidro)
		var gargalo := MeshInstance3D.new()
		var cil := CylinderMesh.new()
		cil.top_radius = 0.016
		cil.bottom_radius = 0.022
		cil.height = 0.06
		gargalo.mesh = cil
		gargalo.position = Vector3(0, 0.07, 0)
		var mg := StandardMaterial3D.new()
		mg.albedo_color = Color(0.55, 0.38, 0.22)
		gargalo.material_override = mg
		_garrafa.add_child(gargalo)
		_garrafa.position = Vector3(0.0, 0.08, 0.04)
	if _garrafa:
		_garrafa.visible = sim


func _fisica_beber(delta: float) -> void:
	var d := _direcao()
	velocity.x = move_toward(velocity.x, d.x * VEL * 0.28, 30.0 * delta)
	velocity.z = move_toward(velocity.z, d.z * VEL * 0.28, 30.0 * delta)
	velocity.y = 0.0 if is_on_floor() else velocity.y - GRAVIDADE * delta
	move_and_slide()
	if d.length() > 0.1 and not _focado():
		rumo = lerp_angle(rumo, atan2(d.x, d.z), clampf(delta * 6.0, 0.0, 1.0))
	visual.rotation.y = rumo
	if not _gole_feito and t_estado >= BEBER_GOLE:
		_gole_feito = true
		bebeu.emit()
		tocar_som("item", -8.0)
		Efeitos.faiscas(global_position + Vector3.UP * 1.0, Color(0.45, 1.0, 0.5), 22, 0.6)
		Efeitos.clarao(global_position + Vector3.UP * 1.0, Color(0.6, 1.0, 0.6), 0.9)
		Efeitos.piscar(visual, 0.18, 0.16, Color(0.5, 1.0, 0.55))
	if t_estado >= BEBER_FIM:
		estado = "livre"
		_mostrar_garrafa(false)


# focar: mira o inimigo mais perto na frente da câmera; de novo, solta
func focar() -> bool:
	if em_cena:
		return false
	if foco != null:
		_soltar_foco()
		return false
	var melhor: Node3D = null
	var nota := 1e9
	var frente := Vector3(-sin(cam_yaw), 0.0, -cos(cam_yaw))
	for e in get_tree().get_nodes_in_group("inimigos"):
		if not e.vivo():
			continue
		var v: Vector3 = e.global_position - global_position
		v.y = 0.0
		var dist := v.length()
		if dist > 16.0:
			continue
		var ang := acos(clampf(frente.dot(v.normalized()), -1.0, 1.0)) if dist > 0.01 else 0.0
		var n := dist + ang * 7.0
		if n < nota:
			nota = n
			melhor = e
	if melhor == null:
		return false
	foco = melhor
	tocar_som("foco", -12.0)
	return true


# trocar de alvo focado (arrastar o dedo para o lado): lado = 1 direita, -1 esquerda
func trocar_foco(lado: int) -> void:
	if not _focado():
		return
	var base := _yaw_para(foco.global_position)
	var melhor: Node3D = null
	var menor := 99.0
	for e in get_tree().get_nodes_in_group("inimigos"):
		if e == foco or not e.vivo() or e.global_position.distance_to(global_position) > 16.0:
			continue
		# ângulo para a direita (vista de cima, olhando para o alvo atual)
		var dif := -wrapf(_yaw_para(e.global_position) - base, -PI, PI)
		if dif * lado > 0.05 and absf(dif) < menor:
			menor = absf(dif)
			melhor = e
	if melhor != null:
		foco = melhor
		tocar_som("foco", -12.0)


func _focado() -> bool:
	return foco != null and is_instance_valid(foco) and foco.vivo() and foco.global_position.distance_to(global_position) < 20.0


func _perdeu_foco() -> void:
	# o alvo morreu ou ficou longe: passa para outro perto, se tiver
	var velho := foco
	foco = null
	if velho != null and is_instance_valid(velho) and not velho.vivo():
		focar()


func _soltar_foco() -> void:
	foco = null


func _yaw_para(p: Vector3) -> float:
	return atan2(p.x - global_position.x, p.z - global_position.z)


# focado: as pernas vão para onde o joystick manda, o peito continua virado para o inimigo
func _virar_focado(d: Vector3, delta: float) -> void:
	var alvo := _yaw_para(foco.global_position)
	var corpo_alvo := alvo
	if d.length() > 0.1:
		var rel := wrapf(atan2(d.x, d.z) - alvo, -PI, PI)
		if absf(rel) <= deg_to_rad(112.0):
			corpo_alvo = alvo + clampf(rel, -1.15, 1.15)
		else:
			andar_tras = true
			corpo_alvo = alvo + clampf(rel - signf(rel) * PI, -0.9, 0.9)
	rumo = lerp_angle(rumo, corpo_alvo, clampf(delta * 10.0, 0.0, 1.0))


func _atualizar_camada(delta: float) -> void:
	if camada == null:
		return
	var tor := 0.0
	if _focado() and estado == "livre":
		tor = clampf(wrapf(_yaw_para(foco.global_position) - rumo, -PI, PI), -1.3, 1.3)
	# A cintura acompanha a lâmina, sem girar a direção usada para o dano.
	if estado == "atacando" and not g_atual.is_empty():
		var fase := _pos_golpe()
		var impacto := float(g_atual["impacto"])
		var fim := float(g_atual["fim"])
		var lado := -1.0 if combo == 1 else 1.0
		var carga := smoothstep(0, impacto * 0.62, fase)
		var corte := smoothstep(impacto * 0.67, impacto * 1.1, fase)
		var soltar := smoothstep(impacto * 1.1, fim, fase)
		tor = lado * lerpf(0.32, -0.42, corte) * carga * (1 - soltar)
		if combo == 2:
			tor *= 0.55
	camada.torcao = lerp(camada.torcao, tor, clampf(delta * 22.0, 0.0, 1.0))
	var p := 1.0 if (segurando_escudo and estado == "livre") else 0.0
	camada.peso_escudo = move_toward(camada.peso_escudo, p, delta * 7.0)
	_vida_corpo(delta)


# ---------------------------------------------------------------- "vida" por cima das animações (13/12/2026)
# Ideia do Zelda: o herói OLHA para as coisas (morador perto, inimigo), respira parado, inclina o peito
# na corrida, joga o peso para trás no preparo do golpe e para a frente no corte. Tudo pequeno e suave.
var _alvo_olhar: Node3D = null
var _t_olhar := 0.0

func _vida_corpo(delta: float) -> void:
	var plano := Vector2(velocity.x, velocity.z).length()
	# --- respiração (parado e livre)
	var resp := 1.0 if (estado == "livre" and plano < 0.4 and is_on_floor()) or em_cena else 0.0
	camada.respirar = move_toward(camada.respirar, resp, delta * 2.0)
	# --- inclinação do peito
	var incl := 0.0
	if estado == "livre" and is_on_floor() and not segurando_escudo:
		incl = clampf((plano - 2.5) / (VEL - 2.5), 0.0, 1.0) * 0.16          # correndo: peito à frente
	elif estado == "atacando" and not g_atual.is_empty():
		var pg := _pos_golpe()
		var ip := float(g_atual.get("impacto", 0.4))
		if pg < ip * 0.7:
			incl = -0.16 * (pg / (ip * 0.7))                                   # preparo: peso para trás
		elif pg < ip:
			incl = lerpf(-0.16, 0.26, (pg - ip * 0.7) / (ip * 0.3))            # corte: o corpo entra no golpe
		else:
			incl = lerpf(0.26, 0.0, clampf((pg - ip) / maxf(float(g_atual.get("fim", 1.0)) - ip, 0.05), 0.0, 1.0))
	elif estado == "bebendo":
		incl = -0.12 * sin(clampf(t_estado / BEBER_FIM, 0.0, 1.0) * PI)       # cabeça para trás no gole
	# poção: a mão vai à boca, segura o gole e desce
	var b := 0.0
	if estado == "bebendo":
		b = clampf(t_estado / 0.3, 0.0, 1.0) * (1.0 - clampf((t_estado - 0.8) / 0.25, 0.0, 1.0))
	camada.beber = b
	# o escudo fica virado para fora (para a esquerda do herói) enquanto a mão sobe: não tampa o rosto
	if escudo:
		if b > 0.001:
			var fora := visual.global_basis * Basis.from_euler(Vector3(0.0, PI * 0.5, 0.0))
			var atual := escudo.global_basis.orthonormalized()
			var q := atual.get_rotation_quaternion().slerp(fora.get_rotation_quaternion(), b)
			escudo.global_basis = Basis(q).scaled(Vector3.ONE * 0.92)
		elif escudo.has_meta("_bebeu"):
			escudo.transform = encaixe_escudo
		if b > 0.001:
			escudo.set_meta("_bebeu", true)
		elif escudo.has_meta("_bebeu"):
			escudo.remove_meta("_bebeu")
	var vel_incl := 14.0 if estado == "atacando" else 6.0
	camada.inclinar = lerpf(camada.inclinar, incl, clampf(delta * vel_incl, 0.0, 1.0))
	# --- para onde olhar (escolhe de vez em quando, gira a cabeça devagar)
	_t_olhar -= delta
	if _t_olhar <= 0.0:
		_t_olhar = 0.25
		_alvo_olhar = _escolher_olhar()
	var quer := Vector2.ZERO
	if _alvo_olhar != null and is_instance_valid(_alvo_olhar) and estado in ["livre", "bebendo"] or (em_cena and _alvo_olhar != null and is_instance_valid(_alvo_olhar)):
		var alvo := _alvo_olhar.global_position + Vector3.UP * 1.55
		var d := alvo - (global_position + Vector3.UP * 1.6)
		var yaw := wrapf(atan2(d.x, d.z) - visual.rotation.y, -PI, PI)
		if absf(yaw) < 1.9:
			quer = Vector2(clampf(yaw, -1.1, 1.1), clampf(-atan2(d.y, Vector2(d.x, d.z).length()), -0.35, 0.35))
	camada.olhar = camada.olhar.lerp(quer, clampf(delta * 4.0, 0.0, 1.0))


func _escolher_olhar() -> Node3D:
	if foco != null and is_instance_valid(foco):
		return foco
	var melhor: Node3D = null
	var md := 1e9
	for grupo in [["inimigos", 9.0], ["olhavel", 5.0]]:
		for n in get_tree().get_nodes_in_group(grupo[0]):
			var no := n as Node3D
			if no == null or not no.is_visible_in_tree():
				continue
			if no.has_method("vivo") and not no.vivo():
				continue
			var d := no.global_position.distance_to(global_position)
			if d < float(grupo[1]) and d < md and d > 0.6:
				var dd := no.global_position - global_position
				if absf(wrapf(atan2(dd.x, dd.z) - rumo, -PI, PI)) < 1.9:
					md = d
					melhor = no
	return melhor


# ---------------------------------------------------------------- fôlego (vigor)
func _gastar(v: float) -> void:
	vigor = maxf(vigor - v, -15.0)
	t_sem_gastar = 0.0


func _atualizar_vigor(delta: float) -> void:
	t_sem_gastar += delta
	if t_sem_gastar > 0.55 and estado != "morto":
		var taxa := 16.0 if segurando_escudo else 48.0
		vigor = minf(vigor + taxa * delta, VIGOR_MAX)


# ---------------------------------------------------------------- vida
func vida_max() -> float:
	return float(ficha.hp_max) if ficha != null else 594.0


func vida_atual() -> float:
	return float(ficha.hp) if ficha != null else vida_propria


func _perder_vida(d: float) -> void:
	if ficha != null:
		ficha.hp = maxf(float(ficha.hp) - d, 0.0)
	else:
		vida_propria = maxf(vida_propria - d, 0.0)
	if vida_atual() <= 0.0:
		morrer()


func morrer() -> void:
	if estado == "morto":
		return
	estado = "morto"
	t_estado = 0.0
	foco = null
	defendendo = false
	segurando_escudo = false
	if tem_av:
		_tocar_av("av_morrer", 1.0, 0.1)
	_capsula(ALTURA_BAIXA)
	morreu.emit()


func reviver() -> void:
	if ficha != null:
		ficha.hp = ficha.hp_max
		ficha.mp = ficha.mp_max
	else:
		vida_propria = 300.0
	vigor = VIGOR_MAX
	global_position = ponto_inicio
	velocity = Vector3.ZERO
	empurrao = Vector3.ZERO
	estado = "livre"
	_capsula(ALTURA)
	anim_atual = ""


# um inimigo golpeou o herói: devolve o que aconteceu
#   "esquivou" (rolando), "aparado", "defendido", "quebrou" (guarda quebrada), "acertou"
# tipo (opcional, golpes de chefe): "derruba" joga o herói no chão; "inaparavel" não dá para aparar;
# "pesado" gasta mais fôlego no escudo
func receber_golpe(dano: float, de: Node3D, tipo := "") -> String:
	if estado == "morto":
		return "nada"
	if estado == "derrubado" and t_estado < 1.35:
		return "nada"                    # no chão / levantando: não apanha de novo (como no Dark Souls)
	if ficha != null and "defesa" in ficha:
		dano *= AJ.DEFESA_BASE / (AJ.DEFESA_BASE + float(ficha.defesa))
	if furia:
		dano *= 0.55
	if estado == "rolando" and t_estado > AJ.ROLAR_INVENCIVEL[0] and t_estado < AJ.ROLAR_INVENCIVEL[1]:
		# desviou no último instante (o golpe chegou logo no começo do rolamento) = ESQUIVA PERFEITA
		if t_estado <= AJ.ESQUIVA_PERFEITA_ATE and _recarga_esquiva <= 0.0:
			_esquiva_perfeita(de)
		return "esquivou"
	var para_ele := de.global_position - global_position
	para_ele.y = 0.0
	para_ele = para_ele.normalized()
	var frente := Vector3(sin(rumo), 0.0, cos(rumo))
	var de_frente := frente.dot(para_ele) > 0.35
	var ponto := global_position + Vector3.UP * 1.15 + para_ele * 0.45
	if estado == "aparando" and t_estado >= JANELA_APARAR[0] and t_estado <= JANELA_APARAR[1] and de_frente and not "inaparavel" in tipo:
		Efeitos.faiscas(ponto, Color(1.0, 0.92, 0.55), 40, 1.3)
		Efeitos.clarao(ponto, Color(1.0, 0.95, 0.75), 1.1)
		tocar_som("aparar", -3.0)
		Efeitos.parar(AJ.HITSTOP_APARO)
		Efeitos.tremer(AJ.TREMOR_APARO, para_ele)
		Efeitos.vibrar(AJ.VIBRA_APARO)
		camera_lenta(AJ.APARO_LENTO, AJ.APARO_LENTO_SEG)
		Efeitos.clarao_tela(Color(1.0, 0.97, 0.88), AJ.APARO_CLARAO_TELA, 0.25)
		aparou_agora = true
		_acao("Aparou!")
		get_tree().call_group("recompensa", "evento", "aparo")   # conta para a missão "Lição do Guarda"
		return "aparado"
	if segurando_escudo and estado == "livre" and de_frente:
		# fôlego gasto no escudo: proporcional ao golpe comparado com a vida (não depende da escala dos números)
		_gastar(dano / maxf(vida_max(), 1.0) * 100.0 * (AJ.BLOQUEIO_FOLEGO_PESADO if "pesado" in tipo else AJ.BLOQUEIO_FOLEGO))
		empurrao = -para_ele * 3.2
		if vigor <= 0.0:
			estado = "guarda_quebrada"
			t_estado = 0.0
			if tem_av:
				_tocar_av("av_guarda_quebrada", 1.0, 0.05)
				anim.seek(0.0, true)
			_perder_vida(dano * 0.35)
			Efeitos.faiscas(ponto, Color(1.0, 0.6, 0.3), 24, 1.2)
			tocar_som("guarda", -4.0)
			tocar_som_var("metal", 3, -6.0)
			Efeitos.parar(AJ.HITSTOP_GUARDA_QUEBRADA)
			Efeitos.tremer(AJ.TREMOR_GUARDA_QUEBRADA, para_ele)
			Efeitos.vibrar(AJ.VIBRA_GUARDA_QUEBRADA)
			_acao("Guarda quebrada!")
			return "quebrou"
		Efeitos.faiscas(ponto, Color(1.0, 0.8, 0.45), 14)
		if AJ.BLOQUEIO_CLARAO > 0.0:
			Efeitos.clarao(ponto, Color(0.55, 0.92, 1.0), AJ.BLOQUEIO_CLARAO)
		tocar_som_var("metal", 3, -5.0)
		Efeitos.parar(AJ.HITSTOP_BLOQUEIO)
		Efeitos.tremer(AJ.TREMOR_BLOQUEIO, para_ele)
		_acao("Defendeu")
		return "defendido"
	# levou o golpe
	_perder_vida(dano)
	empurrao = -para_ele * 4.0
	tocar_som_var("apanhou", 3, -3.0)
	Efeitos.sangue(ponto, -para_ele, 14)
	Efeitos.faiscas(ponto, Color(0.9, 0.15, 0.1), 10)
	Efeitos.piscar(visual, 0.14, 0.7, Color(1.0, 0.35, 0.3))
	var forte := "derruba" in tipo or "pesado" in tipo
	Efeitos.parar(AJ.HITSTOP_APANHOU_FORTE if forte else AJ.HITSTOP_APANHOU)
	Efeitos.tremer(AJ.TREMOR_APANHOU * (1.4 if forte else 1.0), para_ele)
	Efeitos.vibrar(AJ.VIBRA_APANHOU * (2 if forte else 1))
	if estado != "morto" and "derruba" in tipo:
		estado = "derrubado"
		t_estado = 0.0
		empurrao = -para_ele * 7.0
		rumo = atan2(para_ele.x, para_ele.z)
		visual.rotation.y = rumo
		if tem_av:
			_tocar_av("av_derrubado", 1.0, 0.05)
			anim.seek(0.0, true)
		_acao("Derrubado!")
	elif estado != "morto":
		estado = "atingido"
		t_estado = 0.0
		if tem_av:
			_tocar_av("av_dor", 1.2, 0.05)
			anim.seek(0.0, true)
	return "acertou"


func _fisica_luta(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 30.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 30.0 * delta)
	velocity.y -= GRAVIDADE * delta
	velocity += empurrao
	move_and_slide()
	velocity -= empurrao
	empurrao = empurrao.move_toward(Vector3.ZERO, 12.0 * delta)
	segurando_escudo = false
	match estado:
		"aparando":
			if t_estado >= DUR_APARAR:
				estado = "livre"
		"atingido":
			if t_estado >= 0.42:
				estado = "livre"
		"guarda_quebrada":
			if t_estado >= 1.15:
				estado = "livre"
		"derrubado":
			# no chão e levantando (sem apanhar até quase de pé)
			if t_estado >= 0.75 and tem_av and anim_atual != "av/av_levantar":
				_tocar_av("av_levantar", 1.35, 0.1)
				anim.seek(0.0, true)
			if t_estado >= 0.75 + _dur("av_levantar") / 1.35:
				estado = "livre"
		"estocada":
			if is_instance_valid(alvo_estocada):
				# encostado na frente do inimigo
				var dist_e: float = alvo_estocada.get("dist_estocada") if alvo_estocada.get("dist_estocada") != null else 1.05
				var na_frente: Vector3 = alvo_estocada.global_position + Vector3(sin(alvo_estocada.rumo), 0.0, cos(alvo_estocada.rumo)) * dist_e
				global_position.x = lerpf(global_position.x, na_frente.x, clampf(delta * 14.0, 0.0, 1.0))
				global_position.z = lerpf(global_position.z, na_frente.z, clampf(delta * 14.0, 0.0, 1.0))
				rumo = _yaw_para(alvo_estocada.global_position)
				visual.rotation.y = rumo
			if not estocada_feita and t_estado >= 0.3:
				estocada_feita = true
				if is_instance_valid(alvo_estocada):
					var dano := _dano_base() * AJ.ESTOCADA_DANO
					alvo_estocada.levar_estocada(dano, self)
					var pe: Vector3 = alvo_estocada.global_position + Vector3.UP * 1.1
					Efeitos.faiscas(pe, Color(1.0, 0.45, 0.15), 36, 1.5)
					Efeitos.sangue(pe, Vector3(sin(rumo), 0.0, cos(rumo)), 24)
					Efeitos.clarao(pe, Color(1.0, 0.75, 0.45), 1.8)
					tocar_som("estocada", -2.0)
					tocar_som("final_impacto", -4.0)
					Efeitos.parar(AJ.ESTOCADA_HITSTOP)
					Efeitos.tremer(AJ.ESTOCADA_TREMOR, Vector3(sin(rumo), 0.0, cos(rumo)), 1.0)
					Efeitos.vibrar(AJ.ESTOCADA_VIBRA)
					camera_lenta(0.22, 0.25)
			if t_estado >= 1.05:
				estado = "livre"
		"morto":
			pass


# ---------------------------------------------------------------- golpes no inimigo
func _dano_base() -> float:
	var f := 1.8 if furia else 1.0
	if ficha != null and "forca" in ficha:
		return maxf(float(ficha.forca), 12.0) * f
	return 22.0 * f


# um inimigo avisa: o golpe dele começou a pegar e o herói estava rolando ali perto
func desviou_perto(de: Node3D) -> void:
	if estado == "rolando" and t_estado <= AJ.ESQUIVA_PERFEITA_ATE and _recarga_esquiva <= 0.0:
		_esquiva_perfeita(de)


# ESQUIVA PERFEITA: rolou no último instante. Câmera lenta curta, clarão azul, poeira, som próprio e
# recompensa: fôlego de volta + o próximo golpe (em até 1,6 s) sai com dano extra e impacto forte.
func _esquiva_perfeita(de: Node3D) -> void:
	_recarga_esquiva = AJ.ESQUIVA_PERFEITA_RECARGA
	bonus_esquiva = AJ.ESQUIVA_PERFEITA_BONUS_SEG
	vigor = minf(vigor + AJ.ESQUIVA_PERFEITA_VIGOR, VIGOR_MAX)
	Efeitos.lento(AJ.ESQUIVA_PERFEITA_LENTO, AJ.ESQUIVA_PERFEITA_SEG)
	Efeitos.clarao_tela(Color(0.6, 0.88, 1.0), AJ.ESQUIVA_PERFEITA_CLARAO, 0.35)
	Efeitos.piscar(visual, 0.35, 0.55, Color(0.55, 0.85, 1.0))
	Efeitos.clarao(global_position + Vector3.UP * 0.9, Color(0.6, 0.88, 1.0), 1.0)
	Efeitos.poeira(global_position, AJ.POEIRA_ROLAR + 6)
	Efeitos.vibrar(25)
	tocar_som("esquiva_perfeita", -4.0)
	_acao("Esquiva perfeita!")


func _acertar_golpe() -> void:
	var frente := Vector3(sin(rumo), 0.0, cos(rumo))
	var c := clampi(combo, 0, 2)
	var final := c == golpes.size() - 1
	var mult: float = AJ.DANO_COMBO[c]
	# recompensa da esquiva perfeita: este golpe sai com dano extra e impacto de golpe final
	var contra := bonus_esquiva > 0.0
	if contra:
		mult *= AJ.ESQUIVA_PERFEITA_BONUS
		final = true
	var algum := false
	var ponto_forte := Vector3.ZERO
	for e in get_tree().get_nodes_in_group("inimigos"):
		if not e.vivo():
			continue
		var v: Vector3 = e.global_position - global_position
		if absf(v.y) > 1.4:
			continue
		v.y = 0.0
		var raio_e: float = e.get("raio_corpo") if e.get("raio_corpo") != null else 0.0
		if v.length() > ALCANCE_GOLPE + raio_e or (v.length() > 0.6 + raio_e and frente.dot(v.normalized()) < 0.35):
			continue
		e.receber_dano(_dano_base() * mult * randf_range(0.92, 1.08), self, 2 if contra else c)
		var ponto: Vector3 = e.global_position + Vector3.UP * 1.1 - v.normalized() * (0.3 + raio_e * 0.6)
		Efeitos.faiscas(ponto, Color(1.0, 0.55, 0.2) if final else Color(1.0, 0.75, 0.4), AJ.FAISCAS_FINAL if final else AJ.FAISCAS_ACERTO, 1.4 if final else 1.0)
		Efeitos.sangue(ponto, v.normalized(), AJ.SANGUE_ACERTO * (2 if final else 1))
		ponto_forte = ponto
		algum = true
	if algum:
		# IMPACTO: congela um instante (hit stop), treme a câmera para o lado do golpe e faz o som de carne
		var cf := 2 if contra else c
		Efeitos.parar(AJ.HITSTOP_COMBO[cf])
		Efeitos.tremer(AJ.TREMOR_COMBO[cf], frente, AJ.SOCO_ZOOM_COMBO[cf])
		if contra:
			bonus_esquiva = 0.0
			_acao("Contra-golpe!")
		if final:
			tocar_som("final_impacto", -2.0)
			Efeitos.clarao(ponto_forte, Color(1.0, 0.8, 0.5), AJ.CLARAO_FINAL)
			Efeitos.poeira(global_position + frente * 1.4, 12)
			Efeitos.vibrar(AJ.VIBRA_GOLPE_FINAL)
		else:
			tocar_som_var("carne", 3, -4.0)
	else:
		tocar_som("vazio", -14.0)


# rastro de luz da espada: aceso só na parte do golpe que corta
func _atualizar_rastro() -> void:
	if rastro == null:
		return
	var ligar := false
	if estado == "atacando":
		# só no corte (do fim do preparo até logo depois do impacto)
		var p := _pos_golpe()
		ligar = p >= _inicio_corte() and p <= float(g_atual.get("impacto", 0.4)) + 0.1
	elif estado == "estocada":
		ligar = t_estado >= 0.18 and t_estado <= 0.42
	if ligar and not rastro.ligado:
		var final := estado == "estocada" or combo == golpes.size() - 1
		var c := clampi(combo, 0, 2)
		rastro.ligar(AJ.RASTRO_LARGURA[c] if estado == "atacando" else 1.3,
			Color(1.0, 0.7, 0.35) if final else Color(0.75, 0.85, 1.0),
			AJ.RASTRO_FORCA[c] if estado == "atacando" else 0.8)
	elif not ligar and rastro.ligado:
		rastro.desligar()


func _inimigo_para_estocada() -> Node3D:
	var frente := Vector3(sin(rumo), 0.0, cos(rumo))
	for e in get_tree().get_nodes_in_group("inimigos"):
		if not e.vivo() or not e.pode_estocada():
			continue
		var v: Vector3 = e.global_position - global_position
		v.y = 0.0
		var raio_e: float = e.get("raio_corpo") if e.get("raio_corpo") != null else 0.0
		if v.length() < 3.3 + raio_e and (frente.dot(v.normalized()) > 0.3 or _focado() and foco == e):
			return e
	return null


func _estocada(e: Node3D) -> void:
	estado = "estocada"
	t_estado = 0.0
	estocada_feita = false
	alvo_estocada = e
	e.preparar_estocada(self)
	rumo = _yaw_para(e.global_position)
	visual.rotation.y = rumo
	if tem_av:
		_tocar_av("av_estocada", _dur("av_estocada") / 1.05, 0.05)
		anim.seek(0.0, true)
	_acao("Contra-ataque!")


# ---------------------------------------------------------------- efeitos
func soltar_faiscas(pos: Vector3, cor: Color, n := 20) -> void:
	Efeitos.faiscas(pos, cor, n)


# câmera lenta curtinha (aparada, contra-ataque): o tempo real é contado sem a lentidão
func camera_lenta(escala: float, segundos: float) -> void:
	Efeitos.lento(escala, segundos)


# som com variações (ex.: "carne" -> carne_0/1/2)
func tocar_som_var(nome: String, n: int, vol := -8.0) -> void:
	tocar_som("%s_%d" % [nome, randi() % n], vol)
