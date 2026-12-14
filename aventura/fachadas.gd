extends Node3D
## O kit exportou só a frente das sacadas. Cada guarda-corpo tem quatro metros.
## Chaves = índices de casas em arinar.json. Valor = andares com sacada.
const SACADAS := {0:2, 3:1, 9:1, 10:1, 12:2, 16:1, 19:1}
var lotes := [[],[],[]]
var total := 0
var vidro: StandardMaterial3D

func _bloco(grupo:int, t:Transform3D, p:Vector3, tamanho:Vector3, giro:=0.0) -> void:
	lotes[grupo].append(t * Transform3D(Basis(Vector3.BACK,giro)*Basis.from_scale(tamanho),p))

func montar(casas:Array) -> void:
	for i in casas.size():
		var c:Array = casas[i]
		var t := Transform3D(Basis(Vector3.UP,deg_to_rad(c[4])),Vector3(c[0],c[7],c[1]))
		var largura := float(c[2])
		var fundo := float(c[3])
		var altura := float(c[5])-float(c[7])
		# Parede interna contínua recuada atrás do vidro, treliças e batentes.
		_bloco(0,t,Vector3.UP*altura*0.5,Vector3(largura-0.49,altura-0.04,fundo-0.49))
		for piso in int(SACADAS.get(i,0)):
			for lado in [-1.0,1.0]:
				var x:float = lado*largura*0.5
				var y := 3.0*(piso+1)
				var z:float = lado*fmod(fundo*0.5,2.0)
				total+=1
				_bloco(1,t,Vector3(x+lado*0.49,y-0.035,z),Vector3(1.13,0.16,4.1))
				for extremo in [-1.0,1.0]:
					var borda:float = z+extremo*1.98
					_bloco(2,t,Vector3(x+lado,y+0.52,borda),Vector3(0.13,1.22,0.13))
					for h in [0.52,1.08]:
						_bloco(2,t,Vector3(x+0.5*lado,y+h,borda),Vector3(1.1,0.09,0.105))
					_bloco(2,t,Vector3(x+lado*0.44,y-0.48,borda-extremo*0.21),Vector3(1.22,0.135,0.14),lado*0.7)
	for i in 3:
		var m := StandardMaterial3D.new()
		m.albedo_color = [Color("233142"),Color("815534"),Color("583823")][i]
		m.roughness = 0.96
		if i == 0:
			vidro = m
			m.emission_enabled = true
			m.emission = Color("efa556")
			m.emission_energy_multiplier = 0.0
		var cubo := BoxMesh.new()
		cubo.material = m
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = cubo
		mm.instance_count = lotes[i].size()
		for k in mm.instance_count:
			mm.set_instance_transform(k,lotes[i][k])
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		n.name = ["Fundos","Pisos","Apoios"][i]
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
