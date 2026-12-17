extends CanvasLayer
# Soulgate Aventura — tela por cima do jogo, tudo no estilo novo (discos escuros, aro dourado, Cinzel):
#   painel do herói (retrato, nível, vida, mana, XP, ouro, poções) · quadro da missão · minimapa
#   relógio · letreiro do lugar · avisos · quadro do alvo (monstro) · controles de toque
#   MENU grande com abas (pausa o jogo): Mochila, Equipamento, Missões, Mapa, Bestiário, Opções.
# Uso: hud.estado = estado; hud.destinos = [...]; add_child(hud); hud.montar(heroi, camera, ciclo, "Vila de Arinar")

signal botao(nome: String)

const UI := "res://aventura/interface/"
const AJ := preload("res://aventura/ajustes_combate.gd")
const IT := preload("res://scripts/itens.gd")
const MARFIM := Color(0.965, 0.925, 0.82)
const OURO := Color(0.886, 0.769, 0.518)
const VIDA_COR := Color(0.92, 0.27, 0.22)
const MANA_COR := Color(0.3, 0.58, 1.0)
const XP_COR := Color(1.0, 0.84, 0.36)
const VIGOR_COR := Color(0.36, 0.82, 0.4)
const ABAS := [["mochila", "Mochila"], ["equipamento", "Equipamento"], ["atributos", "Atributos"], ["missao", "Missões"],
	["mapa", "Mapa"], ["bestiario", "Bestiário"], ["controle", "Controle"], ["pc", "PC"], ["opcoes", "Opções"]]

var heroi: CharacterBody3D
var camera: Node3D
var estado: RefCounted
var ciclo: Node
var controles: Control
var dialogo: CanvasLayer             # caixa de diálogo (aventura/dialogo.gd)
var aviso: Label
var letreiro: Control
var letreiro_txt: Label
var pular_letreiro := false   # a cena mostra uma chegada especial no lugar do letreiro comum
var menu: Control
var conteudo: Control
var abas_box: HBoxContainer
var aba_atual := "mochila"
var fonte_titulo: FontVariation
var fonte_texto: Font
var _tw_aviso: Tween
var _tw_letreiro: Tween
var destinos: Array = []     # [[texto, cena, icone], ...] na aba Opções
var ao_tocar_missao: Callable   # ação opcional do guia de missão
var marcas_mapa: Array = []  # [[texto, x, z], ...] nomes no mapa grande
var barra_vida: Control
var barra_mana: Control
var barra_xp: Control
var barra_vigor: Control
var morte: Control
var _t_alvo := 0.0
var _ultimo_alvo: Node3D
var nivel_lbl: Label
var nome_lbl: Label
var ouro_lbl: Label
var pocao_lbl: Label
var pocao_mana_lbl: Label
var retrato: TextureRect
var missao_t1: Label
var quadro_missao: Button
var missao_t2: Label
var minimapa: Control
var alvo_painel: Control
var alvo_nome: Label
var alvo_barra: Control
var sel_mochila := -1
var tex_mapa: Texture2D
var botao_fechar: TextureButton
var mapa := ""               # textura do mapa da região ("" = sem minimapa)
var mapa_origem := -40.0     # a textura do mapa cobre o mundo de origem até origem + tam (x e z)
var mapa_tam := 200.0
var mapa_raio := 26.0        # metros do centro até a borda do minimapa
var mapa_regiao := [0.0, 0.0, 120.0]    # x0, z0, lado: pedaço mostrado na aba Mapa
var mapa_titulo := "Vila de Arinar"
var mapa_texto := "A seta mostra onde você está.\nOs telhados são as casas e o círculo azul é a fonte da praça.\nAs estradas de terra saem pelos quatro portões."
var lugar_id := ""           # quem sou eu ("arinar", "guilda"...): a próxima cena sabe de onde o herói veio
var cortina: ColorRect
var controle: Node                 # controle bluetooth (aventura/controle_fisico.gd)
var teclado: Node                  # teclado e mouse (aventura/teclado_mouse.gd)
var _foco_acao := ""
var _indo := false


func montar(h: CharacterBody3D, cam: Node3D, ciclo_: Node = null, lugar := "") -> void:
	# qualidade gráfica escolhida no menu (aventura/graficos.gd): aplica depois que a cena termina de abrir
	get_tree().process_frame.connect(func(): preload("res://aventura/graficos.gd").aplicar(get_tree()), CONNECT_ONE_SHOT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("recompensa")
	heroi = h
	dialogo = preload("res://aventura/dialogo.gd").new()
	add_child(dialogo)
	camera = cam
	ciclo = ciclo_
	fonte_titulo = FontVariation.new()
	fonte_titulo.base_font = load(UI + "fontes/Cinzel.ttf")
	fonte_titulo.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 700}
	fonte_texto = load(UI + "fontes/AlegreyaSans-ExtraBold.ttf")
	if mapa != "" and ResourceLoader.exists(mapa):
		tex_mapa = load(mapa)
	controles = preload("res://aventura/controles.gd").new()
	controles.process_mode = Node.PROCESS_MODE_PAUSABLE
	controles.heroi = heroi
	controles.camera = camera
	controles.botao.connect(_botao)
	add_child(controles)
	# poção de vida: o herói bebe (animação) e no gole o estado cura e gasta a poção
	if "pode_beber" in heroi:
		heroi.pode_beber = _pode_beber
		heroi.bebeu.connect(_bebeu)
	controle = preload("res://aventura/controle_fisico.gd").new()
	controle.hud = self
	add_child(controle)
	controle.mudou.connect(_controle_mudou)
	teclado = preload("res://aventura/teclado_mouse.gd").new()
	teclado.hud = self
	add_child(teclado)
	teclado.mudou.connect(_controle_mudou)
	if estado != null:
		_painel_heroi()
		_quadro_missao()
		estado.mudou.connect(_atualizar_textos)
		_atualizar_textos()
	if tex_mapa != null:
		_minimapa()
	if ciclo != null:
		var rel := preload("res://aventura/relogio.gd").new()
		rel.ciclo = ciclo
		rel.set_anchors_preset(Control.PRESET_CENTER_TOP)
		rel.offset_left = -85
		rel.offset_right = 85
		rel.offset_top = 4
		rel.offset_bottom = 96
		add_child(rel)
		_botao_dia_noite()
	_contador_fps()
	_quadro_alvo()
	_criar_aviso()
	_criar_letreiro()
	_criar_menu()
	_criar_cortina()
	heroi.aviso.connect(mostrar_aviso)
	if heroi.has_signal("morreu"):
		heroi.morreu.connect(_heroi_morreu)
	if estado != null and "ficha" in heroi:
		heroi.ficha = estado
	if lugar != "" and not pular_letreiro:
		mostrar_lugar(lugar)


# ================================================================ peças reutilizáveis
func _rotulo(t: String, tam: int, cor := MARFIM, titulo := false, contorno := 7) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", fonte_titulo if titulo else fonte_texto)
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", cor)
	if contorno > 0:
		l.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.07, 0.8))
		l.add_theme_constant_override("outline_size", contorno)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _img(nome: String) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = load(UI + nome + ".png")
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


func _estilo(cor_mod := Color.WHITE, margem := 22) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = load(UI + "painel.png")
	for lado in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		sb.set_texture_margin(lado, 30)
		sb.set_content_margin(lado, margem)
	sb.modulate_color = cor_mod
	return sb


func _botao_texto(texto: String, icone: String, acao: Callable, altura := 64) -> Button:
	var b := Button.new()
	b.text = "  " + tr(texto)
	if icone != "":
		b.icon = load(UI + icone + ".png")
	b.add_theme_constant_override("icon_max_width", 32)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(0, altura)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", fonte_texto)
	b.add_theme_font_size_override("font_size", 26)
	b.add_theme_color_override("font_color", MARFIM)
	b.add_theme_color_override("font_hover_color", Color(1, 0.88, 0.6))
	b.add_theme_color_override("font_pressed_color", Color(1, 0.82, 0.5))
	b.add_theme_color_override("icon_normal_color", MARFIM)
	b.add_theme_stylebox_override("normal", _estilo(Color(1, 1, 1, 0.85), 18))
	b.add_theme_stylebox_override("hover", _estilo(Color(1.15, 1.1, 1.0), 18))
	b.add_theme_stylebox_override("pressed", _estilo(Color(1.3, 1.15, 0.9), 18))
	b.add_theme_stylebox_override("disabled", _estilo(Color(0.6, 0.6, 0.6, 0.6), 18))
	b.add_theme_stylebox_override("focus", _estilo_foco())
	b.pressed.connect(acao)
	return b


# barra desenhada: moldura dourada + recheio colorido + número
class Barra extends Control:
	var cor := Color.RED
	var valor := 1.0
	var mostrado := 1.0
	var texto := ""
	var fonte: Font
	var moldura: Texture2D
	var recheio: Texture2D
	var cor_atraso := Color(1.0, 0.8, 0.22, 0.95)   # pedaço perdido (amarelo, como no Dark Souls)
	var _espera := 0.0
	var _antes := -1.0

	func _process(d: float) -> void:
		if _antes >= 0.0 and valor < _antes - 0.0005:
			_espera = AJ.BARRA_ATRASO_SEG          # acabou de perder: segura o pedaço amarelo
		_antes = valor
		if valor >= mostrado:
			mostrado = valor                       # subindo (cura, fôlego voltando): sem pedaço amarelo
		elif _espera > 0.0:
			_espera -= d
		else:
			mostrado = move_toward(mostrado, valor, d * AJ.BARRA_ATRASO_VEL)
		queue_redraw()

	func _draw() -> void:
		var m := Rect2(Vector2.ZERO, size)
		var dentro := Rect2(Vector2(size.y * 0.32, size.y * 0.2), Vector2(size.x - size.y * 0.64, size.y * 0.6))
		draw_texture_rect(moldura, m, false)
		if mostrado > valor + 0.002:
			draw_texture_rect(recheio, Rect2(dentro.position, Vector2(dentro.size.x * mostrado, dentro.size.y)), false, cor_atraso)
		draw_texture_rect(recheio, Rect2(dentro.position, Vector2(dentro.size.x * clampf(valor, 0, 1), dentro.size.y)), false, cor)
		if texto != "" and size.y >= 20:
			var tam := int(size.y * 0.56)
			var w := fonte.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
			var p := Vector2(size.x * 0.5 - w * 0.5, size.y * 0.5 + tam * 0.36)
			draw_string_outline(fonte, p, texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, 5, Color(0, 0, 0, 0.75))
			draw_string(fonte, p, texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color(1, 0.98, 0.94))


func _barra(cor: Color, pos: Vector2, tam: Vector2, pai: Control) -> Control:
	var b := Barra.new()
	b.cor = cor
	b.fonte = fonte_texto
	b.moldura = load(UI + "barra_moldura.png")
	b.recheio = load(UI + "barra_recheio.png")
	b.position = pos
	b.size = tam
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pai.add_child(b)
	return b


