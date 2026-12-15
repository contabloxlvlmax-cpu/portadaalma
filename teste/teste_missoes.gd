extends SceneTree
# Joga as missões do quadro (javalis e aparo) sozinho na vila (a 1, o juramento, já é testada no teste_prologo).
# Aceita no quadro, conta abates/aparos pelo hud, teletransporta até lugares/cristais/moradores e passa as falas.
# A Mirtes fica na Guilda: aqui um "boneco" faz o papel dela perto do herói (a Guilda é testada à parte: FASE=guilda).
# godot --path . --rendering-driver opengl3 -s res://teste/teste_missoes.gd
const SAVE := preload("res://aventura/save.gd")
const ESTADO := preload("res://aventura/estado.gd")

var cena: Node
var f := 0
var t := 0.0
var espera := 0.0
var fotos := {}
var log: Array = []
var falhas: Array = []
var ultimo := ""
var mirtes_falsa: Node3D
var fase := ""


func _initialize() -> void:
	fase = OS.get_environment("FASE")
	SAVE.apagar_tudo()
	var e := ESTADO.new()
	e.carregar()
	e.missao = 1 if fase != "guilda" else 1
	e.marcos["acordou"] = true
	e.receber_kit()
	if fase == "guilda":
		e.falou_missao = true
		e.missao_estado = 1     # javalis já mortos: falta falar com a Mirtes
	e.salvar()
	change_scene_to_file("res://aventura/guilda.tscn" if fase == "guilda" else "res://aventura/arinar.tscn")


func _foto(nome: String) -> void:
	if fotos.has(nome):
		return
	fotos[nome] = true
	root.get_viewport().get_texture().get_image().save_jpg("/tmp/m_%s.jpg" % nome, 0.85)


func _process(d: float) -> bool:
	f += 1
	t += d
	cena = current_scene
	if cena == null or not ("missoes" in cena) or cena.missoes == null or not ("estado" in cena) or cena.estado == null:
		return t > 240.0 and _fim("cena não carregou")
	if fase == "guilda":
		return _fase_guilda(d)
	var hud = cena.hud
	var est = cena.estado
	var mis = cena.missoes
	var heroi: CharacterBody3D = cena.heroi
	if mirtes_falsa == null:
		mirtes_falsa = Node3D.new()
		cena.add_child(mirtes_falsa)
		cena.npcs["Anciã Mirtes"] = mirtes_falsa
	# falas: passa sozinho
	if hud.dialogo.ativo:
		espera -= d
		if espera <= 0.0:
			espera = 0.12
			var linha := ""
			if hud.dialogo.has_method("_avancar"):
				hud.dialogo._avancar()
		return false
	# treino com o Roderic (aparo): o robô "apara" contando direto pelo hud
	if mis.treino != null:
		espera -= d
		if espera <= 0.0:
			espera = 0.4
			hud.evento("aparo")
		return false
	if mis.ocupado or heroi.em_cena:
		return false
	espera -= d
	if espera > 0.0:
		return false
	var m: Dictionary = est.missao_atual()
	# 14/12: daqui em diante é o prólogo da lore, com cenas próprias (teste/teste_prologo_lore.tscn)
	if m.is_empty() or str(m.get("id", "")) == "lanternas":
		_foto("fim")
		return _fim("")
	var p: Dictionary = est.passo_atual()
	var chave := "%d.%d.%d" % [est.missao, est.missao_estado, est.missao_prog]
	if chave != ultimo:
		ultimo = chave
		log.append("missão %d (%s) passo %d %s: %s" % [est.missao + 1, m.get("id"), est.missao_estado, p.get("tipo", "quadro?"), est.texto_objetivo()])
		printerr("MISSOES ", log[-1])
	var tipo := str(p.get("tipo", ""))
	if est.precisa_quadro():
		if est.quem_da() == "quadro":
			est.aceitar_missao()
			hud._atualizar_textos()
			espera = 0.3
			return false
		# quem dá a missão está com a "?": vai até a pessoa e conversa
		if mis._marca == null or mis._marca.text != "?":
			if est.quem_da() != "Anciã Mirtes":
				falhas.append("sem ? em " + est.quem_da())
		p = {"tipo": "falar", "quem": est.quem_da()}
		tipo = "falar"
	match tipo:
		"caca":
			hud.abateu(str(p.get("alvo_tipo", "")))
			espera = 0.15
		"evento":
			hud.evento(str(p.get("evento", "")))
			espera = 0.15
		"ir":
			var lp = cena._lugar_pos(str(p.get("lugar", "")))
			if lp == null:
				return _fim("lugar sem posição: " + str(p.get("lugar")))
			heroi.global_position = lp + Vector3(0.5, 0.6, 0.5)
			espera = 0.4
		"coletar":
			if mis._cristais.is_empty():
				espera = 0.3
				if t > 200.0:
					return _fim("nenhum cristal apareceu")
				return false
			var c = mis._cristais[0]
			heroi.global_position = c[1].global_position + Vector3(0.6, 0.4, 0.0)
			if not fotos.has("cristais"):
				heroi.global_position = c[1].global_position + Vector3(2.5, 0.5, 2.5)
				cena.camera.yaw = 0.8
				espera = 1.2
				_foto_depois("cristais", 0.8)
				return false
			mis._pegar(c)          # o botão "Pegar"
			espera = 0.5
		"falar":
			var quem := str(p.get("quem", ""))
			var no: Node3D = cena.npcs.get(quem)
			if no == null:
				return _fim("morador não existe na vila: " + quem)
			if quem == "Anciã Mirtes":
				mirtes_falsa.global_position = heroi.global_position + Vector3(0, 0, 1.2)
			else:
				var fr := Vector3(sin(no.rotation.y), 0, cos(no.rotation.y))
				heroi.global_position = no.global_position + fr * 1.6 + Vector3(0, 0.4, 0)
				if quem == "Vó Zefa" and not fotos.has("marca"):
					espera = 1.0
					_foto_depois("marca", 0.6)
					return false
			cena.missoes.conversar_com(quem)
			if quem == "Vó Zefa" and est.missao_atual().get("id") == "lua_azul":
				_foto_depois("zefa", 1.6)
			espera = 0.3
		_:
			return _fim("passo desconhecido: " + tipo)
	return t > 900.0 and _fim("tempo esgotado")


