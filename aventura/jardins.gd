extends Node3D
## Arte pré-calculada. Uma malha compartilhada para cada tipo de árvore.
const BOSQUE := [
	[52.9,51.65,0,1.05,0.25], [64.3,51.9,1,0.88,1.9],
	[46.2,66.7,1,0.72,0.8], [67.4,69.7,0,0.74,3.1],
	[25.9,30.4,1,0.81,2.8], [39.3,32.6,0,0.96,1.5]
]
var modelos := {}
var materiais := {}
var alma: MeshInstance3D
var orbitas: MeshInstance3D

func _peca(id: String, tipo: int = 0) -> MeshInstance3D:
	var parte := MeshInstance3D.new()
	parte.name = id
	parte.mesh = modelos[id]
	parte.material_override = materiais[tipo]
	parte.visibility_range_end = 84.0 if tipo == 1 or id.begins_with("Ramos") else 53.0
	parte.visibility_range_end_margin = 3.0
	parte.extra_cull_margin = 0.25
	if tipo != 1 and not id.begins_with("Ramos"):
		parte.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(parte)
	return parte

func montar(vila) -> void:
	for i in 3:
		var m := ShaderMaterial.new()
		m.shader = preload("res://aventura/shaders/jardins.gdshader")
		m.set_shader_parameter("tipo",i)
		materiais[i] = m
	var banco := load("res://aventura/jardins.res") as ArrayMesh
	for i in banco.get_surface_count():
		var id := banco.surface_get_name(i)
		var parte := ArrayMesh.new()
		parte.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,banco.surface_get_arrays(i))
		modelos[id] = parte
		if id == "Alma":
			alma = _peca(id,2)
		elif id == "Orbitas":
			orbitas = _peca(id)
		elif not id.begins_with("Ramos") and not id.begins_with("Copa"):
			_peca(id)
	for b in BOSQUE:
		var p := Vector3(b[0],vila.altura(b[0],b[1]),b[1])
		var t := Transform3D(Basis(Vector3.UP,b[4]).scaled(Vector3.ONE*b[3]),p)
		_peca("Ramos"+str(b[2])).transform = t
		_peca("Copa"+str(b[2]),1).transform = t
		if b[2] == 0:
			vila.arvores_floridas.append([t,false])
		var col := CollisionShape3D.new()
		var tronco := CylinderShape3D.new()
		tronco.radius = 0.53*b[3]
		tronco.height = 3.1*b[3]
		col.shape = tronco
		col.position = p+Vector3.UP*tronco.height*0.5
		vila.corpo_estatico.add_child(col)
	orbitas.position = Vector3(58,18.21,62)
	alma.position = orbitas.position

func _process(delta: float) -> void:
	orbitas.rotate_y(delta*0.39)
	alma.rotate_y(-delta*0.71)
	alma.position.y = orbitas.position.y + 0.11*sin(orbitas.rotation.y*4.0)
