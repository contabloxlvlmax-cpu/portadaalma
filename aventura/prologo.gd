extends Node3D
# Soulgate Aventura — PRÓLOGO NA VILA (14/12/2026). Vai dentro da vila de Arinar (arinar.gd cria).
# Olha a missão atual e monta o mundo dela:
#   sempre     : Parede dos Nomes (praça), poço (oeste da praça) e o portão da vila (antes da Ponte Velha)
#   lanternas  : noite de festa — lanternas na praça e no rio, moradores na praça, Nina na beira do rio,
#                a lanterna do Teo descendo o rio, a Mirtes na porta da Guilda e o sino tocando sozinho
#   chamas     : noite em chamas — casas pegando fogo, Edgar no portão, Profanados, Carlota na padaria,
#                Nina no poço, o Carrasco de Cinzas na praça, o Roderic entrando na frente do golpe e a fúria
#   partida    : amanhecer — as despedidas no começo da Ponte Velha (precisa ter visto a cripta)
# As falas e os passos estão em data/missoes.json; aqui ficam o cenário, as pessoas e as cenas de cinema.

const PAREDE := Vector2(46.9, 63.2)
const POCO := Vector2(36.0, 64.0)
const PORTAO := Vector2(58.2, 128.0)
const PRACA := Vector2(58.0, 62.0)
const PADARIA_PORTA := Vector2(71.4, 67.3)
const PADARIA_FORA := Vector2(68.6, 66.0)
const NINA_RIO := Vector2(49.5, 137.0)
const NOMES_PAREDE := ["Tobias, o pescador", "Ana Rosa", "Severino", "Lia das Cabras", "Joaquim Ferreiro",
	"Teo", "Mariana", "Velho Abílio", "Clara", "Dito", "Rosa da Ponte", "Gaspar", "Benedita"]
const CASAS_FOGO := [3, 4, 5, 13, 11, 1]
const ALVO_NOITE := 21.3

var vila: Node3D
var estado: RefCounted
var hud: CanvasLayer
var heroi: CharacterBody3D
var camera: Node3D
var missoes: Node

var lugares := {}                 # nome -> Vector3 (missoes.pos_lugar procura aqui primeiro)
var fase := ""
var _passo_visto := Vector2i(-1, -1)
var _feitos := {}
var _hora_trava := -1.0
var _fogos: Array = []           # [OmniLight3D, energia]
var _luzes_festa: Array = []
var _lanternas_rio: Array = []    # [Node3D, progresso, velocidade]
var _profanados: Array = []
var carrasco: Node3D
var _cam: Camera3D
var _t := 0.0
var _musica_luta: AudioStreamPlayer
var _som_fogo: AudioStreamPlayer
var _vinheta: ColorRect
var _furia_t := 0.0
var roderic_caiu := false
var _extras := {}                # moradores criados aqui (Mirtes, Tomás) -> Node3D
var _maca: MeshInstance3D
var _tex_brilho: Texture2D
var _portas_portao: Array = []
var _no_fase: Node3D                # tudo o que a fase monta (some quando a fase muda)


func montar(v: Node3D) -> void:
	vila = v
	estado = v.estado
	hud = v.hud
	heroi = v.heroi
	camera = v.camera
	missoes = v.missoes
	process_priority = 100              # roda depois do ciclo dia/noite (pode travar a hora)
	_tex_brilho = _textura_brilho()
	_parede_dos_nomes()
	_poco()
	_portao()
	_atualizar_fase(true)
	if heroi:
		heroi.morreu.connect(_heroi_morreu)


func _id() -> String:
	return str(estado.missao_atual().get("id", "")) if estado else ""


func _process(delta: float) -> void:
	_t += delta
	if estado == null:
		return
	if _hora_trava >= 0.0 and vila.ciclo:
		vila.ciclo.hora = _hora_trava
	_atualizar_fase(false)
	if fase == "chamas" and vila.env:
		vila.env.fog_light_color = Color(0.62, 0.24, 0.12)
		vila.env.ambient_light_color = vila.env.ambient_light_color.lerp(Color(0.7, 0.35, 0.25), 0.5)
	_mexer_lanternas(delta)
	_tremer_fogos()
	_atualizar_furia(delta)


# ================================================================ fases e passos
func _atualizar_fase(inicio: bool) -> void:
	var id := _id()
	var nova := id if id in ["lanternas", "chamas", "partida"] else ""
	if nova != fase:
		fase = nova
		_montar_fase()
	var p := Vector2i(estado.missao, estado.missao_estado if not estado.precisa_quadro() else -1)
	if p != _passo_visto:
		var antes := _passo_visto
		_passo_visto = p
		_mudou_passo(antes, inicio)


func _montar_fase() -> void:
	if _no_fase:
		_no_fase.queue_free()
	_no_fase = Node3D.new()
	_no_fase.name = "Fase"
	add_child(_no_fase)
	_luzes_festa.clear()
	_lanternas_rio.clear()
	_fogos.clear()
	match fase:
		"lanternas":
			_trava_hora(ALVO_NOITE)
			_festa()
		"chamas":
			_trava_hora(22.4)
			_incendio()
		"partida":
			if not bool(estado.marcos.get("cripta", false)):
				# fechou o jogo no meio da cripta: volta para ela
				hud.ir_para.call_deferred("res://aventura/cripta.tscn")
				return
			_trava_hora(6.2)
			_despedida()


func _trava_hora(h: float) -> void:
	_hora_trava = h
	if vila.ciclo:
		vila.ciclo.hora = h
		if vila.ciclo.has_method("atualizar_agora"):
			vila.ciclo.atualizar_agora()
		elif vila.ciclo.has_method("aplicar"):
			vila.ciclo.aplicar()


func _mudou_passo(antes: Vector2i, inicio: bool) -> void:
	var passo: int = estado.missao_estado
	var falou_quadro: bool = estado.precisa_quadro()
	match fase:
		"lanternas":
			if falou_quadro:
				return
			if antes.y == 2 and passo == 3 and not inicio:
				_cena_lanterna_teo.call_deferred()
			if passo == 4:
				_mostrar_extra("Anciã Mirtes", vila.porta_guilda + vila.porta_normal * 1.2, vila.porta_guilda + vila.porta_normal * 4.0)
			if passo == 5 and not _feitos.has("sino"):
				_cena_sino.call_deferred()
		"chamas":
			_pessoas_chamas(passo)
			if passo == 1:
				_soltar_profanados()
			if passo == 4:
				_soltar_carrasco()
			if antes.y == 0 and passo == 1 and not inicio:
				_edgar_foge()


