extends SceneTree
# Foto do Thalion deitado na cama no começo do prólogo (sem o HUD na frente).
const SAVE := preload("res://aventura/save.gd")
var f := 0
func _initialize() -> void:
	SAVE.apagar_tudo()
	change_scene_to_file("res://aventura/guilda.tscn")
func _process(_d: float) -> bool:
	f += 1
	var c := current_scene
	if c == null or not ("hud" in c) or c.hud == null:
		return f > 3000
	if c.hud.dialogo.ativo:
		f = maxi(f, 10000)
	if f == 10040:
		c.hud.visible = false
		if c.hud.dialogo is CanvasItem or c.hud.dialogo is CanvasLayer: c.hud.dialogo.visible = false
		for n in c.hud.get_children():
			if n is CanvasItem: n.visible = false
	if f == 10044:
		root.get_viewport().get_texture().get_image().save_jpg("/tmp/cama.jpg", 0.85)
		printerr("FOTO CAMA OK")
		return true
	return false
