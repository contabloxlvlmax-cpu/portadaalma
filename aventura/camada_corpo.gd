extends SkeletonModifier3D
# Soulgate Aventura — camada por cima da animação do corpo (herói e inimigos):
#   torcao      : gira o tronco em volta do eixo de cima (radianos). Focado num inimigo, as pernas andam
#                 para o lado e o peito continua virado para ele (não temos animação de andar de lado).
#   peso_escudo : 0..1 — braço do escudo e tronco na pose de defesa (av_escudo) por cima de qualquer
#                 animação: dá para andar, parar e virar segurando o escudo levantado.
# Os ossos têm a pose de descanso alinhada com o mundo (esqueleto do Mixamo), então girar em volta de
# Vector3.UP no espaço do pai é girar o tronco de verdade.

const OSSOS_ESCUDO := ["Spine1", "Spine2", "LeftShoulder", "LeftArm", "LeftForeArm", "LeftHand"]
const OSSOS_TORCAO := ["Spine", "Spine1", "Spine2"]

var torcao := 0.0
var peso_escudo := 0.0
# (13/12/2026) "vida" por cima das animações (só o herói liga):
var olhar := Vector2.ZERO     # cabeça vira para (yaw, pitch) em radianos: olha NPC, inimigo, coisa perto
var inclinar := 0.0           # peito para a frente (+) / para trás (-): corrida, golpe entrando, preparo
var respirar := 0.0           # 0..1: respiração parado (peito e ombros sobem e descem)
var _t_resp := 0.0
var _idx_cabeca: Array = []   # Neck, Head
var _idx_ombros: Array = []   # LeftShoulder, RightShoulder
var beber := 0.0              # 0..1: leva a mão esquerda (com a poção) até a boca (IK de dois ossos)
var _idx_braco: Array = []    # LeftArm, LeftForeArm, LeftHand, Head
var pose_escudo := {}       # índice do osso -> Quaternion
var _idx_torcao: Array = []
# esqueleto com outro descanso (modelo novo do herói): índice do osso -> rotação que leva o eixo do pai
# antigo (alinhado com o mundo) para o eixo do pai novo. Vazio = ossos alinhados com o mundo.
var eixos := {}


# gira "q" (pensado no espaço do pai alinhado com o mundo) no espaço do pai deste esqueleto
func _g(i: int, q: Quaternion) -> Quaternion:
	if eixos.has(i):
		var k: Quaternion = eixos[i]
		return k * q * k.inverse()
	return q


func preparar(anim: Animation, tempo := 0.5) -> void:
	# guarda a pose dos ossos do escudo num instante da animação de defesa
	pose_escudo.clear()
	var sk := get_skeleton()
	if sk == null:
		return
	_idx_torcao.clear()
	for nome in OSSOS_TORCAO:
		_idx_torcao.append(sk.find_bone(nome))
	_idx_cabeca = [sk.find_bone("Neck"), sk.find_bone("Head")]
	_idx_ombros = [sk.find_bone("LeftShoulder"), sk.find_bone("RightShoulder")]
	_idx_braco = [sk.find_bone("LeftArm"), sk.find_bone("LeftForeArm"), sk.find_bone("LeftHand"), sk.find_bone("Head")]
	if anim == null:
		return
	for t in anim.get_track_count():
		if anim.track_get_type(t) != Animation.TYPE_ROTATION_3D:
			continue
		var caminho := str(anim.track_get_path(t))
		var osso := caminho.get_slice(":", 1)
		if OSSOS_ESCUDO.has(osso):
			var i := sk.find_bone(osso)
			if i >= 0:
				pose_escudo[i] = anim.rotation_track_interpolate(t, minf(tempo, anim.length))


