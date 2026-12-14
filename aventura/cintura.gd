extends RefCounted
## Só o Thalion do Tripo. Opera na cópia importada, sem alterar o GLB compartilhado.
## A bolsa à direita e o casaco precisam acompanhar o cinto, e não uma das pernas.
static func ajustar(mi:MeshInstance3D) -> void:
	if mi.skin == null or mi.mesh.get_surface_count() != 1:
		return
	var sk := mi.get_node(mi.skeleton) as Skeleton3D
	var ids := {}
	for i in mi.skin.get_bind_count():
		var nome := str(mi.skin.get_bind_name(i))
		if nome == "" and mi.skin.get_bind_bone(i) >= 0:
			nome = sk.get_bone_name(mi.skin.get_bind_bone(i))
		ids[nome] = i
	if not ids.has_all(["Hips","LeftUpLeg","RightUpLeg","Spine","Spine1","Spine2"]):
		return
	var a := mi.mesh.surface_get_arrays(0)
	var pontos:PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ossos:PackedInt32Array = a[Mesh.ARRAY_BONES]
	var pesos:PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	if pesos.size() != pontos.size()*4:
		return
	var total := 0
	for i in pontos.size():
		var p := pontos[i]
		if p.y < 0.69 or p.y > 1.21 or absf(p.x)>0.28:
			continue
		var k := i*4
		# Não alterar mangas, mãos ou itens ligados aos braços.
		if ossos[k] not in [ids.Hips,ids.LeftUpLeg,ids.RightUpLeg,ids.Spine,ids.Spine1,ids.Spine2]:
			continue
		if p.y <= 0.96:
			var perna := (1.0-smoothstep(0.755,0.938,p.y))*smoothstep(0.0,0.043,absf(p.x))
			if absf(p.x)>0.198 and p.y>0.76:
				perna *= 1.0-smoothstep(0.198,0.216,absf(p.x))
			ossos[k]=ids.Hips
			ossos[k+1]=ids.LeftUpLeg if p.x>0 else ids.RightUpLeg
			pesos[k]=1.0-perna
			pesos[k+1]=perna
			pesos[k+2]=0
			pesos[k+3]=0
		else:
			var coluna := smoothstep(0.969,1.146,p.y)
			var peito := smoothstep(1.025,1.226,p.y)
			var topo := 0.21*smoothstep(1.132,1.21,p.y)
			ossos[k]=ids.Hips
			ossos[k+1]=ids.Spine
			ossos[k+2]=ids.Spine1
			ossos[k+3]=ids.Spine2
			pesos[k]=1.0-coluna
			pesos[k+1]=coluna*(1.0-peito)
			pesos[k+2]=coluna*peito*(1.0-topo)
			pesos[k+3]=coluna*peito*topo
		total+=1
	a[Mesh.ARRAY_BONES]=ossos
	a[Mesh.ARRAY_WEIGHTS]=pesos
	var nova := ArrayMesh.new()
	nova.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	nova.surface_set_material(0,mi.mesh.surface_get_material(0))
	mi.mesh=nova
	mi.set_meta("cintura",total)
