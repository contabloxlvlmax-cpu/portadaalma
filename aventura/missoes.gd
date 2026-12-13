extends Node
# Soulgate Aventura — motor das missões (13/12/2026). Vai em cada cena (vila, guilda, salão).
# Lê o passo atual da missão (estado.passo_atual) e cuida de:
#   falar   -> botão "Falar com X" perto do morador certo; mostra as falas e avança
#   ir      -> ao chegar perto do lugar, mostra as falas e avança
#   coletar -> espalha os fragmentos brilhando; encostou, pegou
#   caca / evento -> contados pelo hud (abateu / evento); aqui só a "dica" de quem deu a missão
# A cena entrega: npcs (nome -> Node3D), pos_lugar (Callable nome -> Vector3 ou null), altura (Callable x, z -> y).

var hud: CanvasLayer
var estado: RefCounted
var heroi: CharacterBody3D
var camera: Node3D
var npcs: Dictionary = {}
var pos_lugar: Callable
var altura: Callable

var ocupado := false
var _marca: Label3D             # "!" em cima de quem você tem que procurar
var _marca_de: Node3D
var _cristais: Array = []       # [indice, Node3D]
var _passo_cristais := ""
var _pegar_de: Array = []      # cristal com o botão "Pegar" na tela
var _t := 0.0


func _process(delta: float) -> void:
	_t += delta
	if estado == null or hud == null or heroi == null:
		return
	_atualizar_marca()
	_atualizar_cristais(delta)
	if ocupado or (hud.dialogo and hud.dialogo.ativo) or heroi.em_cena:
		return
	var p: Dictionary = estado.passo_atual() if not estado.precisa_quadro() else {}
	var tipo := str(p.get("tipo", ""))
	var h := heroi.global_position
	if tipo == "ir" and pos_lugar.is_valid():
		var alvo = pos_lugar.call(str(p.get("lugar", "")))
		if alvo != null and Vector2(h.x, h.z).distance_to(Vector2(alvo.x, alvo.z)) < float(p.get("raio", 5.0)):
			_chegou(p)
			return
	if tipo == "coletar":
		var perto: Array = []
		for c in _cristais:
			var no: Node3D = c[1]
			if is_instance_valid(no) and no.visible and h.distance_to(no.global_position) < 2.0:
				perto = c
				break
		if not perto.is_empty() and _pegar_de != perto:
			_pegar_de = perto
			hud.mostrar_interacao("Pegar", func(): _pegar(perto))
		elif perto.is_empty() and not _pegar_de.is_empty():
			_pegar_de = []
			hud.esconder_interacao()
	elif not _pegar_de.is_empty():
		_pegar_de = []
		hud.esconder_interacao()


# ---------------------------------------------------------------- conversa com um morador. Devolve true se era da missão
func conversar_com(nome: String) -> bool:
	if ocupado or estado == null:
		return false
	# quem dá a próxima missão (está com a "?" amarela): conta o pedido e a missão começa
	if estado.precisa_quadro() and estado.quem_da() == nome:
		var m: Dictionary = estado.missao_atual()
		ocupado = true
		_encarar(npcs.get(nome))
		hud.cena_iniciar()
		await hud.dialogo.falar(m.get("inicio", []))
		estado.aceitar_missao()
		hud._atualizar_textos()
		if hud.has_method("_tocar_som_ui"):
			hud._tocar_som_ui("missao", -4.0)
		hud.faixa_grande("Nova missão: " + str(m.get("nome", "")), estado.texto_objetivo(), "missao")
		hud.cena_terminar()
		ocupado = false
		return true
	var p: Dictionary = estado.passo_atual() if not estado.precisa_quadro() else {}
	var tipo := str(p.get("tipo", ""))
	if tipo == "falar" and str(p.get("quem", "")) == nome and not p.has("script"):
		ocupado = true
		_encarar(npcs.get(nome))
		hud.cena_iniciar()
		await hud.dialogo.falar(p.get("fala", []))
		if p.has("ganha"):
			hud.receber_itens("Você recebeu", [str(p["ganha"])])
			await get_tree().create_timer(1.0).timeout
		await _avancar()
		hud.cena_terminar()
		ocupado = false
		return true
	# quem deu a missão repete a dica enquanto ela não acaba
	var dica: Array = p.get("dica", [])
	if tipo in ["caca", "evento", "coletar"] and not dica.is_empty() and str(dica[0].get("q", "")) == nome:
		ocupado = true
		_encarar(npcs.get(nome))
		await hud.conversa(dica)
		ocupado = false
		return true
	return false


# é com esse morador que a missão quer que você fale?
func quer_falar(nome: String) -> bool:
	if estado == null:
		return false
	if estado.precisa_quadro():
		return estado.quem_da() == nome
	var p: Dictionary = estado.passo_atual()
	if str(p.get("tipo", "")) == "falar" and str(p.get("quem", "")) == nome:
		return true
	var dica: Array = p.get("dica", [])
	return not dica.is_empty() and str(dica[0].get("q", "")) == nome


