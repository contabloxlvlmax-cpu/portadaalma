extends Node
# Teste do PRÓLOGO inteiro (save zerado):
#   GUILDA: "Quinze anos depois..." -> Thalion deitado no colchão -> Dutra grita -> levanta -> fala com a Mirtes
#   (juramento + kit) -> Quadro de Missões -> aceita "Javalis Corrompidos"
#   VILA: Pasto da Ribeira com javalis -> derrota 5 -> "Volte à Guilda"
#   GUILDA: entrega para a Mirtes -> recompensa -> "Prólogo concluído"
# Fotos com env SHOTS. Robô: passa os diálogos sozinho (escolhe a 1ª opção).
const SAVE := preload("res://aventura/save.gd")
var falhas: Array = []
var pasta := ""
var cena: Node


func _checar(ok: bool, nome: String, valor) -> void:
	printerr("TESTE %-50s %s  (%s)" % [nome, "ok" if ok else "FALHOU", str(valor)])
	if not ok:
		falhas.append(nome)


func _ready() -> void:
	pasta = OS.get_environment("SHOTS")
	SAVE.apagar_tudo()
	_checar(SAVE.cena_de_jogo() == "res://aventura/guilda.tscn", "herói novo começa na Guilda", SAVE.cena_de_jogo())
	# ---------------- 1) acordar
	cena = load("res://aventura/guilda.tscn").instantiate()
	add_child(cena)
	var hud = cena.hud
	var h = cena.heroi
	await _esperar(1.5)
	await _foto("01_quinze_anos_depois")
	await _esperar_ate(func(): return hud.dialogo.ativo, 15.0)
	await _esperar(1.2)
	await _foto("02_dutra_grita")
	var corpo: Skeleton3D = h.visual.find_children("*", "Skeleton3D", true, false)[0]
	for parte in ["Head", "Hips", "LeftFoot", "RightFoot"]:
		var local: Vector3 = corpo.global_transform * corpo.get_bone_global_pose(corpo.find_bone(parte)).origin - cena.CAMA_POS
		_checar(absf(local.x) < 0.68 and absf(local.z) < 1.0 and local.y > 0.64 and local.y < 1.05, parte + " sobre a cama", local)
		if parte == "Head":
			_checar(absf(local.z + 0.83) < 0.2, "cabeça no travesseiro", local.z)
	var quarto := cena.find_child("Quarto", true, false) as MeshInstance3D
	_checar(quarto != null, "quarto montado", cena.CAMA_POS)
	if quarto:
		var nomes := []
		for i in quarto.mesh.get_surface_count():
			var material := quarto.get_active_material(i) as StandardMaterial3D
			if material and material.albedo_texture:
				nomes.append(material.resource_name)
		_checar(nomes == ["MI_WoodTrim", "MI_UnevenBrick", "Guilda_Tapete"], "texturas da Guilda", nomes)
	var mundo: PhysicsDirectSpaceState3D = cena.get_world_3d().direct_space_state
	for percurso in [
		["piso do sótão", Vector3(13,7,5), Vector3(13,6,5)],
		["patamar", Vector3(4,4,6), Vector3(4,2.7,6)],
		["parede da escada", Vector3(10,8,8), Vector3(8,8,8)],
		["parede da mesa", Vector3(18,8,6), Vector3(20,8,6)],
		["parede da cama", Vector3(14,8,4), Vector3(14,8,2)],
		["parede do fundo", Vector3(14,8,8), Vector3(14,8,10)],
		["forro alto", Vector3(14,9.8,6), Vector3(14,11,6)]]:
		var toque := mundo.intersect_ray(PhysicsRayQueryParameters3D.create(percurso[1], percurso[2], 1))
		_checar(not toque.is_empty(), percurso[0], toque.get("position"))
	await _passar_dialogo(hud)            # Dutra
	await _esperar(0.7)
	await _foto("03_levantando")
	await _esperar_ate(func(): return hud.dialogo.ativo, 5.0)
	await _passar_dialogo(hud)            # Thalion + escolha
	await _esperar(0.5)
	_checar(not h.em_cena and bool(cena.estado.marcos.get("acordou", false)), "acordou e ficou livre", cena.estado.marcos)
	await _foto("04_atrasado_de_novo")
	_checar(h.is_on_floor() and h.global_position.distance_to(cena.AO_LADO) < 0.18, "em pé ao lado da cama", h.global_position)
	_checar(cena.camera.cam.current, "câmera voltou ao jogador", cena.camera.cam.current)
	if OS.get_environment("TESTAR_ESCADA") != "":
		cena.guiar_missao()
		await _esperar_ate(func(): return not cena.guia.ativo, 18.0)
		_checar(h.global_position.y < 0.5 and h.global_position.distance_to(cena.mirtes.global_position) < 2.3, "desceu até a Mirtes", h.global_position)
		h.global_position = Vector3(4,0.05,12.25)
		h.velocity = Vector3.ZERO
		for ponto in [Vector3(4,3,6), Vector3(12,6.3,6)]:
			var alvo: Vector3 = ponto
			for i in 300:
				var dir: Vector3 = alvo - h.global_position
				dir.y = 0
				if dir.length() < 0.18:
					break
				h.dir_teste = dir.normalized()
				await get_tree().physics_frame
			h.dir_teste = null
			await _esperar(0.2)
			_checar(h.global_position.distance_to(alvo) < 0.45 and h.is_on_floor(), "subiu até " + str(alvo), h.global_position)
	if OS.get_environment("SO_ACORDAR") != "":
		get_tree().quit(0 if falhas.is_empty() else 1)
		return
	# ---------------- 2) Mirtes: juramento e kit
	h.global_position = Vector3(cena.MIRTES_POS.x + 0.8, 0.1, cena.MIRTES_POS.y + 1.4)
	await _esperar(0.4)
	_checar(hud._botao_inter != null and hud._botao_inter.visible and hud._botao_inter.text.contains("Falar"), "botão Falar aparece perto da Mirtes", hud._botao_inter.text if hud._botao_inter else "")
	await _foto("05_botao_falar")
	hud._botao_inter.pressed.emit()
	await _esperar_ate(func(): return hud.dialogo.ativo, 3.0)
	await _esperar(0.8)
	await _foto("06_mirtes_fala")
	await _passar_dialogo(hud, 0, "07_juramento_escolha")
	await _esperar(0.4)
	await _foto("08_kit_recebido")
	await _esperar_ate(func(): return hud.dialogo.ativo, 4.0)
	await _passar_dialogo(hud)
	await _esperar(0.6)
	var e = cena.estado
	_checar(e.missao == 1 and e.equip.has("w") and int(e.pocoes[0]) == 3, "recebeu o kit e foi para a missão 2", "missao %d, arma %s, poções %d" % [e.missao, e.equip.get("w", {}).get("n", "-"), e.pocoes[0]])
	_checar(e.objetivo() == "quadro", "objetivo agora é o quadro", e.objetivo())
	# ---------------- 3) Quadro de Missões
	h.global_position = Vector3(cena.QUADRO_POS.x, 0.1, cena.QUADRO_POS.y + 0.5)
	await _esperar(0.4)
	_checar(hud._botao_inter.visible and hud._botao_inter.text.contains("Ler o quadro"), "botão Ler o quadro aparece", hud._botao_inter.text)
	hud._botao_inter.pressed.emit()
	await _esperar(0.6)
	await _foto("09_quadro_de_missoes")
	var aceitar: Button = null
	for b in hud._quadro.find_children("*", "Button", true, false):
		if (b as Button).text.strip_edges() == "Aceitar":
			aceitar = b
	_checar(aceitar != null, "panfleto tem botão Aceitar", aceitar)
	if aceitar:
		aceitar.pressed.emit()
		await _esperar(0.35)
		await _foto("10_carimbo_aceita")
		await _esperar(1.3)
	_checar(e.falou_missao and e.objetivo() == "lugar:Pasto da Ribeira", "missão aceita: objetivo é o pasto", e.objetivo())
	await _foto("11_missao_aceita")
	# ---------------- 4) Pasto da Ribeira
	cena.queue_free()
	await _esperar(0.3)
	cena = load("res://aventura/arinar.tscn").instantiate()
	add_child(cena)
	await _esperar(1.0)
	h = cena.heroi
	hud = cena.hud
	e = cena.estado
	_checar(e.objetivo() == "lugar:Pasto da Ribeira" and e.falou_missao, "na vila a missão continua (save)", e.texto_objetivo())
	_checar(cena.prologo.find_child("ParedeDosNomes",true,false) == null and not cena.prologo.lugares.has("Parede dos Nomes"), "praça livre durante os javalis", cena.prologo.fase)
	_checar(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality.mobile") == 1, "filtro de sombras no celular", cena.sol.shadow_blur)
	var js: Array = get_tree().get_nodes_in_group("javalis")
	_checar(js.size() >= 5, "javalis no pasto", js.size())
	var j0 = js[0]
	# o tutorial dos botões congela o jogo: um "robô" que roda mesmo com o jogo pausado aperta "Entendi!"
	var viu := [false]
	var robo := Timer.new()
	robo.process_mode = Node.PROCESS_MODE_ALWAYS
	robo.wait_time = 0.3
	robo.autostart = true
	add_child(robo)
	robo.timeout.connect(func():
		if get_tree().paused:
			for b in cena.hud.find_children("*", "Button", true, false):
				if (b as Button).text == "Entendi!":
					viu[0] = true
					if pasta != "":
						get_viewport().get_texture().get_image().save_png("%s/12b_tutorial.png" % pasta)
					(b as Button).pressed.emit())
	h.global_position = j0.global_position + Vector3(-6.0, 1.0, -5.0)
	h.rumo = h._yaw_para(j0.global_position)
	h.visual.rotation.y = h.rumo
	cena.camera.atras_do_heroi()
	await _esperar(3.0)
	_checar(viu[0] and not get_tree().paused, "tutorial dos botões perto do 1º javali", viu[0])
	await _foto("12_pasto_javali")
	var n := 0
	for j in js:
		if n >= 5:
			break
		j.receber_dano(9999.0, h, 2)
		n += 1
		await _esperar(0.3)
	await _esperar(0.6)
	await _foto("13_objetivo_cumprido")
	_checar(e.missao_estado == 1 and e.objetivo() == "mirtes", "5 javalis: volte à Guilda", e.texto_objetivo())
	# ---------------- 5) entrega
	cena.queue_free()
	await _esperar(0.3)
	cena = load("res://aventura/guilda.tscn").instantiate()
	add_child(cena)
	await _esperar(1.0)
	h = cena.heroi
	hud = cena.hud
	e = cena.estado
	var ouro0: int = e.ouro
	h.global_position = Vector3(cena.MIRTES_POS.x + 0.8, 0.1, cena.MIRTES_POS.y + 1.4)
	await _esperar(0.4)
	hud._botao_inter.pressed.emit()
	await _esperar_ate(func(): return hud.dialogo.ativo, 3.0)
	await _passar_dialogo(hud)
	await _esperar(0.7)
	await _foto("14_prologo_concluido")
	_checar(e.missao == 2 and e.ouro == ouro0 + 60, "entregou: recompensa e prólogo concluído", "missão %d, ouro %d" % [e.missao, e.ouro])
	SAVE.apagar_tudo()
	printerr("TESTE ", "OK" if falhas.is_empty() else "FALHOU " + str(falhas))
	get_tree().quit()


# passa o diálogo inteiro sozinho (escolhe 'escolha' quando houver opções); tira 'foto_op' na hora da escolha
func _passar_dialogo(hud, escolha := 0, foto_op := "") -> void:
	var d = hud.dialogo
	var n := 0
	while d.ativo and n < 200:
		n += 1
		if d._esperando_opcao:
			if foto_op != "":
				await _foto(foto_op)
				foto_op = ""
			d._escolher(escolha)
		else:
			d._avancar()
		await _esperar(0.12)


func _esperar(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _esperar_ate(cond: Callable, maximo: float) -> void:
	var t := 0.0
	while t < maximo and not cond.call():
		await get_tree().create_timer(0.1).timeout
		t += 0.1


func _foto(nome: String) -> void:
	if pasta == "":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [pasta, nome])
