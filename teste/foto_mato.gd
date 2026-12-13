extends SceneTree
# Foto no mato (perto do Pasto da Ribeira) depois do carregamento: ver até onde a grama vai.
var f := 0
var pronto := -1
func _initialize() -> void:
	change_scene_to_file("res://aventura/arinar.tscn")
func _process(_d: float) -> bool:
	f += 1
	var c := current_scene
	if c == null or not ("hud" in c) or c.hud == null:
		return f > 4000
	if f == 5:
		c.heroi.global_position = Vector3(92.0, c.altura(92.0, 160.0) + 0.5, 160.0)
		c.heroi.rumo = PI * 0.75
	if pronto < 0 and c.hud.cortina.color.a < 0.05:
		pronto = f
		printerr("MATO cortina abriu no quadro ", f)
	if pronto > 0:
		c.camera.yaw = PI * 0.75 + PI
		c.camera.pitch = -0.18
		c.camera.t_sem_mexer = 0.0
	if pronto > 0 and f - pronto == 30:
		root.get_viewport().get_texture().get_image().save_jpg("/tmp/mato.jpg", 0.85)
		printerr("FOTO MATO OK")
		return true
	return f > 6000