# ================================================================ cenário que fica sempre
func _parede_dos_nomes() -> void:
	var y: float = vila.altura(PAREDE.x, PAREDE.y)
	var raiz := Node3D.new()
	raiz.name = "ParedeDosNomes"
	add_child(raiz)
	raiz.position = Vector3(PAREDE.x, y, PAREDE.y)
	var para := Vector2(PRACA.x - PAREDE.x, PRACA.y - PAREDE.y).normalized()
	raiz.rotation.y = atan2(para.x, para.y)
	var pedra := StandardMaterial3D.new()
	pedra.albedo_color = Color(0.56, 0.54, 0.5)
	pedra.roughness = 0.95
	var muro := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(3.6, 2.1, 0.45)
	muro.mesh = bm
	muro.material_override = pedra
	muro.position = Vector3(0, 1.05, 0)
	raiz.add_child(muro)
	var topo := MeshInstance3D.new()
	var bt := BoxMesh.new()
	bt.size = Vector3(3.9, 0.2, 0.6)
	topo.mesh = bt
	topo.material_override = pedra
	topo.position = Vector3(0, 2.18, 0)
	raiz.add_child(topo)
	var titulo := Label3D.new()
	titulo.text = "PAREDE DOS NOMES"
	titulo.font_size = 40
	titulo.pixel_size = 0.004
	titulo.modulate = Color(0.25, 0.2, 0.16)
	titulo.outline_size = 0
	titulo.position = Vector3(0, 1.86, 0.235)
	raiz.add_child(titulo)
	var txt := ""
	for i in NOMES_PAREDE.size():
		txt += NOMES_PAREDE[i] + ("\n" if i % 2 == 1 else "      ")
	var nomes := Label3D.new()
	nomes.text = txt
	nomes.font_size = 28
	nomes.pixel_size = 0.0036
	nomes.modulate = Color(0.22, 0.18, 0.15)
	nomes.outline_size = 0
	nomes.line_spacing = 6
	nomes.position = Vector3(0, 0.98, 0.235)
	raiz.add_child(nomes)
	# velas e flores no pé da parede
	for k in 5:
		var vela := _vela(Vector3(-1.4 + k * 0.7, 0.0, 0.42))
		raiz.add_child(vela)
	_colisao_caixa(raiz.global_transform, Vector3(3.6, 2.2, 0.5), Vector3(0, 1.1, 0))
	var frente := Vector3(PAREDE.x + para.x * 1.8, 0, PAREDE.y + para.y * 1.8)
	lugares["Parede dos Nomes"] = Vector3(frente.x, vila.altura(frente.x, frente.z), frente.z)


func _vela(pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	var c := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.035
	cm.bottom_radius = 0.04
	cm.height = 0.18
	c.mesh = cm
	var mc := StandardMaterial3D.new()
	mc.albedo_color = Color(0.95, 0.9, 0.78)
	c.material_override = mc
	c.position.y = 0.09
	n.add_child(c)
	var chama := Sprite3D.new()
	chama.texture = _tex_brilho
	chama.pixel_size = 0.0022
	chama.modulate = Color(1.0, 0.75, 0.35)
	chama.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	chama.shaded = false
	chama.position.y = 0.22
	n.add_child(chama)
	return n


func _poco() -> void:
	var y: float = vila.altura(POCO.x, POCO.y)
	var raiz := Node3D.new()
	raiz.name = "Poco"
	raiz.position = Vector3(POCO.x, y, POCO.y)
	add_child(raiz)
	var pedra := StandardMaterial3D.new()
	pedra.albedo_color = Color(0.5, 0.48, 0.45)
	pedra.roughness = 0.95
	var anel := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.95
	cm.bottom_radius = 1.0
	cm.height = 0.85
	cm.radial_segments = 14
	anel.mesh = cm
	anel.material_override = pedra
	anel.position.y = 0.42
	raiz.add_child(anel)
	var agua := MeshInstance3D.new()
	var ca := CylinderMesh.new()
	ca.top_radius = 0.78
	ca.bottom_radius = 0.78
	ca.height = 0.02
	agua.mesh = ca
	var ma := StandardMaterial3D.new()
	ma.albedo_color = Color(0.04, 0.06, 0.08)
	agua.material_override = ma
	agua.position.y = 0.86
	raiz.add_child(agua)
	var madeira := StandardMaterial3D.new()
	madeira.albedo_color = Color(0.36, 0.24, 0.14)
	for lado in [-1.0, 1.0]:
		var poste := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.14, 1.9, 0.14)
		poste.mesh = bm
		poste.material_override = madeira
		poste.position = Vector3(lado * 0.88, 0.95, 0)
		raiz.add_child(poste)
	var trave := MeshInstance3D.new()
	var bt := BoxMesh.new()
	bt.size = Vector3(2.0, 0.12, 0.12)
	trave.mesh = bt
	trave.material_override = madeira
	trave.position = Vector3(0, 1.85, 0)
	raiz.add_child(trave)
	var telhado := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(2.4, 0.55, 1.3)
	telhado.mesh = pm
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color(0.55, 0.25, 0.18)
	telhado.material_override = mt
	telhado.position = Vector3(0, 2.18, 0)
	raiz.add_child(telhado)
	_colisao_cilindro(raiz.position, 1.0, 1.0)
	lugares["Poço"] = Vector3(POCO.x + 1.6, vila.altura(POCO.x + 1.6, POCO.y + 0.6), POCO.y + 0.6)


