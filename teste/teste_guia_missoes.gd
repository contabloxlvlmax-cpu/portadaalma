extends SceneTree
# O guia (tocar no quadro da missão) acha caminho para cada tipo de objetivo novo.
const SAVE := preload("res://aventura/save.gd")
var f := 0
var casos := [[2, 0], [2, 1], [3, 0], [4, 0], [4, 1], [6, 0], [6, 1], [8, 0], [9, 0]]
var i := 0
var ok := 0
func _initialize() -> void:
	change_scene_to_file("res://aventura/arinar.tscn")
func _process(_d: float) -> bool:
	f += 1
	var c := current_scene
	if c == null or not ("missoes" in c) or c.missoes == null:
		return f > 3000
	if f % 20 != 0:
		return false
	if i >= casos.size():
		printerr("TESTE GUIA MISSOES ", "OK" if ok == casos.size() else "FALHOU", " (", ok, "/", casos.size(), ")")
		return true
	var e = c.estado
	e.missao = casos[i][0]
	e.missao_estado = casos[i][1]
	e.falou_missao = true
	c.guia.parar()
	var avisos: Array = []
	var antes: int = c.hud.get_child_count()
	c.guiar_missao()
	var indo: bool = c.guia.ativo
	printerr("GUIA missão ", e.missao + 1, " passo ", e.missao_estado, " -> ", e.objetivo(), " | guia ativo: ", indo)
	if indo:
		ok += 1
	c.guia.parar()
	i += 1
	return false
