extends Node
# Fotos da Vila de Arinar (Soulgate Aventura) de vários pontos. env SHOTS=pasta, PONTOS="x,z,rumo_graus;..."
var p
var pasta := ""
var n := 0

func _ready() -> void:
	pasta = OS.get_environment("SHOTS")
	if OS.get_environment("PORTA") != "":
		Engine.set_meta("aventura_chegada", "guilda")
	var t0 := Time.get_ticks_msec()
	p = load("res://aventura/arinar.tscn").instantiate()
	add_child(p)
	print("montou em %d ms, grama=%d" % [Time.get_ticks_msec() - t0, p.n_grama])
	if OS.get_environment("PORTA") != "":
		await get_tree().create_timer(1.0).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/porta_saida.png" % pasta)
		print("TESTE voltou da guilda em ", p.heroi.global_position, " porta ", p.porta_guilda)
		p.heroi.rumo = PI
		p.heroi.visual.rotation.y = PI
		p.camera.atras_do_heroi()
		await get_tree().create_timer(0.8).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/porta_frente.png" % pasta)
		p.heroi.dir_teste = Vector3(0, 0, -1)
		for k in 120:
			await get_tree().process_frame
			if p.entrando:
				break
		print("TESTE entrou na guilda: ", p.entrando, " em ", p.heroi.global_position)
		get_tree().quit()
		return
	if OS.get_environment("CAMS") != "":
		# câmera livre: CAMS="x,y,z,olha_x,olha_y,olha_z;..."
		for i in 5:
			await RenderingServer.frame_post_draw
		var cam := Camera3D.new()
		cam.far = 600.0
		cam.fov = float(OS.get_environment("FOV")) if OS.get_environment("FOV") != "" else 60.0
		add_child(cam)
		cam.make_current()
		if p.hud:
			p.hud.visible = false
		var k := 0
		for q in OS.get_environment("CAMS").split(";"):
			var v := q.split(",")
			cam.global_position = Vector3(float(v[0]), float(v[1]), float(v[2]))
			cam.look_at(Vector3(float(v[3]), float(v[4]), float(v[5])))
			p.heroi.global_position = cam.global_position + Vector3(0, -3, 0)
			await get_tree().create_timer(0.6).timeout
			await RenderingServer.frame_post_draw
			k += 1
			get_viewport().get_texture().get_image().save_png("%s/cam%02d.png" % [pasta, k])
		get_tree().quit()
		return
	if OS.get_environment("GUIA") != "":
		# tocar no quadro da missão: o herói tem que chegar sozinho em cada objetivo
		for i in 4:
			await RenderingServer.frame_post_draw
		var est = p.estado
		var ini: Array = p.plano["inicio"]
		if OS.get_environment("TOQUE") != "":
			p.hud.teclado.botoes_tela = true
			p.hud.controles.visible = true
		for caso in OS.get_environment("GUIA").split(","):
			est.falou_missao = true
			est.missao_estado = 0
			est.missao = {"ferraria": 0, "campo": 1, "salao": 4, "guilda": 1}[caso]
			if caso == "guilda":
				est.falou_missao = false
			var h = p.heroi
			h.global_position = Vector3(float(ini[0]), float(ini[2]) + 0.2, float(ini[1]))
			h.velocity = Vector3.ZERO
			var tg := Time.get_ticks_msec()
			p.guiar_missao()
			print("TESTE guia %s: objetivo=%s ativo=%s caminho=%d pontos (%d ms)" % [caso, est.objetivo(), p.guia.ativo, p.guia.caminho.size(), Time.get_ticks_msec() - tg])
			var tt := 0.0
			var foto := false
			while p.guia.ativo and tt < 90.0:
				await get_tree().physics_frame
				tt += 1.0 / Engine.physics_ticks_per_second
				if not foto and tt > 3.0 and pasta != "":
					foto = true
					await RenderingServer.frame_post_draw
					get_viewport().get_texture().get_image().save_png("%s/guia_%s.png" % [pasta, caso])
			print("TESTE guia %s: %s em %.0f s, herói em %s, entrando=%s" % [caso, "ativo ainda" if p.guia.ativo else "terminou", tt, h.global_position.snapped(Vector3.ONE * 0.1), p.entrando])
			if p.entrando:
				# a cena vai trocar: um observador fica na raiz e olha a próxima cena
				var obs = load("res://teste/observa_guia.gd").new()
				obs.pasta = pasta
				get_tree().root.add_child(obs)
				return
		get_tree().quit()
		return
	if OS.get_environment("ANDAR") != "":
		for i in 3:
			await RenderingServer.frame_post_draw
		# segue as ruas andando de verdade (física): não pode travar nem cair
		var h = p.heroi
		for caminho in [["principal", true], ["leste", true], ["alta", false], ["mirante", false], ["oeste", false], ["ribeira", false]]:
			var pts: Array = p.plano["ruas"][caminho[0]].duplicate()
			if caminho[1]:
				pts.reverse()
			# começa perto da vila
			var ini := 0
			var fim := pts.size()
			if caminho[0] in ["leste", "oeste", "mirante"]:
				fim = mini(pts.size(), 26)
			if caminho[0] == "principal":
				fim = mini(pts.size(), 48)
			var a: Array = pts[ini]
			h.global_position = Vector3(a[0], p.altura(a[0], a[1]) + 0.2, a[1])
			h.velocity = Vector3.ZERO
			var travou := false
			var t_total := 0.0
			for k in range(ini + 1, fim):
				var alvo := Vector3(pts[k][0], 0, pts[k][1])
				var t := 0.0
				while true:
					var dd := alvo - Vector3(h.global_position.x, 0, h.global_position.z)
					if dd.length() < 1.6:
						break
					h.dir_teste = dd.normalized()
					await get_tree().physics_frame
					t += 1.0 / Engine.physics_ticks_per_second
					if t > 7.0:
						travou = true
						break
				t_total += t
				if travou:
					break
			h.dir_teste = Vector3.ZERO
			var ult: Array = pts[fim - 1]
			print("TESTE rua %s: %s em %s (y=%.1f, esperado %.1f) %.0f s" % [caminho[0], "TRAVOU" if travou else "ok", h.global_position.snapped(Vector3.ONE * 0.1), h.global_position.y, float(ult[2]), t_total])
			if pasta != "":
				get_viewport().get_texture().get_image().save_png("%s/rua_%s.png" % [pasta, caminho[0]])
		# chegar andando até a porta de cada casa (vindo de 7 m na frente dela)
		var ruins := 0
		for porta in p.info["portas"]:
			var pp := Vector3(float(porta["x"]), 0, float(porta["z"]))
			var nn := Vector3(float(porta["nx"]), 0, float(porta["nz"]))
			var ini2 := pp + nn * 7.0
			if porta.has("acesso"):
				ini2 = Vector3(float(porta["acesso"][0]), 0, float(porta["acesso"][1]))
			h.global_position = Vector3(ini2.x, p.altura(ini2.x, ini2.z) + 0.3, ini2.z)
			h.velocity = Vector3.ZERO
			var t2 := 0.0
			while t2 < 6.0:
				var dd2 := pp - Vector3(h.global_position.x, 0, h.global_position.z)
				if dd2.length() < 0.7:
					break
				h.dir_teste = dd2.normalized()
				await get_tree().physics_frame
				t2 += 1.0 / Engine.physics_ticks_per_second
			h.dir_teste = Vector3.ZERO
			var chegou := Vector2(h.global_position.x - pp.x, h.global_position.z - pp.z).length() < 1.0 and absf(h.global_position.y - float(porta["y"])) < 0.6
			if porta["casa"] == "guilda":
				chegou = chegou or p.entrando
			if not chegou:
				ruins += 1
				print("TESTE porta %s: NÃO chegou (herói %s, porta %s y=%.1f)" % [porta["casa"], h.global_position.snapped(Vector3.ONE * 0.1), pp, float(porta["y"])])
				if pasta != "":
					get_viewport().get_texture().get_image().save_png("%s/porta_%s.png" % [pasta, porta["casa"]])
			if p.entrando:
				break
		print("TESTE portas: %d de %d sem chegar" % [ruins, p.info["portas"].size()])
		# portal do Salão do Uivo: atravessar a névoa
		if not p.portal.is_empty() and not p.entrando:
			var dp := Vector3(p.portal[3], 0, p.portal[4])
			var ini3 := Vector3(p.portal[0], 0, p.portal[2]) - dp * 5.0
			h.global_position = Vector3(ini3.x, p.altura(ini3.x, ini3.z) + 0.3, ini3.z)
			h.velocity = Vector3.ZERO
			h.rumo = atan2(dp.x, dp.z)
			p.camera.atras_do_heroi()
			await get_tree().create_timer(0.5).timeout
			if pasta != "":
				get_viewport().get_texture().get_image().save_png("%s/portal.png" % pasta)
			h.dir_teste = dp
			var t3 := 0.0
			while t3 < 5.0 and not p.entrando:
				await get_tree().physics_frame
				t3 += 1.0 / Engine.physics_ticks_per_second
			print("TESTE portal do Salão: ", "entrou ok" if p.entrando else "NÃO entrou (herói %s)" % h.global_position)
		get_tree().quit()
		return
	var pontos := OS.get_environment("PONTOS")
	if pontos == "":
		pontos = "58,72.5,180;37,42,160;66,118,20;60,150,0;100,128,90;12,0,170,-20"
	for i in 5:
		var tf := Time.get_ticks_msec()
		await RenderingServer.frame_post_draw
		print("quadro %d: %d ms" % [i, Time.get_ticks_msec() - tf])
	if OS.get_environment("NOITE") != "":
		# toque no botão de dia/noite (ao lado do relógio) e espera anoitecer
		var tam := get_viewport().get_visible_rect().size
		var pb := Vector2(tam.x * 0.5 + 128, 56)
		for apertado in [true, false]:
			var t := InputEventScreenTouch.new()
			t.index = 0
			t.position = pb
			t.pressed = apertado
			Input.parse_input_event(t)
			for k in 3:
				await get_tree().process_frame
		await get_tree().create_timer(1.0).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/anoitecendo.png" % pasta)
		await get_tree().create_timer(2.6).timeout
		print("TESTE botão dia/noite: hora ", p.ciclo.texto_hora(), " noite=", p.ciclo.e_noite())
	for q in pontos.split(";"):
		var v := q.split(",")
		var h = p.heroi
		h.global_position = Vector3(float(v[0]), p.altura(float(v[0]), float(v[1])) + 0.1, float(v[1]))
		h.velocity = Vector3.ZERO
		h.rumo = deg_to_rad(float(v[2]))
		h.visual.rotation.y = h.rumo
		p.camera.atras_do_heroi()
		p.camera._primeiro = true
		if v.size() > 3:
			p.camera.pitch = deg_to_rad(float(v[3]))
		await get_tree().create_timer(0.8).timeout
		await RenderingServer.frame_post_draw
		n += 1
		get_viewport().get_texture().get_image().save_png("%s/%02d.png" % [pasta, n])
	# andar um pouco para ver se nada trava
	p.heroi.dir_teste = Vector3(0, 0, -1)
	await get_tree().create_timer(1.5).timeout
	print("andou até ", p.heroi.global_position)
	print("FPS ", Engine.get_frames_per_second(), " desenhos ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " triangulos ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	if OS.get_environment("MENU") != "":
		# toque rápido no botão de menu (aperta e solta): o menu tem que CONTINUAR aberto
		var pm := Vector2(get_viewport().get_visible_rect().size.x - 54, 50)
		for apertado in [true, false]:
			var t := InputEventScreenTouch.new()
			t.index = 0
			t.position = pm
			t.pressed = apertado
			Input.parse_input_event(t)
			for k in 4:
				await get_tree().process_frame
		await get_tree().create_timer(0.3).timeout
		print("TESTE toque no menu: ", "ABERTO ok" if p.hud.menu.visible else "FECHOU (bug)")
		await get_tree().create_timer(0.3).timeout
		for apertado in [true, false]:
			var t2 := InputEventScreenTouch.new()
			t2.index = 0
			t2.position = pm
			t2.pressed = apertado
			Input.parse_input_event(t2)
			for k in 4:
				await get_tree().process_frame
		print("TESTE toque no X: ", "FECHOU ok" if not p.hud.menu.visible else "continuou aberto (bug)")
		p.hud.fechar_menu()
		p.hud.mostrar_alvo("Lobo Cinzento", 3, 0.62)
		await get_tree().create_timer(0.6).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/hud.png" % pasta)
		p.hud.esconder_alvo()
		if p.estado.mochila.is_empty():
			var IT = load("res://scripts/itens.gd")
			for k in 7:
				p.estado.mochila.append(IT.gerar(p.estado.nivel, k % 4))
			p.estado.equip["w"] = IT.gerar(p.estado.nivel, 1, "w")
		for aba in ["mochila", "equipamento", "missao", "mapa", "bestiario", "opcoes"]:
			p.hud.abrir_menu(aba)
			if aba == "mochila" and p.estado.mochila.size() > 0:
				p.hud.sel_mochila = 0
				p.hud._mostrar_aba()
			for k in 12:
				await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/menu_%s.png" % [pasta, aba])
		p.hud.fechar_menu()
	print("TESTE OK")
	get_tree().quit()