func _foto_depois(nome: String, seg: float) -> void:
	create_timer(seg).timeout.connect(func(): _foto(nome))


func _fase_guilda(d: float) -> bool:
	var hud = cena.hud
	var est = cena.estado
	if hud.dialogo.ativo:
		espera -= d
		if espera <= 0.0:
			espera = 0.12
			hud.dialogo._avancar()
		return false
	if f == 60:
		cena._falar_mirtes()
	if f > 60 and not cena._em_conversa and not hud.dialogo.ativo:
		var marca: String = cena.missoes._marca.text if cena.missoes._marca else "-"
		var ok: bool = est.missao == 2 and str(est.missao_atual().get("id")) == "aparo" and est.precisa_quadro() and marca == "?"
		printerr("MISSOES guilda: próxima espera ser aceita: ", est.precisa_quadro(), " | marca na Mirtes: ", marca)
		printerr("MISSOES guilda: Mirtes entregou os javalis -> missão ", est.missao + 1, " ", est.missao_atual().get("nome"), " | objetivo: ", est.texto_objetivo())
		printerr("TESTE MISSOES GUILDA " + ("OK" if ok else "FALHOU"))
		return true
	return t > 200.0


func _fim(erro: String) -> bool:
	var est = cena.estado if cena and "estado" in cena else null
	if est:
		var eq: Dictionary = est.equip
		printerr("MISSOES equipamento: ", ", ".join(PackedStringArray([str(eq.get("w", {}).get("n", "-")), str(eq.get("h", {}).get("n", "-")), str(eq.get("a", {}).get("n", "-")), str(eq.get("r", {}).get("n", "-"))])), " | nível ", est.nivel, " | ouro ", est.ouro, " | poções ", est.pocoes)
	if not falhas.is_empty():
		printerr("MISSOES problemas: ", falhas)
	if erro == "" and est and (est.missao == est.missoes.size() or str(est.missao_atual().get("id", "")) == "lanternas") and falhas.is_empty():
		printerr("TESTE MISSOES OK (" + str(est.missoes.size()) + " missões, nenhum passo travou)")
	else:
		printerr("TESTE MISSOES FALHOU: ", erro, " missão ", est.missao if est else -1)
	return true
