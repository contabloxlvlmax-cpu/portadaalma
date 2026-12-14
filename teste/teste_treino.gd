extends Node
# Teste (13/12/2026): TREINO DE APARO com o Roderic ali mesmo + POÇÃO com animação + FUGA DAS GALINHAS + mochila.
# Fotos com env SHOTS.
const SAVE := preload("res://aventura/save.gd")
const ESTADO := preload("res://aventura/estado.gd")
var falhas: Array = []
var pasta := ""
var cena: Node
var robo_aparar := false
var _apertou_golpe := -1


func _checar(ok: bool, nome: String, valor) -> void:
	printerr("TESTE %-52s %s  (%s)" % [nome, "ok" if ok else "FALHOU", str(valor)])
	if not ok:
		falhas.append(nome)


func _ready() -> void:
	pasta = OS.get_environment("SHOTS")
	SAVE.apagar_tudo()
	var e := ESTADO.new()
	e.carregar()
	e.marcos["acordou"] = true
	e.marcos["viu_arinar"] = true
	e.receber_kit()
	for i in e.missoes.size():
		if str(e.missoes[i]["id"]) == "aparo":
			e.missao = i
	e.falou_missao = true
	e.missao_estado = 0
	e.ouro = 70
	e.salvar()
	cena = load("res://aventura/arinar.tscn").instantiate()
	add_child(cena)
	await _esperar_ate(func(): return cena.hud != null and cena.missoes != null and cena.hud.cortina.color.a < 0.05, 60.0)
	await _esperar(1.0)
	var hud = cena.hud
	var h = cena.heroi
	var m = cena.missoes
	var rod: Node3D = cena.npcs["Guarda Roderic"]
	hud.teclado.botoes_tela = true          # mostra os botões de toque (como no celular) nas fotos
	h.global_position = rod.global_position + Vector3(0, 0.3, 2.0)
	await _esperar(0.5)
	_checar(m.quer_falar("Guarda Roderic"), "Roderic tem o '!' (falar)", m.quer_falar("Guarda Roderic"))
	m.conversar_com("Guarda Roderic")
	await _esperar_ate(func(): return hud.dialogo.ativo, 5.0)
	await _passar_dialogo(hud)
	await _esperar_ate(func(): return m.treino != null, 5.0)
	_checar(m.treino != null, "treino começa ali mesmo, logo depois da fala", m.treino)
	_checar(hud.controles.so_estes == ["aparar"], "só o botão de aparar na tela", hud.controles.so_estes)
	_checar(not hud.controles.joystick_livre(), "joystick some no treino", hud.controles.joystick_livre())
	await _esperar(3.2)
	await _foto("01_treino_comeco")
	# 1º golpe: o robô NÃO apara (tem que levar o golpe e ouvir "Tarde")
	var vida0: float = h.vida_atual()
	await _esperar_ate(func(): return m.treino._fase == "preparo", 8.0)
	await _esperar(0.35)
	await _foto("02_roderic_preparando")
	await _esperar_ate(func(): return m.treino._bateu, 6.0)
	await _esperar(0.1)
	_checar(h.vida_atual() < vida0, "sem aparar: leva o golpe", "%d -> %d" % [vida0, h.vida_atual()])
	_checar("Tarde" in m.treino._fala.text, "Roderic diz que foi tarde", m.treino._fala.text)
	# agora o robô apara no tempo certo
	robo_aparar = true
	Engine.time_scale = 0.3        # na máquina de teste o jogo roda a poucos quadros: câmera lenta para o robô acertar o tempo
	await _esperar_ate(func(): return m.treino == null or m.treino._acabou, 40.0)
	await _foto("03_treino_fim")
	await _esperar_ate(func(): return hud.dialogo.ativo, 6.0)
	await _passar_dialogo(hud)
	robo_aparar = false
	Engine.time_scale = 1.0
	await _esperar(1.5)
	_checar(hud.controles.so_estes.is_empty(), "botões voltam depois do treino", hud.controles.so_estes)
	_checar(str(cena.estado.missao_atual().get("id", "")) == "galinhas", "próxima missão: Fuga das Galinhas", cena.estado.missao_atual().get("id", ""))
	_checar(cena.estado.equip.get("h") != null, "ganhou o elmo do Roderic", cena.estado.equip.get("h"))
	# ---------------- POÇÃO com animação
	var est = cena.estado
	await _esperar(4.0)
	est.hp = est.hp_max * 0.4
	var p0: int = int(est.pocoes[0])
	await _esperar(0.3)
	hud.controles._apertar("pocao")
	await _esperar(0.3)
	_checar(h.estado == "bebendo", "botão de poção: o herói bebe", h.estado)
	cena.camera.yaw = h.rumo + PI + 0.9
	await _foto("04_bebendo_pocao")
	await _esperar(1.0)
	_checar(int(est.pocoes[0]) == p0 - 1 and est.hp > est.hp_max * 0.6, "gole cura e gasta 1 poção", "%d -> %d, vida %d/%d" % [p0, est.pocoes[0], est.hp, est.hp_max])
	_checar(hud.controles.pocoes == int(est.pocoes[0]), "número no botão de poção", hud.controles.pocoes)
	# ---------------- loja do Doutor Cardo
	var ouro0: int = est.ouro
	_checar(est.comprar_pocao() and est.ouro == ouro0 - est.PRECO_POCAO, "comprar poção no Doutor Cardo", "%d -> %d" % [ouro0, est.ouro])
	# ---------------- galinhas
	var carlota: Node3D = cena.npcs["Dona Carlota"]
	h.global_position = carlota.global_position + Vector3(0, 0.3, 1.8)
	await _esperar(0.5)
	_checar(m.quer_falar("Dona Carlota"), "Dona Carlota tem o '?'", m.quer_falar("Dona Carlota"))
	m.conversar_com("Dona Carlota")
	await _esperar_ate(func(): return hud.dialogo.ativo, 5.0)
	await _passar_dialogo(hud)
	await _esperar(1.5)
	_checar(m._cristais.size() == 5, "5 galinhas soltas pela vila", m._cristais.size())
	if m._cristais.size() > 0:
		var g: Node3D = m._cristais[0][1]
		var casa: Vector3 = g.get_meta("casa")
		h.global_position = casa + Vector3(3.0, 0.4, 0.0)
		await _esperar(0.6)
		await _foto("05_galinha")
		# chega correndo: ela foge
		var antes := g.global_position
		h.velocity = Vector3(-6, 0, 0)
		h.entrada = Vector2(-1, 0)
		await _esperar(0.5)
		h.entrada = Vector2.ZERO
		_checar(g.global_position.distance_to(antes) > 0.5, "galinha foge de quem chega correndo", snappedf(g.global_position.distance_to(antes), 0.01))
	# pega todas (como o botão "Pegar galinha")
	var voltas := 0
	while m._cristais.size() > 0 and voltas < 60:
		voltas += 1
		if hud.dialogo.ativo:
			await _passar_dialogo(hud)        # o Thalion comenta quando vê a primeira galinha
		var c: Array = m._cristais[0]
		h.global_position = (c[1] as Node3D).global_position + Vector3(0.8, 0.3, 0)
		await _esperar(0.3)
		m._pegar(c)
		await _esperar(0.3)
	await _esperar(1.0)
	h.global_position = carlota.global_position + Vector3(0, 0.3, 1.8)
	await _esperar(0.5)
	m.conversar_com("Dona Carlota")
	await _esperar_ate(func(): return hud.dialogo.ativo, 5.0)
	await _passar_dialogo(hud)
	await _esperar(2.0)
	_checar(est.quantos("ovos") == 3, "ganhou 3 ovos cozidos na mochila", est.quantos("ovos"))
	_checar(str(est.missao_atual().get("id", "")) == "luz_roxa", "depois vem a Luz Roxa", est.missao_atual().get("id", ""))
	est.hp = est.hp_max * 0.5
	var i_ovos := -1
	for i in est.mochila.size():
		if str(est.mochila[i].get("id", "")) == "ovos":
			i_ovos = i
	var curou: float = est.usar_item(i_ovos)
	_checar(curou > 0.0 and est.quantos("ovos") == 2, "comer ovo cura e gasta 1", "%d, sobrou %d" % [curou, est.quantos("ovos")])
	var antes_mochila: int = est.mochila.size()
	var caiu: Array = []
	for k in 30:
		caiu += est.espolio("javali")
	_checar(est.quantos("couro") > 0 and est.quantos("carne") > 0, "javali deixa cair couro e carne", "couro %d, carne %d" % [est.quantos("couro"), est.quantos("carne")])
	hud.abrir_menu("mochila")
	hud.sel_mochila = 0
	hud._mostrar_aba()
	await _esperar(0.5)
	await _foto("06_mochila")
	hud.fechar_menu()
	SAVE.apagar_tudo()
	printerr("TESTE ", "OK" if falhas.is_empty() else "FALHOU " + str(falhas))
	get_tree().quit()


func _process(_d: float) -> void:
	if not robo_aparar or cena == null or cena.missoes == null or cena.missoes.treino == null:
		return
	var t = cena.missoes.treino
	if not t._fase in ["preparo", "golpe"] or t._ap == null:
		return
	# tempo (de jogo) que falta para a espada chegar: aperta entre 0,07 e 0,22 s antes (a janela é 0,05-0,27 s)
	var L: float = t._ap.current_animation_length
	var p: float = t._ap.current_animation_position
	var g: Dictionary = t._golpe
	var falta: float
	if t._fase == "preparo":
		falta = (float(g["prep"]) * L - p) / float(g["v_prep"]) + (float(g["acerta"]) - float(g["prep"])) * L / float(g["v"])
	else:
		falta = (float(g["acerta"]) * L - p) / float(g["v"])
	if _apertou_golpe != t._n_golpes and falta > 0.07 and falta < 0.22:
		_apertou_golpe = t._n_golpes
		cena.heroi.aparar()


func _passar_dialogo(hud, escolha := 0) -> void:
	var d = hud.dialogo
	var n := 0
	while d.ativo and n < 200:
		n += 1
		if d._esperando_opcao:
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
