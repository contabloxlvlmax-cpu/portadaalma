extends SceneTree
# Fotos da capa nova (15/12/2026): capa de longe, meio do mergulho e o menu. Env SHOTS=pasta.
var etapa := 0
var marca := 0
var pasta := OS.get_environment("SHOTS") if OS.get_environment("SHOTS") != "" else "/tmp"
func _initialize() -> void:
	change_scene_to_file("res://aventura/inicio.tscn")
func _foto(n: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [pasta, n])
	printerr("FOTO ", n)
func _process(_d: float) -> bool:
	var c := current_scene
	var agora := Time.get_ticks_msec()
	if c == null:
		return false
	if etapa == 0 and c.get("fase") == "capa":
		etapa = 1
		marca = agora
	elif etapa == 1 and agora - marca > 30000:
		_foto("capa")
		printerr("DESENHOS ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			" TRIANGULOS ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		if OS.get_environment("SO_CAPA") != "":
			return true
		c.tocar()
		etapa = 2
		marca = agora
	elif etapa == 2 and c.get("t_zoom") > 1.3:
		_foto("mergulho")
		etapa = 3
	elif etapa == 3 and c.get("fase") == "menu":
		etapa = 4
		marca = agora
	elif etapa == 4 and agora - marca > 2500:
		_foto("menu")
		return true
	return false
