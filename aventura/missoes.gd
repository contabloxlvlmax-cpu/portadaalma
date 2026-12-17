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
		if not perto.is_empty() and (_pegar_de != perto or hud._texto_inter == ""):
			_pegar_de = perto
			hud.mostrar_interacao(str(p.get("acao", "Pegar")), func(): _pegar(perto))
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
		hud.faixa_grande(tr("Nova missão: ") + tr(str(m.get("nome", ""))), estado.texto_objetivo(), "missao")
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
		if p.has("preparar") or p.has("banco"):
			estado.missao_prog |= estado.BANCO if p.has("banco") else estado.AJUDANDO
			estado.salvar()
			estado.mudou.emit()
			hud._atualizar_textos()
		else:
			await _avancar()
		hud.cena_terminar()
		ocupado = false
		return true
	# treino com um morador (ex.: aparo com o Roderic): falar com ele começa (ou recomeça) o treino
	if tipo == "evento" and str(p.get("treino", "")) == nome:
		await treinar(p)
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
	if str(p.get("treino", "")) == nome:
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
	if p.has("encarar"):
		_encarar(npcs.get(str(p["encarar"])))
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
		var p: Dictionary = estado.passo_atual()
		if p.has("treino") and npcs.has(str(p["treino"])):
			# o treino começa ali mesmo, logo depois da explicação (sem ir para longe)
			hud.cena_terminar()
			ocupado = false
			treinar.call_deferred(p)
			return
		if p.get("evento", "") != "sino":
			hud.faixa_grande("Novo objetivo", estado.texto_objetivo(), "missao")
		if str(p.get("tipo", "")) == "coletar" and p.has("fala_inicio"):
			pass   # as falas aparecem quando ele chega perto dos fragmentos


# o último passo da missão foi contado (caça/evento): entrega a recompensa e passa para a próxima
func checar_fim() -> void:
	if estado and not estado.missao_atual().is_empty() and estado.passo_atual().is_empty() and not estado.precisa_quadro():
		await concluir()


func concluir() -> void:
	var m: Dictionary = estado.missao_atual()
	var itens: Array = []
	for it in m.get("itens", []):
		itens.append(str(it.get("n", "")))
	if int(m.get("pocoes", 0)) > 0:
		itens.append(tr("%d Poções de Vida") % int(m["pocoes"]))
	estado.concluir_missao()
	hud.ganhar(int(m.get("xp", 0)), int(m.get("ouro", 0)))
	if not itens.is_empty():
		hud.receber_itens("Recompensa", itens)
		await get_tree().create_timer(1.4).timeout
	hud._atualizar_textos()
	if bool(m.get("fim", false)):
		await get_tree().create_timer(1.0).timeout
		await hud.cartao_titulo(str(m.get("fim_titulo", "Fim do Capítulo 1")), str(m.get("fim_sub", "O Portão das Almas espera por Thalion...")), 6.0)
		if m.has("fim_depois"):
			await hud.cartao_titulo(str(m["fim_depois"]), "", 3.0)
		hud.tela_preta(false, 1.5)
		return
	# 14/12: missão que termina levando para outra cena (a Noite em Chamas leva para a cripta da Guilda)
	if m.has("depois"):
		hud.faixa_grande(tr("Missão cumprida: ") + tr(str(m.get("nome", ""))), "", "missao")
		await get_tree().create_timer(2.2).timeout
		hud.ir_para(str(m["depois"]))
		return
	# a próxima missão NÃO começa sozinha: quem dá fica com a "?" amarela
	hud.faixa_grande(tr("Missão cumprida: ") + tr(str(m.get("nome", ""))), estado.texto_objetivo(), "missao")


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
		elif p.has("treino") and not ocupado:
			alvo = npcs.get(str(p["treino"]))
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
				var visual := str(p.get("visual", "cristal"))
				var no: Node3D = _galinha() if visual == "galinha" else (_erva() if visual == "erva" else _cristal())
				no.set_meta("visual", visual)
				add_child(no)
				no.global_position = Vector3(x, float(altura.call(x, z)) + 0.05, z)
				no.set_meta("casa", no.global_position)
				_cristais.append([i, no])
			_falou_inicio = false
	for c in _cristais:
		var no: Node3D = c[1]
		if is_instance_valid(no) and no.visible:
			var mt: StandardMaterial3D = no.get_child(0).get_meta("mat")
			mt.emission_energy_multiplier = 0.7 + 0.6 * (0.5 + 0.5 * sin(_t * 2.2 + float(c[0])))
			if str(no.get_meta("visual", "")) == "galinha":
				_mexer_galinha(no, float(c[0]), delta)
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