func _chegou(p: Dictionary) -> void:
	ocupado = true
	if hud.has_method("esconder_interacao"):
		hud.esconder_interacao()
	if camera and "guia" in get_parent() and get_parent().guia and get_parent().guia.ativo:
		get_parent().guia.parar()
	hud.cena_iniciar()
	await get_tree().create_timer(0.4).timeout
	await hud.dialogo.falar(p.get("fala", []))
	if p.has("ganha"):
		hud.receber_itens("Você recebeu", [str(p["ganha"])])
		await get_tree().create_timer(1.0).timeout
	await _avancar()
	hud.cena_terminar()
	ocupado = false


# próximo passo; se a missão acabou, entrega a recompensa e começa a próxima
func _avancar() -> void:
	var fim: bool = estado.avancar_passo()
	hud._atualizar_textos()
	if fim:
		await concluir()
	else:
		hud.faixa_grande("Novo objetivo", estado.texto_objetivo(), "missao")
		var p: Dictionary = estado.passo_atual()
		if str(p.get("tipo", "")) == "coletar" and p.has("fala_inicio"):
			pass   # as falas aparecem quando ele chega perto dos fragmentos


func concluir() -> void:
	var m: Dictionary = estado.missao_atual()
	var itens: Array = []
	for it in m.get("itens", []):
		itens.append(str(it.get("n", "")))
	if int(m.get("pocoes", 0)) > 0:
		itens.append("%d Poções de Vida" % int(m["pocoes"]))
	estado.concluir_missao()
	hud.ganhar(int(m.get("xp", 0)), int(m.get("ouro", 0)))
	if not itens.is_empty():
		hud.receber_itens("Recompensa", itens)
		await get_tree().create_timer(1.4).timeout
	hud._atualizar_textos()
	if bool(m.get("fim", false)):
		await get_tree().create_timer(1.0).timeout
		hud.cartao_titulo("Fim do Capítulo 1", "O Portão das Almas espera por Thalion...", 5.0)
		return
	# a próxima missão NÃO começa sozinha: quem dá fica com a "?" amarela
	hud.faixa_grande("Missão cumprida: " + str(m.get("nome", "")), estado.texto_objetivo(), "missao")


# ---------------------------------------------------------------- olhar um para o outro (câmera atrás do ombro do Thalion)
func _encarar(npc) -> void:
	if npc == null or not is_instance_valid(npc):
		return
	var d: Vector3 = (npc as Node3D).global_position - heroi.global_position
	heroi.rumo = atan2(d.x, d.z)
	(npc as Node3D).rotation.y = atan2(-d.x, -d.z)
	if camera:
		camera.yaw = heroi.rumo + PI + 0.45
		camera.pitch = -0.2


# ---------------------------------------------------------------- "!" dourado em cima de quem procurar
func _atualizar_marca() -> void:
	var alvo: Node3D = null
	var sinal := "!"
	if estado.precisa_quadro():
		alvo = npcs.get(estado.quem_da())
		sinal = "?"
	else:
		var p: Dictionary = estado.passo_atual()
		if str(p.get("tipo", "")) == "falar" and not p.has("script"):
			alvo = npcs.get(str(p.get("quem", "")))
	if alvo != _marca_de or (_marca and _marca.text != sinal):
		if _marca and is_instance_valid(_marca):
			_marca.queue_free()
		_marca = null
		_marca_de = alvo
		if alvo:
			_marca = Label3D.new()
			_marca.text = sinal
			_marca.font_size = 130
			_marca.outline_size = 24
			_marca.modulate = Color(1.0, 0.85, 0.2)
			_marca.outline_modulate = Color(0.3, 0.15, 0.0)
			_marca.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			_marca.no_depth_test = false
			_marca.pixel_size = 0.005
			_marca.position = Vector3(0, 2.75, 0)
			alvo.add_child(_marca)
	if _marca:
		_marca.position.y = 2.75 + sin(_t * 3.0) * 0.08


# ---------------------------------------------------------------- fragmentos de cristal (passo "coletar")
func _atualizar_cristais(delta: float) -> void:
	var p: Dictionary = estado.passo_atual() if not estado.precisa_quadro() else {}
	var chave := ""
	if str(p.get("tipo", "")) == "coletar" and altura.is_valid():
		chave = str(estado.missao_atual().get("id", "")) + str(estado.missao_estado)
	if chave != _passo_cristais:
		_passo_cristais = chave
		_desde_cristais = _t
		for c in _cristais:
			if is_instance_valid(c[1]):
				c[1].queue_free()
		_cristais.clear()
		if chave != "":
			var pegos: Array = estado.coletados()
			var pts: Array = p.get("pontos", [])
			for i in pts.size():
				if i in pegos:
					continue
				var x := float(pts[i][0])
				var z := float(pts[i][1])
				var no := _cristal()
				add_child(no)
				no.global_position = Vector3(x, float(altura.call(x, z)) + 0.05, z)
				_cristais.append([i, no])
			_falou_inicio = false
	for c in _cristais:
		var no: Node3D = c[1]
		if is_instance_valid(no) and no.visible:
			var mt: StandardMaterial3D = no.get_child(0).get_meta("mat")
			mt.emission_energy_multiplier = 0.7 + 0.6 * (0.5 + 0.5 * sin(_t * 2.2 + float(c[0])))
	# a primeira vez que chega perto dos fragmentos, o Thalion comenta
	if chave != "" and not _falou_inicio and not ocupado and p.has("fala_inicio") and heroi and not heroi.em_cena \
			and _t - _desde_cristais > 4.0:
		for c in _cristais:
			if is_instance_valid(c[1]) and heroi.global_position.distance_to(c[1].global_position) < 14.0:
				_falou_inicio = true
				ocupado = true
				await hud.conversa(p["fala_inicio"])
				ocupado = false
				break

