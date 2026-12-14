extends Node
# Soulgate Aventura — EFEITOS DE SENSAÇÃO (autoload "Efeitos", sempre ligado em todas as cenas).
#   Efeitos.parar(0.1)                  hit stop: congela o jogo por um instante (tempo real)
#   Efeitos.lento(0.3, 0.3)             câmera lenta (aparo, contra-ataque); hit stop e câmera lenta não brigam
#   Efeitos.tremer(0.5, dir, soco)      tremor da câmera com direção + "soco" de zoom (respeita a opção)
#   Efeitos.vibrar(40)                  vibra o celular (respeita a opção)
#   Efeitos.faiscas(pos, cor, n)        faíscas / sangue / poeira / clarão: REAPROVEITADOS (pooling), nada é criado na luta
#   Efeitos.piscar(no)                  pisca em branco quem apanhou;  Efeitos.esmagar(visual) "amassa" no impacto
# Opções (Menu > Opções): config [geral] tremor / vibracao (Sim por padrão). Qualidade "Leve" usa metade das partículas.
# Os números de cada golpe ficam em aventura/ajustes_combate.gd.

const AJ := preload("res://aventura/ajustes_combate.gd")
const GR := preload("res://aventura/graficos.gd")

var camera: Node = null            # a câmera do jogo se registra aqui (camera.gd)
var tremor_ligado := true
var vibracao_ligada := true
var _tempos: Array = []            # [fim em ms reais, escala]
var _pools := {}
var _prox := {}
var _tex_brilho: Texture2D
var _shader_flash: Shader
var _mult := 1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	ler_opcoes()
	_montar_som()
	_tex_brilho = _textura_brilho()
	_shader_flash = Shader.new()
	_shader_flash.code = """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled;
uniform vec4 cor : source_color = vec4(1.0);
uniform float forca = 0.0;
void fragment() { ALBEDO = cor.rgb * forca; }
"""
	_pools["faisca"] = _criar_pool(10, _nova_faisca)
	_pools["sangue"] = _criar_pool(6, _novo_sangue)
	_pools["poeira"] = _criar_pool(6, _nova_poeira)
	_pools["clarao"] = _criar_pool(4, _novo_clarao)


func ler_opcoes() -> void:
	var conf := ConfigFile.new()
	conf.load("user://config.cfg")
	tremor_ligado = bool(conf.get_value("geral", "tremor", true))
	vibracao_ligada = bool(conf.get_value("geral", "vibracao", true))
	_mult = 0.5 if GR.nivel() == 2 else 1.0


func trocar_opcao(chave: String) -> bool:
	var conf := ConfigFile.new()
	conf.load("user://config.cfg")
	var v := not bool(conf.get_value("geral", chave, true))
	conf.set_value("geral", chave, v)
	conf.save("user://config.cfg")
	ler_opcoes()
	if chave == "vibracao" and v:
		vibrar(60)
	return v


# ================================================================ TEMPO
func parar(seg: float) -> void:
	_por_tempo(0.03, seg)


func lento(escala: float, seg: float) -> void:
	_por_tempo(escala, seg)


func _por_tempo(escala: float, seg: float) -> void:
	if seg <= 0.0:
		return
	_tempos.append([Time.get_ticks_msec() + int(seg * 1000.0), escala])
	_aplicar_tempo()


func _aplicar_tempo() -> void:
	var agora := Time.get_ticks_msec()
	var escala := 1.0
	var i := _tempos.size() - 1
	while i >= 0:
		if _tempos[i][0] <= agora:
			_tempos.remove_at(i)
		else:
			escala = minf(escala, _tempos[i][1])
		i -= 1
	if not is_equal_approx(Engine.time_scale, escala):
		Engine.time_scale = escala


func _process(delta: float) -> void:
	if not _tempos.is_empty() or Engine.time_scale != 1.0:
		_aplicar_tempo()
	if not _numeros.is_empty():
		_atualizar_numeros(delta)
	if _tela != null and _tela.color.a > 0.0:
		var real := delta / maxf(Engine.time_scale, 0.01)
		_tela.color.a = maxf(_tela.color.a - real * _tela_vel, 0.0)
		_tela.visible = _tela.color.a > 0.0


# ================================================================ CLARÃO NA TELA (aparo, esquiva perfeita)
var _tela: ColorRect
var _tela_vel := 3.0

