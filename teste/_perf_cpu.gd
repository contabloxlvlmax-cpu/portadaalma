extends SceneTree
# Mede quanto cada tipo de script pesa no _process (desliga um tipo por vez). Env CENA, MISSAO.
const SAVE := preload("res://aventura/save.gd")
var cena: Node
var f := 0
var tipos: Array = []
var k := -1
var soma := 0.0
var n := 0
var base := 0.0
func _initialize() -> void:
	SAVE.apagar_tudo()
	var e = preload("res://aventura/estado.gd").new()
	e.carregar(); e.marcos["acordou"] = true; e.receber_kit(); e.nivel = 6
	var mid := OS.get_environment("MISSAO")
	e.missao = e.missoes.size()
	for i in e.missoes.size():
		if e.missoes[i]["id"] == mid: e.missao = i
	e.salvar()
	cena = load(OS.get_environment("CENA")).instantiate()
	root.add_child(cena)
	current_scene = cena
func _nome(no: Node) -> String:
	var s = no.get_script()
	return s.resource_path.get_file() if s else no.get_class()
func _process(_d: float) -> bool:
	f += 1
	if f == 240:
		var cont := {}
		for no in root.find_children("*", "", true, false):
			if no.is_processing() or no.is_physics_processing():
				var nm := _nome(no)
				cont[nm] = cont.get(nm, 0) + 1
		printerr("COM_PROCESS ", cont)
		tipos = cont.keys()
	if f < 250: return false
	soma += Performance.get_monitor(Performance.TIME_PROCESS) + Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
	n += 1
	if n < 150: return false
	var media := soma / n * 1000.0
	if k == -1:
		base = media
		printerr("BASE %.2f ms" % base)
	else:
		printerr("SEM %-28s %.2f ms  (economia %.2f)" % [tipos[k], media, base - media])
		for no in root.find_children("*", "", true, false):
			if _nome(no) == tipos[k]:
				no.set_process(true); no.set_physics_process(true)
	k += 1
	if k >= tipos.size(): return true
	for no in root.find_children("*", "", true, false):
		if _nome(no) == tipos[k]:
			no.set_process(false); no.set_physics_process(false)
	soma = 0.0; n = 0
	return false
