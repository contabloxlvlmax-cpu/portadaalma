extends Node
# Teste do game feel (etapas 4/5/7): inclinação na curva, derrapada ao frear, FOV correndo, borda de vida baixa,
# subir de nível marcante, botão sem fôlego. Fotos com env SHOTS.
var falhas: Array = []
func _checar(ok: bool, nome: String, v) -> void:
	printerr("TESTE %-44s %s  (%s)" % [nome, "ok" if ok else "FALHOU", str(v)])
	if not ok: falhas.append(nome)
func _foto(n: String) -> void:
	if OS.get_environment("SHOTS") == "": return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("SHOTS"), n])
func _esperar(s: float) -> void:
	await get_tree().create_timer(s).timeout
func _ready() -> void:
	preload("res://aventura/save.gd").apagar_tudo()
	var p = load("res://aventura/prototipo.tscn").instantiate()
	add_child(p)
	var h = p.heroi
	for e in get_tree().get_nodes_in_group("inimigos"):
		e.set_physics_process(false); e.global_position += Vector3(80, 0, 0)
	var est = preload("res://aventura/estado.gd").new()
	est.carregar()
	p.hud.estado = est
	p.hud._painel_heroi(); p.hud._quadro_missao(); p.hud._atualizar_textos()
	h.ficha = est
	await _esperar(0.5)
	# corre em curva
	h.dir_teste = Vector3(0, 0, 1)
	await _esperar(1.0)
	var fov0: float = p.camera.cam.fov
	var lado := 0.0
	for i in 30:
		var a := i * 0.08
		h.dir_teste = Vector3(sin(a), 0, cos(a))
		await get_tree().physics_frame
		lado = maxf(lado, absf(h.visual.rotation.z))
	await _foto("1_curva_inclinada")
	_checar(lado > 0.04, "corpo inclina na curva", "%.1f graus" % rad_to_deg(lado))
	_checar(p.camera.cam.fov > 63.0, "campo de visão abre correndo", "%.1f -> %.1f" % [62.0, p.camera.cam.fov])
	# solta: derrapa
	var t0: float = h._t_derrapar
	h.dir_teste = Vector3.ZERO
	await get_tree().physics_frame
	await get_tree().physics_frame
	_checar(h._t_derrapar > t0, "freada correndo levanta poeira", h._t_derrapar)
	await _esperar(0.6)
	# vida baixa
	est.hp = est.hp_max * 0.15
	await _esperar(1.2)
	var forca: float = p.hud._borda.material.get_shader_parameter("forca") if p.hud._borda else 0.0
	_checar(forca > 0.2, "borda vermelha com vida baixa", forca)
	await _foto("2_vida_baixa")
	est.hp = est.hp_max
	await _esperar(0.8)
	forca = p.hud._borda.material.get_shader_parameter("forca")
	_checar(forca < 0.1, "borda some com vida cheia", forca)
	# subir de nível
	var nv0: int = est.nivel
	var pt0: int = est.pontos
	p.hud.ganhar(est.xp_proximo(), 0)
	await _esperar(0.4)
	await _foto("3_subiu_de_nivel")
	_checar(est.nivel == nv0 + 1 and est.pontos == pt0 + 1, "subiu de nível com ponto", est.nivel)
	# sem fôlego
	h.vigor = 5.0
	await get_tree().process_frame
	await get_tree().process_frame
	_checar(p.hud.controles._sem_folego, "botões avisam falta de fôlego", h.vigor)
	await _foto("4_sem_folego")
	printerr("TESTE ", "OK" if falhas.is_empty() else "FALHOU " + str(falhas))
	get_tree().quit()
