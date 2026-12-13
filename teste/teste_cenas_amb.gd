extends SceneTree
var t := 0.0
var cenas := ["res://aventura/guilda.tscn", "res://aventura/salao.tscn"]
var i := 0
func _initialize() -> void:
	change_scene_to_file(cenas[0])
func _process(d: float) -> bool:
	t += d
	if t < 6.0:
		return false
	var ok := false
	for a in get_nodes_in_group("ambiente_cena"):
		for n in a.camadas:
			var c: Dictionary = a.camadas[n]
			printerr("CENA ", cenas[i].get_file(), " camada ", n, " tocando=", c["p"].playing, " volume=", snappedf(c["p"].volume_db, 0.1), " canal=", c["p"].bus)
			ok = c["p"].playing and c["atual"] > 0.9
	printerr("TESTE ", cenas[i].get_file(), " ", "OK" if ok else "FALHOU")
	i += 1
	if i >= cenas.size():
		return true
	t = 0.0
	change_scene_to_file(cenas[i])
	return false