func _portao() -> void:
	var y: float = vila.altura(PORTAO.x, PORTAO.y)
	var raiz := Node3D.new()
	raiz.name = "PortaoDaVila"
	raiz.position = Vector3(PORTAO.x, y, PORTAO.y)
	add_child(raiz)
	var madeira := StandardMaterial3D.new()
	madeira.albedo_color = Color(0.33, 0.22, 0.13)
	madeira.roughness = 0.9
	var pedra := StandardMaterial3D.new()
	pedra.albedo_color = Color(0.5, 0.48, 0.44)
	for lado in [-1.0, 1.0]:
		var torre := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.9, 4.2, 0.9)
		torre.mesh = bm
		torre.material_override = pedra
		torre.position = Vector3(lado * 3.4, 2.1, 0)
		raiz.add_child(torre)
		_colisao_caixa(raiz.global_transform, Vector3(0.9, 4.2, 0.9), Vector3(lado * 3.4, 2.1, 0))
		# folha do portão (fechada de dia, aberta na Noite em Chamas)
		var dobra := Node3D.new()
		dobra.position = Vector3(lado * 2.95, 0, 0)
		raiz.add_child(dobra)
		var folha := MeshInstance3D.new()
		var bf := BoxMesh.new()
		bf.size = Vector3(2.9, 3.2, 0.16)
		folha.mesh = bf
		folha.material_override = madeira
		folha.position = Vector3(-lado * 1.45, 1.6, 0)
		dobra.add_child(folha)
		_portas_portao.append([dobra, lado])
	var arco := MeshInstance3D.new()
	var ba := BoxMesh.new()
	ba.size = Vector3(7.7, 0.6, 1.0)
	arco.mesh = ba
	arco.material_override = madeira
	arco.position = Vector3(0, 4.3, 0)
	raiz.add_child(arco)
	# portão aberto (sempre: de dia ele fica aberto também, é uma vila em paz)
	for d in _portas_portao:
		(d[0] as Node3D).rotation.y = float(d[1]) * deg_to_rad(-95.0)
	lugares["Portão da vila"] = Vector3(PORTAO.x, y, PORTAO.y - 3.5)
	var fim := Vector2(58.2, 167.5)
	lugares["Fim da Ponte Velha"] = Vector3(fim.x, vila.altura(fim.x, fim.y), fim.y)
	lugares["Padaria"] = Vector3(PADARIA_FORA.x, vila.altura(PADARIA_FORA.x, PADARIA_FORA.y), PADARIA_FORA.y)
	if vila.porta_guilda != Vector2.ZERO:
		var pg: Vector2 = vila.porta_guilda + vila.porta_normal * 2.0
		lugares["Porta da Guilda"] = Vector3(pg.x, vila.altura(pg.x, pg.y), pg.y)


# ================================================================ moradores (mover, esconder, criar)
func _npc(nome: String) -> Node3D:
	if vila.npcs.has(nome):
		return vila.npcs[nome]
	return null


func _por(nome: String, x: float, z: float, olha: Vector2) -> void:
	var n := _npc(nome)
	if n == null:
		return
	n.visible = true
	n.position = Vector3(x, vila.altura(x, z), z)
	n.rotation.y = atan2(olha.x - x, olha.y - z)
	var col = n.get_meta("colisor", null)
	if col:
		(col as CollisionShape3D).position = n.position + Vector3(0, 0.9, 0)
		(col as CollisionShape3D).disabled = false


func _esconder(nome: String) -> void:
	var n := _npc(nome)
	if n == null:
		return
	n.visible = false
	var col = n.get_meta("colisor", null)
	if col:
		(col as CollisionShape3D).disabled = true


func _criar_extra(nome: String, modelo: String) -> Node3D:
	if _extras.has(nome):
		return _extras[nome]
	if not ResourceLoader.exists(modelo):
		return null
	var no: Node3D = load(modelo).instantiate()
	add_child(no)
	if vila.has_method("_cores_vertice"):
		vila._cores_vertice(no)
	for ap in no.find_children("*", "AnimationPlayer", true, false):
		if (ap as AnimationPlayer).has_animation("idle"):
			(ap as AnimationPlayer).get_animation("idle").loop_mode = Animation.LOOP_LINEAR
			(ap as AnimationPlayer).play("idle")
	var rotulo := Label3D.new()
	rotulo.text = nome
	rotulo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	rotulo.pixel_size = 0.0036
	rotulo.font_size = 34
	rotulo.visibility_range_end = 10.0
	rotulo.outline_size = 10
	rotulo.modulate = Color(1.0, 0.93, 0.6)
	rotulo.outline_modulate = Color(0.1, 0.06, 0.02)
	rotulo.position = Vector3(0, 2.3, 0)
	no.add_child(rotulo)
	var f := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = 0.35
	cs.height = 1.8
	f.shape = cs
	vila.corpo_estatico.add_child(f)
	no.set_meta("colisor", f)
	no.add_to_group("olhavel")
	vila.npcs[nome] = no
	_extras[nome] = no
	no.visible = false
	f.disabled = true
	return no


func _mostrar_extra(nome: String, pos: Vector2, olha: Vector2) -> void:
	var modelo := {"Anciã Mirtes": "res://modelos/moradores/npc_mirtes.glb", "Tomás, o Ferreiro": "res://modelos/moradores/npc_tomas.glb"}
	if not _extras.has(nome):
		_criar_extra(nome, str(modelo.get(nome, "")))
	_por(nome, pos.x, pos.y, olha)


func _animar(nome: String, a: String) -> void:
	var n := _npc(nome)
	if n == null:
		return
	for ap in n.find_children("*", "AnimationPlayer", true, false):
		if (ap as AnimationPlayer).has_animation(a):
			if a == "walk":
				(ap as AnimationPlayer).get_animation(a).loop_mode = Animation.LOOP_LINEAR
			(ap as AnimationPlayer).play(a, 0.2)


