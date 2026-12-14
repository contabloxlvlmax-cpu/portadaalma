extends SceneTree
func _initialize():
	var file := FileAccess.open("res://jardins.tmp", FileAccess.READ)
	var mesh := ArrayMesh.new()
	while file.get_position() < file.get_length():
		var nome := file.get_buffer(32).get_string_from_ascii()
		var n := file.get_32()
		var f := file.get_32()
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = file.get_buffer(n*12).to_vector3_array()
		a[Mesh.ARRAY_NORMAL] = file.get_buffer(n*12).to_vector3_array()
		a[Mesh.ARRAY_COLOR] = file.get_buffer(n*16).to_color_array()
		a[Mesh.ARRAY_INDEX] = file.get_buffer(f*12).to_int32_array()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
		mesh.surface_set_name(mesh.get_surface_count()-1,nome)
	quit(ResourceSaver.save(mesh,"res://aventura/jardins.res",ResourceSaver.FLAG_COMPRESS))