func clarao_tela(cor: Color, forca: float, dur := 0.22) -> void:
	if forca <= 0.0:
		return
	if _tela == null:
		var cl := CanvasLayer.new()
		cl.layer = 90
		add_child(cl)
		_tela = ColorRect.new()
		_tela.set_anchors_preset(Control.PRESET_FULL_RECT)
		_tela.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cl.add_child(_tela)
	_tela.color = Color(cor.r, cor.g, cor.b, forca)
	_tela_vel = forca / maxf(dur, 0.02)
	_tela.visible = true


# ================================================================ NÚMERO DE DANO QUE SOMA (Dark Souls)
# Um número por inimigo: cada golpe soma no mesmo número (21 -> 42 -> 140) e dá um "pulo";
# some AJ.NUMERO_SOMA_SEG segundos depois do último acerto.
var _numeros := {}
var _fonte_num: Font

func numero_dano(alvo: Node3D, valor: float, forte := false, altura := 2.2) -> void:
	if alvo == null or not is_instance_valid(alvo) or not alvo.is_inside_tree():
		return
	var id := alvo.get_instance_id()
	var n: Dictionary = _numeros.get(id, {})
	if n.is_empty() or not is_instance_valid(n["l"]):
		if _fonte_num == null:
			_fonte_num = load("res://aventura/interface/fontes/AlegreyaSans-ExtraBold.ttf")
		var l := Label3D.new()
		l.font = _fonte_num
		l.font_size = 46
		l.pixel_size = 0.005
		l.outline_size = 12
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.outline_modulate = Color(0.15, 0.04, 0.02)
		l.top_level = true
		alvo.add_child(l)
		n = {"l": l, "soma": 0.0, "t": 0.0, "pulo": 0.0, "alt": altura, "alvo": alvo}
		_numeros[id] = n
	n["soma"] = float(n["soma"]) + valor
	n["t"] = 0.0
	n["pulo"] = 1.0
	var lb: Label3D = n["l"]
	lb.text = str(roundi(float(n["soma"])))
	lb.modulate = Color(1.0, 0.85, 0.35) if forte else Color(1.0, 0.97, 0.9)
	_atualizar_numeros(0.0)


func _atualizar_numeros(delta: float) -> void:
	for id in _numeros.keys():
		var n: Dictionary = _numeros[id]
		var l = n["l"]
		var alvo = n["alvo"]
		if not is_instance_valid(l) or not is_instance_valid(alvo):
			if is_instance_valid(l):
				l.queue_free()
			_numeros.erase(id)
			continue
		n["t"] = float(n["t"]) + delta
		n["pulo"] = move_toward(float(n["pulo"]), 0.0, delta * 7.0)
		var p: float = n["pulo"]
		l.global_position = alvo.global_position + Vector3(0.0, float(n["alt"]) + 0.12 * p, 0.0)
		l.scale = Vector3.ONE * (1.0 + 0.45 * p * p)
		var t: float = n["t"]
		var a := 1.0 if t < AJ.NUMERO_SOMA_SEG else 1.0 - (t - AJ.NUMERO_SOMA_SEG) / 0.5
		l.modulate.a = clampf(a, 0.0, 1.0)
		if a <= 0.0:
			l.queue_free()
			_numeros.erase(id)


# ================================================================ CÂMERA E VIBRAÇÃO
func tremer(forca: float, dir := Vector3.ZERO, soco := 0.0) -> void:
	if not tremor_ligado or camera == null or not is_instance_valid(camera):
		return
	if camera.has_method("tremer_dir"):
		camera.tremer_dir(forca, dir, soco)
	elif camera.has_method("tremer"):
		camera.tremer(forca)


func vibrar(ms: int) -> void:
	if vibracao_ligada and ms > 0 and OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)


# ================================================================ PARTÍCULAS (reaproveitadas)
func faiscas(pos: Vector3, cor: Color, n := 16, forca := 1.0) -> void:
	var p: CPUParticles3D = _pegar("faisca")
	p.global_position = pos
	p.amount = maxi(4, int(n * _mult))
	p.initial_velocity_min = 2.5 * forca
	p.initial_velocity_max = 6.5 * forca
	var g := Gradient.new()
	g.set_color(0, Color(minf(cor.r * 1.8, 3.0), minf(cor.g * 1.8, 3.0), minf(cor.b * 1.8, 3.0), 1.0))
	g.set_color(1, Color(cor, 0.0))
	p.color_ramp = g
	p.restart()


