extends Node3D
# foto do modelo parado (frente e costas), sem animação
func _ready() -> void:
	var m: Node3D = load(OS.get_environment("MODELO")).instantiate()
	add_child(m)
	var luz := DirectionalLight3D.new()
	luz.rotation_degrees = Vector3(-40, 30, 0)
	add_child(luz)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color(0.75, 0.8, 0.85)
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color(0.7, 0.7, 0.7)
	add_child(we)
	var cam := Camera3D.new()
	add_child(cam)
	for i in 2:
		var ang := PI * i
		cam.position = Vector3(sin(ang) * float(OS.get_environment("DIST")), float(OS.get_environment("ALT")), cos(ang) * float(OS.get_environment("DIST")))
		cam.look_at(Vector3(float(OS.get_environment("MX")), float(OS.get_environment("ALT")), 0))
		for k in 4:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS") + "/mod_%d.png" % i)
	get_tree().quit()