func _shader_circulo() -> Shader:
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	float d = distance(UV, vec2(0.5));
	c.a *= 1.0 - smoothstep(0.47, 0.5, d);
	COLOR = c;
}"""
	return sh


func _retrato_redondo(pai: Control, pos: Vector2, lado: float) -> void:
	var circ := ShaderMaterial.new()
	circ.shader = _shader_circulo()
	var fundo := TextureRect.new()
	fundo.texture = load(UI + "brilho.png")
	fundo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fundo.modulate = Color(0.25, 0.3, 0.5)
	fundo.position = pos
	fundo.size = Vector2(lado, lado)
	fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pai.add_child(fundo)
	var r := TextureRect.new()
	var cam := "res://ui/hud/rosto_%s.png" % estado.classe_id
	r.texture = load(cam) if ResourceLoader.exists(cam) else load("res://ui/hud/rosto.png")
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	r.position = pos
	r.size = Vector2(lado, lado)
	r.material = circ
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pai.add_child(r)
	retrato = r


# ================================================================ painel do herói (canto de cima, esquerda)
func _painel_heroi() -> void:
	var p := Control.new()
	p.position = Vector2(14, 8)
	p.size = Vector2(400, 140)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(p)
	_retrato_redondo(p, Vector2(14, 14), 72)
	var aro := _img("retrato_moldura")
	aro.position = Vector2(0, 0)
	aro.size = Vector2(100, 100)
	p.add_child(aro)
	var selo := _img("selo")
	selo.position = Vector2(30, 76)
	selo.size = Vector2(40, 40)
	p.add_child(selo)
	nivel_lbl = _rotulo("1", 17, MARFIM, true, 5)
	nivel_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nivel_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	nivel_lbl.position = Vector2(30, 77)
	nivel_lbl.size = Vector2(40, 38)
	p.add_child(nivel_lbl)
	var toque := Button.new()
	toque.flat = true
	toque.focus_mode = Control.FOCUS_NONE
	toque.position = Vector2(0, 0)
	toque.size = Vector2(100, 112)
	toque.pressed.connect(func(): abrir_menu("equipamento"))
	p.add_child(toque)
	nome_lbl = _rotulo(estado.nome, 22, MARFIM, true, 6)
	nome_lbl.position = Vector2(108, 6)
	nome_lbl.size = Vector2(280, 28)
	p.add_child(nome_lbl)
	barra_vida = _barra(VIDA_COR, Vector2(100, 34), Vector2(280, 30), p)
	barra_mana = _barra(MANA_COR, Vector2(100, 62), Vector2(250, 24), p)
	barra_vigor = _barra(VIGOR_COR, Vector2(100, 84), Vector2(260, 16), p)
	barra_xp = _barra(XP_COR, Vector2(100, 99), Vector2(220, 12), p)
	barra_xp.cor_atraso = Color(0, 0, 0, 0)     # XP zera ao subir de nível: sem pedaço amarelo
	var linha := HBoxContainer.new()
	linha.position = Vector2(104, 110)
	linha.add_theme_constant_override("separation", 6)
	p.add_child(linha)
	var ic_ouro := _img("icone_ouro")
	ic_ouro.custom_minimum_size = Vector2(28, 28)
	ic_ouro.modulate = Color(1.0, 0.82, 0.36)
	linha.add_child(ic_ouro)
	ouro_lbl = _rotulo("0", 21, Color(1.0, 0.86, 0.45), false, 6)
	linha.add_child(ouro_lbl)
	var esp := Control.new()
	esp.custom_minimum_size = Vector2(14, 0)
	linha.add_child(esp)
	pocao_lbl = _botao_pocao(linha, 0, Color(1.0, 0.5, 0.48))
	pocao_mana_lbl = _botao_pocao(linha, 1, Color(0.5, 0.7, 1.0))


func _botao_pocao(linha: Control, i: int, cor: Color) -> Label:
	var bp := Button.new()
	bp.flat = true
	bp.focus_mode = Control.FOCUS_NONE
	bp.custom_minimum_size = Vector2(70, 30)
	bp.pressed.connect(_usar_pocao.bind(i))
	linha.add_child(bp)
	var ic_p := _img("icone_pocao")
	ic_p.position = Vector2(0, 0)
	ic_p.size = Vector2(30, 30)
	ic_p.modulate = cor
	bp.add_child(ic_p)
	var l := _rotulo("0", 21, MARFIM, false, 6)
	l.position = Vector2(32, 0)
	bp.add_child(l)
	return l


func _pode_beber() -> String:
	if estado == null:
		return "Sem poções"
	if int(estado.pocoes[0]) <= 0:
		return "Sem poções de vida"
	if estado.hp >= estado.hp_max:
		return "A vida já está cheia"
	return ""


func _bebeu() -> void:
	if estado == null:
		return
	var antes: float = estado.hp
	if estado.usar_pocao(0):
		mostrar_aviso(tr("+%d de vida") % roundi(estado.hp - antes))
		_atualizar_textos()


func _usar_pocao(i := 0) -> void:
	# poção de vida: o herói bebe com animação (se ele estiver na cena)
	if i == 0 and heroi and heroi.has_method("beber"):
		heroi.beber()
		return
	if estado.usar_pocao(i):
		mostrar_aviso(tr("+%d de %s") % [roundi((estado.hp_max if i == 0 else estado.mp_max) * 0.4), tr("vida" if i == 0 else "mana")])
	elif int(estado.pocoes[i]) <= 0:
		mostrar_aviso("Sem poções de vida" if i == 0 else "Sem poções de mana")
	else:
		mostrar_aviso("A vida já está cheia" if i == 0 else "A mana já está cheia")


func _atualizar_textos() -> void:
	if estado == null:
		return
	nivel_lbl.text = str(estado.nivel)
	nome_lbl.text = estado.nome
	if _ouro_vis < 0.0:
		_ouro_vis = float(estado.ouro)
		ouro_lbl.text = str(estado.ouro)
	pocao_lbl.text = str(estado.pocoes[0])
	if controles:
		controles.pocoes = int(estado.pocoes[0])
	pocao_mana_lbl.text = str(estado.pocoes[1])
	missao_t2.text = estado.texto_objetivo()
	var m: Dictionary = estado.missao_atual()
	missao_t1.text = str(m.get("nome", "Sem missão"))


# ================================================================ quadro da missão
var destino_missao: Callable
var _sinal: Control
var _metros: Label
var _ponto_guia: Variant
var _espera_guia := 0.0


func sobre_missao(posicao: Vector2) -> bool:
	return quadro_missao != null and quadro_missao.is_visible_in_tree() and quadro_missao.get_global_rect().has_point(posicao)


func _exibir_destino(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if not destino_missao.is_valid() or not cam or heroi.em_cena or _indo or (menu and menu.visible) or not quadro_missao.is_visible_in_tree():
		if minimapa:
			minimapa.objetivo = null
		if _sinal:
			_sinal.hide()
		_espera_guia = 0.0
		return
	# Consulta o destino cinco vezes por segundo. Só a projeção acompanha cada quadro.
	_espera_guia -= delta
	if _espera_guia <= 0.0:
		_espera_guia = 0.2
		var alvo: Dictionary = destino_missao.call()
		_ponto_guia = alvo.get("ponto")
		if minimapa:
			minimapa.objetivo = _ponto_guia
	if _ponto_guia == null:
		if _sinal:
			_sinal.hide()
		return
	if not _sinal:
		_sinal = Control.new()
		_sinal.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_sinal)
		_sinal.draw.connect(func():
			var ouro := Color("ffcf68")
			_sinal.draw_circle(Vector2.ZERO, 15, Color("21172cee"))
			_sinal.draw_arc(Vector2.ZERO, 15, 0, TAU, 24, ouro, 2, true)
			_sinal.draw_colored_polygon(PackedVector2Array([Vector2(11,0), Vector2(-8,-8), Vector2(-4,0), Vector2(-8,8)]), ouro))
		_metros = _rotulo("", 19, Color("ffe2a1"), false, 5)
		_metros.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_metros.size = Vector2(100, 28)
		_sinal.add_child(_metros)
	var alvo: Vector3 = _ponto_guia
	var distancia := heroi.global_position.distance_to(alvo)
	_sinal.visible = distancia > 2.2
	if not _sinal.visible:
		return
	var centro := get_viewport().get_visible_rect().size * 0.5
	var limite := centro - Vector2(66, 84)
	var ponto := alvo + Vector3.UP * 2.6
	var seta := Vector2.DOWN
	var deslocamento: Vector2
	if cam.is_position_behind(ponto):
		var local := cam.to_local(ponto)
		deslocamento = Vector2(local.x, maxf(local.z, 0.1)).normalized() * centro.length() * 2
	else:
		deslocamento = cam.unproject_position(ponto) - centro
	var fator := maxf(absf(deslocamento.x) / limite.x, absf(deslocamento.y) / limite.y)
	if fator > 1.0:
		seta = deslocamento.normalized()
		deslocamento /= fator
	var pos := centro + deslocamento
	if pos.y < 265 and (pos.x < 450 or pos.x > centro.x * 2 - 285):
		pos.y = 265
	_sinal.position = pos
	_sinal.rotation = seta.angle()
	_metros.rotation = -_sinal.rotation
	_metros.position = Vector2(-50, -45).rotated(_metros.rotation)
	_metros.text = "%d m" % roundi(distancia)


func _quadro_missao() -> void:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_stylebox_override("normal", _estilo(Color(1, 1, 1, 0.8), 10))
	b.add_theme_stylebox_override("hover", _estilo(Color(1, 1, 1, 0.9), 10))
	b.add_theme_stylebox_override("pressed", _estilo(Color(1.2, 1.1, 0.95), 10))
	b.position = Vector2(14, 150)
	b.size = Vector2(380, 70)
	b.pressed.connect(func():
		if teclado.pc and ao_tocar_missao.is_valid():
			ao_tocar_missao.call()
		else:
			abrir_menu("missao"))
	add_child(b)
	quadro_missao = b
	var ic := _img("icone_missao")
	ic.position = Vector2(14, 15)
	ic.size = Vector2(40, 40)
	ic.modulate = OURO
	b.add_child(ic)
	missao_t1 = _rotulo("", 19, Color(1.0, 0.85, 0.5), true, 5)
	missao_t1.position = Vector2(62, 9)
	missao_t1.size = Vector2(305, 26)
	missao_t1.clip_text = true
	b.add_child(missao_t1)
	missao_t2 = _rotulo("", 18, MARFIM, false, 5)
	missao_t2.position = Vector2(62, 35)
	missao_t2.size = Vector2(305, 26)
	missao_t2.clip_text = true
	b.add_child(missao_t2)
	if teclado.pc and teclado.mouse_camera:
		var dica := _rotulo("Alt + clique para seguir a missão", 16, MARFIM, false, 4)
		dica.position = Vector2(8, 72)
		b.add_child(dica)


# ================================================================ minimapa (canto de cima, direita)
class Minimapa extends Control:
	var tex: Texture2D
	var aro: Texture2D
	var seta: Texture2D
	var heroi: Node3D
	var camera: Node3D
	var raio_mundo := 26.0      # metros mostrados do centro até a borda
	var origem := -40.0
	var tam := 200.0
	var objetivo: Variant
	var pontos: Array = []      # [Vector2 mundo, Color]

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := size.x * 0.5 * 0.9
		var hp := Vector2(heroi.global_position.x, heroi.global_position.z)
		var ang: float = camera.yaw if camera else 0.0
		# o mapa gira junto com a câmera (para cima = para onde a câmera olha)
		var pts := PackedVector2Array()
		var uvs := PackedVector2Array()
		var k := r / raio_mundo
		for i in 40:
			var a := i * TAU / 40.0
			var v := Vector2(cos(a), sin(a))
			pts.append(c + v * r)
			var w := v.rotated(-ang) * raio_mundo + hp
			uvs.append((w - Vector2(origem, origem)) / tam)
		draw_colored_polygon(pts, Color(1, 1, 1), uvs, tex)
		for p in pontos:
			var rel: Vector2 = ((p[0] as Vector2) - hp).rotated(ang) * k
			if rel.length() < r - 6:
				draw_circle(c + rel, 4.0, p[1])
		for e in get_tree().get_nodes_in_group("inimigos"):
			if not e.vivo():
				continue
			var rel2: Vector2 = (Vector2(e.global_position.x, e.global_position.z) - hp).rotated(ang) * k
			if rel2.length() < r - 6:
				draw_circle(c + rel2, 5.0, Color(0.1, 0.02, 0.02))
				draw_circle(c + rel2, 3.6, Color(0.95, 0.22, 0.18))
		if objetivo != null:
			# O losango para na borda quando o objetivo fica fora do mapa.
			var rumo_obj := (Vector2(objetivo.x, objetivo.z) - hp).rotated(ang) * k
			var pos := c + rumo_obj.limit_length(r - 11.0)
			draw_set_transform(pos, PI / 4.0, Vector2.ONE)
			draw_rect(Rect2(-7, -7, 14, 14), Color("35200f"))
			draw_rect(Rect2(-5, -5, 10, 10), Color("ffda63"))
			draw_rect(Rect2(-2, -2, 4, 4), Color("50321a"))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		draw_texture_rect(aro, Rect2(Vector2.ZERO, size), false)
		var rumo: float = heroi.rumo
		draw_set_transform(c, -(rumo - ang) + PI, Vector2.ONE)
		draw_texture_rect(seta, Rect2(Vector2(-14, -14), Vector2(28, 28)), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _minimapa() -> void:
	minimapa = Minimapa.new()
	minimapa.tex = tex_mapa
	minimapa.aro = load(UI + "mapa_aro.png")
	minimapa.seta = load(UI + "mapa_seta.png")
	minimapa.heroi = heroi
	minimapa.camera = camera
	minimapa.origem = mapa_origem
	minimapa.tam = mapa_tam
	minimapa.raio_mundo = mapa_raio
	minimapa.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	minimapa.offset_left = -196
	minimapa.offset_right = -24
	minimapa.offset_top = 96
	minimapa.offset_bottom = 268
	minimapa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(minimapa)
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.set_anchors_preset(Control.PRESET_FULL_RECT)
	b.pressed.connect(func(): abrir_menu("mapa"))
	minimapa.add_child(b)


# ================================================================ botão de dia e noite (ao lado do relógio)
var bt_dia_noite: TextureButton
var ic_dia_noite: TextureRect


func _botao_dia_noite() -> void:
	bt_dia_noite = TextureButton.new()
	bt_dia_noite.texture_normal = load(UI + "botao_pequeno.png")
	bt_dia_noite.ignore_texture_size = true
	bt_dia_noite.stretch_mode = TextureButton.STRETCH_SCALE
	bt_dia_noite.set_anchors_preset(Control.PRESET_CENTER_TOP)
	bt_dia_noite.offset_left = 96
	bt_dia_noite.offset_right = 160
	bt_dia_noite.offset_top = 24
	bt_dia_noite.offset_bottom = 88
	bt_dia_noite.focus_mode = Control.FOCUS_NONE
	bt_dia_noite.pivot_offset = Vector2(32, 32)
	bt_dia_noite.pressed.connect(_dia_noite)
	add_child(bt_dia_noite)
	ic_dia_noite = _img("icone_lua")
	ic_dia_noite.set_anchors_preset(Control.PRESET_FULL_RECT)
	ic_dia_noite.offset_left = 15
	ic_dia_noite.offset_right = -15
	ic_dia_noite.offset_top = 15
	ic_dia_noite.offset_bottom = -15
	bt_dia_noite.add_child(ic_dia_noite)


func _dia_noite() -> void:
	if ciclo == null or not ciclo.has_method("alternar"):
		return
	if ciclo.get("preparando_festa") == true:
		mostrar_aviso("Termine os preparativos e espere a noite no banco da praça.")
		return
	var vai_noite: bool = not ciclo.e_noite()
	ciclo.alternar()
	mostrar_aviso("Anoitecendo..." if vai_noite else "Amanhecendo...")
	var tw := create_tween()
	tw.tween_property(bt_dia_noite, "scale", Vector2(0.85, 0.85), 0.07)
	tw.tween_property(bt_dia_noite, "scale", Vector2.ONE, 0.12)


func _atualizar_dia_noite() -> void:
	if bt_dia_noite == null:
		return
	# o ícone mostra para onde o botão leva: lua de dia, sol de noite
	var noite: bool = ciclo.e_noite()
	var tex: Texture2D = load(UI + ("icone_sol.png" if noite else "icone_lua.png"))
	if ic_dia_noite.texture != tex:
		ic_dia_noite.texture = tex
		ic_dia_noite.modulate = Color(1.0, 0.85, 0.45) if noite else Color(0.82, 0.88, 1.0)


func pontos_minimapa(lista: Array) -> void:
	if minimapa:
		minimapa.pontos = lista


# ================================================================ alvo (monstro em foco)
func _quadro_alvo() -> void:
	alvo_painel = Control.new()
	alvo_painel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	alvo_painel.offset_left = -170
	alvo_painel.offset_right = 170
	alvo_painel.offset_top = 98
	alvo_painel.offset_bottom = 150
	alvo_painel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	alvo_painel.visible = false
	add_child(alvo_painel)
	alvo_nome = _rotulo("", 20, Color(1.0, 0.78, 0.66), true, 6)
	alvo_nome.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	alvo_nome.size = Vector2(340, 24)
	alvo_painel.add_child(alvo_nome)
	alvo_barra = _barra(Color(0.85, 0.2, 0.16), Vector2(20, 24), Vector2(300, 24), alvo_painel)


# ================================================================ barra de CHEFE (embaixo, larga, como no Dark Souls)
var chefe_painel: Control
var chefe_nome: Label
var chefe_barra: Control


func mostrar_chefe(nome: String, fracao: float) -> void:
	if chefe_painel == null:
		chefe_painel = Control.new()
		chefe_painel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		chefe_painel.offset_left = -430
		chefe_painel.offset_right = 430
		chefe_painel.offset_top = -118
		chefe_painel.offset_bottom = -58
		chefe_painel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(chefe_painel)
		move_child(chefe_painel, 0)
		chefe_nome = _rotulo("", 26, Color(0.96, 0.9, 0.8), true, 6)
		chefe_nome.position = Vector2(26, -4)
		chefe_nome.size = Vector2(800, 30)
		chefe_nome.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
		chefe_nome.add_theme_constant_override("shadow_offset_y", 2)
		chefe_painel.add_child(chefe_nome)
		chefe_barra = _barra(Color(0.62, 0.08, 0.06), Vector2(0, 28), Vector2(860, 30), chefe_painel)
		chefe_painel.modulate.a = 0.0
		create_tween().tween_property(chefe_painel, "modulate:a", 1.0, 0.8)
	# no celular (botões de toque na tela) a barra fica em cima, senão cobre o escudo; no PC fica embaixo
	var em_cima: bool = controles != null and controles.visible
	if em_cima:
		chefe_painel.anchor_top = 0.0
		chefe_painel.anchor_bottom = 0.0
		chefe_painel.offset_top = 92
		chefe_painel.offset_bottom = 152
	else:
		chefe_painel.anchor_top = 1.0
		chefe_painel.anchor_bottom = 1.0
		chefe_painel.offset_top = -118
		chefe_painel.offset_bottom = -58
	chefe_painel.visible = true
	chefe_nome.text = nome
	chefe_barra.valor = clampf(fracao, 0.0, 1.0)


func esconder_chefe() -> void:
	if chefe_painel != null:
		chefe_painel.visible = false


# letreiro grande no meio da tela ("INIMIGO DERROTADO")
func letreiro_grande(texto: String, cor := Color(0.95, 0.8, 0.45)) -> void:
	var l := _rotulo(texto, 72, cor, true, 0)
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	l.add_theme_constant_override("shadow_offset_y", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.modulate.a = 0.0
	add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "modulate:a", 1.0, 0.9)
	tw.tween_interval(2.6)
	tw.tween_property(l, "modulate:a", 0.0, 1.2)
	tw.tween_callback(l.queue_free)


func mostrar_alvo(nome: String, nivel: int, fracao: float) -> void:
	alvo_painel.visible = true
	alvo_nome.text = tr("%s  · Nv %d") % [tr(nome), nivel]
	alvo_barra.valor = clampf(fracao, 0.0, 1.0)


func esconder_alvo() -> void:
	alvo_painel.visible = false


# ================================================================ avisos curtos
func _criar_aviso() -> void:
	aviso = _rotulo("", 28, MARFIM, false, 9)
	aviso.set_anchors_preset(Control.PRESET_CENTER_TOP)
	aviso.offset_left = -400
	aviso.offset_right = 400
	aviso.offset_top = 158
	aviso.offset_bottom = 198
	aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aviso.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.35))
	aviso.add_theme_constant_override("shadow_offset_y", 3)
	aviso.modulate.a = 0.0
	add_child(aviso)


func mostrar_aviso(t: String) -> void:
	if t.begins_with("Golpe") or t in ["Pulou", "Rolou", "Aparar", "Defendeu"]:
		return    # ações comuns não precisam de texto na tela
	aviso.text = t
	aviso.modulate.a = 1.0
	if _tw_aviso:
		_tw_aviso.kill()
	_tw_aviso = create_tween()
	_tw_aviso.tween_interval(1.4)
	_tw_aviso.tween_property(aviso, "modulate:a", 0.0, 0.6)


# ================================================================ letreiro do lugar
func _criar_letreiro() -> void:
	letreiro = Control.new()
	letreiro.set_anchors_preset(Control.PRESET_CENTER_TOP)
	letreiro.offset_left = -450
	letreiro.offset_right = 450
	letreiro.offset_top = 200
	letreiro.offset_bottom = 336
	letreiro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	letreiro.modulate.a = 0.0
	add_child(letreiro)
	var faixa: Texture2D = load(UI + "faixa.png")
	for y in [0.0, 96.0]:
		var tr := TextureRect.new()
		tr.texture = faixa
		tr.position = Vector2(0, y)
		tr.size = Vector2(900, 40)
		tr.stretch_mode = TextureRect.STRETCH_SCALE
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		letreiro.add_child(tr)
	letreiro_txt = _rotulo("", 50, MARFIM, true, 10)
	letreiro_txt.position = Vector2(0, 30)
	letreiro_txt.size = Vector2(900, 66)
	letreiro_txt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	letreiro_txt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	letreiro_txt.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.4))
	letreiro_txt.add_theme_constant_override("shadow_offset_y", 4)
	letreiro.add_child(letreiro_txt)


func mostrar_lugar(nome: String) -> void:
	letreiro_txt.text = nome
	if _tw_letreiro:
		_tw_letreiro.kill()
	letreiro.modulate.a = 0.0
	letreiro.scale = Vector2(0.96, 0.96)
	letreiro.pivot_offset = Vector2(450, 60)
	_tw_letreiro = create_tween()
	_tw_letreiro.tween_interval(0.4)
	_tw_letreiro.tween_property(letreiro, "modulate:a", 1.0, 0.8)
	_tw_letreiro.parallel().tween_property(letreiro, "scale", Vector2.ONE, 1.6).set_trans(Tween.TRANS_SINE)
	_tw_letreiro.tween_interval(2.2)
	_tw_letreiro.tween_property(letreiro, "modulate:a", 0.0, 1.0)


# ---------------------------------------------------------------- tutorial dos botões (primeiro javali): o jogo congela
const TUTORIAL_BOTOES := {
	"joystick": ["Mover", "Arraste aqui para andar. Arraste o resto da tela para girar a câmera."],
	"atacar": ["Atacar", "Toque para golpear. Toques seguidos fazem um combo."],
	"rolar": ["Rolar", "Esquiva de qualquer golpe. Gasta fôlego (barra verde)."],
	"defender": ["Defender", "Segure para levantar o escudo."],
	"aparar": ["Aparar", "Toque no último instante antes do golpe: o inimigo fica tonto."],
	"camera": ["Mirar", "Trava a câmera no inimigo mais perto."],
	"pular": ["Pular", "Pula e sobe em caixas e muros baixos."],
	"menu": ["Menu", "Mochila, atributos, mapa e opções."],
}
func tutorial_luta() -> void:
	if controles == null:
		return
	get_tree().paused = true
	var raiz := Control.new()
	raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	raiz.process_mode = Node.PROCESS_MODE_ALWAYS
	raiz.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(raiz)
	var escuro := ColorRect.new()
	escuro.color = Color(0.0, 0.0, 0.02, 0.0)
	escuro.set_anchors_preset(Control.PRESET_FULL_RECT)
	escuro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.add_child(escuro)
	var tela := get_viewport().get_visible_rect().size
	var itens: Array = []   # [número, centro, raio, nome]
	itens.append(["joystick", Vector2(200, tela.y - 175), 110.0])
	for b in controles.botoes:
		if TUTORIAL_BOTOES.has(b["nome"]) and controles._vale(b["nome"]):
			itens.append([b["nome"], b["centro"], float(b["raio"])])
	var n := 0
	var lista := VBoxContainer.new()
	lista.add_theme_constant_override("separation", 6)
	for it in itens:
		n += 1
		var c: Vector2 = it[1]
		var r: float = it[2]
		var anel := _anel_tutorial(r + 10.0)
		anel.position = c - Vector2(r + 10.0, r + 10.0)
		raiz.add_child(anel)
		var num := _bolinha_numero(n)
		num.position = c + Vector2(-r * 0.75, -r * 0.75) - Vector2(19, 19)
		raiz.add_child(num)
		var tx: Array = TUTORIAL_BOTOES[it[0]]
		var linha := RichTextLabel.new()
		linha.bbcode_enabled = true
		linha.fit_content = true
		linha.scroll_active = false
		linha.custom_minimum_size = Vector2(480, 0)
		linha.add_theme_font_override("normal_font", fonte_texto)
		linha.add_theme_font_override("bold_font", fonte_titulo)
		linha.add_theme_font_size_override("normal_font_size", 19)
		linha.add_theme_font_size_override("bold_font_size", 21)
		linha.text = "[color=#ffd27a][b]%d. %s[/b][/color]  %s" % [n, tr(tx[0]), tr(tx[1])]
		lista.add_child(linha)
	var painel := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.07, 0.05, 0.03, 0.92)
	st.border_color = Color(0.85, 0.66, 0.35)
	st.set_border_width_all(3)
	st.set_corner_radius_all(14)
	st.content_margin_left = 22
	st.content_margin_right = 22
	st.content_margin_top = 16
	st.content_margin_bottom = 16
	painel.add_theme_stylebox_override("panel", st)
	var caixa := VBoxContainer.new()
	caixa.add_theme_constant_override("separation", 10)
	painel.add_child(caixa)
	var titulo := Label.new()
	titulo.text = "Javalis à frente!"
	titulo.add_theme_font_override("font", fonte_titulo)
	titulo.add_theme_font_size_override("font_size", 38)
	titulo.add_theme_color_override("font_color", Color(1.0, 0.86, 0.55))
	caixa.add_child(titulo)
	var dica := Label.new()
	dica.text = "Javali raspando a pata no chão vai investir: role para o lado e bata enquanto ele estiver cansado. As poções (lá em cima, à esquerda) curam."
	dica.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dica.custom_minimum_size = Vector2(480, 0)
	dica.add_theme_font_override("font", fonte_texto)
	dica.add_theme_font_size_override("font_size", 19)
	dica.add_theme_color_override("font_color", Color(0.92, 0.88, 0.8))
	caixa.add_child(dica)
	caixa.add_child(lista)
	var ok := Button.new()
	ok.text = "Entendi!"
	ok.add_theme_font_override("font", fonte_titulo)
	ok.add_theme_font_size_override("font_size", 28)
	ok.custom_minimum_size = Vector2(220, 58)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	caixa.add_child(ok)
	raiz.add_child(painel)
	# no espaço livre entre o joystick (esquerda) e os botões de luta (direita)
	var esq_botoes := tela.x
	for it in itens:
		if it[0] != "joystick" and it[0] != "menu" and it[0] != "pular":
			esq_botoes = minf(esq_botoes, (it[1] as Vector2).x - float(it[2]))
	var largura := 530.0
	var x := clampf((320.0 + esq_botoes) * 0.5 - largura * 0.5, 12.0, tela.x - largura - 12.0)
	painel.position = Vector2(x, 24)
	painel.modulate.a = 0.0
	_tocar_som_ui("papel", -4.0)
	var tw := raiz.create_tween()
	tw.tween_property(escuro, "color:a", 0.45, 0.35)
	tw.parallel().tween_property(painel, "modulate:a", 1.0, 0.35)
	await ok.pressed
	_tocar_som_ui("item", -6.0)
	get_tree().paused = false
	var tw2 := raiz.create_tween()
	tw2.tween_property(raiz, "modulate:a", 0.0, 0.25)
	tw2.tween_callback(raiz.queue_free)


func _anel_tutorial(r: float) -> Control:
	var c := Control.new()
	c.size = Vector2(r * 2, r * 2)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		c.draw_arc(Vector2(r, r), r, 0.0, TAU, 48, Color(1.0, 0.82, 0.4, 0.95), 5.0, true)
		c.draw_arc(Vector2(r, r), r + 6.0, 0.0, TAU, 48, Color(1.0, 0.82, 0.4, 0.3), 3.0, true))
	var tw := c.create_tween().set_loops()
	c.pivot_offset = Vector2(r, r)
	tw.tween_property(c, "scale", Vector2(1.07, 1.07), 0.6).set_trans(Tween.TRANS_SINE)
	tw.tween_property(c, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_SINE)
	return c


func _bolinha_numero(n: int) -> Control:
	var p := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.95, 0.72, 0.3)
	st.border_color = Color(0.25, 0.12, 0.02)
	st.set_border_width_all(3)
	st.set_corner_radius_all(19)
	p.add_theme_stylebox_override("panel", st)
	p.custom_minimum_size = Vector2(38, 38)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := Label.new()
	l.text = str(n)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", fonte_titulo)
	l.add_theme_font_size_override("font_size", 24)
	l.add_theme_color_override("font_color", Color(0.2, 0.1, 0.02))
	p.add_child(l)
	return p


# chegada especial (primeira vez num lugar): título grande e dourado com linhas que se abrem e fanfarra
func chegada_grande(nome: String, sub := "") -> void:
	var raiz := Control.new()
	raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(raiz)
	var faixa := ColorRect.new()
	faixa.color = Color(0.03, 0.02, 0.01, 0.0)
	faixa.set_anchors_preset(Control.PRESET_HCENTER_WIDE)
	faixa.offset_top = -150
	faixa.offset_bottom = 70
	faixa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.add_child(faixa)
	var titulo := Label.new()
	titulo.text = nome
	titulo.add_theme_font_override("font", fonte_titulo)
	titulo.add_theme_font_size_override("font_size", 84)
	titulo.add_theme_color_override("font_color", Color(1.0, 0.88, 0.58))
	titulo.add_theme_color_override("font_outline_color", Color(0.18, 0.09, 0.02))
	titulo.add_theme_constant_override("outline_size", 14)
	titulo.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	titulo.add_theme_constant_override("shadow_offset_y", 5)
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.set_anchors_preset(Control.PRESET_HCENTER_WIDE)
	titulo.offset_top = -130
	titulo.offset_bottom = -20
	raiz.add_child(titulo)
	var subt := Label.new()
	subt.text = sub
	subt.add_theme_font_override("font", fonte_texto)
	subt.add_theme_font_size_override("font_size", 28)
	subt.add_theme_color_override("font_color", Color(0.95, 0.9, 0.8))
	subt.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	subt.add_theme_constant_override("outline_size", 8)
	subt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subt.set_anchors_preset(Control.PRESET_HCENTER_WIDE)
	subt.offset_top = 8
	subt.offset_bottom = 50
	raiz.add_child(subt)
	var linhas: Array = []
	for lado in [-1, 1]:
		var l := ColorRect.new()
		l.color = Color(1.0, 0.85, 0.5, 0.9)
		l.set_anchors_preset(Control.PRESET_CENTER)
		l.size = Vector2(0, 3)
		l.position = Vector2(0, -4)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		raiz.add_child(l)
		linhas.append([l, lado])
	titulo.modulate.a = 0.0
	subt.modulate.a = 0.0
	titulo.pivot_offset = Vector2(get_viewport().get_visible_rect().size.x * 0.5, 55)
	titulo.scale = Vector2(1.12, 1.12)
	_tocar_som_ui("chegada", -3.0)
	var tw := create_tween()
	tw.tween_property(faixa, "color:a", 0.42, 0.6)
	tw.parallel().tween_property(titulo, "modulate:a", 1.0, 1.1).set_delay(0.15)
	tw.parallel().tween_property(titulo, "scale", Vector2.ONE, 1.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var meio := get_viewport().get_visible_rect().size.x * 0.5
	for par in linhas:
		var l: ColorRect = par[0]
		var lado: int = par[1]
		l.position = Vector2(meio, get_viewport().get_visible_rect().size.y * 0.5 - 4)
		var w := 330.0
		tw.parallel().tween_property(l, "size:x", w, 1.2).set_delay(0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		if lado < 0:
			tw.parallel().tween_property(l, "position:x", meio - w, 1.2).set_delay(0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(subt, "modulate:a", 1.0, 0.9).set_delay(1.4)
	tw.tween_interval(3.0)
	tw.tween_property(raiz, "modulate:a", 0.0, 1.3)
	tw.tween_callback(raiz.queue_free)


# ================================================================ MENU GRANDE (pausa)
func _criar_menu() -> void:
	menu = Control.new()
	menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu.visible = false
	add_child(menu)
	var escuro := ColorRect.new()
	escuro.color = Color(0.02, 0.02, 0.05, 0.62)
	escuro.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu.add_child(escuro)
	abas_box = HBoxContainer.new()
	abas_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	abas_box.offset_left = -480
	abas_box.offset_right = 480
	abas_box.offset_top = 10
	abas_box.offset_bottom = 104
	abas_box.alignment = BoxContainer.ALIGNMENT_CENTER
	abas_box.add_theme_constant_override("separation", 8)
	menu.add_child(abas_box)
	var fechar := TextureButton.new()
	fechar.texture_normal = load(UI + "botao_pequeno.png")
	fechar.ignore_texture_size = true
	fechar.stretch_mode = TextureButton.STRETCH_SCALE
	fechar.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	fechar.offset_left = -92
	fechar.offset_right = -14
	fechar.offset_top = 14
	fechar.offset_bottom = 92
	fechar.pressed.connect(fechar_menu)
	botao_fechar = fechar
	menu.add_child(fechar)
	var xi := _img("icone_fechar")
	xi.set_anchors_preset(Control.PRESET_FULL_RECT)
	xi.offset_left = 22
	xi.offset_right = -22
	xi.offset_top = 22
	xi.offset_bottom = -22
	fechar.add_child(xi)
	var caixa := PanelContainer.new()
	caixa.add_theme_stylebox_override("panel", _estilo(Color.WHITE, 26))
	caixa.set_anchors_preset(Control.PRESET_FULL_RECT)
	caixa.offset_left = 50
	caixa.offset_right = -50
	caixa.offset_top = 112
	caixa.offset_bottom = -18
	menu.add_child(caixa)
	# 13/12: todas as abas ficam dentro de uma área que rola (antes não dava para descer no celular)
	rolagem_menu = ScrollContainer.new()
	rolagem_menu.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rolagem_menu.size_flags_vertical = Control.SIZE_EXPAND_FILL
	caixa.add_child(rolagem_menu)
	conteudo = MarginContainer.new()
	conteudo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	conteudo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rolagem_menu.add_child(conteudo)
	caixa_menu = caixa


# arrastar o dedo no painel rola a aba (mesmo começando em cima de um botão). Se arrastou, o botão
# que estava embaixo do dedo não é apertado.
var rolagem_menu: ScrollContainer
var caixa_menu: Control
var _arrasto := 0.0
var _arrastando := false

func _rolagem_em(p: Vector2) -> ScrollContainer:
	var melhor: ScrollContainer = null
	for sc in caixa_menu.find_children("*", "ScrollContainer", true, false):
		var c := sc as ScrollContainer
		if c.is_visible_in_tree() and c.get_global_rect().has_point(p):
			var filho := c.get_child(0) as Control if c.get_child_count() > 0 else null
			if filho and filho.size.y > c.size.y + 2.0:
				melhor = c     # o mais de dentro que consegue rolar
	return melhor


var _engolir_ate := 0       # até quando (ms) os "soltar" do dedo são engolidos depois de um arrasto

func _input(ev: InputEvent) -> void:
	if menu == null or not menu.visible or caixa_menu == null:
		return
	# soltar o dedo depois de arrastar: o botão embaixo do dedo NÃO recebe o "soltar", então não dispara.
	# (antes um "soltar" falso era enviado, mas o Godot o transformava em fim de toque e a rolagem travava)
	var soltou: bool = (ev is InputEventScreenTouch and not ev.pressed) or (ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed)
	if soltou and (_arrastando or Time.get_ticks_msec() < _engolir_ate):
		if _arrastando:
			_engolir_ate = Time.get_ticks_msec() + 150   # pega também o "soltar" duplicado (toque + mouse emulado)
		_arrastando = false
		get_viewport().set_input_as_handled()
		return
	var toque: bool = ev is InputEventScreenDrag or ev is InputEventScreenTouch
	var mouse_real: bool = (ev is InputEventMouseMotion or ev is InputEventMouseButton) and ev.device != InputEvent.DEVICE_ID_EMULATION
	if not (toque or mouse_real):
		return
	if (ev is InputEventScreenTouch and ev.pressed) or (ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed):
		_arrasto = 0.0
		_arrastando = false
		return
	var arrastou: bool = ev is InputEventScreenDrag or (ev is InputEventMouseMotion and (ev.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0)
	if arrastou:
		if not caixa_menu.get_global_rect().has_point(ev.position):
			return
		_arrasto += absf(ev.relative.y)
		if _arrasto > 14.0:
			var sc := _rolagem_em(ev.position)
			if sc == null:
				return
			_arrastando = true
			sc.scroll_vertical -= int(ev.relative.y)
			get_viewport().set_input_as_handled()


func abrir_menu(aba := "") -> void:
	esconder_interacao()          # o botão "Falar" não fica por cima do menu
	if aba != "":
		aba_atual = aba
	if estado == null and not aba_atual in ["opcoes", "mapa", "controle", "pc"]:
		aba_atual = "opcoes"
	if tex_mapa == null and aba_atual == "mapa":
		aba_atual = "opcoes"
	menu.visible = true
	menu.modulate.a = 0.0
	controles.soltar_tudo()
	get_tree().paused = true
	# o X fica no mesmo lugar do botão de menu: o mesmo toque que abriu o menu "apertava" o X e fechava.
	# Ele fica desligado um instante, até esse dedo sair.
	botao_fechar.disabled = true
	get_tree().create_timer(0.35, true).timeout.connect(func(): botao_fechar.disabled = false)
	create_tween().tween_property(menu, "modulate:a", 1.0, 0.18)
	_montar_abas()
	_mostrar_aba()


func fechar_menu() -> void:
	menu.visible = false
	get_tree().paused = false


func abrir_pausa() -> void:
	abrir_menu("opcoes")


func fechar_pausa() -> void:
	fechar_menu()


func _montar_abas() -> void:
	for c in abas_box.get_children():
		c.queue_free()
	for a in ABAS:
		var id: String = a[0]
		if estado == null and id in ["mochila", "equipamento", "atributos", "missao", "bestiario"]:
			continue
		if tex_mapa == null and id == "mapa":
			continue
		var b := TextureButton.new()
		b.texture_normal = load(UI + ("aba_ativa.png" if id == aba_atual else "aba.png"))
		b.ignore_texture_size = true
		b.stretch_mode = TextureButton.STRETCH_SCALE
		b.custom_minimum_size = Vector2(100, 92)
		b.pressed.connect(func():
			aba_atual = id
			sel_mochila = -1
			_montar_abas()
			_mostrar_aba())
		abas_box.add_child(b)
		var ic := _img("icone_heroi" if id == "atributos" else "icone_" + id)
		ic.position = Vector2(30, 8)
		ic.size = Vector2(40, 40)
		ic.modulate = Color(1.0, 0.88, 0.6) if id == aba_atual else Color(0.85, 0.82, 0.75)
		b.add_child(ic)
		var l := _rotulo(a[1], 17, Color(1.0, 0.9, 0.65) if id == aba_atual else Color(0.82, 0.78, 0.7), false, 4)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.position = Vector2(0, 54)
		l.size = Vector2(100, 26)
		b.add_child(l)
		if id == "atributos" and estado != null and estado.pontos > 0:
			var bola := _rotulo(str(estado.pontos), 18, Color(0.15, 0.08, 0.02), true, 0)
			var fundo := Panel.new()
			var st := StyleBoxFlat.new()
			st.bg_color = Color(1.0, 0.8, 0.3)
			st.set_corner_radius_all(14)
			fundo.add_theme_stylebox_override("panel", st)
			fundo.position = Vector2(70, 2)
			fundo.size = Vector2(28, 28)
			fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(fundo)
			bola.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			bola.size = Vector2(28, 28)
			fundo.add_child(bola)


func _mostrar_aba() -> void:
	for c in conteudo.get_children():
		c.queue_free()
	if rolagem_menu:
		rolagem_menu.scroll_vertical = 0
	match aba_atual:
		"mochila": _aba_mochila()
		"equipamento": _aba_equipamento()
		"atributos": _aba_atributos()
		"missao": _aba_missao()
		"mapa": _aba_mapa()
		"bestiario": _aba_bestiario()
		"controle": _aba_controle()
		"pc": _aba_pc()
		"adm": _aba_adm()
		"som": _aba_som()
		_: _aba_opcoes()
	_focar_no_menu.call_deferred()


func _titulo_aba(pai: Control, t: String) -> void:
	pai.add_child(_rotulo(t, 30, MARFIM, true, 0))


# ---------------------------------------------------------------- Mochila
func _slot_item(it, tam := 88.0, selecionado := false) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(tam, tam)
	c.size = Vector2(tam, tam)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if selecionado:
		var g := _img("brilho")
		g.position = Vector2(-14, -14)
		g.size = Vector2(tam + 28, tam + 28)
		g.modulate = Color(1, 0.85, 0.5, 0.8)
		c.add_child(g)
	var f := _img("slot")
	f.position = Vector2.ZERO
	f.size = Vector2(tam, tam)
	f.modulate = IT.cor(it) if it != null else Color(0.55, 0.5, 0.42, 0.7)
	c.add_child(f)
	if it != null:
		var ic := TextureRect.new()
		ic.texture = IT.icone(it)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ic.position = Vector2(tam * 0.18, tam * 0.18)
		ic.size = Vector2(tam * 0.64, tam * 0.64)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(ic)
		if IT.e_pilha(it):
			ic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			if int(it.get("q", 1)) > 1:
				var q := _rotulo("%d" % int(it["q"]), 20, MARFIM, true, 5)
				q.position = Vector2(tam - 30, tam - 30)
				c.add_child(q)
		if int(it.get("u", 0)) > 0:
			var u := _rotulo("+%d" % int(it["u"]), 16, Color(1, 0.9, 0.5), false, 4)
			u.position = Vector2(tam - 34, 4)
			c.add_child(u)
	return c


func _aba_mochila() -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 26)
	conteudo.add_child(h)
	var esq := VBoxContainer.new()
	esq.add_theme_constant_override("separation", 10)
	h.add_child(esq)
	_titulo_aba(esq, tr("Mochila  %d/24") % estado.mochila.size())
	var g := GridContainer.new()
	g.columns = 6
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	esq.add_child(g)
	for k in 24:
		var it = estado.mochila[k] if k < estado.mochila.size() else null
		var b := Button.new()
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(84, 84)
		b.add_child(_slot_item(it, 84.0, k == sel_mochila))
		if it != null:
			var kk := k
			b.pressed.connect(func():
				sel_mochila = kk
				_mostrar_aba())
		g.add_child(b)
	var dir := VBoxContainer.new()
	dir.custom_minimum_size = Vector2(420, 0)
	dir.add_theme_constant_override("separation", 10)
	h.add_child(dir)
	var linha_ouro := HBoxContainer.new()
	linha_ouro.add_theme_constant_override("separation", 8)
	var io := _img("icone_ouro")
	io.custom_minimum_size = Vector2(32, 32)
	io.modulate = Color(1, 0.82, 0.36)
	linha_ouro.add_child(io)
	linha_ouro.add_child(_rotulo(tr("%d de ouro") % estado.ouro, 24, Color(1, 0.86, 0.45)))
	var ip := _img("icone_pocao")
	ip.custom_minimum_size = Vector2(32, 32)
	ip.modulate = Color(1, 0.5, 0.48)
	linha_ouro.add_child(ip)
	linha_ouro.add_child(_rotulo("%d" % estado.pocoes[0], 24))
	var ipm := _img("icone_pocao")
	ipm.custom_minimum_size = Vector2(32, 32)
	ipm.modulate = Color(0.5, 0.7, 1.0)
	linha_ouro.add_child(ipm)
	linha_ouro.add_child(_rotulo("%d" % estado.pocoes[1], 24))
	dir.add_child(linha_ouro)
	if sel_mochila >= 0 and sel_mochila < estado.mochila.size():
		var it2: Dictionary = estado.mochila[sel_mochila]
		var pilha: bool = IT.e_pilha(it2)
		dir.add_child(_ficha_pilha(it2) if pilha else _ficha_item(it2, estado.equip.get(str(it2["s"]))))
		var i_sel := sel_mochila
		var bts := HBoxContainer.new()
		bts.add_theme_constant_override("separation", 10)
		if not pilha:
			var be := _botao_texto("Equipar", "icone_equipamento", func():
				estado.equipar(i_sel)
				_tocar_som_ui("item", -6.0)
				sel_mochila = -1
				_mostrar_aba())
			be.custom_minimum_size = Vector2(200, 60)
			bts.add_child(be)
		elif str(it2.get("s", "")) == "c":
			var bu := _botao_texto("Usar", "icone_vida", func():
				var curou: float = estado.usar_item(i_sel)
				if curou > 0.0:
					_tocar_som_ui("item", -6.0)
					mostrar_aviso(tr("+%d de vida") % roundi(curou))
					if heroi:
						Efeitos.faiscas(heroi.global_position + Vector3.UP, Color(0.45, 1.0, 0.5), 16, 0.5)
				else:
					mostrar_aviso("A vida já está cheia")
				if i_sel >= estado.mochila.size() or not IT.e_pilha(estado.mochila[i_sel]) or str(estado.mochila[i_sel].get("id", "")) != str(it2.get("id", "")):
					sel_mochila = -1
				_mostrar_aba())
			bu.custom_minimum_size = Vector2(200, 60)
			bts.add_child(bu)
		var bv := _botao_texto(tr("Vender %d") % IT.valor(it2), "icone_ouro", func():
			estado.vender(i_sel)
			sel_mochila = -1
			_mostrar_aba())
		bv.custom_minimum_size = Vector2(200, 60)
		bts.add_child(bv)
		dir.add_child(bts)
	else:
		var info := _rotulo("A mochila está vazia. O que os monstros deixarem cair e as recompensas das missões aparecem aqui." if estado.mochila.is_empty()
			else "Toque num item para ver, usar, equipar ou vender.", 22, Color(0.9, 0.86, 0.78), false, 0)
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.custom_minimum_size = Vector2(400, 0)
		dir.add_child(info)


func _ficha_pilha(it: Dictionary) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	var n := _rotulo(IT.nome(it), 26, MARFIM, true, 5)
	v.add_child(n)
	v.add_child(_rotulo(IT.nome_tipo(str(it["s"])), 20, Color(0.85, 0.8, 0.7), false, 0))
	var d := _rotulo(IT.descricao(it), 21, Color(0.9, 0.86, 0.78), false, 0)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size = Vector2(400, 0)
	v.add_child(d)
	if IT.cura(it) > 0.0 and estado:
		var l := HBoxContainer.new()
		var ic := _img("icone_vida")
		ic.custom_minimum_size = Vector2(26, 26)
		l.add_child(ic)
		l.add_child(_rotulo(tr("Cura  %d de vida") % roundi(float(estado.hp_max) * IT.cura(it)), 22, Color(0.6, 1.0, 0.6), false, 0))
		v.add_child(l)
	return v


func _ficha_item(it: Dictionary, atual) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	var n := _rotulo(IT.nome(it), 26, IT.cor(it), true, 5)
	n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	n.custom_minimum_size = Vector2(400, 0)
	v.add_child(n)
	v.add_child(_rotulo(tr("%s %s · Nível %d") % [tr(IT.nome_tipo(str(it["s"]))), tr(IT.nome_raridade(it)), int(it["l"])], 20, Color(0.85, 0.8, 0.7), false, 0))
	for st in [["atq", "Ataque", IT.atk(it)], ["def", "Defesa", IT.defe(it)], ["vida", "Vida", IT.vida(it)]]:
		if float(st[2]) <= 0.0:
			continue
		var l := HBoxContainer.new()
		var ic := _img("icone_" + st[0])
		ic.custom_minimum_size = Vector2(26, 26)
		l.add_child(ic)
		l.add_child(_rotulo("%s  %d" % [st[1], roundi(float(st[2]))], 22, MARFIM, false, 0))
		v.add_child(l)
	if atual != null:
		var dif: float = IT.pontos(it) - IT.pontos(atual)
		v.add_child(_rotulo(("▲ melhor que o equipado" if dif >= 0 else "▼ pior que o equipado"), 20,
			Color(0.5, 0.95, 0.5) if dif >= 0 else Color(1, 0.5, 0.45), false, 0))
		v.add_child(_rotulo(tr("Equipado: %s") % IT.nome(atual), 18, Color(0.8, 0.76, 0.68), false, 0))
	return v


# ---------------------------------------------------------------- Equipamento
func _aba_equipamento() -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 34)
	conteudo.add_child(h)
	var esq := VBoxContainer.new()
	esq.add_theme_constant_override("separation", 6)
	esq.custom_minimum_size = Vector2(260, 0)
	h.add_child(esq)
	var med := Control.new()
	med.custom_minimum_size = Vector2(220, 220)
	esq.add_child(med)
	var antigo := retrato
	_retrato_redondo(med, Vector2(32, 32), 156)
	retrato = antigo
	var aro := _img("retrato_moldura")
	aro.size = Vector2(220, 220)
	med.add_child(aro)
	esq.add_child(_rotulo(estado.nome, 30, MARFIM, true, 0))
	esq.add_child(_rotulo(tr("%s · Nível %d") % [tr(str(estado.classe.get("nome", ""))), estado.nivel], 22, OURO, false, 0))
	esq.add_child(_rotulo(tr("Facção: %s") % ("Profanados" if estado.faccao == "pro" else "Luminaris"), 20, Color(0.85, 0.8, 0.72), false, 0))
	var bx := Control.new()
	bx.custom_minimum_size = Vector2(240, 24)
	esq.add_child(bx)
	var bxp := _barra(XP_COR, Vector2.ZERO, Vector2(240, 24), bx)
	bxp.valor = float(estado.xp) / maxf(1.0, float(estado.xp_proximo()))
	bxp.mostrado = bxp.valor
	bxp.texto = "XP %d / %d" % [estado.xp, estado.xp_proximo()]
	var meio := VBoxContainer.new()
	meio.add_theme_constant_override("separation", 10)
	h.add_child(meio)
	_titulo_aba(meio, "Equipamento")
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 18)
	g.add_theme_constant_override("v_separation", 12)
	meio.add_child(g)
	for s in [["w", "Arma"], ["h", "Elmo"], ["a", "Armadura"], ["r", "Anel"]]:
		var it = estado.equip.get(s[0])
		var cel := HBoxContainer.new()
		cel.add_theme_constant_override("separation", 10)
		cel.add_child(_slot_item(it, 84.0))
		var t := VBoxContainer.new()
		t.add_child(_rotulo(s[1], 18, Color(0.8, 0.76, 0.68), false, 0))
		var nl := _rotulo(IT.nome(it) if it != null else "(vazio)", 20, IT.cor(it) if it != null else Color(0.6, 0.58, 0.55), false, 0)
		nl.custom_minimum_size = Vector2(170, 0)
		nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.add_child(nl)
		if it != null:
			t.add_child(_rotulo(IT.texto_atributos(it), 16, Color(0.8, 0.8, 0.8), false, 0))
			if s[0] != "w":
				# tocar na peça tira e guarda na mochila (para trocar por outra)
				var bt := Button.new()
				bt.text = "Tirar"
				bt.focus_mode = Control.FOCUS_NONE
				bt.custom_minimum_size = Vector2(90, 34)
				bt.add_theme_font_override("font", fonte_texto)
				bt.add_theme_font_size_override("font_size", 18)
				var slot_s: String = s[0]
				bt.pressed.connect(func():
					if estado.desequipar(slot_s):
						_tocar_som_ui("item", -8.0)
					else:
						mostrar_aviso("A mochila está cheia")
					_mostrar_aba())
				t.add_child(bt)
		cel.add_child(t)
		g.add_child(cel)
	var dir := VBoxContainer.new()
	dir.add_theme_constant_override("separation", 12)
	h.add_child(dir)
	_titulo_aba(dir, "Atributos")
	for st in [["vida", "Vida", "%d" % estado.hp_max, VIDA_COR], ["mana", "Mana", "%d" % estado.mp_max, MANA_COR],
			["def", "Fôlego", "%d" % roundi(estado.folego_max), Color(0.5, 0.85, 0.4)],
			["atq", "Ataque", "%d" % roundi(estado.forca), MARFIM], ["def", "Defesa", "%d" % roundi(estado.defesa), MARFIM],
			["bestiario", "Cartas", "%d" % estado.cartas_unicas(), MARFIM]]:
		var l := HBoxContainer.new()
		l.add_theme_constant_override("separation", 10)
		var ic := _img("icone_" + st[0])
		ic.custom_minimum_size = Vector2(32, 32)
		ic.modulate = st[3]
		l.add_child(ic)
		var nlb := _rotulo(st[1], 24, Color(0.86, 0.82, 0.74), false, 0)
		nlb.custom_minimum_size = Vector2(110, 0)
		l.add_child(nlb)
		l.add_child(_rotulo(st[2], 26, MARFIM, true, 0))
		dir.add_child(l)


# ---------------------------------------------------------------- Atributos (Dark Souls)
# Cada nível ganho dá 1 PONTO. Aqui o jogador escolhe onde gastar (como na fogueira do Dark Souls).
func _aba_atributos() -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 40)
	conteudo.add_child(h)
	# esquerda: nível, XP e pontos
	var esq := VBoxContainer.new()
	esq.add_theme_constant_override("separation", 10)
	esq.custom_minimum_size = Vector2(270, 0)
	h.add_child(esq)
	_titulo_aba(esq, estado.nome)
	esq.add_child(_rotulo(tr("Nível %d") % estado.nivel, 30, OURO, true, 0))
	var bx := Control.new()
	bx.custom_minimum_size = Vector2(250, 24)
	esq.add_child(bx)
	var bxp := _barra(XP_COR, Vector2.ZERO, Vector2(250, 24), bx)
	bxp.cor_atraso = Color(0, 0, 0, 0)
	bxp.valor = float(estado.xp) / maxf(1.0, float(estado.xp_proximo()))
	bxp.mostrado = bxp.valor
	bxp.texto = "XP %d / %d" % [estado.xp, estado.xp_proximo()]
	var pts := _rotulo(tr("Pontos para gastar: %d") % estado.pontos, 24,
		Color(1.0, 0.82, 0.35) if estado.pontos > 0 else Color(0.7, 0.67, 0.6), true, 0)
	esq.add_child(pts)
	var dica := _rotulo("Cada nível que você sobe dá 1 ponto.\nToque no + para fortalecer o herói." if estado.pontos > 0
		else "Derrote inimigos e cumpra missões para subir de nível e ganhar pontos.", 17, Color(0.8, 0.77, 0.7), false, 0)
	dica.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dica.custom_minimum_size = Vector2(260, 0)
	esq.add_child(dica)
	esq.add_child(_rotulo(" ", 8, MARFIM, false, 0))
	for st in [["Vida", "%d" % estado.hp_max, VIDA_COR], ["Fôlego", "%d" % roundi(estado.folego_max), Color(0.55, 0.9, 0.45)],
			["Mana", "%d" % estado.mp_max, MANA_COR], ["Ataque", "%d" % roundi(estado.forca), MARFIM],
			["Defesa", "%d" % roundi(estado.defesa), MARFIM]]:
		var l := HBoxContainer.new()
		var n := _rotulo(st[0], 21, Color(0.84, 0.8, 0.72), false, 0)
		n.custom_minimum_size = Vector2(120, 0)
		l.add_child(n)
		l.add_child(_rotulo(st[1], 23, st[2], true, 0))
		esq.add_child(l)
	# direita: os 8 atributos com o botão +
	var dir := VBoxContainer.new()
	dir.add_theme_constant_override("separation", 6)
	h.add_child(dir)
	_titulo_aba(dir, "Atributos")
	for a in estado.ATRIBUTOS:
		var id: String = a[0]
		var linha := HBoxContainer.new()
		linha.add_theme_constant_override("separation", 12)
		var nome := _rotulo(a[1], 23, MARFIM, true, 0)
		nome.custom_minimum_size = Vector2(170, 0)
		linha.add_child(nome)
		var val := _rotulo(str(estado.atrib(id)), 26, OURO, true, 0)
		val.custom_minimum_size = Vector2(44, 0)
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		linha.add_child(val)
		var mais := Button.new()
		mais.text = "+"
		mais.custom_minimum_size = Vector2(52, 44)
		mais.add_theme_font_size_override("font_size", 28)
		mais.disabled = estado.pontos <= 0
		mais.focus_mode = Control.FOCUS_ALL
		mais.pressed.connect(func():
			if estado.subir_atributo(id):
				_montar_abas()
				_mostrar_aba())
		linha.add_child(mais)
		var o := _rotulo(a[2], 17, Color(0.78, 0.75, 0.68), false, 0)
		o.custom_minimum_size = Vector2(300, 0)
		o.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		linha.add_child(o)
		dir.add_child(linha)


# ---------------------------------------------------------------- Missões
func _aba_missao() -> void:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	conteudo.add_child(v)
	var m: Dictionary = estado.missao_atual()
	if m.is_empty():
		_titulo_aba(v, "Todas as missões cumpridas!")
		return
	var cab := HBoxContainer.new()
	cab.add_theme_constant_override("separation", 12)
	var ic := _img("icone_missao")
	ic.custom_minimum_size = Vector2(48, 48)
	ic.modulate = OURO
	cab.add_child(ic)
	cab.add_child(_rotulo(str(m.get("nome", "")), 34, MARFIM, true, 0))
	v.add_child(cab)
	var faixa := TextureRect.new()
	faixa.texture = load(UI + "faixa.png")
	faixa.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	faixa.stretch_mode = TextureRect.STRETCH_SCALE
	faixa.custom_minimum_size = Vector2(700, 24)
	v.add_child(faixa)
	var lugar := HBoxContainer.new()
	var im := _img("icone_mapa")
	im.custom_minimum_size = Vector2(28, 28)
	lugar.add_child(im)
	lugar.add_child(_rotulo(str(m.get("local", "")), 22, OURO, false, 0))
	v.add_child(lugar)
	if ao_tocar_missao.is_valid() and not teclado.pc:
		var ir := _botao_texto("Caminhada automática", "icone_continuar", func():
			fechar_menu()
			ao_tocar_missao.call(), 54)
		ir.name = "Caminhada"
		lugar.add_child(ir)
	var t := _rotulo(str(m.get("texto", "")), 24, MARFIM, false, 0)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size = Vector2(1000, 0)
	v.add_child(t)
	v.add_child(_rotulo(tr("Objetivo: ") + estado.texto_objetivo(), 24, Color(0.6, 0.92, 1.0), false, 0))
	var rec := HBoxContainer.new()
	rec.add_theme_constant_override("separation", 10)
	rec.add_child(_rotulo("Recompensa:", 22, Color(0.85, 0.8, 0.72), false, 0))
	var io := _img("icone_ouro")
	io.custom_minimum_size = Vector2(28, 28)
	io.modulate = Color(1, 0.82, 0.36)
	rec.add_child(io)
	rec.add_child(_rotulo("%d" % int(m.get("ouro", 0)), 22, Color(1, 0.86, 0.45), false, 0))
	var ix := _img("icone_nivel")
	ix.custom_minimum_size = Vector2(28, 28)
	ix.modulate = XP_COR
	rec.add_child(ix)
	rec.add_child(_rotulo("%d XP" % int(m.get("xp", 0)), 22, XP_COR, false, 0))
	v.add_child(rec)
	if estado.missao > 0:
		var feitas: Array = []
		for k in mini(estado.missao, estado.missoes.size()):
			feitas.append(tr(str(estado.missoes[k].get("nome", ""))))
		var f := _rotulo(tr("Concluídas: ") + ", ".join(feitas), 19, Color(0.7, 0.68, 0.62), false, 0)
		f.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		f.custom_minimum_size = Vector2(1000, 0)
		v.add_child(f)


# ---------------------------------------------------------------- Mapa
class MapaGrande extends Control:
	var tex: Texture2D
	var seta: Texture2D
	var heroi: Node3D
	var fonte: Font
	var marcas: Array = []
	var x0 := 0.0
	var z0 := 0.0
	var lado := 120.0
	var origem := -40.0
	var tam := 200.0

	func _draw() -> void:
		var q := minf(size.x, size.y)
		var r := Rect2((size - Vector2(q, q)) * 0.5, Vector2(q, q))
		var px := tex.get_width() / tam
		var reg := Rect2((x0 - origem) * px, (z0 - origem) * px, lado * px, lado * px)
		draw_texture_rect_region(tex, r, reg)
		draw_rect(r, Color(0.886, 0.769, 0.518), false, 3.0)
		var k := q / lado
		for m in marcas:
			var p: Vector2 = r.position + (Vector2(m[1], m[2]) - Vector2(x0, z0)) * k
			if not r.grow(-10).has_point(p):
				continue
			var w := fonte.get_string_size(m[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
			draw_string_outline(fonte, p - Vector2(w * 0.5, 0), m[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 6, Color(0.1, 0.07, 0.04, 0.9))
			draw_string(fonte, p - Vector2(w * 0.5, 0), m[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 0.95, 0.82))
		var hp: Vector2 = r.position + (Vector2(heroi.global_position.x, heroi.global_position.z) - Vector2(x0, z0)) * k
		draw_set_transform(hp, -heroi.rumo + PI, Vector2.ONE)
		draw_texture_rect(seta, Rect2(Vector2(-16, -16), Vector2(32, 32)), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _aba_mapa() -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 24)
	conteudo.add_child(h)
	var m := MapaGrande.new()
	m.tex = tex_mapa
	m.seta = load(UI + "mapa_seta.png")
	m.heroi = heroi
	m.fonte = fonte_texto
	m.marcas = marcas_mapa
	m.origem = mapa_origem
	m.tam = mapa_tam
	m.x0 = float(mapa_regiao[0])
	m.z0 = float(mapa_regiao[1])
	m.lado = float(mapa_regiao[2])
	m.custom_minimum_size = Vector2(540, 540)
	m.size_flags_vertical = Control.SIZE_EXPAND_FILL
	h.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	h.add_child(v)
	_titulo_aba(v, mapa_titulo)
	var t := _rotulo(mapa_texto, 22, Color(0.88, 0.84, 0.76), false, 0)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size = Vector2(420, 0)
	v.add_child(t)


# ---------------------------------------------------------------- Bestiário
func _aba_bestiario() -> void:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	conteudo.add_child(v)
	_titulo_aba(v, "Bestiário")
	var dados: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/bestiario.json"))
	var maxc := int(dados.get("max_copias", 5))
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 14)
	v.add_child(g)
	for c in dados["cartas"]:
		var id := str(c["id"])
		var n := int(estado.cartas.get(id, 0))
		var mortos := int(estado.abates.get(id, 0)) if estado.abates is Dictionary else 0
		var conhecido := n > 0 or mortos > 0
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", _estilo(Color(1, 1, 1, 0.9 if conhecido else 0.5), 14))
		p.custom_minimum_size = Vector2(262, 120)
		g.add_child(p)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		p.add_child(hb)
		var ic := _img("icone_bestiario" if conhecido else "icone_cadeado")
		ic.custom_minimum_size = Vector2(56, 56)
		ic.modulate = Color.html(str(c.get("cor", "#ffffff"))).lightened(0.2) if conhecido else Color(0.5, 0.5, 0.5)
		hb.add_child(ic)
		var t := VBoxContainer.new()
		hb.add_child(t)
		var nl := _rotulo(str(c["nome"]) if conhecido else "???", 19, Color(1, 0.8, 0.45) if c.get("chefe", false) else MARFIM, true, 0)
		nl.custom_minimum_size = Vector2(170, 0)
		nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.add_child(nl)
		t.add_child(_rotulo(tr("Cartas %d/%d") % [mini(n, maxc), maxc], 18, OURO, false, 0))
		if mortos > 0:
			t.add_child(_rotulo(tr("Derrotados: %d") % mortos, 17, Color(0.8, 0.76, 0.7), false, 0))


# ---------------------------------------------------------------- Controle (bluetooth e mapeamento)
func _estilo_foco() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 0.85, 0.5, 0.08)
	sb.border_color = Color(1.0, 0.82, 0.42)
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(14)
	sb.set_expand_margin_all(3)
	return sb


func _aba_controle() -> void:
	var c = controle
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 30)
	conteudo.add_child(h)
	# esquerda: conexão
	var esq := VBoxContainer.new()
	esq.custom_minimum_size = Vector2(500, 0)
	esq.add_theme_constant_override("separation", 12)
	h.add_child(esq)
	_titulo_aba(esq, "Controle")
	var nome: String = c.nome_controle()
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 10)
	var ic := _img("icone_controle")
	ic.custom_minimum_size = Vector2(52, 52)
	ic.modulate = Color(0.5, 0.95, 0.5) if nome != "" else Color(0.6, 0.58, 0.55)
	linha.add_child(ic)
	var st := _rotulo((tr("Conectado: ") + nome) if nome != "" else "Nenhum controle conectado", 24,
		Color(0.6, 1.0, 0.6) if nome != "" else Color(0.85, 0.8, 0.72), false, 0)
	st.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	st.custom_minimum_size = Vector2(420, 0)
	linha.add_child(st)
	esq.add_child(linha)
	if nome != "":
		esq.add_child(_rotulo("Reconhecido: o automático já funciona." if c.conhecido()
			else "Controle desconhecido: use \"Mapear tudo\".", 20, OURO if c.conhecido() else Color(1, 0.6, 0.45), false, 0))
	esq.add_child(_botao_texto("Abrir o Bluetooth do celular", "icone_bluetooth", func():
		if not c.abrir_bluetooth():
			mostrar_aviso("Abra no celular: Configurações > Bluetooth")))
	var ajuda := _rotulo("Como conectar:\n1. Ligue o controle no modo de parear:\n   Xbox: segure o botão de parear (em cima)\n   PS4/PS5: segure Share/Create + o botão PS\n   8BitDo e outros: veja o manual (quase sempre Start + Y ou X)\n2. No Bluetooth do celular, toque em \"Parear novo dispositivo\"\n   e escolha o controle.\n3. Volte para o jogo: ele aparece aqui sozinho.", 19, Color(0.88, 0.84, 0.76), false, 0)
	ajuda.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ajuda.custom_minimum_size = Vector2(490, 0)
	esq.add_child(ajuda)
	# direita: mapeamento
	var dir := VBoxContainer.new()
	dir.add_theme_constant_override("separation", 8)
	dir.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(dir)
	var topo := HBoxContainer.new()
	topo.add_theme_constant_override("separation", 10)
	var ba := _botao_texto("Automático", "icone_continuar", func(): c.automatico(); mostrar_aviso("Mapeamento automático"), 56)
	ba.custom_minimum_size.x = 210
	topo.add_child(ba)
	var bt := _botao_texto("Mapear tudo", "icone_controle", func(): c.mapear_tudo(), 56)
	bt.custom_minimum_size.x = 210
	topo.add_child(bt)
	dir.add_child(topo)
	dir.add_child(_rotulo(tr("Modo: ") + tr("automático" if c.modo == "automatico" else "normal (do seu jeito)"), 19, OURO, false, 0))
	if c.capturando != "":
		var nome_acao := ""
		for a in c.ACOES:
			if a[0] == c.capturando:
				nome_acao = a[1]
		var aviso_cap := _rotulo(tr("Aperte no controle o botão para:\n") + tr(nome_acao).to_upper(), 26, Color(1.0, 0.86, 0.45), true, 6)
		dir.add_child(aviso_cap)
		dir.add_child(_botao_texto("Cancelar", "icone_fechar", func(): c.cancelar_mapeamento(), 52))
		return
	var rolagem := ScrollContainer.new()
	rolagem.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rolagem.custom_minimum_size = Vector2(0, 360)
	rolagem.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rolagem.follow_focus = true
	dir.add_child(rolagem)
	var lista := VBoxContainer.new()
	lista.add_theme_constant_override("separation", 4)
	lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rolagem.add_child(lista)
	for a in c.ACOES:
		var id: String = a[0]
		var l := HBoxContainer.new()
		var nl := _rotulo(a[1], 21, MARFIM, false, 0)
		nl.custom_minimum_size = Vector2(250, 0)
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.add_child(nl)
		var b := _botao_texto(c.nome_ligacao(c.mapa.get(id, [])), "", func(): _foco_acao = id; c.mapear(id), 46)
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.custom_minimum_size.x = 150
		b.set_meta("acao", id)
		l.add_child(b)
		lista.add_child(l)
	var inv := _botao_texto(tr("Inverter câmera (cima/baixo): ") + tr("sim" if c.inverter_y else "não"), "icone_camera", func():
		c.inverter_y = not c.inverter_y
		c.salvar_opcoes()
		_mostrar_aba(), 46)
	lista.add_child(inv)
	var sens := HBoxContainer.new()
	sens.add_theme_constant_override("separation", 8)
	sens.add_child(_rotulo(tr("Câmera: %d%%") % roundi(c.sensibilidade * 100.0), 21, MARFIM, false, 0))
	for passo in [-0.2, 0.2]:
		var bs := _botao_texto("−" if passo < 0 else "+", "", func():
			c.sensibilidade = clampf(c.sensibilidade + passo, 0.4, 2.4)
			c.salvar_opcoes()
			_mostrar_aba(), 46)
		bs.custom_minimum_size.x = 70
		bs.alignment = HORIZONTAL_ALIGNMENT_CENTER
		sens.add_child(bs)
	lista.add_child(sens)


func _controle_mudou() -> void:
	if menu != null and menu.visible and aba_atual in ["controle", "pc"]:
		_mostrar_aba.call_deferred()


# controle na mão: os botões do menu ganham foco (setas escolhem, A confirma)
func _focar_no_menu() -> void:
	if controle == null or not controle._usou_controle or not menu.visible:
		return
	var primeiro: Control = null
	var preferido: Control = null
	for n in conteudo.find_children("*", "BaseButton", true, false):
		var bb := n as BaseButton
		if not bb.is_visible_in_tree():
			continue
		bb.focus_mode = Control.FOCUS_ALL
		if primeiro == null:
			primeiro = bb
		if _foco_acao != "" and bb.has_meta("acao") and bb.get_meta("acao") == _foco_acao:
			preferido = bb
	if preferido:
		preferido.grab_focus()
	elif primeiro:
		primeiro.grab_focus()


func trocar_aba(d: int) -> void:
	var ids: Array = []
	for a in ABAS:
		var id: String = a[0]
		if estado == null and id in ["mochila", "equipamento", "atributos", "missao", "bestiario"]:
			continue
		if tex_mapa == null and id == "mapa":
			continue
		ids.append(id)
	var i := ids.find(aba_atual)
	aba_atual = ids[posmod(i + d, ids.size())]
	sel_mochila = -1
	_foco_acao = ""
	_montar_abas()
	_mostrar_aba()


# ---------------------------------------------------------------- PC (teclado e mouse)
func _aba_pc() -> void:
	var t = teclado
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 30)
	conteudo.add_child(h)
	var esq := VBoxContainer.new()
	esq.custom_minimum_size = Vector2(500, 0)
	esq.add_theme_constant_override("separation", 10)
	h.add_child(esq)
	_titulo_aba(esq, "Teclado e mouse")
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 10)
	var ic := _img("icone_teclado")
	ic.custom_minimum_size = Vector2(52, 52)
	ic.modulate = Color(0.5, 0.95, 0.5) if t.pc else Color(0.85, 0.8, 0.72)
	linha.add_child(ic)
	var st := _rotulo(tr("Jogando no computador (%s)") % OS.get_name() if t.pc else "Celular: teclado bluetooth também funciona", 22,
		Color(0.6, 1.0, 0.6) if t.pc else Color(0.85, 0.8, 0.72), false, 0)
	st.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	st.custom_minimum_size = Vector2(420, 0)
	linha.add_child(st)
	esq.add_child(linha)
	esq.add_child(_botao_texto(tr("Mouse gira a câmera: ") + tr("sim" if t.mouse_camera else "não"), "icone_camera", func():
		t.mouse_camera = not t.mouse_camera
		t.salvar_opcoes(), 50))
	esq.add_child(_botao_texto(tr("Inverter câmera (cima/baixo): ") + tr("sim" if t.inverter_y else "não"), "icone_lupa", func():
		t.inverter_y = not t.inverter_y
		t.salvar_opcoes(), 50))
	var sens := HBoxContainer.new()
	sens.add_theme_constant_override("separation", 8)
	var ls := _rotulo(tr("Mouse: %d%%") % roundi(t.sensibilidade * 100.0), 22, MARFIM, false, 0)
	ls.custom_minimum_size = Vector2(170, 0)
	sens.add_child(ls)
	for passo in [-0.2, 0.2]:
		var bs := _botao_texto("−" if passo < 0 else "+", "", func():
			t.sensibilidade = clampf(t.sensibilidade + passo, 0.2, 3.0)
			t.salvar_opcoes(), 50)
		bs.custom_minimum_size.x = 70
		bs.alignment = HORIZONTAL_ALIGNMENT_CENTER
		sens.add_child(bs)
	esq.add_child(sens)
	esq.add_child(_botao_texto(tr("Botões de toque na tela: ") + tr("mostrar" if t.botoes_tela else "esconder"), "icone_heroi", func():
		t.botoes_tela = not t.botoes_tela
		t.salvar_opcoes(), 50))
	var ajuda := _rotulo("Clique no jogo para o mouse olhar em volta (o cursor some).\nEsc abre o menu e solta o mouse.", 19, Color(0.88, 0.84, 0.76), false, 0)
	ajuda.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ajuda.custom_minimum_size = Vector2(490, 0)
	esq.add_child(ajuda)
	_coluna_mapeamento(h, t, "tecla")


# lista de ações com a tecla/botão de cada uma; tocar numa troca (serve para controle e teclado)
func _coluna_mapeamento(h: Control, obj, palavra: String) -> void:
	var dir := VBoxContainer.new()
	dir.add_theme_constant_override("separation", 8)
	dir.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(dir)
	var topo := HBoxContainer.new()
	topo.add_theme_constant_override("separation", 10)
	var ba := _botao_texto("Automático", "icone_continuar", func(): obj.automatico(); mostrar_aviso("Mapeamento automático"), 56)
	ba.custom_minimum_size.x = 210
	topo.add_child(ba)
	var bt := _botao_texto("Mapear tudo", "icone_teclado" if palavra == "tecla" else "icone_controle", func(): obj.mapear_tudo(), 56)
	bt.custom_minimum_size.x = 210
	topo.add_child(bt)
	dir.add_child(topo)
	dir.add_child(_rotulo(tr("Modo: ") + tr("automático" if obj.modo == "automatico" else "normal (do seu jeito)"), 19, OURO, false, 0))
	if obj.capturando != "":
		var nome_acao := ""
		for a in obj.ACOES:
			if a[0] == obj.capturando:
				nome_acao = a[1]
		var txt := tr("Aperte a tecla (ou botão do mouse) para:\n" if palavra == "tecla" else "Aperte no controle o botão para:\n") + tr(nome_acao).to_upper()
		dir.add_child(_rotulo(txt, 26, Color(1.0, 0.86, 0.45), true, 6))
		if palavra == "tecla":
			dir.add_child(_rotulo("Esc cancela", 20, Color(0.85, 0.8, 0.72), false, 0))
		else:
			dir.add_child(_botao_texto("Cancelar", "icone_fechar", func(): obj.cancelar_mapeamento(), 52))
		return
	var rolagem := ScrollContainer.new()
	rolagem.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rolagem.custom_minimum_size = Vector2(0, 360)
	rolagem.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rolagem.follow_focus = true
	dir.add_child(rolagem)
	var lista := VBoxContainer.new()
	lista.add_theme_constant_override("separation", 4)
	lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rolagem.add_child(lista)
	for a in obj.ACOES:
		var id: String = a[0]
		var l := HBoxContainer.new()
		var nl := _rotulo(a[1], 21, MARFIM, false, 0)
		nl.custom_minimum_size = Vector2(240, 0)
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.add_child(nl)
		var b := _botao_texto(obj.nome_ligacao(obj.mapa.get(id, [])), "", func(): _foco_acao = id; obj.mapear(id), 46)
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.custom_minimum_size.x = 190 if palavra == "tecla" else 150
		b.set_meta("acao", id)
		l.add_child(b)
		lista.add_child(l)


# ---------------------------------------------------------------- Opções
# ---------------------------------------------------------------- Som: volumes de música e efeitos
func _aba_som() -> void:
	var centro := CenterContainer.new()
	centro.size_flags_vertical = Control.SIZE_EXPAND_FILL
	conteudo.add_child(centro)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 22)
	v.custom_minimum_size = Vector2(620, 0)
	centro.add_child(v)
	var t := _rotulo("Som", 34, MARFIM, true, 0)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	for par in [["geral", "Volume geral"], ["musica", "Música"], ["efeitos", "Efeitos (golpes, passos, vozes)"], ["ambiente", "Ambiente (pássaros, vento, rio)"]]:
		var tipo: String = par[0]
		var linha := VBoxContainer.new()
		linha.add_theme_constant_override("separation", 6)
		var topo := HBoxContainer.new()
		var nome := _rotulo(par[1], 24, MARFIM, false, 0)
		nome.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		topo.add_child(nome)
		var valor := _rotulo("%d%%" % int(Efeitos.volumes.get(tipo, 100)), 24, OURO, true, 0)
		topo.add_child(valor)
		linha.add_child(topo)
		var barra := HSlider.new()
		barra.name = "volume_" + tipo
		barra.min_value = 0
		barra.max_value = 100
		barra.step = 5
		barra.value = int(Efeitos.volumes.get(tipo, 100))
		barra.custom_minimum_size = Vector2(620, 46)
		barra.mouse_filter = Control.MOUSE_FILTER_STOP
		var trilho := StyleBoxFlat.new()
		trilho.bg_color = Color(0.12, 0.09, 0.06)
		trilho.border_color = Color(0.55, 0.42, 0.25)
		trilho.set_border_width_all(2)
		trilho.set_corner_radius_all(8)
		trilho.content_margin_top = 7
		trilho.content_margin_bottom = 7
		var cheio := StyleBoxFlat.new()
		cheio.bg_color = Color(0.95, 0.72, 0.32)
		cheio.set_corner_radius_all(8)
		cheio.content_margin_top = 7
		cheio.content_margin_bottom = 7
		barra.add_theme_stylebox_override("slider", trilho)
		barra.add_theme_stylebox_override("grabber_area", cheio)
		barra.add_theme_stylebox_override("grabber_area_highlight", cheio)
		var bolinha := GradientTexture2D.new()
		bolinha.width = 40
		bolinha.height = 40
		bolinha.fill = GradientTexture2D.FILL_RADIAL
		bolinha.fill_from = Vector2(0.5, 0.5)
		bolinha.fill_to = Vector2(1.0, 0.5)
		var gb := Gradient.new()
		gb.offsets = PackedFloat32Array([0.0, 0.62, 0.7, 1.0])
		gb.colors = PackedColorArray([Color(1.0, 0.93, 0.75), Color(1.0, 0.85, 0.5), Color(0.3, 0.17, 0.05), Color(0.3, 0.17, 0.05, 0.0)])
		bolinha.gradient = gb
		barra.add_theme_icon_override("grabber", bolinha)
		barra.add_theme_icon_override("grabber_highlight", bolinha)
		barra.value_changed.connect(func(x: float):
			Efeitos.mudar_volume(tipo, int(x))
			valor.text = "%d%%" % int(x)
			if tipo == "geral" or tipo == "efeitos":
				_tocar_som_ui("item", -8.0))
		linha.add_child(barra)
		v.add_child(linha)
	v.add_child(_botao_texto("Voltar", "icone_continuar", func():
		aba_atual = "opcoes"
		_mostrar_aba()))


func _aba_adm() -> void:
	var lista := VBoxContainer.new()
	lista.add_theme_constant_override("separation", 12)
	conteudo.add_child(lista)
	_titulo_aba(lista, "ADM • Missões")
	lista.add_child(_rotulo("A mudança será salva no personagem atual.", 23))
	var atual: Dictionary = estado.missao_atual()
	if not atual.is_empty():
		var texto := tr("Completar agora • ") + tr(str(atual["nome"]))
		lista.add_child(_botao_texto(texto, "icone_missao", _confirmar_adm.bind(estado.missao, true)))
	lista.add_child(_rotulo("Ir direto ao início de uma missão", 24))
	for i in estado.missoes.size():
		var nome := str(estado.missoes[i]["nome"])
		lista.add_child(_botao_texto(nome, "icone_missao", _confirmar_adm.bind(i, false)))
	lista.add_child(_botao_texto("Voltar às opções", "icone_continuar", abrir_menu.bind("opcoes")))


func _confirmar_adm(indice: int, concluir: bool) -> void:
	for filho in conteudo.get_children():
		filho.queue_free()
	rolagem_menu.scroll_vertical = 0
	var acao := "Completar " if concluir else "Recomeçar em "
	var lista := VBoxContainer.new()
	lista.add_theme_constant_override("separation", 12)
	conteudo.add_child(lista)
	_titulo_aba(lista, tr(acao) + tr(str(estado.missoes[indice]["nome"])) + "?")
	var aviso := "Você receberá a recompensa." if concluir else "O objetivo atual será substituído. O salto não dá recompensas."
	lista.add_child(_rotulo(aviso, 23))
	lista.add_child(_botao_texto("Cancelar", "icone_continuar", _mostrar_aba))
	lista.add_child(_botao_texto("Confirmar e salvar", "icone_salvar", _aplicar_adm.bind(indice, concluir)))
	_focar_no_menu.call_deferred()


func _aplicar_adm(indice: int, concluir: bool) -> void:
	if _indo or not menu.visible or (concluir and indice != estado.missao):
		return
	var destino: int = indice + 1 if concluir else indice
	var cena := "res://aventura/arinar.tscn"
	if destino == 0:
		cena = "res://aventura/guilda.tscn"
		estado.marcos.erase("acordou")
	else:
		estado.marcos["acordou"] = true
		if not estado.tem_kit():
			estado.receber_kit()
		estado.marcos["kit"] = true
	var partida: bool = destino >= estado.missoes.size() or estado.missoes[destino]["id"] == "partida"
	var ver_cripta: bool = concluir and estado.missoes[indice].has("depois")
	estado.marcos["cripta"] = partida and not ver_cripta
	estado.marcos["cabo_juramento"] = partida and not ver_cripta
	if concluir:
		var feita: Dictionary = estado.concluir_missao()
		ganhar(int(feita.get("xp", 0)), int(feita.get("ouro", 0)))
		cena = str(feita.get("depois", cena))
	else:
		estado.missao = destino
	if destino < estado.missoes.size():
		estado.aceitar_missao()
	fechar_menu()
	ir_para(cena)


func _aba_opcoes() -> void:
	var centro := CenterContainer.new()
	centro.size_flags_vertical = Control.SIZE_EXPAND_FILL
	conteudo.add_child(centro)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.custom_minimum_size = Vector2(460, 0)
	centro.add_child(v)
	var t := _rotulo("Opções", 34, MARFIM, true, 0)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	v.add_child(_botao_texto("Continuar", "icone_continuar", fechar_menu))
	if estado != null:
		v.add_child(_botao_texto("ADM • Missões", "icone_missao", func():
			aba_atual = "adm"
			_mostrar_aba()))
		v.add_child(_botao_texto("Salvar o jogo", "icone_salvar", func():
			estado.salvar()
			fechar_menu()
			mostrar_aviso("Jogo salvo")))
		v.add_child(_botao_texto("Som", "icone_som", func():
			aba_atual = "som"
			_mostrar_aba()))
	var dist: float = camera.braco.spring_length
	var nome_dist := "perto" if dist < 3.3 else ("longe" if dist > 4.2 else "normal")
	v.add_child(_botao_texto(tr("Câmera: ") + tr(nome_dist), "icone_lupa", func():
		camera.braco.spring_length = {"normal": 4.8, "longe": 2.9, "perto": 3.7}[nome_dist]
		_mostrar_aba()))
	var gr := preload("res://aventura/graficos.gd")
	v.add_child(_botao_texto(tr("Gráficos: ") + tr(gr.NOMES[gr.nivel()]), "icone_lupa", func():
		gr.trocar()
		gr.aplicar(get_tree())
		Efeitos.ler_opcoes()
		_mostrar_aba()))
	v.add_child(_botao_texto(tr("Estilo: ") + tr(gr.ESTILOS[gr.estilo()]), "icone_lupa", func():
		gr.trocar_estilo()
		gr.aplicar(get_tree())
		_mostrar_aba()))
	v.add_child(_botao_texto(tr("Shaders: ") + tr("Ligados" if gr.shaders() else "Desligados"), "icone_lupa", func():
		gr.trocar_shaders()
		gr.aplicar(get_tree())
		_mostrar_aba()))
	v.add_child(_botao_texto(tr("Tremor da câmera: ") + tr("Sim" if Efeitos.tremor_ligado else "Não"), "icone_lupa", func():
		Efeitos.trocar_opcao("tremor")
		_mostrar_aba()))
	v.add_child(_botao_texto(tr("Vibração: ") + tr("Sim" if Efeitos.vibracao_ligada else "Não"), "icone_lupa", func():
		Efeitos.trocar_opcao("vibracao")
		_mostrar_aba()))
	for d in destinos:
		var cena: String = d[1]
		v.add_child(_botao_texto(d[0], d[2] if d.size() > 2 else "icone_mapa", func(): _ir(cena)))
	v.add_child(_botao_texto("Tela inicial", "icone_voltar", func(): _ir("res://aventura/inicio.tscn")))


func _ir(cena: String) -> void:
	get_tree().paused = false
	menu.visible = false
	ir_para(cena)


# ================================================================ troca de cena com a tela escurecendo
func _criar_cortina() -> void:
	cortina = ColorRect.new()
	cortina.color = Color(0.02, 0.015, 0.01, 1.0)
	cortina.set_anchors_preset(Control.PRESET_FULL_RECT)
	cortina.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cortina)
	var l := _rotulo("Carregando...", 30, Color(0.9, 0.84, 0.7), true, 0)
	l.name = "texto"
	l.set_anchors_preset(Control.PRESET_CENTER)
	l.offset_left = -200
	l.offset_right = 200
	l.offset_top = -20
	l.offset_bottom = 20
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.visible = false
	cortina.add_child(l)
	if lugar_id != "" and Engine.get_meta("porta_rapida", "") == lugar_id:
		Engine.remove_meta("porta_rapida")
		# Na porta basta revelar a visão de chegada, sem a volta completa da câmera.
		create_tween().tween_property(cortina, "color:a", 0.0, 0.23)
	else:
		_aquecer()


# 13/12: a cena nova só abre quando está rodando liso. Enquanto a cortina está fechada, a câmera dá uma volta
# (o celular prepara os shaders e as texturas de todos os lados: antes isso acontecia enquanto o herói andava,
# com engasgos e coisas aparecendo atrasadas).
func _aquecer() -> void:
	cortina.get_node("texto").visible = true
	cortina.mouse_filter = Control.MOUSE_FILTER_STOP
	if controles:
		controles.process_mode = Node.PROCESS_MODE_DISABLED
	var t0 := Time.get_ticks_msec()
	var lisos := 0
	var ultimo := Time.get_ticks_msec()
	var giro := 0.0
	while true:
		await get_tree().process_frame
		if not is_inside_tree() or _indo:
			return
		var agora := Time.get_ticks_msec()
		var dt := agora - ultimo
		ultimo = agora
		if camera and giro < TAU:
			giro = minf(giro + 0.35, TAU)
			camera.giro_extra = giro
		lisos = lisos + 1 if dt < 45 else 0
		var passou := agora - t0
		if (giro >= TAU and lisos >= 8 and passou > 600) or passou > 6000:
			break
	if camera:
		camera.giro_extra = 0.0
	if controles:
		controles.process_mode = Node.PROCESS_MODE_PAUSABLE
	cortina.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cortina.get_node("texto").visible = false
	var tw := create_tween()
	tw.tween_property(cortina, "color:a", 0.0, 0.6)


func ir_para(cena: String) -> void:
	if _indo:
		return
	if Engine.has_meta("teste_ir_para"):        # testes: só anota para onde ia (não troca de cena)
		Engine.set_meta("teste_ir_para", cena)
		return
	_indo = true
	if lugar_id != "":
		Engine.set_meta("aventura_chegada", lugar_id)
	controles.soltar_tudo()
	controles.process_mode = Node.PROCESS_MODE_DISABLED
	cortina.mouse_filter = Control.MOUSE_FILTER_STOP
	var porta := ""
	if lugar_id == "guilda" and cena == "res://aventura/arinar.tscn":
		porta = "arinar"
	elif lugar_id == "arinar" and cena == "res://aventura/guilda.tscn":
		porta = "guilda"
	var duracao := 0.18 if porta != "" else 0.35
	var tw := create_tween()
	tw.tween_property(cortina, "color:a", 1.0, duracao)
	# a música do lugar some junto com a tela
	for m in get_tree().get_nodes_in_group("musica_cena"):
		tw.parallel().tween_property(m, "volume_db", -40.0, duracao)
	for a in get_tree().get_nodes_in_group("ambiente_cena"):
		a.calar(duracao)
	if porta == "":
		tw.tween_callback(func(): cortina.get_node("texto").visible = true)
		tw.tween_interval(0.05)
	tw.tween_callback(func():
		if porta != "":
			Engine.set_meta("porta_rapida", porta)
		if get_tree().change_scene_to_file(cena) != OK:
			Engine.remove_meta("porta_rapida")
			_indo = false
			controles.process_mode = Node.PROCESS_MODE_PAUSABLE
			cortina.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cortina.color.a = 0.0)


# ================================================================ atualização
# ---------------------------------------------------------------- contador de FPS (quadros por segundo)
var fps_lbl: Label
var _t_fps := 0.0


func _contador_fps() -> void:
	fps_lbl = _rotulo("-- FPS", 20, Color(0.6, 1.0, 0.6), false, 5)
	fps_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	fps_lbl.offset_left = -210
	fps_lbl.offset_right = -100
	fps_lbl.offset_top = 12
	fps_lbl.offset_bottom = 36
	fps_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(fps_lbl)


func _atualizar_fps(d: float) -> void:
	_t_fps += d
	if _t_fps < 0.5:
		return
	_t_fps = 0.0
	var f := Engine.get_frames_per_second()
	fps_lbl.text = "%d FPS" % f
	fps_lbl.add_theme_color_override("font_color", Color(0.6, 1.0, 0.6) if f >= 45 else (Color(1.0, 0.9, 0.45) if f >= 28 else Color(1.0, 0.5, 0.45)))


func _process(_d: float) -> void:
	if fps_lbl:
		_atualizar_fps(_d)
	_atualizar_dia_noite()
	if heroi != null and alvo_painel != null:
		_atualizar_alvo(_d)
	if estado == null or barra_vida == null:
		return
	_exibir_destino(_d)
	barra_vida.valor = estado.hp / maxf(1.0, float(estado.hp_max))
	barra_vida.texto = "%d / %d" % [roundi(estado.hp), estado.hp_max]
	barra_mana.valor = estado.mp / maxf(1.0, float(estado.mp_max))
	barra_mana.texto = "%d / %d" % [roundi(estado.mp), estado.mp_max]
	barra_xp.valor = float(estado.xp) / maxf(1.0, float(estado.xp_proximo()))
	if "vigor" in heroi:
		barra_vigor.valor = clampf(heroi.vigor / heroi.VIGOR_MAX, 0.0, 1.0)
	_contar_ouro(_d)
	_vida_baixa(_d, barra_vida.valor)


# ---------------------------------------------------------------- VIDA BAIXA: borda vermelha pulsando + coração
var _borda: ColorRect
var _t_coracao := 0.0
var _som_coracao: AudioStreamPlayer

func _vida_baixa(d: float, frac: float) -> void:
	var baixa := frac < AJ.VIDA_BAIXA and frac > 0.0
	if _borda == null:
		if not baixa:
			return
		_borda = ColorRect.new()
		_borda.set_anchors_preset(Control.PRESET_FULL_RECT)
		_borda.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sh := Shader.new()
		sh.code = """shader_type canvas_item;