# ================================================================ NOITE DAS LANTERNAS
func _festa() -> void:
	# moradores na praça (em roda, olhando para a fonte), a Nina na beira do rio
	var roda := {"Dona Carlota": [55.0, 55.2], "Bóris, o Queijeiro": [64.2, 56.6], "Anselmo, o Padeiro": [66.6, 63.5],
		"Ilma, a Tecelã": [61.5, 70.6], "Dalva, a Feirante": [52.4, 69.0], "Anita": [51.0, 57.6],
		"Vó Zefa": [50.8, 57.0], "Tonho, o Lavrador": [65.0, 69.4], "Mestre Edgar": [56.4, 72.0],
		"Doutor Cardo": [68.0, 59.4], "Clone Orlan": [62.4, 73.2]}
	for nome in roda:
		_por(nome, roda[nome][0], roda[nome][1], PRACA)
	_por("Nina", NINA_RIO.x, NINA_RIO.y, Vector2(NINA_RIO.x + 1.0, 145.0))
	vila.papo_fase = {
		"Anselmo, o Padeiro": "Pão de mel da festa! Um por pessoa. Thalion, você já pegou três. Eu contei.",
		"Vó Zefa": "Na minha época a gente soltava lanterna cantando. Agora ninguém lembra a letra... nem eu.",
		"Dalva, a Feirante": "Nenhuma caravana chegou este mês. A estrada do oeste anda dando voltas, dizem.",
		"Anita": "Um dia eu vou ver as lanternas de Lumen. Dizem que lá o rio fica todo dourado.",
		"Tonho, o Lavrador": "Depois dos javalis, os bichos do pasto andam quietos demais. Não gosto disso.",
		"Mestre Edgar": "...Lanternas. Vinte anos soltando lanternas. E nenhuma nunca voltou, Thalion.",
		"Doutor Cardo": "Noite de festa é noite de dor de barriga. Já separei o chá.",
		"Ilma, a Tecelã": "Bordei mais quatro nomes no Manto este ano. Quatro. A vila está encolhendo.",
		"Clone Orlan": "Eu sou o Orlan original. O outro é que é o clone. Pode anotar.",
		"Guarda Roderic": "Vá para a festa, novato. Eu fico de olho na estrada. Alguém tem que ficar.",
	}
	# burburinho da festa vindo da praça (some longe dela)
	if ResourceLoader.exists("res://aventura/sons/amb_festa.ogg"):
		var som := AudioStreamPlayer3D.new()
		var o: AudioStreamOggVorbis = load("res://aventura/sons/amb_festa.ogg")
		o.loop = true
		som.stream = o
		som.bus = "Ambiente"
		som.unit_size = 14.0
		som.max_distance = 60.0
		som.volume_db = -6.0
		som.position = Vector3(PRACA.x, vila.altura(PRACA.x, PRACA.y) + 2.0, PRACA.y)
		_no_fase.add_child(som)
		som.play()
	# varais de lanternas em volta da praça
	var cores := [Color(1.0, 0.62, 0.25), Color(1.0, 0.82, 0.4), Color(0.95, 0.45, 0.3)]
	var n := 34
	for i in n:
		var a := TAU * i / n
		var r := 12.6
		var x := PRACA.x + cos(a) * r
		var z := PRACA.y + sin(a) * r
		var y: float = vila.altura(x, z) + 3.1 + sin(i * 1.7) * 0.15
		var l := _lanterna_papel(cores[i % 3], 0.16)
		l.position = Vector3(x, y, z)
		_no_fase.add_child(l)
	for i in 6:
		var a := TAU * i / 6.0 + 0.3
		var luz := OmniLight3D.new()
		luz.light_color = Color(1.0, 0.7, 0.4)
		luz.light_energy = 1.3
		luz.omni_range = 11.0
		luz.shadow_enabled = false
		var x := PRACA.x + cos(a) * 10.0
		var z := PRACA.y + sin(a) * 10.0
		luz.position = Vector3(x, vila.altura(x, z) + 3.4, z)
		_no_fase.add_child(luz)
		_luzes_festa.append(luz)
	# lanternas descendo o rio (a correnteza leva para leste)
	for i in 14:
		var l := _lanterna_papel(cores[i % 3], 0.22)
		_no_fase.add_child(l)
		_lanternas_rio.append([l, randf(), randf_range(0.010, 0.016)])
	_mexer_lanternas(0.0)


func _lanterna_papel(cor: Color, tam: float) -> Node3D:
	var raiz := Node3D.new()
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = tam
	sm.height = tam * 2.6
	sm.radial_segments = 8
	sm.rings = 4
	mi.mesh = sm
	var m := StandardMaterial3D.new()
	m.albedo_color = cor
	m.emission_enabled = true
	m.emission = cor
	m.emission_energy_multiplier = 2.2
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	raiz.add_child(mi)
	var brilho := Sprite3D.new()
	brilho.texture = _tex_brilho
	brilho.pixel_size = tam * 0.045
	brilho.modulate = Color(cor.r, cor.g, cor.b, 0.55)
	brilho.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	brilho.shaded = false
	brilho.transparent = true
	raiz.add_child(brilho)
	return raiz


# ponto do rio (0..1 no trecho perto da vila) e altura da água
func _ponto_rio(u: float) -> Vector3:
	var pts: Array = vila.plano["rio"]
	var trecho: Array = []
	for p in pts:
		if float(p[0]) > 20.0 and float(p[0]) < 130.0:
			trecho.append(p)
	if trecho.size() < 2:
		return Vector3(40.0 + u * 80.0, 1.0, 145.0)
	trecho.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	var f := clampf(u, 0.0, 0.999) * (trecho.size() - 1)
	var i := int(f)
	var a: Array = trecho[i]
	var b: Array = trecho[mini(i + 1, trecho.size() - 1)]
	var x := lerpf(float(a[0]), float(b[0]), f - i)
	var z := lerpf(float(a[1]), float(b[1]), f - i)
	var y: float = float(vila.AGUA)
	return Vector3(x, y + 0.12, z)


func _mexer_lanternas(delta: float) -> void:
	for l in _lanternas_rio:
		l[1] = fmod(float(l[1]) + float(l[2]) * delta, 1.0)
		var p := _ponto_rio(float(l[1]))
		var desvio := sin(float(l[2]) * 900.0) * 3.0
		(l[0] as Node3D).position = p + Vector3(0, sin(_t * 1.3 + float(l[2]) * 400.0) * 0.04, desvio)


# a lanterna do Teo: sai da mão da Nina e desce o rio
func _cena_lanterna_teo() -> void:
	_feitos["teo"] = true
	missoes.ocupado = true
	hud.cena_iniciar()
	var l := _lanterna_papel(Color(1.0, 0.85, 0.5), 0.26)
	var nome := Label3D.new()
	nome.text = "Teo"
	nome.font_size = 46
	nome.pixel_size = 0.003
	nome.modulate = Color(0.35, 0.18, 0.08)
	nome.outline_size = 0
	nome.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	nome.no_depth_test = true
	nome.position = Vector3(0, 0.02, 0)
	l.add_child(nome)
	add_child(l)
	var ini := Vector3(NINA_RIO.x + 0.6, vila.altura(NINA_RIO.x, NINA_RIO.y) + 0.9, NINA_RIO.y + 0.6)
	var agua := _ponto_rio(0.0)
	var meio := Vector3(NINA_RIO.x + 1.2, agua.y, NINA_RIO.y + 4.5)
	l.position = ini
	_camera_cena(Vector3(NINA_RIO.x - 4.0, ini.y + 1.6, NINA_RIO.y - 3.5), meio + Vector3(2.0, 0.5, 2.0), 45.0)
	var tw := create_tween()
	tw.tween_property(l, "position", meio, 2.4).set_trans(Tween.TRANS_SINE)
	tw.tween_property(l, "position", meio + Vector3(9.0, 0.0, 2.5), 6.0)
	tw.parallel().tween_property(_cam, "position", _cam.position + Vector3(6.0, 0.6, 0.0), 6.0)
	await get_tree().create_timer(3.0).timeout
	await hud.dialogo.falar([{"q": "Thalion", "t": "Tchau, Teo."}, {"q": "Nina", "t": "...Ele ia rir da gente agora. Dois chorões."}])
	await tw.finished
	_fim_camera()
	l.queue_free()
	hud.cena_terminar()
	missoes.ocupado = false


