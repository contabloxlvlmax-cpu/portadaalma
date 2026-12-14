extends Node
# fotos de perto das animações novas: beber poção, olhar para morador, correr, golpe, filtro desenho
const SAVE := preload("res://aventura/save.gd")
const ESTADO := preload("res://aventura/estado.gd")
var cena: Node
func _ready() -> void:
	var pasta := OS.get_environment("SHOTS")
	SAVE.apagar_tudo()
	var e := ESTADO.new()
	e.carregar()
	e.marcos["acordou"] = true
	e.marcos["viu_arinar"] = true
	e.receber_kit()
	e.missao = 5
	e.falou_missao = true
	e.salvar()
	var conf := ConfigFile.new()
	conf.load("user://config.cfg")
	conf.set_value("geral", "estilo", int(OS.get_environment("ESTILO")) if OS.has_environment("ESTILO") else 0)
	conf.save("user://config.cfg")
	cena = load("res://aventura/arinar.tscn").instantiate()
	add_child(cena)
	while cena.hud == null or cena.hud.cortina.color.a > 0.05:
		await get_tree().create_timer(0.2).timeout
	await get_tree().create_timer(1.5).timeout
	var h = cena.heroi
	var cam = cena.camera
	var pre := OS.get_environment("PREFIXO")
	# vista geral
	await _foto(pasta, pre + "a_geral")
	# bebendo, de lado e de perto
	cena.estado.hp = cena.estado.hp_max * 0.5
	h.beber()
	cam.yaw = h.rumo + PI * 0.5
	cam.pitch = -0.08
	cam.braco.spring_length = 2.2
	await get_tree().create_timer(0.55).timeout
	await _foto(pasta, pre + "b_bebendo_lado")
	cam.yaw = h.rumo + PI * 0.15
	await get_tree().create_timer(0.1).timeout
	await _foto(pasta, pre + "c_bebendo_frente")
	await get_tree().create_timer(1.0).timeout
	# olhando a Dalva (feirante)
	var dalva: Node3D = cena.npcs["Dalva, a Feirante"]
	h.global_position = dalva.global_position + Vector3(2.5, 0.3, 0.8)
	h.rumo = atan2(-1.0, -0.2)
	h.visual.rotation.y = h.rumo
	cam.yaw = h.rumo + PI + 0.6
	cam.braco.spring_length = 3.2
	await get_tree().create_timer(1.2).timeout
	await _foto(pasta, pre + "d_olhando_dalva")
	SAVE.apagar_tudo()
	get_tree().quit()
func _foto(pasta: String, nome: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [pasta, nome])
