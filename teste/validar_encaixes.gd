extends SceneTree
## Teste geométrico de Thalion, sem tela ou save.
var erros := 0
var sk:Skeleton3D

func _initialize():
	executar.call_deferred()

func exigir(ok:bool, detalhe:String):
	if not ok:
		push_error(detalhe)
		erros+=1

func ponto(nome:String) -> Vector3:
	return sk.global_transform * sk.get_bone_global_pose(sk.find_bone(nome)).origin

func executar():
	var h=load("res://aventura/heroi.gd").new()
	root.add_child(h)
	h.set_physics_process(false)
	h.set_process(false)
	h.trocar_modelo("res://modelos/heroi.glb","res://aventura/modelos/anim/g.glb")
	exigir(h.espada_kit != null and h.espada_kit.scene_file_path == "res://modelos/espada.glb","Espada da Mirtes ausente")
	exigir(h.escudo.scene_file_path == "res://aventura/modelos/escudo/escudo.gltf","Escudo original ausente")
	if erros:
		quit(1)
		return
	h.armar(false)
	exigir(not h.espada_kit.is_visible_in_tree() and not h.escudo.is_visible_in_tree(),"Kit visível antes da entrega")
	h.armar(true)
	exigir(h.espada_kit.is_visible_in_tree() and h.escudo.is_visible_in_tree(),"Kit oculto após a entrega")
	sk=h.modelo.find_children("*","Skeleton3D",true,false)[0]
	var item:MeshInstance3D
	var corpo:MeshInstance3D
	for mi in h.modelo.find_children("*","MeshInstance3D",true,false):
		if mi.skin:
			corpo=mi
		if mi.has_meta("centro_local"):
			item=mi
	exigir(corpo.get_meta("cintura",0)>1000,"Cintura sem correção")
	var a=corpo.mesh.surface_get_arrays(0)
	var pontos:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var cinto: Array[int]=[]
	for i in pontos.size():
		var p=pontos[i]
		if absf(p.y-0.96)<0.018 and absf(p.x)<0.242:
			cinto.append(i)
			var soma:=0.0
			for j in 4:
				var k=i*4+j
				var nome=corpo.skin.get_bind_name(a[Mesh.ARRAY_BONES][k])
				var peso:float=a[Mesh.ARRAY_WEIGHTS][k]
				soma+=peso
				exigir(peso<0.001 or nome in [&"Hips",&"Spine"],"Influência externa no cinto")
			exigir(absf(soma-1)<0.001,"Pesos não normalizados")
	exigir(cinto.size()>100,"Amostra do cinto")
	var total:=0
	for n in ["av_parado","av_pulo_ini","av_pulo_ar","av_pulo_fim","av_salto_ar","av_escudo","av_correr","av_golpe_a","av_golpe_b","av_golpe_c"]:
		h.estado = "atacando" if n.begins_with("av_golpe") else "livre"
		h._atualizar_camada(0.15)
		var minimo:=10.0
		for j in 34:
			h.anim.play("av/"+n)
			h.anim.seek(h.anim.current_animation_length*j/34.0,true)
			h.anim.pause()
			await process_frame
			await process_frame
			var centro:=Vector3.ZERO
			for dedo in ["HandIndex1","HandPinky1","HandIndex3","HandPinky3"]:
				centro+=ponto("Right"+dedo)*0.25
			var encaixe:Vector3=item.global_transform*item.get_meta("centro_local")
			exigir(encaixe.distance_to(centro)<0.002,n+" mão fora do pivô")
			exigir(absf(encaixe.distance_to(h.rastro.ponta.global_position)-0.843)<0.01,n+" alcance do rastro")
			exigir(h.rastro.ponta.global_position.y > 0.0,n+" ponta no chão")
			var braco:=ponto("LeftForeArm")-ponto("LeftHand")
			exigir(braco.normalized().dot(h.escudo.global_basis.y.normalized())>0.999,n+" eixo do antebraço")
			var cabeca:=ponto("Head")+Vector3.UP*0.11
			var perto:=Geometry3D.get_closest_point_to_segment(cabeca,centro,h.rastro.ponta.global_position)
			minimo=minf(minimo,cabeca.distance_to(perto))
			total+=1
		exigir(minimo>0.21,n+" interseção perto da cabeça")
		print(n," distância mínima até o centro da cabeça ",snappedf(minimo,0.001))
	print("TESTE ","OK" if erros==0 else "FALHOU"," • ",total," poses e ",cinto.size()," vértices no cinto")
	h.queue_free()
	await process_frame
	quit(0 if erros==0 else 1)
