extends SceneTree
# godot --headless -s res://teste/validar_arinar.gd
var falhas := 0

func _initialize() -> void:
	_validar.call_deferred()

func checar(ok: bool, nome: String) -> void:
	if not ok:
		falhas += 1
		push_error("Falha: " + nome)

func _validar() -> void:
	var passeio = load("res://aventura/passeio_arinar.tscn").instantiate()
	root.add_child(passeio)
	await physics_frame
	await physics_frame
	var v = passeio.vila
	print("Arinar: %d tufos, %d árvores floridas" % [v.n_grama,v.brisa.flores.size()])
	checar(v.brisa.flores.size() > 0, "pétalas")
	checar(v.brisa.luzes.size() == 2, "pontos de vaga-lumes")
	checar(v.get_node("PracaArinar").get_child_count() == 1, "praça sem postes")
	checar(v.get_node("Fachadas").total == 18, "18 sacadas completas")
	checar(v.get_node("Fachadas/Fundos").multimesh.instance_count == 20, "20 casas fechadas")
	checar(v.heroi == null, "passeio independente do jogador")
	for i in passeio.VISTAS.size():
		var pos: Vector3 = passeio.VISTAS[i][1]
		var alvo: Vector3 = passeio.VISTAS[i][2]
		var raio := PhysicsRayQueryParameters3D.create(pos,alvo)
		var hit: Dictionary = v.get_world_3d().direct_space_state.intersect_ray(raio)
		var livre := pos.distance_to(hit.get("position",alvo))
		print(passeio.VISTAS[i][0], " • linha de visão em metros: ", snappedf(livre,0.1))
		checar(livre > 2.5,"câmera " + str(i))
		for j in passeio.HORAS.size():
			passeio.mostrar(i,j)
			checar(is_equal_approx(v.ciclo.hora,passeio.HORAS[j]),"hora")
			checar(v.ceu_mat.get_shader_parameter("noite") == v.ciclo.noite_fator(),"céu")
			for n in 3:
				v.ajustar_paisagem(n)
				checar(v.grama_viva.get_shader_parameter("sumir_fim") == [48.0,42.0,32.0][n], "distância da grama")
				checar(v.brisa.luzes[0].visible == (n < 2 and j == 4),"vaga-lumes")
				checar(v.brisa.flores[0].visible == (n < 2),"qualidade")
	var filtro := load("res://aventura/filtro_desenho.gdshader") as Shader
	checar(filtro.get_shader_uniform_list().size() > 0, "filtro de desenho")
	for nome in ["brisa","jardins","cascata","agua","rio","grama","folhagem","ceu","terreno","casa"]:
		var shader := load("res://aventura/shaders/%s.gdshader" % nome) as Shader
		checar(shader != null, nome)
		shader.get_shader_uniform_list()
	passeio.queue_free()
	await process_frame
	print("TESTE ", "OK" if falhas == 0 else "FALHOU", " • 5 vistas × 5 horários × 3 níveis")
	quit(0 if falhas == 0 else 1)
