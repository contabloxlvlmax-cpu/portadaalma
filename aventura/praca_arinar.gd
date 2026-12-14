extends Node3D
## Jatos da fonte, sem postes ou cabos sobre o mercado.
func montar(dados: Dictionary) -> void:
	var centro: Array = dados["fonte"]
	position = Vector3(centro[0], centro[2], centro[1])
	_cascatas()

func _finalizar(st: SurfaceTool, material: Material, titulo: String, alcance: float) -> void:
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = titulo
	mi.mesh = st.commit()
	mi.material_override = material
	mi.visibility_range_end = alcance
	mi.extra_cull_margin = 0.45
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _cascatas() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 8:
		var dir := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/8.0)
		var lado := dir.cross(Vector3.UP)
		for k in 12:
			for uv in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.DOWN]:
				var t: float = (k+uv.y)/12.0
				var centro := dir*(1.12+1.18*t) + Vector3.UP*(1.81+1.36*t-2.62*t*t)
				st.set_uv(Vector2(uv.x,t))
				st.add_vertex(centro + lado*(uv.x-0.5)*(0.26-0.085*t))
	var agua := ShaderMaterial.new()
	agua.shader = preload("res://aventura/shaders/cascata.gdshader")
	_finalizar(st, agua, "Cascatas", 46.0)