uniform float forca = 0.0;
void fragment() {
	vec2 p = UV - 0.5;
	p.x *= 1.6;
	float v = smoothstep(0.32, 0.78, length(p));
	COLOR = vec4(0.75, 0.02, 0.02, v * forca);
}"""
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("forca", 0.0)
		_borda.material = m
		add_child(_borda)
		move_child(_borda, 0)
		_som_coracao = AudioStreamPlayer.new()
		if ResourceLoader.exists("res://aventura/sons/coracao.wav"):
			_som_coracao.stream = load("res://aventura/sons/coracao.wav")
		_som_coracao.volume_db = -6.0
		add_child(_som_coracao)
	var alvo := 0.0
	if baixa:
		# quanto menos vida, mais forte e mais rápido o coração
		var perigo := 1.0 - frac / AJ.VIDA_BAIXA
		var periodo := lerpf(1.1, 0.6, perigo)
		_t_coracao -= d
		if _t_coracao <= 0.0:
			_t_coracao = periodo
			if _som_coracao.stream:
				_som_coracao.play()
		var pulso := pow(clampf(_t_coracao / periodo, 0.0, 1.0), 3.0)
		alvo = (0.45 + 0.35 * perigo) * (0.65 + 0.35 * pulso)
	var m2: ShaderMaterial = _borda.material
	var atual := float(m2.get_shader_parameter("forca") if m2.get_shader_parameter("forca") != null else 0.0)
	m2.set_shader_parameter("forca", lerpf(atual, alvo, clampf(d * 10.0, 0.0, 1.0)))
	_borda.visible = atual > 0.005 or baixa


# ---------------------------------------------------------------- SUBIU DE NÍVEL (bem marcado)
func _comemorar_nivel(nivel: int) -> void:
	faixa_grande(tr("Nível %d!") % nivel, "Você ganhou 1 ponto: Menu > Atributos", "nivel")
	Efeitos.clarao_tela(Color(1.0, 0.85, 0.45), 0.35, 0.5)
	Efeitos.vibrar(60)
	if heroi:
		Efeitos.clarao(heroi.global_position + Vector3.UP, Color(1.0, 0.85, 0.4), 2.0)
		Efeitos.piscar(heroi.visual, 0.6, 0.7, Color(1.0, 0.85, 0.45))
		for k in 3:
			get_tree().create_timer(0.12 * k).timeout.connect(func():
				if heroi:
					Efeitos.faiscas(heroi.global_position + Vector3.UP * (0.4 + 0.6 * k), Color(1.0, 0.85, 0.4), 16, 1.0))


# o ouro SOBE CONTANDO até o valor novo (gastou: cai direto)
var _ouro_vis := -1.0
var _ouro_vel := 0.0

func _contar_ouro(d: float) -> void:
	if ouro_lbl == null:
		return
	var alvo := float(estado.ouro)
	if _ouro_vis < 0.0 or alvo < _ouro_vis:
		_ouro_vis = alvo
		ouro_lbl.text = str(estado.ouro)
		ouro_lbl.modulate = Color.WHITE
		return
	if _ouro_vis < alvo:
		if _ouro_vel <= 0.0:
			_ouro_vel = maxf((alvo - _ouro_vis) / AJ.CONTADOR_SEG, 8.0)
		_ouro_vis = minf(_ouro_vis + _ouro_vel * d, alvo)
		ouro_lbl.text = str(int(_ouro_vis))
		ouro_lbl.modulate = Color(1.35, 1.25, 1.0)        # brilha enquanto conta
		if _ouro_vis >= alvo:
			_ouro_vel = 0.0
			ouro_lbl.modulate = Color.WHITE


func _mais_ouro(qtd: int) -> void:
	if ouro_lbl == null or qtd <= 0:
		return
	var l := _rotulo("+%d" % qtd, 20, Color(1.0, 0.9, 0.5), false, 6)
	l.position = Vector2(-4.0, -10.0)          # nasce em cima do número e sobe
	ouro_lbl.add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", -34.0, 1.1).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.5).set_delay(0.8)
	tw.tween_callback(l.queue_free)


# inimigo derrotado: XP e ouro (sobe de nível quando enche a barra)
func ganhar(xp: int, ouro: int) -> void:
	if estado == null:
		mostrar_aviso("Inimigo derrotado")
		return
	estado.xp += xp
	estado.ouro += ouro
	_ouro_vel = 0.0
	_mais_ouro(ouro)
	var subiu := false
	while estado.xp >= estado.xp_proximo():
		estado.xp -= estado.xp_proximo()
		estado.nivel += 1
		estado.pontos += 1          # como no Dark Souls: cada nível = 1 ponto para um atributo
		subiu = true
	if subiu:
		estado.calcular()
		estado.hp = estado.hp_max
		_comemorar_nivel(estado.nivel)
	else:
		mostrar_aviso(tr("+%d XP   +%d de ouro") % [xp, ouro])
	if estado.has_signal("mudou"):
		estado.mudou.emit()
	estado.salvar()


# barra do inimigo no alto: o focado, ou o último que apanhou (por alguns segundos)
func _atualizar_alvo(delta: float) -> void:
	var e: Node3D = null
	if "foco" in heroi and heroi.foco != null and is_instance_valid(heroi.foco) and heroi.foco.vivo() \
			and (heroi.foco.fracao_vida() < 0.999 or heroi.foco.t_mostrar > 0.0):
		e = heroi.foco      # como no Dark Souls: a barra do inimigo só aparece depois que ele apanha
	else:
		for x in get_tree().get_nodes_in_group("inimigos"):
			if x.t_mostrar > 0.0 and x.vivo():
				e = x
				break
	if e != null and e.get("e_chefe") == true:
		e = null           # o chefe tem a barra grande embaixo
	if e != null:
		mostrar_alvo(e.nome, e.nivel, e.fracao_vida())
	elif alvo_painel.visible:
		esconder_alvo()


# ================================================================ "VOCÊ MORREU"
func _heroi_morreu() -> void:
	if morte == null:
		morte = Control.new()
		morte.set_anchors_preset(Control.PRESET_FULL_RECT)
		morte.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(morte)
		var faixa := ColorRect.new()
		faixa.color = Color(0, 0, 0, 0.62)
		faixa.set_anchors_preset(Control.PRESET_HCENTER_WIDE)
		faixa.anchor_top = 0.5
		faixa.anchor_bottom = 0.5
		faixa.offset_top = -70
		faixa.offset_bottom = 70
		morte.add_child(faixa)
		var l := _rotulo("VOCÊ MORREU", 86, Color(0.72, 0.1, 0.08), true, 0)
		l.set_anchors_preset(Control.PRESET_FULL_RECT)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
		l.add_theme_constant_override("shadow_offset_y", 4)
		morte.add_child(l)
	morte.visible = true
	morte.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_interval(0.8)
	tw.tween_property(morte, "modulate:a", 1.0, 1.2)
	tw.tween_interval(1.6)
	tw.tween_property(cortina, "color:a", 1.0, 0.6)
	tw.tween_callback(func():
		morte.visible = false
		heroi.reviver()
		get_tree().call_group("inimigos", "_renascer")
		camera.atras_do_heroi())
	tw.tween_property(cortina, "color:a", 0.0, 0.8)


func _botao(nome: String) -> void:
	if nome == "menu":
		if menu.visible:
			fechar_menu()
		else:
			abrir_menu()
	botao.emit(nome)


# ================================================================ PRÓLOGO: cenas, diálogo, interação, quadro de missões
# Cena (diálogo/cutscene): o herói fica parado, os botões somem. cena_iniciar() / cena_terminar().
func cena_iniciar() -> void:
	if heroi and heroi.has_method("cena"):
		heroi.cena(true)
	if controles:
		if controles.has_method("soltar_tudo"):
			controles.soltar_tudo()
		controles.visible = false
		controles.set_process_input(false)
	esconder_interacao()


func cena_terminar() -> void:
	if heroi and heroi.has_method("cena"):
		heroi.cena(false)
	if controles:
		controles.visible = true
		controles.set_process_input(true)


# conversa completa: entra em cena, mostra as falas, sai. Devolve a última escolha.
func conversa(linhas: Array) -> int:
	cena_iniciar()
	var r: int = await dialogo.falar(linhas)
	cena_terminar()
	return r


# ---------------------------------------------------------------- botão de interagir ("Falar", "Ler o quadro")
var _botao_inter: Button
var _acao_inter: Callable
var _texto_inter := ""

func mostrar_interacao(texto: String, acao: Callable) -> void:
	if dialogo and dialogo.ativo:
		return
	if menu and menu.visible:
		return
	if _botao_inter == null:
		_botao_inter = Button.new()
		_botao_inter.focus_mode = Control.FOCUS_NONE
		_botao_inter.add_theme_font_override("font", fonte_titulo)
		_botao_inter.add_theme_font_size_override("font_size", 28)
		_botao_inter.add_theme_color_override("font_color", Color(1.0, 0.9, 0.65))
		for nome_st in ["normal", "hover", "pressed"]:
			var st := StyleBoxFlat.new()
			st.bg_color = {"normal": Color(0.12, 0.08, 0.05, 0.88), "hover": Color(0.25, 0.16, 0.08, 0.92), "pressed": Color(0.42, 0.27, 0.1, 0.95)}[nome_st]
			st.border_color = OURO
			st.set_border_width_all(3)
			st.set_corner_radius_all(16)
			st.content_margin_left = 64
			st.content_margin_right = 26
			_botao_inter.add_theme_stylebox_override(nome_st, st)
		_botao_inter.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		_botao_inter.offset_left = -170
		_botao_inter.offset_right = 170
		_botao_inter.offset_top = -250
		_botao_inter.offset_bottom = -176
		var ic := _img("icone_falar")
		ic.position = Vector2(16, 17)
		ic.size = Vector2(40, 40)
		ic.modulate = OURO
		_botao_inter.add_child(ic)
		_botao_inter.pressed.connect(interagir)
		_botao_inter.grow_horizontal = Control.GROW_DIRECTION_BOTH
		add_child(_botao_inter)
	if _texto_inter != texto or not _botao_inter.visible:
		_texto_inter = texto
		var legenda := tr(texto)
		if teclado and teclado.pc:
			var tecla: String = teclado.nome_ligacao(teclado.mapa.get("interagir", []))
			legenda = "[%s]  %s" % [tr(tecla), legenda]
		_botao_inter.text = legenda
		_botao_inter.visible = true
		_botao_inter.pivot_offset = Vector2(170, 37)
		_botao_inter.scale = Vector2(0.8, 0.8)
		create_tween().tween_property(_botao_inter, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_acao_inter = acao


func esconder_interacao() -> void:
	if _botao_inter:
		_botao_inter.visible = false
	_texto_inter = ""


func interagir() -> void:
	if not _botao_inter or not _botao_inter.is_visible_in_tree() or not _acao_inter.is_valid():
		return
	if _indo or _quadro or (dialogo and dialogo.ativo) or (menu and menu.visible):
		return
	var executar := _acao_inter
	esconder_interacao()
	executar.call()


# ---------------------------------------------------------------- inimigo morto: conta para a missão
func abateu(tipo: String) -> void:
	if estado == null or not estado.has_method("abateu"):
		return
	var antes: int = estado.missao_estado
	_contou(estado.abateu(tipo), antes)
	# o que o monstro deixou cair (carne, couro, cristal, às vezes uma peça de equipamento)
	if estado.has_method("espolio"):
		var caiu: Array = estado.espolio(tipo)
		for k in caiu.size():
			get_tree().create_timer(0.5 + 0.7 * k).timeout.connect(func(): mostrar_aviso("+ " + str(caiu[k])))


# algo que o herói fez e que pode contar para a missão (ex.: "aparo")
func evento(nome: String) -> void:
	if estado == null or not estado.has_method("evento"):
		return
	var antes: int = estado.missao_estado
	_contou(estado.evento(nome), antes)


func _contou(txt: String, antes: int) -> void:
	if txt == "":
		return
	_atualizar_textos()
	if estado.missao_estado != antes:
		faixa_grande("Objetivo cumprido!", estado.texto_objetivo(), "missao")
	else:
		mostrar_aviso(txt)


# ---------------------------------------------------------------- faixa grande no meio da tela (missão aceita/cumprida)
func faixa_grande(titulo: String, sub := "", som := "") -> void:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_CENTER_TOP)
	c.offset_left = -520
	c.offset_right = 520
	c.offset_top = 250
	c.offset_bottom = 400
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	var fundo := ColorRect.new()
	fundo.color = Color(0.05, 0.03, 0.02, 0.72)
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(fundo)
	for y in [0.0, 146.0]:
		var linha := ColorRect.new()
		linha.color = OURO
		linha.position = Vector2(0, y)
		linha.size = Vector2(1040, 3)
		c.add_child(linha)
	var t := _rotulo(titulo, 48, Color(1.0, 0.86, 0.5), true, 8)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.position = Vector2(0, 18)
	t.size = Vector2(1040, 64)
	c.add_child(t)
	if sub != "":
		var s2 := _rotulo(sub, 26, MARFIM, false, 6)
		s2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		s2.position = Vector2(0, 88)
		s2.size = Vector2(1040, 40)
		c.add_child(s2)
	if som != "":
		_tocar_som_ui(som)
	c.pivot_offset = Vector2(520, 75)
	c.scale = Vector2(1.0, 0.0)
	var tw := c.create_tween()
	tw.tween_property(c, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(2.6)
	tw.tween_property(c, "modulate:a", 0.0, 0.6)
	tw.tween_callback(c.queue_free)


var _som_ui: AudioStreamPlayer

func _tocar_som_ui(nome: String, vol := -6.0) -> void:
	var c := "res://aventura/sons/%s.wav" % nome
	if not ResourceLoader.exists(c):
		return
	if _som_ui == null:
		_som_ui = AudioStreamPlayer.new()
		_som_ui.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(_som_ui)
	_som_ui.stream = load(c)
	_som_ui.volume_db = vol
	_som_ui.play()


# ---------------------------------------------------------------- itens recebidos (kit da Mirtes)
func receber_itens(titulo: String, nomes: Array) -> void:
	var c := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.08, 0.06, 0.04, 0.93)
	st.border_color = OURO
	st.set_border_width_all(3)
	st.set_corner_radius_all(14)
	st.content_margin_left = 34
	st.content_margin_right = 34
	st.content_margin_top = 18
	st.content_margin_bottom = 20
	c.add_theme_stylebox_override("panel", st)
	c.set_anchors_preset(Control.PRESET_CENTER)
	c.offset_left = -300
	c.offset_right = 300
	c.offset_top = -170
	c.offset_bottom = 60
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	c.add_child(v)
	var t := _rotulo(titulo, 34, Color(1.0, 0.86, 0.5), true, 6)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	for n in nomes:
		var l := _rotulo("+  " + str(n), 26, MARFIM, false, 4)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	add_child(c)
	_tocar_som_ui("item", -4.0)
	c.pivot_offset = Vector2(300, 115)
	c.scale = Vector2(0.6, 0.6)
	c.modulate.a = 0.0
	var tw := c.create_tween()
	tw.tween_property(c, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(c, "modulate:a", 1.0, 0.2)
	tw.tween_interval(2.8)
	tw.tween_property(c, "modulate:a", 0.0, 0.5)
	tw.tween_callback(c.queue_free)


# ---------------------------------------------------------------- cartão de título em tela preta ("Quinze anos depois...")
var _preto: ColorRect

func tela_preta(ligar: bool, dur := 0.0) -> void:
	if _preto == null:
		_preto = ColorRect.new()
		_preto.color = Color.BLACK
		_preto.set_anchors_preset(Control.PRESET_FULL_RECT)
		_preto.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_preto.z_index = 50
		add_child(_preto)
	_preto.visible = true
	if dur <= 0.0:
		_preto.modulate.a = 1.0 if ligar else 0.0
		_preto.visible = ligar
		return
	var tw := _preto.create_tween()
	tw.tween_property(_preto, "modulate:a", 1.0 if ligar else 0.0, dur)
	if not ligar:
		tw.tween_callback(func(): _preto.visible = false)
	await tw.finished


func cartao_titulo(titulo: String, sub := "", dur := 3.2) -> void:
	tela_preta(true)
	var t := _rotulo(titulo, 56, Color(1.0, 0.88, 0.6), true, 0)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.set_anchors_preset(Control.PRESET_CENTER)
	t.offset_left = -700
	t.offset_right = 700
	t.offset_top = -70
	t.offset_bottom = 0
	t.z_index = 51
	t.modulate.a = 0.0
	add_child(t)
	var s2 := _rotulo(sub, 28, Color(0.85, 0.82, 0.75), false, 0)
	s2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s2.set_anchors_preset(Control.PRESET_CENTER)
	s2.offset_left = -700
	s2.offset_right = 700
	s2.offset_top = 10
	s2.offset_bottom = 60
	s2.z_index = 51
	s2.modulate.a = 0.0
	add_child(s2)
	var tw := create_tween()
	tw.tween_property(t, "modulate:a", 1.0, 0.9)
	tw.tween_property(s2, "modulate:a", 1.0, 0.7)
	tw.tween_interval(dur)
	tw.tween_property(t, "modulate:a", 0.0, 0.6)
	tw.parallel().tween_property(s2, "modulate:a", 0.0, 0.6)
	await tw.finished
	t.queue_free()
	s2.queue_free()


# ---------------------------------------------------------------- QUADRO DE MISSÕES (panfletos)
# A missão atual que precisa ser escolhida no quadro aparece como panfleto que dá para aceitar;
# outros panfletos ficam pregados mas trancados (rank mais alto / em breve), para o quadro parecer vivo.
var _quadro: Control
const PANFLETOS_FUTUROS := [
	["Escolta até Luminaris", "Uma caravana de mercadores precisa de proteção pela Estrada Velha.", "Rank Bronze"],
	["Ervas para a Anciã", "A Mirtes precisa de folhas de Lunária que só brotam na margem do rio.", "Em breve"],
	["O Portão das Almas", "Ninguém volta do Portão. Ninguém deveria ir.", "Proibido"],
]

func abrir_quadro(ao_aceitar: Callable = Callable()) -> void:
	if _quadro != null:
		return
	cena_iniciar()
	_tocar_som_ui("papel", -4.0)
	_quadro = Control.new()
	_quadro.set_anchors_preset(Control.PRESET_FULL_RECT)
	_quadro.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_quadro)
	var escuro := ColorRect.new()
	escuro.color = Color(0, 0, 0, 0.6)
	escuro.set_anchors_preset(Control.PRESET_FULL_RECT)
	_quadro.add_child(escuro)
	# a madeira do quadro
	var tabua := Panel.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.33, 0.21, 0.12)
	st.border_color = Color(0.2, 0.12, 0.06)
	st.set_border_width_all(14)
	st.set_corner_radius_all(8)
	st.shadow_color = Color(0, 0, 0, 0.6)
	st.shadow_size = 18
	tabua.add_theme_stylebox_override("panel", st)
	tabua.set_anchors_preset(Control.PRESET_CENTER)
	tabua.offset_left = -620
	tabua.offset_right = 620
	tabua.offset_top = -330
	tabua.offset_bottom = 330
	_quadro.add_child(tabua)
	var tit := _rotulo("Quadro de Missões", 40, Color(1.0, 0.86, 0.55), true, 8)
	tit.position = Vector2(0, 22)
	tit.size = Vector2(1240, 56)
	tit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tabua.add_child(tit)
	var fechar := _botao_texto("Fechar", "icone_fechar", func(): _fechar_quadro(), 54)
	fechar.position = Vector2(1240 - 210, 16)
	fechar.custom_minimum_size = Vector2(190, 54)
	tabua.add_child(fechar)
	var m: Dictionary = estado.missao_atual() if estado else {}
	var disponivel: bool = estado != null and bool(m.get("quadro", false)) and not estado.falou_missao
	var aceita: bool = estado != null and bool(m.get("quadro", false)) and estado.falou_missao
	var x0 := 40.0
	var lista: Array = []
	if bool(m.get("quadro", false)):
		lista.append([str(m.get("nome", "")), str(m.get("texto", "")), "Novato", "atual"])
	for f in PANFLETOS_FUTUROS:
		lista.append([f[0], f[1], f[2], "trancado"])
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in lista.size():
		var f: Array = lista[i]
		var atual: bool = f[3] == "atual"
		var papel := Panel.new()
		var sp := StyleBoxFlat.new()
		sp.bg_color = Color(0.93, 0.86, 0.7) if atual else Color(0.72, 0.66, 0.55)
		sp.border_color = Color(0.55, 0.42, 0.25)
		sp.set_border_width_all(2)
		sp.shadow_color = Color(0, 0, 0, 0.45)
		sp.shadow_size = 8
		sp.shadow_offset = Vector2(4, 6)
		papel.add_theme_stylebox_override("panel", sp)
		var larg := 330.0 if atual else 250.0
		papel.size = Vector2(larg, 470 if atual else 360)
		papel.position = Vector2(x0, 100 + rng.randf_range(0, 40))
		papel.pivot_offset = papel.size * 0.5
		papel.rotation = deg_to_rad(rng.randf_range(-3.5, 3.5))
		x0 += larg + 34.0
		tabua.add_child(papel)
		# prego
		var prego := ColorRect.new()
		prego.color = Color(0.25, 0.25, 0.28)
		prego.size = Vector2(14, 14)
		prego.position = Vector2(larg * 0.5 - 7, 8)
		papel.add_child(prego)
		var cab := _rotulo("PROCURA-SE" if atual else f[2], 22 if atual else 18, Color(0.55, 0.12, 0.08) if atual else Color(0.35, 0.3, 0.25), true, 0)
		cab.position = Vector2(0, 30)
		cab.size = Vector2(larg, 30)
		cab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		papel.add_child(cab)
		var nome := _rotulo(f[0], 26 if atual else 21, Color(0.18, 0.1, 0.05), true, 0)
		nome.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nome.custom_minimum_size = Vector2(larg - 28, 0)
		nome.position = Vector2(14, 64)
		nome.size = Vector2(larg - 28, 70)
		nome.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		papel.add_child(nome)
		var txt := _rotulo(f[1], 17 if atual else 17, Color(0.22, 0.16, 0.1), false, 0)
		txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		txt.custom_minimum_size = Vector2(larg - 36, 0)
		txt.position = Vector2(18, 128 if atual else 130)
		txt.size = Vector2(larg - 36, 220)
		papel.add_child(txt)
		if atual:
			var rec := _rotulo(tr("Recompensa: %d de ouro · %d XP") % [int(m.get("ouro", 0)), int(m.get("xp", 0))], 18, Color(0.45, 0.25, 0.05), true, 0)
			rec.position = Vector2(10, 352)
			rec.size = Vector2(larg - 20, 26)
			rec.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			papel.add_child(rec)
			if disponivel:
				var b := _botao_texto("Aceitar", "icone_continuar", func():
					estado.aceitar_missao()
					_tocar_som_ui("carimbo", -2.0)
					_carimbo(papel, "ACEITA")
					get_tree().create_timer(1.1).timeout.connect(func():
						_fechar_quadro()
						faixa_grande(tr("Missão aceita: ") + tr(str(m.get("nome", ""))), str(m.get("local", "")), "")
						if ao_aceitar.is_valid():
							ao_aceitar.call()), 54)
				b.position = Vector2(larg * 0.5 - 100, 392)
				b.custom_minimum_size = Vector2(200, 54)
				papel.add_child(b)
			elif aceita:
				_carimbo(papel, "ACEITA", false)
		else:
			var cad := _img("icone_cadeado")
			cad.size = Vector2(46, 46)
			cad.position = Vector2(larg * 0.5 - 23, 300)
			cad.modulate = Color(0.3, 0.25, 0.2, 0.8)
			papel.add_child(cad)
	if lista.size() == len(PANFLETOS_FUTUROS):
		var aviso_q := _rotulo("Nenhum trabalho novo para você hoje.", 22, MARFIM, false, 4)
		aviso_q.position = Vector2(0, 600)
		aviso_q.size = Vector2(1240, 30)
		aviso_q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tabua.add_child(aviso_q)


func _carimbo(papel: Control, texto: String, animar := true) -> void:
	var c := _rotulo(texto, 54, Color(0.75, 0.1, 0.08, 0.85), true, 0)
	c.size = Vector2(papel.size.x, 80)
	c.position = Vector2(0, papel.size.y * 0.42)
	c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.pivot_offset = Vector2(papel.size.x * 0.5, 40)
	c.rotation = deg_to_rad(-14)
	papel.add_child(c)
	if animar:
		c.scale = Vector2(2.2, 2.2)
		c.modulate.a = 0.0
		var tw := c.create_tween()
		tw.tween_property(c, "scale", Vector2.ONE, 0.16).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(c, "modulate:a", 1.0, 0.1)


func _fechar_quadro() -> void:
	if _quadro:
		_quadro.queue_free()
		_quadro = null
	cena_terminar()
	_atualizar_textos()