# o sino toca sozinho e sobe fumaça perto do portão da vila
func _cena_sino() -> void:
	_feitos["sino"] = true
	await get_tree().create_timer(0.6).timeout
	missoes.ocupado = true
	hud.cena_iniciar()
	if ResourceLoader.exists("res://aventura/sons/sino.wav"):
		for k in 3:
			get_tree().create_timer(k * 1.6).timeout.connect(func(): _som_simples("sino", -3.0 - k * 2.0))
	var base := Vector3(PORTAO.x, vila.altura(PORTAO.x, PORTAO.y) + 1.0, PORTAO.y + 2.0)
	var fumaca := _fumaca(base, 4.0)
	fumaca.amount = 30
	fumaca.lifetime = 9.0
	(((fumaca.mesh as QuadMesh).material) as StandardMaterial3D).disable_fog = true
	add_child(fumaca)
	var brilho := MeshInstance3D.new()
	var qb := QuadMesh.new()
	qb.size = Vector2(16, 16)
	var mb := StandardMaterial3D.new()
	mb.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mb.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mb.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mb.albedo_texture = _tex_brilho
	mb.albedo_color = Color(1.0, 0.42, 0.12, 0.85)
	mb.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mb.disable_fog = true
	qb.material = mb
	brilho.mesh = qb
	brilho.position = base + Vector3(0, 3.0, 0)
	add_child(brilho)
	var h := heroi.global_position
	var para := (Vector3(PORTAO.x, h.y, PORTAO.y) - h).normalized()
	_camera_cena(h - para * 3.0 + Vector3(0, 2.0, 0), Vector3(PORTAO.x, base.y + 12.0, PORTAO.y), 46.0)
	await hud.dialogo.falar([
		{"q": "Thalion", "t": "O sino? Quem está tocando o sino a essa hora?"},
		{"q": "Anciã Mirtes", "t": "Ninguém. Ninguém toca o sino na Noite das Lanternas..."},
		{"q": "Anciã Mirtes", "t": "Fumaça. Lá embaixo, no portão da ponte."},
		{"q": "Anciã Mirtes", "t": "Thalion, espere! THALION!"},
	])
	_fim_camera()
	hud.cena_terminar()
	missoes.ocupado = false
	hud.evento("sino")       # termina a Noite das Lanternas: começa a Noite em Chamas
	await missoes.checar_fim()


# ================================================================ NOITE EM CHAMAS
func _incendio() -> void:
	vila.papo_fase = {}
	for nome in vila.npcs.keys():
		_esconder(nome)
	# céu e névoa avermelhados
	if vila.env:
		vila.env.fog_light_color = Color(0.55, 0.22, 0.12)
	for i in CASAS_FOGO:
		if i >= vila.info["casas"].size():
			continue
		var c: Array = vila.info["casas"][i]
		var x := float(c[0])
		var z := float(c[1])
		var topo: float = float(c[5]) + float(c[2]) * 0.5 + 0.2   # c[5] = topo das paredes (c[7] chão + c[6] parede); + telhado
		var ang := deg_to_rad(float(c[4]))
		var eixo := Vector3(sin(ang), 0, cos(ang))       # ao longo do comprimento da casa
		var comp := float(c[3]) * 0.32
		for k in [-1.0, 0.0, 1.0]:
			_no_fase.add_child(_fogo(Vector3(x, topo, z) + eixo * comp * k, 1.0, k == 0.0))
		var fu := _fumaca(Vector3(x, topo + 2.5, z), 1.8)
		(((fu.mesh as QuadMesh).material) as StandardMaterial3D).disable_fog = true
		_no_fase.add_child(fu)
	# brasas no ar pela vila
	var brasas := CPUParticles3D.new()
	brasas.amount = 70
	brasas.lifetime = 5.0
	brasas.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	brasas.emission_box_extents = Vector3(28, 2, 28)
	brasas.direction = Vector3(0.3, 1, 0)
	brasas.spread = 30.0
	brasas.gravity = Vector3(0.4, 0.5, 0)
	brasas.initial_velocity_min = 0.4
	brasas.initial_velocity_max = 1.4
	brasas.scale_amount_min = 0.05
	brasas.scale_amount_max = 0.12
	brasas.mesh = _quad_brilho(Color(1.0, 0.5, 0.15))
	brasas.position = Vector3(PRACA.x, vila.altura(PRACA.x, PRACA.y) + 2.0, PRACA.y + 10.0)
	_no_fase.add_child(brasas)
	if ResourceLoader.exists("res://aventura/sons/amb_fogo.ogg"):
		_som_fogo = AudioStreamPlayer.new()
		var o: AudioStreamOggVorbis = load("res://aventura/sons/amb_fogo.ogg")
		o.loop = true
		_som_fogo.stream = o
		_som_fogo.volume_db = -14.0
		_som_fogo.bus = "Ambiente"
		_no_fase.add_child(_som_fogo)
		_som_fogo.play()


func _pessoas_chamas(passo: int) -> void:
	for nome in vila.npcs.keys():
		_esconder(nome)
	match passo:
		0:
			_por("Mestre Edgar", PORTAO.x, PORTAO.y - 0.8, Vector2(PORTAO.x, PORTAO.y - 10.0))
		2:
			_por("Dona Carlota", PADARIA_PORTA.x, PADARIA_PORTA.y, PADARIA_FORA)
		3:
			_por("Nina", POCO.x + 0.9, POCO.y + 0.9, Vector2(POCO.x + 4.0, POCO.y + 2.0))
		5:
			_deitar_roderic(Vector2(54.6, 58.2))
			_por("Doutor Cardo", 53.4, 59.6, Vector2(54.6, 58.2))
			_mostrar_extra("Anciã Mirtes", Vector2(56.6, 60.2), Vector2(54.6, 58.2))


func _edgar_foge() -> void:
	_por("Mestre Edgar", PORTAO.x, PORTAO.y + 2.0, Vector2(PORTAO.x, PORTAO.y + 20.0))
	_esconder("Mestre Edgar")


