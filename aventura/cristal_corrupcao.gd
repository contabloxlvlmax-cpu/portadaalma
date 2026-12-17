extends Node3D
# Recompensa visual. O combate continua mesmo se o chefe cair antes dos soldados.
const VIOLETA := Color(0.67, 0.24, 1.0)
const TOTAL := 26
var heroi: CharacterBody3D
var origem: Vector3
var joia: MeshInstance3D
var poeira: MultiMeshInstance3D
var legenda: Label
var tempo := 0.0
var absorvido := false


func soltar(chefe: Node3D, jogador: CharacterBody3D, hud: CanvasLayer, espera := 0.0) -> void:
	if not jogador or not hud:
		free()
		return
	name = "CristalCorrupcao"
	heroi = jogador
	origem = chefe.global_position
	chefe.get_parent().add_child(self, true)
	global_position = origem
	tempo = -espera
	visible = false
	joia = MeshInstance3D.new()
	poeira = MultiMeshInstance3D.new()
	joia.mesh = _gema()
	joia.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(joia)
	var lote := MultiMesh.new()
	lote.transform_format = MultiMesh.TRANSFORM_3D
	lote.use_colors = true
	lote.mesh = _gema(true)
	lote.instance_count = TOTAL
	for i in TOTAL:
		lote.set_instance_color(i, VIOLETA if i % 4 == 0 else Color("090411"))
	poeira.multimesh = lote
	poeira.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(poeira)
	# A legenda tem duração própria e não disputa o aviso de XP ou de missão.
	var camada := CanvasLayer.new()
	camada.layer = hud.layer
	add_child(camada)
	legenda = hud._rotulo("", 30, Color.WHITE)
	camada.add_child(legenda)
	legenda.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	legenda.offset_left = -400
	legenda.offset_right = 400
	legenda.offset_top = -154
	legenda.offset_bottom = -94
	legenda.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	legenda.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


func _gema(particula := false) -> ArrayMesh:
	var malha := SurfaceTool.new()
	malha.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	malha.set_material(mat)
	var cores := [Color("19072e"), Color("55208a"), Color("301044"), Color("10091e")]
	var lados := 4 if particula else 7
	for i in lados:
		var a := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / lados)
		var b := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + 1) / lados)
		for sinal in [-1, 1]:
			malha.set_color(Color.WHITE if particula else cores[i % 4])
			malha.add_vertex(a)
			malha.set_color(Color.WHITE if particula else VIOLETA)
			malha.add_vertex(b)
			malha.set_color(Color.WHITE if particula else Color("edcaff") if sinal > 0 else Color("090211"))
			malha.add_vertex(Vector3.UP * (2.05 * sinal))
	return malha.commit()


func _process(dt: float) -> void:
	if not is_instance_valid(heroi) or heroi.estado == "morto":
		queue_free()
		return
	if heroi.em_cena:
		legenda.hide()
		return
	tempo += dt
	if tempo < 0:
		return
	legenda.show()
	if tempo >= 5.3:
		queue_free()
		return
	if absorvido:
		legenda.modulate.a = 1.0 - smoothstep(4.8, 5.3, tempo)
		return
	show()
	if tempo >= 0.55 and legenda.text.is_empty():
		legenda.text = tr("Thalion: Ué, mas o que é isso?")
	var peito := heroi.global_position + Vector3.UP * 1.16
	var voo := smoothstep(1.95, 3.0, tempo)
	var altura := 0.46 + 0.73 * smoothstep(0.0, 0.58, tempo) + 0.08 * sin(tempo * 4.0)
	global_position = (origem + Vector3.UP * altura).lerp(peito, voo) + Vector3.UP * sin(PI * voo) * 0.52
	joia.rotation = Vector3(0.18, tempo * (2.0 + voo * 6.0), 0.22)
	joia.scale = Vector3.ONE * (0.21 * smoothstep(0.0, 0.3, tempo) * (1.0 - voo) + 0.001)
	for i in TOTAL:
		var angulo := 2.4 * i + tempo * (2.6 + i % 3)
		var fase := fposmod(i * 0.37 + tempo * 0.79, 1.0)
		var raio := 0.29 + 0.2 * sin(fase * PI)
		var p := Vector3(cos(angulo) * raio, fase * 1.25 - 0.52, sin(angulo) * raio)
		var tam := 0.045 * sin(fase * PI) * (1.0 - voo) + 0.001
		poeira.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.FORWARD, angulo).scaled(Vector3.ONE * tam), p * (1.0 - voo)))
	if tempo >= 3.0:
		absorvido = true
		hide()
		Efeitos.faiscas(peito, VIOLETA, 16, 0.85)
		legenda.text = tr("Você absorveu a Corrupção Pura.")
		legenda.add_theme_color_override("font_color", Color("e4beff"))