# ---------------------------------------------------------------- galinha da Dona Carlota (foge se você chegar correndo)
func _galinha() -> Node3D:
	var raiz := Node3D.new()
	var pivo := Node3D.new()
	raiz.add_child(pivo)
	var branca := StandardMaterial3D.new()
	branca.albedo_color = Color(0.97, 0.95, 0.9)
	branca.roughness = 0.9
	pivo.set_meta("mat", branca)
	var vermelha := StandardMaterial3D.new()
	vermelha.albedo_color = Color(0.9, 0.15, 0.12)
	var laranja := StandardMaterial3D.new()
	laranja.albedo_color = Color(1.0, 0.62, 0.15)
	var corpo := MeshInstance3D.new()
	var esf := SphereMesh.new()
	esf.radius = 0.2
	esf.height = 0.34
	corpo.mesh = esf
	corpo.material_override = branca
	corpo.position = Vector3(0, 0.26, 0)
	corpo.scale = Vector3(0.9, 1.0, 1.15)
	pivo.add_child(corpo)
	var cabeca := MeshInstance3D.new()
	var ec := SphereMesh.new()
	ec.radius = 0.1
	ec.height = 0.2
	cabeca.mesh = ec
	cabeca.material_override = branca
	cabeca.position = Vector3(0, 0.46, 0.15)
	pivo.add_child(cabeca)
	var crista := MeshInstance3D.new()
	var bc := BoxMesh.new()
	bc.size = Vector3(0.03, 0.08, 0.1)
	crista.mesh = bc
	crista.material_override = vermelha
	crista.position = Vector3(0, 0.56, 0.15)
	pivo.add_child(crista)
	var bico := MeshInstance3D.new()
	var cb := CylinderMesh.new()
	cb.top_radius = 0.0
	cb.bottom_radius = 0.035
	cb.height = 0.08
	bico.mesh = cb
	bico.material_override = laranja
	bico.rotation.x = PI * 0.5
	bico.position = Vector3(0, 0.45, 0.27)
	pivo.add_child(bico)
	var rabo := MeshInstance3D.new()
	var br := BoxMesh.new()
	br.size = Vector3(0.05, 0.18, 0.12)
	rabo.mesh = br
	rabo.material_override = branca
	rabo.position = Vector3(0, 0.38, -0.2)
	rabo.rotation.x = -0.5
	pivo.add_child(rabo)
	for lado in [-1.0, 1.0]:
		var perna := MeshInstance3D.new()
		var cp := CylinderMesh.new()
		cp.top_radius = 0.012
		cp.bottom_radius = 0.012
		cp.height = 0.14
		perna.mesh = cp
		perna.material_override = laranja
		perna.position = Vector3(0.06 * lado, 0.07, 0.0)
		pivo.add_child(perna)
		var asa := MeshInstance3D.new()
		var ba := BoxMesh.new()
		ba.size = Vector3(0.03, 0.14, 0.22)
		asa.mesh = ba
		asa.material_override = branca
		asa.position = Vector3(0.18 * lado, 0.28, -0.02)
		asa.name = "asa_e" if lado < 0.0 else "asa_d"
		pivo.add_child(asa)
	return raiz


func _mexer_galinha(no: Node3D, semente: float, delta: float) -> void:
	var pivo := no.get_child(0) as Node3D
	var casa: Vector3 = no.get_meta("casa")
	var h := heroi.global_position
	var para := no.global_position - h
	para.y = 0.0
	var d := para.length()
	var correndo := Vector2(heroi.velocity.x, heroi.velocity.z).length() > 3.2
	var vel := 0.0
	var dir := Vector3.ZERO
	if d < 6.5 and correndo:
		# chegou correndo: ela dispara e bate as asas
		dir = para.normalized()
		vel = 4.6
	elif d < 3.0:
		# chegando de mansinho: ela só dá uns passinhos desconfiados
		dir = para.normalized()
		vel = 0.7
	else:
		# passeia ciscando em volta de casa
		var alvo := casa + Vector3(sin(_t * 0.4 + semente * 2.0), 0.0, cos(_t * 0.33 + semente)) * 1.5
		var pa := alvo - no.global_position
		pa.y = 0.0
		if pa.length() > 0.2:
			dir = pa.normalized()
			vel = 0.5
	var novo := no.global_position + dir * vel * delta
	# não sai de perto de casa (assim dá para encurralar)
	var de_casa := novo - casa
	de_casa.y = 0.0
	if de_casa.length() > 4.0:
		novo = casa + de_casa.limit_length(4.0)
	if altura.is_valid():
		novo.y = float(altura.call(novo.x, novo.z)) + 0.05
	no.global_position = novo
	if vel > 0.1:
		no.rotation.y = lerp_angle(no.rotation.y, atan2(dir.x, dir.z), clampf(delta * 10.0, 0.0, 1.0))
	# pulinhos e asas
	var bater := 1.0 if vel > 2.0 else 0.0
	pivo.position.y = absf(sin(_t * (18.0 if vel > 2.0 else 5.0) + semente)) * (0.12 if vel > 2.0 else 0.02)
	for n in ["asa_e", "asa_d"]:
		var asa := pivo.get_node_or_null(n) as Node3D
		if asa:
			asa.rotation.z = (sin(_t * 30.0) * 0.8 * bater) * (1.0 if n == "asa_d" else -1.0)
	# bicando o chão quando está calma
	pivo.rotation.x = 0.0 if vel > 0.3 else maxf(sin(_t * 2.0 + semente * 3.0), 0.0) * 0.5