func sangue(pos: Vector3, dir: Vector3, n := 10) -> void:
	var p: CPUParticles3D = _pegar("sangue")
	p.global_position = pos
	p.amount = maxi(3, int(n * _mult))
	p.direction = (dir.normalized() + Vector3.UP * 0.6).normalized() if dir.length() > 0.01 else Vector3.UP
	p.restart()


func poeira(pos: Vector3, n := 10) -> void:
	var p: CPUParticles3D = _pegar("poeira")
	p.global_position = pos
	p.amount = maxi(3, int(n * _mult))
	p.restart()


func clarao(pos: Vector3, cor := Color(1.0, 0.9, 0.7), tam := 1.2) -> void:
	var c: MeshInstance3D = _pegar("clarao")
	c.global_position = pos
	c.visible = true
	var m: StandardMaterial3D = c.material_override
	m.albedo_color = Color(cor.r * 2.2, cor.g * 2.2, cor.b * 2.2, 1.0)
	c.scale = Vector3.ONE * tam * 0.3
	var tw := c.create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(c, "scale", Vector3.ONE * tam, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(m, "albedo_color:a", 0.0, 0.16).set_delay(0.04)
	tw.tween_callback(func(): c.visible = false)


func _criar_pool(n: int, fabrica: Callable) -> Array:
	var lista := []
	for i in n:
		var no: Node3D = fabrica.call()
		add_child(no)
		lista.append(no)
	return lista


func _pegar(tipo: String) -> Node3D:
	var lista: Array = _pools[tipo]
	var i: int = _prox.get(tipo, 0)
	_prox[tipo] = (i + 1) % lista.size()
	return lista[i]


func _base_particula(qtd: int, vida: float, tam: float, aditivo: bool) -> CPUParticles3D:
	var f := CPUParticles3D.new()
	f.emitting = false
	f.one_shot = true
	f.amount = qtd
	f.lifetime = vida
	f.explosiveness = 1.0
	f.local_coords = false
	var qm := QuadMesh.new()
	qm.size = Vector2(tam, tam)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if aditivo:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _tex_brilho
	qm.material = m
	f.mesh = qm
	f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return f


func _nova_faisca() -> Node3D:
	var f := _base_particula(24, 0.42, 0.075, true)
	f.spread = 180.0
	f.gravity = Vector3(0, -9.0, 0)
	f.damping_min = 2.0
	f.damping_max = 4.0
	f.scale_amount_min = 0.4
	f.scale_amount_max = 1.1
	var curva := Curve.new()
	curva.add_point(Vector2(0, 1))
	curva.add_point(Vector2(1, 0.2))
	f.scale_amount_curve = curva
	return f


func _novo_sangue() -> Node3D:
	var f := _base_particula(12, 0.75, 0.09, false)
	f.spread = 35.0
	f.initial_velocity_min = 1.8
	f.initial_velocity_max = 4.2
	f.gravity = Vector3(0, -12.0, 0)
	f.scale_amount_min = 0.5
	f.scale_amount_max = 1.2
	var g := Gradient.new()
	g.set_color(0, Color(0.55, 0.03, 0.03, 1.0))
	g.set_color(1, Color(0.3, 0.0, 0.0, 0.0))
	f.color_ramp = g
	return f


func _nova_poeira() -> Node3D:
	var f := _base_particula(14, 0.7, 0.34, false)
	f.direction = Vector3(0, 1, 0)
	f.spread = 80.0
	f.initial_velocity_min = 0.6
	f.initial_velocity_max = 1.7
	f.gravity = Vector3(0, -0.6, 0)
	f.damping_min = 2.0
	f.damping_max = 3.0
	f.scale_amount_min = 0.5
	f.scale_amount_max = 1.1
	var g := Gradient.new()
	g.set_color(0, Color(0.85, 0.78, 0.65, 0.55))
	g.set_color(1, Color(0.85, 0.8, 0.7, 0.0))
	f.color_ramp = g
	return f


func _novo_clarao() -> Node3D:
	var c := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(1, 1)
	c.mesh = qm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.no_depth_test = true
	m.albedo_texture = _tex_brilho
	c.material_override = m
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	c.visible = false
	return c


# ================================================================ REAÇÃO DE QUEM APANHA
func piscar(no: Node, dur := AJ.FLASH_DUR, forca := AJ.FLASH_FORCA, cor := Color.WHITE) -> void:
	if no == null or not is_instance_valid(no):
		return
	var mat: ShaderMaterial = no.get_meta("_flash") if no.has_meta("_flash") else null
	if mat == null:
		mat = ShaderMaterial.new()
		mat.shader = _shader_flash
		no.set_meta("_flash", mat)
	mat.set_shader_parameter("cor", cor)
	var malhas := no.find_children("*", "MeshInstance3D", true, false)
	for mi in malhas:
		(mi as MeshInstance3D).material_overlay = mat
	var tw := no.create_tween()
	tw.tween_method(func(v: float): mat.set_shader_parameter("forca", v), forca, 0.0, dur)
	tw.tween_callback(func():
		for mi in malhas:
			if is_instance_valid(mi) and (mi as MeshInstance3D).material_overlay == mat:
				(mi as MeshInstance3D).material_overlay = null)


func esmagar(visual: Node3D, forca := AJ.ESMAGAR) -> void:
	# forca > 0 amassa (achata e alarga); < 0 estica (pulo)
	if visual == null or is_zero_approx(forca):
		return
	var base: Vector3 = visual.get_meta("_escala") if visual.has_meta("_escala") else visual.scale
	visual.set_meta("_escala", base)
	visual.scale = base * Vector3(1.0 + forca, 1.0 - forca, 1.0 + forca)
	var tw := visual.create_tween()
	tw.tween_property(visual, "scale", base, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _textura_brilho() -> Texture2D:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var d := Vector2(x - 15.5, y - 15.5).length() / 16.0
			img.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - d, 0.0, 1.0) ** 1.5))
	return ImageTexture.create_from_image(img)



