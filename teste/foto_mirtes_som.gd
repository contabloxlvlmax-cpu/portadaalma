extends SceneTree
# Fotos: Mirtes com a "?" (próxima missão esperando) e a tela de Som do menu.
const SAVE := preload("res://aventura/save.gd")
const ESTADO := preload("res://aventura/estado.gd")
var f := 0
var pronto := -1
func _initialize() -> void:
	SAVE.apagar_tudo()
	var e := ESTADO.new()
	e.carregar()
	e.marcos["acordou"] = true
	e.receber_kit()
	e.missao = 2
	e.salvar()
	change_scene_to_file("res://aventura/guilda.tscn")
func _process(_d: float) -> bool:
	f += 1
	var c := current_scene
	if c == null or not ("missoes" in c) or c.missoes == null or c.hud.cortina.color.a > 0.05:
		return f > 6000
	if pronto < 0:
		pronto = f
		var m: Node3D = c.mirtes
		c.heroi.global_position = m.global_position + Vector3(-2.4, 0.3, 2.6)
	var m2: Node3D = c.mirtes
	if f - pronto < 30:
		c.camera.yaw = atan2(c.heroi.global_position.x - m2.global_position.x, c.heroi.global_position.z - m2.global_position.z) + 0.25
		c.camera.pitch = -0.12
		c.camera.t_sem_mexer = 0.0
	if f - pronto == 30:
		root.get_viewport().get_texture().get_image().save_jpg("/tmp/foto_mirtes.jpg", 0.88)
		c.hud.abrir_menu("opcoes")
	if f - pronto == 40:
		c.hud.aba_atual = "som"
		c.hud._mostrar_aba()
	if f - pronto == 50:
		root.get_viewport().get_texture().get_image().save_jpg("/tmp/foto_som.jpg", 0.88)
		printerr("FOTOS OK")
		return true
	return false
