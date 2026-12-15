extends SceneTree
# Câmera no mezanino da Guilda: gira 360° do lado das grades e da parede e conta os "pulos" (> 0,4 m num quadro).
const SAVE := preload("res://aventura/save.gd")
const ESTADO := preload("res://aventura/estado.gd")
var f := 0
var pulos := 0
var ant := -1.0
var minimo := 99.0
var min_hit := 99.0
var fotos := 0
func _initialize() -> void:
	SAVE.apagar_tudo()
	var e := ESTADO.new()
	e.carregar()
	e.marcos["acordou"] = true
	e.receber_kit()
	e.salvar()
	change_scene_to_file("res://aventura/guilda.tscn")
func _process(_d: float) -> bool:
	f += 1
	var c := current_scene
	if c == null or not ("camera" in c) or c.camera == null:
		return f > 3000
	if f < 30:
		return false
	var cam = c.camera
	if f == 30:
		c.heroi.global_position = c.CAMA_POS + Vector3(-1.0, 0.3, -1.6)
	cam.yaw += 0.025
	cam.pitch = -0.35
	cam.t_sem_mexer = 0.0
	var d: float = cam.cam.position.z
	if f > 45:
		if ant >= 0.0 and absf(d - ant) > 0.4:
			pulos += 1
		minimo = minf(minimo, d)
		min_hit = minf(min_hit, cam.braco.get_hit_length())
	ant = d
	if DisplayServer.get_name() != "headless" and f in [80, 140, 200, 260]:
		root.get_viewport().get_texture().get_image().save_jpg("/tmp/camg_%d.jpg" % fotos, 0.8)
		fotos += 1
	if f == 300:
		printerr("CAMERA pulos bruscos: ", pulos, " | menor distância: ", snappedf(minimo, 0.01), " | menor batida do braço: ", snappedf(min_hit, 0.01), " | herói em ", c.heroi.global_position)
		printerr("TESTE CAMERA ", "OK" if pulos <= 2 else "FALHOU")
		return true
	return false
