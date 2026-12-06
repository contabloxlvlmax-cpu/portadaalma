extends Node
# Mede o golpe "modo Souls": tempo até a lâmina acertar, duração, passo à frente, se dá para rolar
# no meio (não deve, antes do impacto), e o arremesso do inimigo ao morrer. Tira fotos (env SHOTS).
var p
var h
var e
var falhas := []

func _foto(nome: String) -> void:
	if OS.get_environment("SHOTS") == "":
		return
	for k in 2:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("SHOTS"), nome])

func _ready() -> void:
	p = load("res://aventura/prototipo.tscn").instantiate()
	add_child(p)
	h = p.heroi
	for i in 5:
		await RenderingServer.frame_post_draw
	e = get_tree().get_nodes_in_group("inimigos")[0]
	e.vida_max = 9999.0
	e.vida = 9999.0
	e.set_physics_process(false)
	# 1) no vazio (inimigo longe): mede tempos e passo
	var longe: Vector3 = e.global_position + Vector3(0.0, 0.0, 12.0)
	for golpe in 3:
		h.global_position = longe
		h.rumo = 0.0
		h.visual.rotation.y = 0.0
		for i in 20:
			await get_tree().physics_frame
		h.combo = golpe - 1
		h.t_ultimo_golpe = 0.0
		var ini: Vector3 = h.global_position
		h.atacar()
		var t_imp := -1.0
		var tentou_rolar := false
		while h.estado == "atacando":
			await get_tree().physics_frame
			if not tentou_rolar and h._pos_golpe() > 0.15 and not h.golpe_acertou:
				tentou_rolar = true
				if h.rolar(false):
					falhas.append("rolou no preparo do golpe %d" % (golpe + 1))
			if t_imp < 0.0 and h.golpe_acertou:
				t_imp = h.t_estado
		var t_tot: float = h.t_estado
		var andou: float = (h.global_position - ini).length()
		print("TESTE golpe %d: acerta em %.2f s, dura %.2f s, passo %.2f m" % [golpe + 1, t_imp, t_tot, andou])
		if t_imp < 0.2:
			falhas.append("golpe %d acerta rápido demais (%.2f)" % [golpe + 1, t_imp])
		h.t_ultimo_golpe = 9.0
	# 2) perto do inimigo: fotos no preparo, na pausa do alto e no impacto
	h.global_position = e.global_position + Vector3(0.0, 0.0, 1.9)
	h.rumo = PI
	h.visual.rotation.y = PI
	p.camera.yaw = 1.25
	p.camera.pitch = -0.2
	h.t_ultimo_golpe = 9.0
	for i in 30:
		await get_tree().physics_frame
	for golpe in 3:
		h.atacar()
		var fotos := {}
		while h.estado == "atacando" and h.combo == golpe:
			await get_tree().physics_frame
			var pos: float = h._pos_golpe()
			if golpe == 0 and not fotos.has("prep") and pos > 0.25:
				fotos["prep"] = 1
				await _foto("1_preparo")
			if golpe == 2 and not fotos.has("alto") and pos > 0.285:
				fotos["alto"] = 1
				await _foto("3_pausa_no_alto")
			if not fotos.has("imp") and h.golpe_acertou and golpe != 1:
				fotos["imp"] = 1
				await _foto("%d_impacto" % (golpe + 1))
		for i in 2:
			await get_tree().physics_frame
	# 3) golpe que mata: inimigo arremessado
	for i in 40:
		await get_tree().physics_frame
	e.set_physics_process(true)
	e.vida = 1.0
	h.global_position = e.global_position + Vector3(0.0, 0.0, 1.9)
	h.rumo = PI
	h.visual.rotation.y = PI
	h.t_ultimo_golpe = 9.0
	for i in 3:
		await get_tree().physics_frame
	var antes: Vector3 = e.global_position
	e.receber_dano(10.0, h, 2)
	var t := 0.0
	while t < 1.6:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		if t > 0.75 and t < 0.8:
			await _foto("4_morte_arremessado")
	var voo: float = (e.global_position - antes).length()
	print("TESTE inimigo morto foi arremessado %.2f m (estado %s)" % [voo, e.estado])
	if voo < 1.2:
		falhas.append("inimigo morto quase não se mexeu (%.2f m)" % voo)
	print("TESTE ", "OK" if falhas.is_empty() else "FALHOU " + str(falhas))
	get_tree().quit()
