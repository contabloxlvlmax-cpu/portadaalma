extends SceneTree
# mede o campo aberto (como no print do usuário): desenhos e triângulos, com e sem grama, e tira um print.
# env FOTO=arquivo.png (obrigatório), OLHAR_FORA=1 (olha para fora da vila, para as montanhas). Rodar com opengl3.
func _initialize():
	change_scene_to_file("res://aventura/arinar.tscn")
	await create_timer(7.0).timeout
	var v = current_scene
	var p := Vector3.ZERO
	for tent in [Vector2(30, 140), Vector2(62, 150), Vector2(10, 110), Vector2(120, 140), Vector2(140, 90)]:
		var mk = v.masc(tent.x, tent.y)
		if mk.r < 0.1 and mk.g < 0.1 and mk.b < 0.05 and v.altura(tent.x, tent.y) > -0.5:
			p = Vector3(tent.x, v.altura(tent.x, tent.y), tent.y)
			break
	v.heroi.global_position = p + Vector3(0, 0.6, 0)
	v.ciclo.hora = 10.8
	if OS.get_environment("OLHAR_FORA") != "":
		var fora := Vector2(p.x - 62.0, p.z - 78.0).normalized()
		v.heroi.rumo = atan2(fora.x, fora.y)
		if v.camera.has_method("atras_do_heroi"):
			v.camera.atras_do_heroi()
	await create_timer(3.0).timeout
	var a = await medir()
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("FOTO"))
	var gramas := []
	for c in v.get_children():
		if c is MultiMeshInstance3D and c.multimesh.mesh and c.multimesh.mesh.surface_get_material(0) is ShaderMaterial and str(c.multimesh.mesh.surface_get_material(0).shader.resource_path).contains("grama"):
			gramas.append(c)
	for g in gramas: g.visible = false
	await create_timer(0.5).timeout
	var b = await medir()
	print("CAMPO em ", p.round(), " tufos ", v.n_grama, ": COM grama %d desenhos %d triângulos · SEM grama %d desenhos %d triângulos" % [a.x, a.y, b.x, b.y])
	quit()
func medir() -> Vector2:
	var d := 0.0
	var t := 0.0
	for i in 3:
		await process_frame
		d += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		t += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	return Vector2(d / 3, t / 3)
