extends SceneTree
# Missão 10: quando o Vorhal morre, conta para a missão e ele diz as últimas palavras.
const SAVE := preload("res://aventura/save.gd")
const ESTADO := preload("res://aventura/estado.gd")
var f := 0
var falas: Array = []
func _initialize() -> void:
	OS.set_environment("CHEFE_SALAO", "1")
	SAVE.apagar_tudo()
	var e := ESTADO.new()
	e.carregar()
	e.missao = 9
	e.marcos["acordou"] = true
	e.salvar()
	change_scene_to_file("res://aventura/salao.tscn")
func _process(_d: float) -> bool:
	f += 1
	var c := current_scene
	if c == null or not ("chefe" in c) or c.chefe == null or c.hud == null:
		return f > 4000
	if f == 40:
		c._chefe_morreu(c.chefe)
	if c.hud.dialogo.ativo and f % 8 == 0:
		c.hud.dialogo._avancar()
		falas.append(f)
	if f == 40 + 60 * 8:
		var e = c.estado
		var ok: bool = e.missao == 9 and e.missao_estado == 1
		root.get_viewport().get_texture().get_image().save_jpg("/tmp/m_vorhal.jpg", 0.85)
		printerr("VORHAL passo agora: ", e.missao_estado, " objetivo: ", e.texto_objetivo(), " | falas passadas: ", falas.size())
		printerr("TESTE VORHAL ", "OK" if ok and falas.size() > 0 else "FALHOU")
		return true
	return false
