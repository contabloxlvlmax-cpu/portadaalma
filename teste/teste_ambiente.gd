extends SceneTree
# Som ambiente: vila de dia (pássaros), perto do rio (água sobe), campo (vento), noite (grilos).
const SAVE := preload("res://aventura/save.gd")
const ESTADO := preload("res://aventura/estado.gd")
var t := 0.0
var fase := 0
var t_fase := 0.0
var log := []
func _initialize() -> void:
	SAVE.apagar_tudo()
	var e := ESTADO.new()
	e.carregar()
	e.marcos["acordou"] = true
	e.marcos["viu_arinar"] = true
	e.receber_kit()
	e.missao = 1
	e.falou_missao = true
	e.salvar()
	change_scene_to_file("res://aventura/arinar.tscn")
func _foto(c) -> Dictionary:
	var r := {}
	for n in c.amb.camadas:
		r[n] = snappedf(c.amb.camadas[n]["atual"], 0.01)
	return r
func _process(d: float) -> bool:
	t += d
	var c := current_scene
	if c == null or not ("amb" in c) or c.amb == null or c.ciclo == null:
		return t > 300.0
	t_fase += d
	match fase:
		0:
			if t_fase > 5.0:
				log.append(["vila de dia", _foto(c), absf(c._lado_rio(c.heroi.global_position.x, c.heroi.global_position.z))])
				# beira do rio, ainda do lado da vila
				var p: Vector2
				var rio: Array = c.plano["rio"]
				var meio: Array = rio[rio.size() / 2]
				p = Vector2(float(meio[0]), float(meio[1]))
				var x := p.x + 7.0
				var z := p.y
				if c._lado_rio(x, z) < 0.0:
					x = p.x - 7.0
				c.heroi.global_position = Vector3(x, c.altura(x, z) + 0.6, z)
				fase = 1; t_fase = 0.0
		1:
			if t_fase > 4.0:
				log.append(["beira do rio", _foto(c), absf(c._lado_rio(c.heroi.global_position.x, c.heroi.global_position.z))])
				c.heroi.global_position = Vector3(58.0, c.altura(58.0, 180.0) + 0.6, 180.0)
				fase = 2; t_fase = 0.0
		2:
			if t_fase > 6.0:
				log.append(["campo de dia", _foto(c), absf(c._lado_rio(58.0, 180.0))])
				c.ciclo.hora = 23.0
				c.ciclo.aplicar()
				fase = 3; t_fase = 0.0
		3:
			if t_fase > 4.0:
				log.append(["campo de noite", _foto(c), 0])
				for l in log:
					printerr("AMB ", l[0], " (rio a ", snappedf(l[2], 0.1), " m): ", l[1])
				var a: Dictionary = log[0][1]
				var b: Dictionary = log[1][1]
				var cc: Dictionary = log[2][1]
				var n: Dictionary = log[3][1]
				var ok: bool = a["vila"] > 0.9 and a["noite"] < 0.1 and b["rio"] > 0.6 and cc["campo"] > 0.9 and cc["vila"] < 0.1 and n["noite"] > 0.9 and n["campo"] < 0.5
				var tocando := 0
				for k in c.amb.camadas:
					if c.amb.camadas[k]["p"].playing and c.amb.camadas[k]["p"].bus == "Ambiente":
						tocando += 1
				printerr("TESTE AMBIENTE ", "OK" if ok and tocando == 4 else "FALHOU", " (camadas tocando no canal Ambiente: ", tocando, ")")
				return true
	return false
