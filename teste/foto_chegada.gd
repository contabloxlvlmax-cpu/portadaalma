extends SceneTree
# Primeira vez na vila: o título grande "Vila de Arinar" aparece (e só na primeira vez).
const SAVE := preload("res://aventura/save.gd")
const ESTADO := preload("res://aventura/estado.gd")
var f := 0
var t := 0.0
var t0 := -1.0
func _initialize() -> void:
	SAVE.apagar_tudo()
	var e := ESTADO.new()
	e.carregar()
	e.marcos["acordou"] = true
	e.receber_kit()
	e.missao = 1
	e.salvar()
	change_scene_to_file("res://aventura/arinar.tscn")
func _process(d: float) -> bool:
	f += 1
	t += d
	var c := current_scene
	if c == null or not ("hud" in c) or c.hud == null:
		return t > 200.0
	if t0 < 0.0:
		t0 = t
	if t - t0 > 2.6 and f % 1 == 0 and not has_meta("foto"):
		set_meta("foto", true)
		root.get_viewport().get_texture().get_image().save_jpg("/tmp/chegada.jpg", 0.85)
		var marcou: bool = c.estado.marcos.get("viu_arinar", false)
		printerr("CHEGADA marco salvo: ", marcou, " | letreiro comum pulado: ", c.hud.pular_letreiro)
		printerr("TESTE CHEGADA ", "OK" if marcou and c.hud.pular_letreiro else "FALHOU")
		return true
	return false
