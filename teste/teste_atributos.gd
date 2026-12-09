extends Node
# Teste do SAVE NOVO e dos ATRIBUTOS do Dark Souls:
#   herói novo = Guerreiro do Dark Souls (nível 4, Vit 11, Sin 8, Fôl 12, For 13, Des 13, Res 11, Int 9, Fé 9)
#   vida 594, fôlego 95; subir de nível dá 1 ponto; gastar o ponto sobe o atributo e a vida
#   golpes para derrubar um Cavaleiro e golpes que o herói aguenta. Foto da aba Atributos (env SHOTS).
const SAVE := preload("res://aventura/save.gd")
var falhas: Array = []


func _checar(ok: bool, nome: String, valor) -> void:
	printerr("TESTE %-48s %s  (%s)" % [nome, "ok" if ok else "FALHOU", str(valor)])
	if not ok:
		falhas.append(nome)


func _ready() -> void:
	SAVE.apagar_tudo()
	var est = preload("res://aventura/estado.gd").new()
	est.carregar()
	_checar(not est.tem_save, "save zerado (sem herói)", est.tem_save)
	_checar(est.nivel == 4, "começa no nível 4", est.nivel)
	_checar(est.atrib("vit") == 11 and est.atrib("fol") == 12 and est.atrib("for") == 13 and est.atrib("des") == 13,
		"atributos do Guerreiro do Dark Souls", est.atributos)
	_checar(est.hp_max == 594, "vida 594 (Vitalidade 11)", est.hp_max)
	_checar(absf(est.folego_max - 94.8) < 0.5, "fôlego ~95 (Fôlego 12)", est.folego_max)
	printerr("TESTE ataque %.1f  defesa %.1f  mana %d  xp p/ nível 5: %d" % [est.forca, est.defesa, est.mp_max, est.xp_proximo()])
	_checar(est.xp_proximo() == 725 or est.xp_proximo() == 724, "XP do nível 5 = custo do Dark Souls (~724)", est.xp_proximo())

	var p = load("res://aventura/prototipo.tscn").instantiate()
	add_child(p)
	for i in 3:
		await RenderingServer.frame_post_draw
	var h = p.heroi
	p.hud.estado = est
	p.hud._painel_heroi()
	p.hud._quadro_missao()
	est.mudou.connect(p.hud._atualizar_textos)
	p.hud._atualizar_textos()
	h.ficha = est
	await get_tree().physics_frame
	await get_tree().physics_frame
	_checar(absf(h.VIGOR_MAX - est.folego_max) < 0.01, "fôlego do herói vem da ficha", h.VIGOR_MAX)

	# subir de nível -> 1 ponto -> gastar em Vitalidade
	p.hud.ganhar(est.xp_proximo(), 50)
	_checar(est.nivel == 5 and est.pontos == 1, "subiu para o 5 e ganhou 1 ponto", "%d / %d" % [est.nivel, est.pontos])
	p.hud.abrir_menu("atributos")
	for i in 4:
		await RenderingServer.frame_post_draw
	await _foto("atributos_com_ponto")
	var ok: bool = est.subir_atributo("vit")
	_checar(ok and est.atrib("vit") == 12 and est.hp_max == 616 and est.pontos == 0, "gastou o ponto: Vitalidade 12, vida 616", est.hp_max)
	p.hud._mostrar_aba()
	for i in 3:
		await RenderingServer.frame_post_draw
	await _foto("atributos_depois")
	_checar(not est.subir_atributo("for"), "sem ponto não sobe", est.pontos)
	# o save gravou
	var cf: ConfigFile = SAVE.ler(est.slot)
	_checar(cf != null and int(cf.get_value("heroi", "nivel", 0)) == 5 and (cf.get_value("heroi", "atributos", {}) as Dictionary).get("vit", 0) == 12,
		"save gravou nível e atributos", cf.get_value("heroi", "atributos", {}) if cf else "sem save")
	p.hud.fechar_menu() if p.hud.has_method("fechar_menu") else null

	# equilíbrio: golpes para derrubar o Cavaleiro (420 de vida) e golpes que o herói aguenta
	var e = get_tree().get_nodes_in_group("inimigos")[0]
	var por_golpe: float = est.forca
	var recebe: float = e.dano * 100.0 / (100.0 + est.defesa)
	printerr("TESTE golpe 1 do herói ~%.0f  -> Cavaleiro (%.0f de vida) cai em ~%.1f golpes" % [por_golpe, e.vida_max, e.vida_max / por_golpe])
	printerr("TESTE Cavaleiro tira ~%.0f por golpe -> herói (%d) aguenta ~%.1f golpes" % [recebe, est.hp_max, est.hp_max / recebe])
	# escudo: fôlego gasto ao bloquear um golpe comum
	var custo: float = recebe / est.hp_max * 100.0 * 1.6
	printerr("TESTE bloquear um golpe comum gasta ~%.0f de fôlego (de %.0f)" % [custo, est.folego_max])
	_checar(custo < est.folego_max * 0.5, "escudo aguenta mais de 2 golpes", custo)
	SAVE.apagar_tudo()
	printerr("TESTE ", "OK" if falhas.is_empty() else "FALHOU " + str(falhas))
	get_tree().quit()


func _foto(nome: String) -> void:
	var pasta := OS.get_environment("SHOTS")
	if pasta == "":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [pasta, nome])