# ---------------------------------------------------------------- erva-de-sangue (folhas vermelhas na beira do rio)
func _erva() -> Node3D:
	var raiz := Node3D.new()
	var pivo := Node3D.new()
	raiz.add_child(pivo)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.85, 0.1, 0.15)
	mat.emission_enabled = true
	mat.emission = Color(0.9, 0.1, 0.12)
	mat.emission_energy_multiplier = 0.6
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	pivo.set_meta("mat", mat)
	var caule := StandardMaterial3D.new()
	caule.albedo_color = Color(0.25, 0.45, 0.18)
	for i in 6:
		var folha := MeshInstance3D.new()
		var pr := PrismMesh.new()
		pr.size = Vector3(0.14, 0.34, 0.02)
		folha.mesh = pr
		folha.material_override = mat
		var ang := TAU * float(i) / 6.0
		folha.position = Vector3(sin(ang) * 0.08, 0.2, cos(ang) * 0.08)
		folha.rotation = Vector3(cos(ang) * 0.5, ang, -sin(ang) * 0.5)
		pivo.add_child(folha)
	var hast := MeshInstance3D.new()
	var ch := CylinderMesh.new()
	ch.top_radius = 0.012
	ch.bottom_radius = 0.02
	ch.height = 0.3
	hast.mesh = ch
	hast.material_override = caule
	hast.position.y = 0.15
	pivo.add_child(hast)
	# brilho vermelho no chão, para achar no meio do mato
	var chao := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.3, 1.3)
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
	gr.set_color(0, Color(0.9, 0.15, 0.15, 0.35))
	gr.set_color(1, Color(0.9, 0.15, 0.15, 0.0))
	g.gradient = gr
	mc.albedo_texture = g
	chao.material_override = mc
	chao.position.y = 0.03
	raiz.add_child(chao)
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
	match str(no.get_meta("visual", "cristal")):
		"galinha":
			Efeitos.faiscas(pos + Vector3.UP * 0.4, Color(1.0, 0.97, 0.9), 26, 0.8)    # penas!
		"erva":
			Efeitos.faiscas(pos + Vector3.UP * 0.3, Color(1.0, 0.35, 0.3), 14, 0.5)
		_:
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


# ---------------------------------------------------------------- treino ali mesmo com o morador (aventura/treino_aparo.gd)
var treino: Node = null

func treinar(p: Dictionary) -> void:
	var npc: Node3D = npcs.get(str(p.get("treino", "")))
	if npc == null or treino != null:
		return
	ocupado = true
	if hud.has_method("esconder_interacao"):
		hud.esconder_interacao()
	treino = preload("res://aventura/treino_aparo.gd").new()
	treino.roderic = npc
	treino.heroi = heroi
	treino.hud = hud
	treino.camera = camera
	treino.qtd = int(p.get("qtd", 3))
	treino.feitos = estado.missao_prog
	var id_passo := str(estado.missao_atual().get("id", "")) + "." + str(estado.missao_estado)
	treino.ainda_vale = func() -> bool: return str(estado.missao_atual().get("id", "")) + "." + str(estado.missao_estado) == id_passo
	add_child(treino)
	await treino.terminou
	treino.queue_free()
	treino = null
	ocupado = false
	# os aparos já contaram (hud.evento); o próximo passo é falar com ele: a conversa vem na hora
	var p2: Dictionary = estado.passo_atual() if not estado.precisa_quadro() else {}
	if str(p2.get("tipo", "")) == "falar" and npcs.has(str(p2.get("quem", ""))):
		await get_tree().create_timer(0.4).timeout
		await conversar_com(str(p2["quem"]))
