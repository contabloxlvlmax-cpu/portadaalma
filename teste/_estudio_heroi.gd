extends Node3D
# estúdio: o herói (heroi.gd de verdade, modelo da classe Guerreiro) parado em poses das animações, fotos de perto
# env SHOTS (pasta), POSES "anim,tempo,yaw_graus;..."  (anim sem o "av/")
const HEROI := preload("res://aventura/heroi.gd")
func _ready() -> void:
	var luz := DirectionalLight3D.new()
	luz.rotation_degrees = Vector3(-45, 35, 0)
	luz.shadow_enabled = true
	add_child(luz)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color(0.72, 0.78, 0.84)
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color(0.65, 0.65, 0.68)
	add_child(we)
	var chao := MeshInstance3D.new()
	chao.mesh = PlaneMesh.new()
	(chao.mesh as PlaneMesh).size = Vector2(8, 8)
	add_child(chao)
	var h := HEROI.new()
	add_child(h)
	h.set_physics_process(false)
	h.set_process(false)
	var dados: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/classes.json"))["classes"]
	var c: Dictionary = dados["guerreiro"] if dados.has("guerreiro") else dados.values()[0]
	h.trocar_modelo(str(c.get("modelo_heroi", c["modelo"])), "res://aventura/modelos/anim/g.glb")
	printerr("ANIMS ", h.anim.get_animation_list())
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 40
	var i := 0
	for p in OS.get_environment("POSES").split(";"):
		var x := p.split(",")
		h.anim.play("av/" + x[0])
		h.anim.seek(float(x[1]), true)
		h.anim.pause()
		var yaw := deg_to_rad(float(x[2]))
		var dist := float(x[3]) if x.size() > 3 else 3.2
		var alt := float(x[4]) if x.size() > 4 else 1.0
		cam.position = Vector3(sin(yaw) * dist, alt + 0.1, cos(yaw) * dist)
		cam.look_at(Vector3(0, alt, 0))
		for k in 4:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS") + "/e_%02d.png" % i)
		i += 1
	get_tree().quit()