func _soltar_profanados() -> void:
	if not _profanados.is_empty():
		return
	var falta: int = 4 - int(estado.missao_prog)
	var pontos := [Vector2(56.0, 132.0), Vector2(61.0, 133.5), Vector2(57.5, 137.0), Vector2(62.5, 129.0)]
	for i in maxi(falta, 0):
		var e: CharacterBody3D = preload("res://aventura/inimigo.gd").new()
		e.nome = "Profanado"
		e.tipo = "profanado"
		e.volta = false
		e.nivel = 6
		e.vida_max = 300.0
		e.dano = 115.0
		e.xp = 120
		e.cor = Color(0.62, 0.42, 0.72)
		var p: Vector2 = pontos[i]
		e.position = Vector3(p.x, vila.altura(p.x, p.y) + 0.3, p.y)
		e.rumo = PI
		vila.add_child(e)
		_profanados.append(e)


func _fogo(pos: Vector3, forca: float, com_luz := true) -> Node3D:
	var raiz := Node3D.new()
	raiz.position = pos
	var p := CPUParticles3D.new()
	p.amount = 32
	p.lifetime = 0.8
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.9, 0.2, 0.9) * forca
	p.direction = Vector3.UP
	p.spread = 8.0
	p.gravity = Vector3(0.3, 3.5, 0)
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 3.8
	p.scale_amount_min = 0.9 * forca
	p.scale_amount_max = 1.7 * forca
	var curva := Curve.new()
	curva.add_point(Vector2(0, 0.5))
	curva.add_point(Vector2(0.25, 1.0))
	curva.add_point(Vector2(1, 0.1))
	p.scale_amount_curve = curva
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.95, 0.6, 1.0))
	g.add_point(0.35, Color(1.0, 0.55, 0.12, 0.95))
	g.set_color(g.get_point_count() - 1, Color(0.7, 0.08, 0.02, 0.0))
	p.color_ramp = g
	var q := _quad_brilho(Color.WHITE)
	q.size = Vector2(1.7, 2.9)
	((q.material) as StandardMaterial3D).disable_fog = true
	p.mesh = q
	raiz.add_child(p)
	# brilho grande e parado atrás das chamas (de longe é ele que mostra que a casa está queimando)
	var halo := MeshInstance3D.new()
	var qh := QuadMesh.new()
	qh.size = Vector2(6.5, 6.5) * forca
	var mh := StandardMaterial3D.new()
	mh.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mh.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mh.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mh.albedo_texture = _tex_brilho
	mh.albedo_color = Color(1.0, 0.38, 0.1, 0.55)
	mh.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mh.disable_fog = true
	qh.material = mh
	halo.mesh = qh
	halo.position.y = 1.2
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	raiz.add_child(halo)
	if com_luz:
		var luz := OmniLight3D.new()
		luz.light_color = Color(1.0, 0.45, 0.15)
		luz.light_energy = 3.4
		luz.omni_range = 15.0
		luz.position.y = 1.2
		raiz.add_child(luz)
		_fogos.append([luz, 3.4, randf() * 10.0])
	return raiz