var _falou_inicio := false
var _desde_cristais := 0.0


func _cristal() -> Node3D:
	var raiz := Node3D.new()
	var pivo := Node3D.new()      # filho 0: pulsa (o _atualizar_cristais mexe nele)
	raiz.add_child(pivo)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.32, 0.12, 0.62)
	mat.emission_enabled = true
	mat.emission = Color(0.5, 0.22, 0.95)
	mat.emission_energy_multiplier = 1.0
	mat.roughness = 0.15
	mat.metallic_specular = 0.9
	mat.rim_enabled = true
	mat.rim = 0.6
	pivo.set_meta("mat", mat)
	# pontas de cristal de 6 lados, inclinadas para fora, de tamanhos diferentes
	var pontas := [[0.0, 0.0, 0.5, 0.07, 0.0, 0.0], [0.09, 0.03, 0.34, 0.05, 0.35, 0.4], [-0.08, 0.05, 0.3, 0.05, -0.4, 0.3],
		[0.02, -0.09, 0.26, 0.045, 0.1, -0.45], [-0.05, -0.06, 0.18, 0.035, -0.3, -0.5]]
	for pt in pontas:
		var corpo := CylinderMesh.new()
		corpo.radial_segments = 6
		corpo.rings = 1
		corpo.height = float(pt[2]) * 0.72
		corpo.top_radius = float(pt[3])
		corpo.bottom_radius = float(pt[3]) * 0.85
		var ponta := CylinderMesh.new()
		ponta.radial_segments = 6
		ponta.rings = 1
		ponta.height = float(pt[2]) * 0.28
		ponta.top_radius = 0.0
		ponta.bottom_radius = float(pt[3])
		var no := Node3D.new()
		no.position = Vector3(float(pt[0]), -0.04, float(pt[1]))
		no.rotation = Vector3(float(pt[5]), 0.0, float(pt[4]))
		pivo.add_child(no)
		for parte in [[corpo, corpo.height * 0.5], [ponta, corpo.height + ponta.height * 0.5]]:
			var mi := MeshInstance3D.new()
			mi.mesh = parte[0]
			mi.material_override = mat
			mi.position.y = float(parte[1])
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			no.add_child(mi)
	# brilho redondo e suave no chão
	var chao := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.6, 1.6)
	q.orientation = PlaneMesh.FACE_Y
	chao.mesh = q
	var mc := StandardMaterial3D.new()
	mc.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mc.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mc.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	var gr := Gradient.new()
	gr.set_color(0, Color(0.45, 0.15, 0.85, 0.35))
	gr.set_color(1, Color(0.45, 0.15, 0.85, 0.0))
	g.gradient = gr
	mc.albedo_texture = g
	chao.material_override = mc
	chao.position.y = 0.03
	chao.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	raiz.add_child(chao)
	var luz := OmniLight3D.new()
	luz.light_color = Color(0.55, 0.25, 1.0)
	luz.light_energy = 0.8
	luz.omni_range = 3.0
	luz.position = Vector3(0, 0.45, 0)
	raiz.add_child(luz)
	return raiz


func _pegar(c: Array) -> void:
	if ocupado or not is_instance_valid(c[1]):
		return
	_pegar_de = []
	hud.esconder_interacao()
	heroi.rumo = atan2((c[1] as Node3D).global_position.x - heroi.global_position.x, (c[1] as Node3D).global_position.z - heroi.global_position.z)
	var no: Node3D = c[1]
	var pos := no.global_position
	no.visible = false
	no.queue_free()
	_cristais.erase(c)
	Efeitos.faiscas(pos + Vector3.UP * 0.4, Color(0.75, 0.45, 1.0), 24, 1.0)
	if hud.has_method("_tocar_som_ui"):
		hud._tocar_som_ui("item", -3.0)
	var antes: int = estado.missao_estado
	var txt: String = estado.coletou(int(c[0]))
	hud._atualizar_textos()
	if estado.missao_estado != antes:
		hud.faixa_grande("Objetivo cumprido!", estado.texto_objetivo(), "missao")
	elif txt != "":
		hud.mostrar_aviso(txt)