# ================================================================ SOM (13/12/2026): canais Música e Efeitos + volumes salvos
# Todo som novo do jogo cai sozinho no canal certo: música (grupo "musica_cena" ou arquivo musica_*) ou efeitos.
const SONS_PADRAO := {"geral": 100, "musica": 80, "efeitos": 100, "ambiente": 80}
var volumes := {}

func _montar_som() -> void:
	for nome in ["Musica", "Efeitos", "Ambiente"]:
		if AudioServer.get_bus_index(nome) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, nome)
			AudioServer.set_bus_send(i, "Master")
	var conf := ConfigFile.new()
	conf.load("user://config.cfg")
	for k in SONS_PADRAO:
		volumes[k] = int(conf.get_value("som", k, SONS_PADRAO[k]))
	AudioServer.set_bus_mute(0, false)      # o antigo "Som: desligado" não existe mais
	for k in volumes:
		_aplicar_volume(k)
	get_tree().node_added.connect(_som_novo)


func _som_novo(n: Node) -> void:
	if not (n is AudioStreamPlayer or n is AudioStreamPlayer2D or n is AudioStreamPlayer3D):
		return
	if str(n.bus) != "Master":
		return
	var st: AudioStream = n.stream
	var e_musica: bool = n.is_in_group("musica_cena") or (st != null and st.resource_path.get_file().begins_with("musica"))
	var e_amb: bool = st != null and st.resource_path.get_file().begins_with("amb_")
	n.bus = "Musica" if e_musica else ("Ambiente" if e_amb else "Efeitos")


func _aplicar_volume(tipo: String) -> void:
	var i := AudioServer.get_bus_index({"geral": "Master", "musica": "Musica", "efeitos": "Efeitos", "ambiente": "Ambiente"}[tipo])
	if i < 0:
		return
	var v: float = clampf(float(volumes.get(tipo, 100)) / 100.0, 0.0, 1.0)
	AudioServer.set_bus_mute(i, v <= 0.001)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.001)))


func mudar_volume(tipo: String, valor: int) -> void:
	volumes[tipo] = clampi(valor, 0, 100)
	_aplicar_volume(tipo)
	var conf := ConfigFile.new()
	conf.load("user://config.cfg")
	conf.set_value("som", tipo, volumes[tipo])
	conf.save("user://config.cfg")