func _process_modification_with_delta(delta: float) -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	_t_resp += delta
	# peito inclinado (corrida / golpe): divide entre as 3 vértebras; a cabeça compensa para olhar em frente
	var incl := inclinar
	if respirar > 0.001:
		incl += sin(_t_resp * 2.1) * 0.022 * respirar
	if absf(incl) > 0.0005 and _idx_torcao.size() == 3:
		var pq := Quaternion(Vector3.RIGHT, incl / 3.0)
		for i in _idx_torcao:
			if i >= 0:
				sk.set_bone_pose_rotation(i, _g(i, pq) * sk.get_bone_pose_rotation(i))
	if respirar > 0.001 and _idx_ombros.size() == 2:
		# ombros sobem um tiquinho na inspiração
		var sobe := maxf(sin(_t_resp * 2.1), 0.0) * 0.035 * respirar
		for k in 2:
			var i: int = _idx_ombros[k]
			if i >= 0:
				var lado := -1.0 if k == 0 else 1.0
				sk.set_bone_pose_rotation(i, _g(i, Quaternion(Vector3.FORWARD, sobe * lado)) * sk.get_bone_pose_rotation(i))
	if _idx_cabeca.size() == 2 and (olhar.length() > 0.001 or absf(incl) > 0.0005):
		# pescoço faz 40% do giro, cabeça 60%; a cabeça desfaz metade da inclinação do peito
		var pesos := [0.4, 0.6]
		for k in 2:
			var i: int = _idx_cabeca[k]
			if i < 0:
				continue
			var q := Quaternion(Vector3.UP, olhar.x * pesos[k]) * Quaternion(Vector3.RIGHT, olhar.y * pesos[k] - incl * 0.5 * pesos[k])
			sk.set_bone_pose_rotation(i, _g(i, q) * sk.get_bone_pose_rotation(i))
	if peso_escudo > 0.001:
		for i in pose_escudo:
			var q: Quaternion = sk.get_bone_pose_rotation(i)
			sk.set_bone_pose_rotation(i, q.slerp(pose_escudo[i], clampf(peso_escudo, 0.0, 1.0)))
	if absf(torcao) > 0.001 and _idx_torcao.size() == 3:
		var parte := Quaternion(Vector3.UP, torcao / 3.0)
		for i in _idx_torcao:
			if i >= 0:
				sk.set_bone_pose_rotation(i, _g(i, parte) * sk.get_bone_pose_rotation(i))
	if beber > 0.001 and _idx_braco.size() == 4 and not -1 in _idx_braco:
		_mao_na_boca(sk, clampf(beber, 0.0, 1.0))


# IK de dois ossos: ombro -> cotovelo -> mão vai até a frente da boca; o cotovelo aponta para baixo e para fora
func _mao_na_boca(sk: Skeleton3D, w: float) -> void:
	var iA: int = _idx_braco[0]
	var iF: int = _idx_braco[1]
	var iH: int = _idx_braco[2]
	var iC: int = _idx_braco[3]
	var gA := sk.get_bone_global_pose(iA)
	var gF := sk.get_bone_global_pose(iF)
	var gH := sk.get_bone_global_pose(iH)
	var gC := sk.get_bone_global_pose(iC)
	var la := gA.origin.distance_to(gF.origin)
	var lb := gF.origin.distance_to(gH.origin)
	# alvo: na frente da boca (o modelo olha para +Z; a esquerda dele é +X)
	var frente := Vector3(gC.basis.z.x, 0.0, gC.basis.z.z).normalized()
	if frente.length() < 0.5:
		frente = Vector3(0, 0, 1)
	var esquerda := Vector3.UP.cross(frente).normalized()
	var alvo := gC.origin + frente * 0.16 - Vector3.UP * 0.02 + esquerda * 0.03
	var para := alvo - gA.origin
	var d := clampf(para.length(), absf(la - lb) + 0.01, la + lb - 0.01)
	var dir := para.normalized()
	var cos_a := clampf((la * la + d * d - lb * lb) / (2.0 * la * d), -1.0, 1.0)
	var polo := (esquerda * 0.6 - Vector3.UP - frente * 0.3).normalized()
	var perp := (polo - dir * polo.dot(dir)).normalized()
	var cotovelo := gA.origin + dir * cos_a * la + perp * sqrt(1.0 - cos_a * cos_a) * la
	# braço: gira o osso para apontar o cotovelo
	var u0 := (gF.origin - gA.origin).normalized()
	var u1 := (cotovelo - gA.origin).normalized()
	_girar_global(sk, iA, Quaternion(u0, u1), w)
	# antebraço: aponta a mão para o alvo
	gF = sk.get_bone_global_pose(iF)
	gH = sk.get_bone_global_pose(iH)
	var f0 := (gH.origin - gF.origin).normalized()
	var f1 := (alvo - gF.origin).normalized()
	_girar_global(sk, iF, Quaternion(f0, f1), w)


func _girar_global(sk: Skeleton3D, i: int, q: Quaternion, w: float) -> void:
	var pai := sk.get_bone_parent(i)
	var g := sk.get_bone_global_pose(i)
	var novo := Basis(q) * g.basis
	var local := novo
	if pai >= 0:
		local = sk.get_bone_global_pose(pai).basis.inverse() * novo
	var atual := sk.get_bone_pose_rotation(i)
	sk.set_bone_pose_rotation(i, atual.slerp(local.get_rotation_quaternion(), w))
