extends Node
# Prints do combate (game feel): o herói faz o combo de 3 golpes num inimigo da pista e fotografa
# o golpe 1 e o golpe final no instante do impacto (rastro, faíscas, clarão, flash). env SHOTS=pasta.
var p
var h
var e
var fotos := 0

func _ready() -> void:
	var cena := OS.get_environment("CENA")
	p = load(cena if cena != "" else "res://aventura/prototipo.tscn").instantiate()
	add_child(p)
	h = p.heroi
	for i in 5:
		await RenderingServer.frame_post_draw
	e = get_tree().get_nodes_in_group("inimigos")[0]
	e.vida_max = 9999.0
	e.vida = 9999.0
	e.set_physics_process(false)          # parado, para a foto
	if OS.get_environment("HORA") != "" and p.get("ciclo") != null:
		p.ciclo.hora = float(OS.get_environment("HORA"))
	h.global_position = e.global_position + Vector3(0.0, 0.0, 1.7)
	h.rumo = PI
	h.visual.rotation.y = PI
	p.camera.yaw = 1.25
	p.camera.pitch = -0.2
	for i in 30:
		await get_tree().physics_frame
	for golpe in 3:
		h.atacar()
		var tirou := false
		while h.estado == "atacando" and h.combo == golpe:
			await get_tree().physics_frame
			if not tirou and h.golpe_acertou:
				tirou = true
				for k in 3:
					await RenderingServer.frame_post_draw
				if golpe != 1:
					get_viewport().get_texture().get_image().save_png("%s/golpe_%d.png" % [OS.get_environment("SHOTS"), golpe + 1])
		for i in 2:
			await get_tree().physics_frame
	print("FOTOS OK")
	get_tree().quit()
