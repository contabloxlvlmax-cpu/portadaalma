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
var pose_escudo := {}       # índice do osso -> Quaternion
var _idx_torcao: Array = []


func preparar(anim: Animation, tempo := 0.5) -> void:
	# guarda a pose dos ossos do escudo num instante da animação de defesa
	pose_escudo.clear()
	var sk := get_skeleton()
	if sk == null:
		return
	_idx_torcao.clear()
	for nome in OSSOS_TORCAO:
		_idx_torcao.append(sk.find_bone(nome))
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


func _process_modification_with_delta(_delta: float) -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	if peso_escudo > 0.001:
		for i in pose_escudo:
			var q: Quaternion = sk.get_bone_pose_rotation(i)
			sk.set_bone_pose_rotation(i, q.slerp(pose_escudo[i], clampf(peso_escudo, 0.0, 1.0)))
	if absf(torcao) > 0.001 and _idx_torcao.size() == 3:
		var parte := Quaternion(Vector3.UP, torcao / 3.0)
		for i in _idx_torcao:
			if i >= 0:
				sk.set_bone_pose_rotation(i, parte * sk.get_bone_pose_rotation(i))
