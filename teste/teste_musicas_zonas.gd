extends SceneTree
# Música: vila do lado de cá do rio, campo depois da ponte (troca suave). Cavaleiros só nas missões 5 e 6.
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
func _v(c, z) -> float:
	return snappedf(c.musicas[z].volume_db, 0.1) if c.musicas[z].playing and not c.musicas[z].stream_paused else -99.0
func _process(d: float) -> bool:
	t += d
	var c := current_scene
	if c == null or not ("musicas" in c) or c.musicas.is_empty() or not c._pronta:
		return t > 300.0
	t_fase += d
	match fase:
		0:
			if t_fase > 4.0:
				log.append(["praça", c.zona, _v(c, "vila"), _v(c, "campo"), c.cavaleiros.size()])
				c.heroi.global_position = Vector3(58.0, c.altura(58.0, 180.0) + 0.6, 180.0)
				fase = 1; t_fase = 0.0
		1:
			if t_fase > 5.5:
				log.append(["campo (missão 2)", c.zona, _v(c, "vila"), _v(c, "campo"), c.cavaleiros.size()])
				c.estado.missao = 3   # "Treino de Aparo" (ordem nova das missões)
				c.estado.missao_estado = 1
				fase = 2; t_fase = 0.0
		2:
			if t_fase > 2.0:
				log.append(["campo (missão 5)", c.zona, _v(c, "vila"), _v(c, "campo"), c.cavaleiros.size()])
				for l in log:
					printerr("ZONAS ", l[0], ": zona=", l[1], " vila=", l[2], "dB campo=", l[3], "dB cavaleiros=", l[4])
				var ok: bool = log[0][1] == "vila" and log[0][4] == 0 and log[1][1] == "campo" and log[1][3] > -15.0 and log[1][2] == -99.0 and log[1][4] == 0 and log[2][4] == 3
				printerr("TESTE ZONAS ", "OK" if ok else "FALHOU")
				return true
	return false