func _fumaca(pos: Vector3, forca: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = pos
	p.amount = 18
	p.lifetime = 6.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 1.0 * forca
	p.direction = Vector3(0.2, 1, 0)
	p.spread = 10.0
	p.gravity = Vector3(0.35, 0.8, 0)
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 2.5
	p.scale_amount_min = 2.0 * forca
	p.scale_amount_max = 4.0 * forca
	var g := Gradient.new()
	g.set_color(0, Color(0.16, 0.14, 0.13, 0.55))
	g.set_color(1, Color(0.3, 0.28, 0.27, 0.0))
	p.color_ramp = g
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _tex_brilho
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var q := QuadMesh.new()
	q.material = m
	p.mesh = q
	return p


func _quad_brilho(cor: Color) -> QuadMesh:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true
	m.albedo_color = cor
	m.albedo_texture = _tex_brilho
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var q := QuadMesh.new()
	q.material = m
	return q


func _tremer_fogos() -> void:
	for f in _fogos:
		var l: OmniLight3D = f[0]
		var s: float = float(f[2])
		l.light_energy = float(f[1]) * (0.8 + 0.2 * sin(_t * 9.0 + s) + 0.12 * sin(_t * 23.0 + s * 2.0))


# ---------------------------------------------------------------- o Carrasco
func _soltar_carrasco() -> void:
	if carrasco != null:
		return
	carrasco = preload("res://aventura/carrasco.gd").new()
	var p := Vector2(PRACA.x + 1.0, PRACA.y + 9.5)
	carrasco.position = Vector3(p.x, vila.altura(p.x, p.y) + 0.05, p.y)
	carrasco.rumo = -PI * 0.5           # olhando para o oeste (de onde o herói vem, do poço)
	vila.add_child(carrasco)
	carrasco.comecou.connect(_carrasco_comecou)
	carrasco.meio.connect(_cena_roderic)
	carrasco.fugiu.connect(_cena_fuga)


func _carrasco_comecou() -> void:
	if _feitos.has("entrada_carrasco"):
		_musica_de_luta(true)
		return
	_feitos["entrada_carrasco"] = true
	carrasco.set_physics_process(false)
	missoes.ocupado = true
	hud.cena_iniciar()
	_musica_de_luta(true)
	# de baixo para cima: ele é enorme (como o Zelda faz com o que intimida o herói)
	var c := carrasco.global_position
	var para_h := (heroi.global_position - c).normalized()
	_camera_cena(c + para_h * 5.0 + Vector3(0, 0.9, 0), c + Vector3(0, 2.3, 0), 50.0)
	await hud.dialogo.falar([
		{"q": "Carrasco de Cinzas", "t": "Hmmm... cheiro de leite e medo. Então você é o menino do cesto."},
		{"q": "Carrasco de Cinzas", "t": "Quinze anos escondido atrás de uma velha. A lua azul mandou buscar você."},
		{"q": "Thalion", "t": "Você queimou a minha vila."},
		{"q": "Carrasco de Cinzas", "t": "Ainda não toda. Vem."},
	])
	_fim_camera()
	hud.cena_terminar()
	missoes.ocupado = false
	carrasco.set_physics_process(true)


func _cena_roderic() -> void:
	if roderic_caiu:
		return
	roderic_caiu = true
	carrasco.set_physics_process(false)
	missoes.ocupado = true
	hud.cena_iniciar()
	hud.esconder_chefe()
	var c := carrasco.global_position
	var h := heroi.global_position
	var para := (h - c)
	para.y = 0
	para = para.normalized()
	# o Carrasco ergue o machado sobre o Thalion
	carrasco.rumo = atan2(para.x, para.z)
	carrasco.visual.rotation.y = carrasco.rumo
	carrasco._tocar("ch_golpe_cima", 0.55, 0.1, true)
	var meio := c + para * 1.9
	_camera_cena(h + Vector3(para.z, 0, -para.x) * 4.5 + Vector3(0, 1.6, 0), meio + Vector3(0, 1.4, 0), 46.0)
	await hud.dialogo.falar([{"q": "Carrasco de Cinzas", "t": "Chega de brincadeira, menino."}])
	# o Roderic entra correndo na frente
	var nome := "Guarda Roderic"
	var de := h - para * 7.0 + Vector3(para.z, 0, -para.x) * 3.0
	_por(nome, de.x, de.z, Vector2(meio.x, meio.z))
	_animar(nome, "walk")
	var rod := _npc(nome)
	var alvo := Vector3(meio.x, vila.altura(meio.x, meio.z), meio.z)
	var tw := create_tween()
	tw.tween_property(rod, "position", alvo, 0.75)
	await get_tree().create_timer(0.25).timeout
	_falar_rapido("Guarda Roderic", "THALION!")
	await tw.finished
	rod.rotation.y = atan2(c.x - alvo.x, c.z - alvo.z)
	carrasco._tocar("ch_golpe_cima", 1.0, 0.05, false)
	await get_tree().create_timer(0.55).timeout
	carrasco._som("chefe_pancada", 2.0)
	Efeitos.tremer(0.9, para)
	Efeitos.clarao_tela(Color(1.0, 0.3, 0.2), 0.6, 0.35)
	carrasco._faiscas_em(alvo + Vector3.UP * 1.2, Color(1.0, 0.4, 0.2), 40)
	# ele cai
	var tw2 := create_tween()
	tw2.tween_property(rod, "rotation:x", -PI * 0.5, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw2.parallel().tween_property(rod, "position", alvo - para * 1.2 + Vector3(0, 0.25, 0), 0.45)
	_animar(nome, "idle")
	await get_tree().create_timer(1.0).timeout
	var chao := alvo - para * 1.2
	var lado_r := Vector3(para.z, 0, -para.x)
	_camera_cena((h + chao) * 0.5 + lado_r * 4.2 + Vector3(0, 1.9, 0), (h + chao) * 0.5 + Vector3(0, 0.7, 0), 46.0)
	await hud.dialogo.falar([
		{"q": "Thalion", "t": "RODERIC!"},
		{"q": "Guarda Roderic", "t": "...De novo... esse menino... sempre na frente do golpe..."},
		{"q": "Thalion", "t": "Você... VOCÊ NÃO VAI TOCAR EM MAIS NINGUÉM!"},
	])
	_fim_camera()
	_ligar_furia(true)
	hud.cena_terminar()
	missoes.ocupado = false
	carrasco.set_physics_process(true)


func _cena_fuga() -> void:
	missoes.ocupado = true
	hud.cena_iniciar()
	var c := carrasco.global_position
	_camera_cena(c + Vector3(3.5, 1.2, 3.5), c + Vector3(0, 1.6, 0), 46.0)
	await get_tree().create_timer(0.8).timeout
	await hud.dialogo.falar([
		{"q": "Carrasco de Cinzas", "t": "Hah... hah... Esses olhos. Eu já vi esses olhos antes."},
		{"q": "Carrasco de Cinzas", "t": "Ainda não, menino da lua azul. Ainda não."},
	])
	carrasco.sumir()
	for e in _profanados:
		if is_instance_valid(e):
			e.queue_free()
	await get_tree().create_timer(1.4).timeout
	# o rosto do Thalion: os olhos brilham roxo por um instante (a raiva também corrompe)
	var h := heroi.global_position
	var frente := Vector3(sin(heroi.rumo), 0, cos(heroi.rumo))
	_camera_cena(h + frente * 1.35 + Vector3(0, 1.62, 0), h + Vector3(0, 1.58, 0), 32.0)
	var olhos := _olhos_roxos()
	await get_tree().create_timer(1.2).timeout
	get_tree().create_timer(2.0).timeout.connect(func():
		_ligar_furia(false)
		if olhos and is_instance_valid(olhos):
			olhos.queue_free())
	await hud.dialogo.falar([
		{"q": "Thalion", "t": "...Fugiu."},
		{"q": "Thalion", "t": "Roderic. RODERIC!"},
	])
	_fim_camera()
	_musica_de_luta(false)
	hud.cena_terminar()
	missoes.ocupado = false
	carrasco.queue_free()
	carrasco = null
	hud.abateu("carrasco")


func _olhos_roxos() -> Node3D:
	var sks := heroi.find_children("*", "Skeleton3D", true, false)
	if sks.is_empty():
		return null
	var sk := sks[0] as Skeleton3D
	var i := sk.find_bone("Head")
	if i < 0:
		return null
	var ba := BoneAttachment3D.new()
	ba.bone_name = "Head"
	sk.add_child(ba)
	var raiz := Node3D.new()
	ba.add_child(raiz)
	# frente do rosto no espaço do herói -> espaço do osso
	var g := sk.global_transform * sk.get_bone_global_pose(i)
	var frente := Vector3(sin(heroi.rumo), 0, cos(heroi.rumo))
	var lado := Vector3(cos(heroi.rumo), 0, -sin(heroi.rumo))
	for s in [-1.0, 1.0]:
		var olho := Sprite3D.new()
		olho.texture = _tex_brilho
		olho.pixel_size = 0.0016
		olho.modulate = Color(0.75, 0.3, 1.0)
		olho.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		olho.shaded = false
		olho.no_depth_test = true
		var pmundo: Vector3 = g.origin + Vector3.UP * 0.075 + frente * 0.11 + lado * 0.034 * s
		olho.global_transform = Transform3D(Basis.IDENTITY, pmundo)
		raiz.add_child(olho)
		olho.global_position = pmundo
	var luz := OmniLight3D.new()
	luz.light_color = Color(0.7, 0.3, 1.0)
	luz.light_energy = 1.4
	luz.omni_range = 1.2
	raiz.add_child(luz)
	luz.global_position = g.origin + frente * 0.3 + Vector3.UP * 0.07
	Efeitos.clarao_tela(Color(0.6, 0.25, 0.9), 0.25, 0.6)
	return ba


func _deitar_roderic(p: Vector2) -> void:
	_por("Guarda Roderic", p.x, p.y, Vector2(p.x + 1.0, p.y))
	var rod := _npc("Guarda Roderic")
	if rod == null:
		return
	if _maca == null:
		_maca = MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.8, 0.25, 2.0)
		_maca.mesh = bm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.78, 0.74, 0.64)
		_maca.material_override = m
		add_child(_maca)
	_maca.visible = true
	_maca.position = Vector3(p.x, vila.altura(p.x, p.y) + 0.12, p.y)
	_maca.rotation.y = rod.rotation.y
	rod.position.y += 0.34
	rod.rotation.x = -PI * 0.5
	var col = rod.get_meta("colisor", null)
	if col:
		(col as CollisionShape3D).disabled = true


