extends Node3D
# Mostra o modelo do herói (env MODELO) com as animações do Guerreiro em várias poses e tira fotos.
var poses := []
var i := 0
var t := 0.0
var ap: AnimationPlayer
var cam: Camera3D

func _ready() -> void:
	var m: Node3D = load(OS.get_environment("MODELO") if OS.get_environment("MODELO") != "" else "res://modelos/thalion.glb").instantiate()
	add_child(m)
	ap = m.find_children("*", "AnimationPlayer", true, false)[0]
	var src: Node = load("res://aventura/modelos/anim/g.glb").instantiate()
	var ap2: AnimationPlayer = src.find_children("*", "AnimationPlayer", true, false)[0]
	var lib := AnimationLibrary.new()
	for n in ap2.get_animation_list():
		lib.add_animation(n, ap2.get_animation(n).duplicate())
	ap.add_animation_library("av", lib)
	printerr("ANIMS ", ap2.get_animation_list())
	for n in m.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s)
			if mat is StandardMaterial3D and (mat as StandardMaterial3D).albedo_texture == null:
				var mm := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
				mm.vertex_color_use_as_albedo = true
				mm.vertex_color_is_srgb = true
				mi.set_surface_override_material(s, mm)
	src.free()
	var luz := DirectionalLight3D.new()
	luz.rotation_degrees = Vector3(-45, -35, 0)
	luz.shadow_enabled = true
	add_child(luz)
	var amb := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.32, 0.33, 0.36)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.75, 0.8)
	env.ambient_light_energy = 0.6
	amb.environment = env
	add_child(amb)
	cam = Camera3D.new()
	add_child(cam)
	var lista := OS.get_environment("POSES").split(";")
	for p in lista:
		var q := p.split(",")
		poses.append([q[0], float(q[1]), float(q[2])])

func _process(d: float) -> void:
	t += d
	if i >= poses.size():
		get_tree().quit()
		return
	var p = poses[i]
	if t < 0.05:
		return
	var nome: String = p[0]
	if not ap.has_animation(nome):
		printerr("SEM ANIM ", nome)
		i += 1
		return
	ap.play(nome)
	ap.seek(p[1] * ap.get_animation(nome).length, true)
	ap.pause()
	var a := deg_to_rad(p[2])
	cam.position = Vector3(sin(a) * 2.3, 1.1, cos(a) * 2.3)
	cam.look_at(Vector3(0, 0.95, 0))
	if t > 0.3:
		get_viewport().get_texture().get_image().save_jpg("/tmp/vit_%02d.jpg" % i, 0.85)
		i += 1
		t = 0.0
