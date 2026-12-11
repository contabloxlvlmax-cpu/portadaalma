extends SceneTree
# Abre a vila, vira a câmera para a frente do herói e tira fotos (YAW em graus, env).
var f := 0
var cena: Node
func _initialize() -> void:
	change_scene_to_file("res://aventura/arinar.tscn")
func _process(_d: float) -> bool:
	f += 1
	cena = current_scene
	if cena == null or not ("camera" in cena) or cena.camera == null:
		return false
	var cam = cena.camera
	var h = cena.heroi
	if f == 30:
		h.rumo = 0.0 if "rumo" in h else 0.0
	if f > 30:
		cam.yaw = h.rotation.y + deg_to_rad(float(OS.get_environment("YAW")))
		cam.pitch = -0.12
		cam.t_sem_mexer = 0.0
		if "braco" in cam and cam.braco: cam.braco.spring_length = float(OS.get_environment("DIST")) if OS.get_environment("DIST") != "" else 2.2
	if f == 90:
		root.get_viewport().get_texture().get_image().save_jpg("/tmp/foto_heroi.jpg", 0.88)
		printerr("FOTO OK")
		return true
	return false
