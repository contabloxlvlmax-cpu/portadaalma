extends SceneTree
# Cristais novos no pasto (missão Luz Roxa) e o botão "Pegar" quando chega perto.
const SAVE := preload("res://aventura/save.gd")
const ESTADO := preload("res://aventura/estado.gd")
var f := 0
var pronto := -1
func _initialize() -> void:
	SAVE.apagar_tudo()
	var e := ESTADO.new()
	e.carregar()
	e.marcos["acordou"] = true
	e.marcos["viu_arinar"] = true
	e.marcos["tutorial_luta"] = true
	e.receber_kit()
	for i in e.missoes.size():
		if e.missoes[i]["id"] == "luz_roxa":
			e.missao = i
	e.falou_missao = true
	e.salvar()
	change_scene_to_file("res://aventura/arinar.tscn")
func _process(_d: float) -> bool:
	f += 1
	var c := current_scene
	if c == null or not ("missoes" in c) or c.missoes == null:
		return f > 4000
	var mis = c.missoes
	if pronto < 0 and c.hud.cortina.color.a < 0.05 and not mis._cristais.is_empty():
		pronto = f
		var cr: Node3D = mis._cristais[0][1]
		c.heroi.global_position = cr.global_position + Vector3(1.3, 0.5, 1.3)
		mis._falou_inicio = true
	if pronto > 0 and f - pronto > 6:
		var cr: Node3D = mis._cristais[0][1]
		c.camera.yaw = atan2(c.heroi.global_position.x - cr.global_position.x, c.heroi.global_position.z - cr.global_position.z) + 0.5
		c.camera.pitch = -0.32
		c.camera.t_sem_mexer = 0.0
	if pronto > 0 and f - pronto == 40:
		root.get_viewport().get_texture().get_image().save_jpg("/tmp/cristal.jpg", 0.88)
		var botao := ""
		for b in c.hud.find_children("*", "Button", true, false):
			if (b as Button).visible and (b as Button).is_visible_in_tree() and "Pegar" in (b as Button).text:
				botao = (b as Button).text
		printerr("CRISTAL botão: '", botao, "' | pegos antes: ", c.estado.missao_prog)
		var antes: int = c.estado.missao_prog
		mis._pegar(mis._cristais[0])
		printerr("CRISTAL depois de apertar: ", c.estado.missao_prog, " | ", c.estado.texto_objetivo())
		printerr("TESTE CRISTAL ", "OK" if c.estado.missao_prog == antes + 1 else "FALHOU")
		return true
	return f > 6000
