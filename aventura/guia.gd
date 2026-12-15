extends Node3D
# Soulgate Aventura — GUIA DA MISSÃO: tocar no quadro da missão faz o herói andar sozinho até o objetivo,
# pelo caminho (ruas, escadas, pontes), com uma trilha de luzinhas no chão.
# Mexer no joystick cancela. Usa uma grade de "onde dá para andar" (AStarGrid2D):
#   montar(origem_xz, n, celula, custos)  custos: PackedByteArray n.x*n.y (linha = z): 0 bloqueado, 1 rua, >1 evita
# Depois: ir(destino, nome, ponto_final_reto)

signal terminou(chegou: bool)

const LOOKAHEAD := 2.2
var heroi: CharacterBody3D
var astar: AStarGrid2D
var origem := Vector2.ZERO
var celula := 1.0
var n := Vector2i.ZERO
var ativo := false
var acesso_ao_terreo: Callable
var fim_acesso := 0
var caminho: PackedVector3Array = PackedVector3Array()
var idx := 0
var destino := Vector3.ZERO
var final_reto = null           # Vector3: depois do caminho, anda reto até aqui (porta, portal)
var nome_destino := ""
var t_parado := 0.0
var idx_antes := 0
var replanos := 0
var t_reto := 0.0
var t_empurra := -1.0
var dir_empurra = null
var trilha: MultiMeshInstance3D
var luz_destino: Node3D
var t := 0.0
var raio_de := 120.0              # altura de onde o raio desce para achar o chão da trilha (dentro de casa: baixo)


func montar(org: Vector2, tam: Vector2i, cel: float, custos: PackedByteArray) -> void:
	origem = org
	n = tam
	celula = cel
	astar = AStarGrid2D.new()
	astar.region = Rect2i(0, 0, n.x, n.y)
	astar.cell_size = Vector2(cel, cel)
	astar.offset = org
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.update()
	var i := 0
	for z in n.y:
		for x in n.x:
			var c := custos[i]
			if c == 0:
				astar.set_point_solid(Vector2i(x, z), true)
			elif c > 1:
				astar.set_point_weight_scale(Vector2i(x, z), float(c))
			i += 1


func bloquear_circulo(c: Vector2, raio: float) -> void:
	if astar == null:
		return
	var a := _celula(c - Vector2(raio, raio))
	var b := _celula(c + Vector2(raio, raio))
	for z in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			var p := Vector2i(x, z)
			if astar.is_in_boundsv(p) and (origem + Vector2(x, z) * celula).distance_to(c) <= raio:
				astar.set_point_solid(p, true)


func _celula(p: Vector2) -> Vector2i:
	return Vector2i(roundi((p.x - origem.x) / celula), roundi((p.y - origem.y) / celula))


func _livre_perto(c: Vector2i, raio: int) -> Vector2i:
	if astar.is_in_boundsv(c) and not astar.is_point_solid(c):
		return c
	for r in range(1, raio + 1):
		var melhor := Vector2i(-1, -1)
		var md := 1e9
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dz)) != r:
					continue
				var p := c + Vector2i(dx, dz)
				if astar.is_in_boundsv(p) and not astar.is_point_solid(p):
					var d := float(dx * dx + dz * dz)
					if d < md:
						md = d
						melhor = p
		if melhor.x >= 0:
			return melhor
	return Vector2i(-1, -1)


# ---------------------------------------------------------------- começar / parar
func ir(para: Vector3, nome: String, reto = null) -> bool:
	if astar == null or heroi == null:
		return false
	destino = para
	final_reto = reto
	nome_destino = nome
	replanos = 0
	if not _planejar():
		return false
	ativo = true
	t_reto = 0.0
	t_empurra = -1.0
	return true


func _planejar() -> bool:
	var hp := heroi.global_position
	var acesso := PackedVector3Array()
	if acesso_ao_terreo.is_valid():
		acesso = acesso_ao_terreo.call(hp)
		if not acesso.is_empty():
			hp = acesso[-1]
	var a := _livre_perto(_celula(Vector2(hp.x, hp.z)), 4)
	var b := _livre_perto(_celula(Vector2(destino.x, destino.z)), 6)
	if a.x < 0 or b.x < 0:
		return false
	var pts := astar.get_point_path(a, b)
	if pts.is_empty():
		return false
	caminho = acesso
	fim_acesso = acesso.size()
	for p in pts:
		caminho.append(Vector3(p.x, 0.0, p.y))
	idx = 0
	idx_antes = 0
	t_parado = 0.0
	_trilha()
	return true


func parar(chegou := false) -> void:
	if not ativo:
		return
	ativo = false
	if heroi:
		heroi.dir_auto = null
	if trilha:
		trilha.visible = false
	if luz_destino:
		luz_destino.visible = false
	terminou.emit(chegou)


