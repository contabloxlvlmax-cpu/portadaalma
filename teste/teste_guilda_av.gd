extends Node
# Guilda nova (Soulgate Aventura): fotos de vários pontos, parede da frente sumindo, escada, saída pela porta.
# env SHOTS=pasta, PONTOS="x,z,rumo_graus[,pitch];..."
var p
var pasta := ""
var n := 0
var falhas: Array = []

func _ready() -> void:
	pasta = OS.get_environment("SHOTS")
	var t0 := Time.get_ticks_msec()
	p = load("res://aventura/guilda.tscn").instantiate()
	add_child(p)
	print("TESTE montou em %d ms" % (Time.get_ticks_msec() - t0))
	for i in 4:
		await RenderingServer.frame_post_draw
	if OS.get_environment("GUIA") != "":
		# objetivo lá fora: o guia sai pela porta e continua na vila
		p.estado.falou_missao = true
		p.estado.missao_estado = 0
		p.estado.missao = 1
		p.heroi.global_position = Vector3(16, 0.05, 12)
		p.guiar_missao()
		print("TESTE guia na guilda: ativo=%s destino=%s" % [p.guia.ativo, p.guia.nome_destino])
		var tt := 0.0
		while p.guia.ativo and tt < 30.0:
			await get_tree().physics_frame
			tt += 1.0 / Engine.physics_ticks_per_second
		print("TESTE guia na guilda terminou em %.0f s, saindo=%s" % [tt, p.saindo])
		var obs = load("res://teste/observa_guia.gd").new()
		obs.pasta = pasta
		get_tree().root.add_child(obs)
		return
	var pontos := OS.get_environment("PONTOS")
	if pontos == "":
		pontos = "16,19.6,180;16,12,180;20,10,0;12,12,90;22,15,270;16,9,0,-20;9,11,200;24,10,135"
	for q in pontos.split(";"):
		var v := q.split(",")
		var h = p.heroi
		h.global_position = Vector3(float(v[0]), 0.05 if v.size() < 5 else float(v[4]), float(v[1]))
		h.velocity = Vector3.ZERO
		h.rumo = deg_to_rad(float(v[2]))
		h.visual.rotation.y = h.rumo
		p.camera.atras_do_heroi()
		p.camera._primeiro = true
		if v.size() > 3:
			p.camera.pitch = deg_to_rad(float(v[3]))
		await get_tree().create_timer(0.7).timeout
		await RenderingServer.frame_post_draw
		n += 1
		get_viewport().get_texture().get_image().save_png("%s/%02d.png" % [pasta, n])
	if OS.get_environment("MENU") != "":
		for aba in ["mapa", "missao"]:
			p.hud.abrir_menu(aba)
			for k in 12:
				await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/menu_%s.png" % [pasta, aba])
		p.hud.fechar_menu()
	if OS.get_environment("SO_FOTOS") == "":
		# subir a escada até o mezanino
		var h = p.heroi
		h.global_position = Vector3(4.0, 0.05, 12.2)
		h.velocity = Vector3.ZERO
		h.dir_teste = Vector3(0, 0, -1)
		await get_tree().create_timer(3.0).timeout
		h.dir_teste = null
		print("TESTE escada: chegou em ", h.global_position)
		if h.global_position.y < 2.8:
			falhas.append("não subiu a escada")
		# sair pela porta
		h.global_position = Vector3(16.0, 0.05, 19.0)
		h.velocity = Vector3.ZERO
		h.dir_teste = Vector3(0, 0, 1)
		for k in 90:
			await get_tree().process_frame
			if p.saindo:
				break
		print("TESTE porta: saindo=", p.saindo, " chegada=", Engine.get_meta("aventura_chegada", ""))
		if not p.saindo:
			falhas.append("não saiu pela porta")
	print("FPS ", Engine.get_frames_per_second(), " desenhos ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " triangulos ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	print("TESTE ", "OK" if falhas.is_empty() else "FALHOU " + str(falhas))
	get_tree().quit()
	set_process(false)