func _ligar_furia(ligar: bool) -> void:
	heroi.furia = ligar
	if ligar:
		hud.letreiro_grande("FÚRIA", Color(1.0, 0.3, 0.2))
		if _vinheta == null:
			var cl := CanvasLayer.new()
			cl.layer = 3
			add_child(cl)
			_vinheta = ColorRect.new()
			_vinheta.set_anchors_preset(Control.PRESET_FULL_RECT)
			_vinheta.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var sh := Shader.new()
			sh.code = """shader_type canvas_item;
uniform float forca = 1.0;
void fragment() {
	vec2 d = UV - vec2(0.5);
	float v = smoothstep(0.28, 0.75, length(d * vec2(1.25, 1.0)));
	COLOR = vec4(0.75, 0.05, 0.02, v * 0.62 * forca);
}"""
			var m := ShaderMaterial.new()
			m.shader = sh
			_vinheta.material = m
			cl.add_child(_vinheta)
		_vinheta.visible = true
	elif _vinheta:
		_vinheta.visible = false


func _atualizar_furia(delta: float) -> void:
	if _vinheta and _vinheta.visible:
		_furia_t += delta
		(_vinheta.material as ShaderMaterial).set_shader_parameter("forca", 0.85 + sin(_furia_t * 5.0) * 0.15)


func _musica_de_luta(ligar: bool) -> void:
	if ligar:
		if _musica_luta == null and ResourceLoader.exists("res://aventura/sons/musica_chefe.ogg"):
			_musica_luta = AudioStreamPlayer.new()
			var o: AudioStreamOggVorbis = load("res://aventura/sons/musica_chefe.ogg")
			o.loop = true
			_musica_luta.stream = o
			_musica_luta.bus = "Musica"
			_musica_luta.volume_db = -8.0
			add_child(_musica_luta)
		if _musica_luta and not _musica_luta.playing:
			_musica_luta.play()
		if vila.musica:
			vila.musica.volume_db = -60.0
	else:
		if _musica_luta:
			var tw := create_tween()
			tw.tween_property(_musica_luta, "volume_db", -50.0, 2.0)
			tw.tween_callback(_musica_luta.stop)


func _heroi_morreu() -> void:
	# o Carrasco volta ao começo; se o Roderic já caiu, a fúria volta quando a luta recomeçar
	if carrasco and is_instance_valid(carrasco) and not carrasco.fugindo:
		carrasco._renascer()
		carrasco.avisou_meio = roderic_caiu
		_feitos.erase("entrada_carrasco")
		_feitos["entrada_carrasco"] = true
	if roderic_caiu:
		get_tree().create_timer(4.0).timeout.connect(func(): if heroi and heroi.estado != "morto": _ligar_furia(true))


# ================================================================ AMANHECER: A PARTIDA
func _despedida() -> void:
	vila.papo_fase = {}
	for nome in vila.npcs.keys():
		_esconder(nome)
	var olha := Vector2(58.2, 124.0)
	_por("Dona Carlota", 54.4, 131.0, olha)
	_por("Nina", 61.8, 131.4, olha)
	_mostrar_extra("Tomás, o Ferreiro", Vector2(52.6, 127.6), olha)
	_deitar_roderic(Vector2(64.6, 126.6))
	_por("Anita", 66.4, 128.6, Vector2(64.6, 126.6))
	_mostrar_extra("Anciã Mirtes", Vector2(58.2, 133.6), olha)
	vila.papo_fase = {
		"Anita": "Treinar todo dia... Tá. Mas quando ele voltar, eu vou na próxima.",
	}
	# chegou da cripta: começa no alto da rua, olhando para a ponte
	if Engine.has_meta("veio_da_cripta"):
		Engine.remove_meta("veio_da_cripta")
		var p := Vector3(58.6, 0, 118.0)
		heroi.global_position = Vector3(p.x, vila.altura(p.x, p.z) + 0.2, p.z)
		heroi.rumo = PI
		if camera and camera.has_method("atras_do_heroi"):
			camera.atras_do_heroi()
		_cartao_e_volta.call_deferred("Amanhecer", "Arinar, depois do fogo")


func _cartao_e_volta(t: String, sub: String) -> void:
	hud.cena_iniciar()
	await hud.cartao_titulo(t, sub, 2.4)
	hud.tela_preta(false, 1.2)
	hud.cena_terminar()


# ================================================================ câmera de cinema e ajudantes
func _camera_cena(pos: Vector3, olha: Vector3, fov: float) -> void:
	if _cam == null:
		_cam = Camera3D.new()
		vila.add_child(_cam)
	_cam.fov = fov
	_cam.global_position = pos
	_cam.look_at(olha)
	_cam.current = true


func _fim_camera() -> void:
	if _cam:
		_cam.queue_free()
		_cam = null
	if camera and "cam" in camera and camera.cam:
		camera.cam.current = true


func _falar_rapido(quem: String, t: String) -> void:
	if hud.has_method("mostrar_aviso"):
		hud.mostrar_aviso(quem.split(",")[0] + ": " + t)


func _som_simples(nome: String, db: float) -> void:
	var s := AudioStreamPlayer.new()
	s.stream = load("res://aventura/sons/%s.wav" % nome)
	s.volume_db = db
	s.bus = "Efeitos"
	add_child(s)
	s.play()
	s.finished.connect(s.queue_free)


func _colisao_caixa(base: Transform3D, tam: Vector3, local: Vector3) -> void:
	var f := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = tam
	f.shape = b
	f.transform = base * Transform3D(Basis.IDENTITY, local)
	vila.corpo_estatico.add_child(f)


func _colisao_cilindro(pos: Vector3, r: float, h: float) -> void:
	var f := CollisionShape3D.new()
	var c := CylinderShape3D.new()
	c.radius = r
	c.height = h
	f.shape = c
	f.position = pos + Vector3(0, h * 0.5, 0)
	vila.corpo_estatico.add_child(f)


func _textura_brilho() -> Texture2D:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var d := Vector2(x - 31.5, y - 31.5).length() / 32.0
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a))
	return ImageTexture.create_from_image(img)
