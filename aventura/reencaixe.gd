extends RefCounted
# Passa animações feitas para um esqueleto (o "velho", das bibliotecas anim/*.glb) para outro esqueleto
# com os mesmos nomes de osso mas outra pose de descanso (o modelo novo do herói, esqueleto Mixamo do Tripo).
# Cada osso do novo faz no mundo a mesma rotação, a partir do descanso, que o osso velho fazia; antes disso
# o descanso do novo é "endireitado" (C) para apontar para onde o osso velho apontava.
#   q_novo = Rn_pai⁻¹ · C_pai⁻¹ · Ro_pai · q_velho · Ro⁻¹ · C · Rn
# (Rn/Ro = rotação global de descanso no novo/velho). Só a bacia guarda a posição; os outros ossos ficam
# com o comprimento do modelo novo. quadro(osso) dá a rotação que, posta embaixo de um BoneAttachment3D do
# osso novo, reproduz o eixo do osso velho (para escudo, espada e garrafa continuarem no lugar).

const FILHO_PREFERIDO := {"Hips": "Spine", "Spine2": "Neck"}

var novo: Skeleton3D
var velho: Skeleton3D
var _rn := {}       # nome -> Quaternion (descanso global no novo)
var _ro := {}       # nome -> Quaternion (descanso global no velho)
var _c := {}        # nome -> Quaternion (endireita o novo para o velho)
var _pai := {}      # nome -> nome do pai (ou "")
var _rest_pos_o := {}
var _rest_pos_n := {}
var _escala_bacia := 1.0


func preparar(sk_novo: Skeleton3D, sk_velho: Skeleton3D) -> void:
	novo = sk_novo
	velho = sk_velho
	var ordem: Array[String] = []
	for i in novo.get_bone_count():
		ordem.append(novo.get_bone_name(i))
	for nome in ordem:
		var i := novo.find_bone(nome)
		var p := novo.get_bone_parent(i)
		_pai[nome] = novo.get_bone_name(p) if p >= 0 else ""
		_rn[nome] = novo.get_bone_global_rest(i).basis.get_rotation_quaternion()
		_rest_pos_n[nome] = novo.get_bone_rest(i).origin
		var j := velho.find_bone(nome)
		if j >= 0:
			_ro[nome] = velho.get_bone_global_rest(j).basis.get_rotation_quaternion()
			_rest_pos_o[nome] = velho.get_bone_rest(j).origin
	# correção de cada osso, do pai para os filhos (quem não tem filho em comum herda a do pai)
	for nome in ordem:
		if not _ro.has(nome):
			_c[nome] = _c.get(_pai[nome], Quaternion.IDENTITY)
			continue
		var filho := _filho_comum(nome)
		if filho == "":
			_c[nome] = _c.get(_pai[nome], Quaternion.IDENTITY)
			continue
		var dn := (novo.get_bone_global_rest(novo.find_bone(filho)).origin - novo.get_bone_global_rest(novo.find_bone(nome)).origin).normalized()
		var dv := (velho.get_bone_global_rest(velho.find_bone(filho)).origin - velho.get_bone_global_rest(velho.find_bone(nome)).origin).normalized()
		_c[nome] = Quaternion(dn, dv) if dn.dot(dv) > -0.999 else Quaternion.IDENTITY
	var hv := velho.find_bone("Hips")
	var hn := novo.find_bone("Hips")
	if hv >= 0 and hn >= 0 and velho.get_bone_global_rest(hv).origin.y > 0.01:
		_escala_bacia = novo.get_bone_global_rest(hn).origin.y / velho.get_bone_global_rest(hv).origin.y


func _filho_comum(nome: String) -> String:
	var pref: String = FILHO_PREFERIDO.get(nome, "")
	if pref != "" and novo.find_bone(pref) >= 0 and velho.find_bone(pref) >= 0:
		return pref
	for f in novo.get_bone_children(novo.find_bone(nome)):
		var n := novo.get_bone_name(f)
		if velho.find_bone(n) >= 0:
			return n
	return ""


# dois esqueletos já são iguais (mesmos ossos e mesmo descanso)? então não precisa converter
static func iguais(a: Skeleton3D, b: Skeleton3D) -> bool:
	if a.get_bone_count() != b.get_bone_count():
		return false
	for i in a.get_bone_count():
		var j := b.find_bone(a.get_bone_name(i))
		if j < 0:
			return false
		if not a.get_bone_rest(i).is_equal_approx(b.get_bone_rest(j)):
			return false
	return true


func _q(nome: String, q_velho: Quaternion) -> Quaternion:
	var p: String = _pai[nome]
	var esq := Quaternion.IDENTITY
	if p != "":
		esq = _rn[p].inverse() * _c[p].inverse() * _ro.get(p, Quaternion.IDENTITY)
	return (esq * q_velho * _ro[nome].inverse() * _c[nome] * _rn[nome]).normalized()


func converter(a: Animation) -> Animation:
	var n := a.duplicate(true) as Animation
	var t := n.get_track_count() - 1
	while t >= 0:
		var caminho := n.track_get_path(t)
		var osso := str(caminho.get_concatenated_subnames())
		var tipo := n.track_get_type(t)
		if osso == "" or not (tipo in [Animation.TYPE_ROTATION_3D, Animation.TYPE_POSITION_3D, Animation.TYPE_SCALE_3D]):
			t -= 1
			continue
		if novo.find_bone(osso) < 0 or not _ro.has(osso):
			n.remove_track(t)
			t -= 1
			continue
		if tipo == Animation.TYPE_ROTATION_3D:
			for k in n.track_get_key_count(t):
				n.track_set_key_value(t, k, _q(osso, n.track_get_key_value(t, k)))
		elif tipo == Animation.TYPE_POSITION_3D:
			if _pai[osso] == "":
				var r0: Vector3 = _rest_pos_o[osso]
				var r1: Vector3 = _rest_pos_n[osso]
				for k in n.track_get_key_count(t):
					var v: Vector3 = n.track_get_key_value(t, k)
					n.track_set_key_value(t, k, r1 + (v - r0) * _escala_bacia)
			else:
				n.remove_track(t)
		else:
			n.remove_track(t)
		t -= 1
	return n


# rotação a pôr embaixo do BoneAttachment3D do osso novo para ter o eixo do osso velho
func quadro(nome: String) -> Basis:
	if not _ro.has(nome):
		return Basis.IDENTITY
	return Basis(_rn[nome].inverse() * _c[nome].inverse() * _ro[nome])


# descanso global do osso no esqueleto velho (a espada do guardião foi modelada em cima dele)
func descanso_velho(nome: String) -> Transform3D:
	var j := velho.find_bone(nome)
	return velho.get_bone_global_rest(j) if j >= 0 else Transform3D.IDENTITY