func _physics_process(delta: float) -> void:
	t += delta
	if luz_destino and luz_destino.visible:
		luz_destino.rotation.y = t * 1.5
	if not ativo or heroi == null:
		return
	# o jogador mexeu no joystick: ele assume
	if heroi.entrada.length() > 0.3 or heroi.dir_teste != null:
		parar()
		return
	var hp := heroi.global_position
	var h2 := Vector2(hp.x, hp.z)
	if idx < caminho.size():
		# avança o índice até o ponto do caminho mais perto (olhando só para frente)
		var melhor := idx
		var md := 1e9
		for k in range(idx, mini(idx + 10, caminho.size())):
			var d := h2.distance_to(Vector2(caminho[k].x, caminho[k].z))
			if d < md:
				md = d
				melhor = k
		idx = melhor
		if idx >= caminho.size() - 1 and md < 0.8:
			idx = caminho.size()
	if idx >= caminho.size():
		# fim do caminho: anda reto até a porta (se tiver) e para
		if final_reto != null:
			var dr: Vector3 = final_reto - hp
			dr.y = 0.0
			t_reto += delta
			# chegou na porta: ainda empurra um pouquinho (a cena percebe e entra)
			if dr.length() < 0.35 and t_empurra < 0.0:
				t_empurra = 0.0
				dir_empurra = heroi.dir_auto if heroi.dir_auto != null else dr.normalized()
			if t_empurra >= 0.0:
				t_empurra += delta
				heroi.dir_auto = dir_empurra
				if t_empurra > 0.6:
					parar(true)
				return
			if t_reto > 4.0:
				parar(true)
				return
			heroi.dir_auto = dr.normalized()
		else:
			parar(true)
		return
	# mira um pouco à frente no caminho
	var passos := 1 if idx < fim_acesso else int(LOOKAHEAD / celula)
	var alvo := caminho[mini(idx + passos, caminho.size() - 1)]
	var dv := Vector3(alvo.x - hp.x, 0.0, alvo.z - hp.z)
	if dv.length() < 0.05:
		dv = Vector3(caminho[caminho.size() - 1].x - hp.x, 0.0, caminho[caminho.size() - 1].z - hp.z)
	heroi.dir_auto = dv.normalized()
	if trilha:
		trilha.multimesh.visible_instance_count = maxi(0, _n_trilha - int(float(idx) * celula / PASSO_TRILHA))
	# preso (bateu em algo): planeja de novo
	if idx > idx_antes:
		idx_antes = idx
		t_parado = 0.0
	else:
		t_parado += delta
		if t_parado > 2.2:
			replanos += 1
			if replanos > 3 or not _planejar():
				parar(false)
				return
			heroi.pedir_pulo = true


# ---------------------------------------------------------------- trilha de luzinhas no chão
const PASSO_TRILHA := 1.6
var _n_trilha := 0


func _trilha() -> void:
	if trilha == null:
		var q := QuadMesh.new()
		q.size = Vector2(0.6, 0.6)
		q.orientation = PlaneMesh.FACE_Y
		var m := ShaderMaterial.new()
		m.shader = preload("res://aventura/shaders/trilha.gdshader")
		q.material = m
		trilha = MultiMeshInstance3D.new()
		trilha.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		trilha.multimesh = MultiMesh.new()
		trilha.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		trilha.multimesh.use_custom_data = true
		trilha.multimesh.mesh = q
		trilha.top_level = true
		add_child(trilha)
		luz_destino = _farol()
		add_child(luz_destino)
	# pontos a cada PASSO_TRILHA metros, do FIM para o começo (assim esconder os já passados = mostrar menos)
	var pts: Array = []
	var acum := 0.0
	for k in range(1, caminho.size()):
		var a := caminho[k - 1]
		var b := caminho[k]
		var seg := Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))
		var s := PASSO_TRILHA - acum
		while s <= seg:
			pts.append(a.lerp(b, s / seg))
			s += PASSO_TRILHA
		acum = seg - (s - PASSO_TRILHA)
	pts.reverse()
	var mm := trilha.multimesh
	mm.instance_count = pts.size()
	_n_trilha = pts.size()
	var espaco := get_world_3d().direct_space_state
	for i in pts.size():
		var p: Vector3 = pts[i]
		p.y = _chao(espaco, p) + 0.07
		mm.set_instance_transform(i, Transform3D(Basis(), p))
		mm.set_instance_custom_data(i, Color(float(pts.size() - i) * 0.35, 0, 0, 0))
	mm.visible_instance_count = pts.size()
	trilha.visible = true
	var fim := destino if final_reto == null else (final_reto as Vector3)
	fim.y = _chao(espaco, fim)
	luz_destino.global_position = fim
	luz_destino.visible = true


func _chao(espaco: PhysicsDirectSpaceState3D, p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, raio_de, p.z), Vector3(p.x, -30.0, p.z), 1)
	var hit := espaco.intersect_ray(q)
	if hit.is_empty():
		return heroi.global_position.y
	return (hit["position"] as Vector3).y


func _farol() -> Node3D:
	# coluna de luz dourada no destino
	var no := Node3D.new()
	no.top_level = true
	var c := CylinderMesh.new()
	c.top_radius = 0.45
	c.bottom_radius = 0.6
	c.height = 6.0
	c.radial_segments = 12
	c.rings = 1
	c.cap_top = false
	c.cap_bottom = false
	var m := ShaderMaterial.new()
	m.shader = preload("res://aventura/shaders/farol.gdshader")
	c.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = c
	mi.position.y = 3.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	no.add_child(mi)
	no.visible = false
	return no
