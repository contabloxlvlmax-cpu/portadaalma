extends SceneTree
# 18/12: a parede invisível segura o herói antes da borda do mapa (Arinar e Estrada), e as saídas continuam livres.
const SAVE := preload("res://aventura/save.gd")
var cena
var f := 0
var etapa := 0
var falhas := []
var casos := []
func _initialize():
	SAVE.apagar_tudo()
	var e = preload("res://aventura/estado.gd").new()
	e.carregar(); e.marcos["acordou"] = true; e.receber_kit(); e.missao = e.missoes.size(); e.salvar()
	Engine.set_meta("teste_ir_para", "")
	cena = load(OS.get_environment("CENA") if OS.get_environment("CENA") != "" else "res://aventura/arinar.tscn").instantiate()
	root.add_child(cena)
	if cena.AREA == "arinar":
		casos = [[Vector2(-130, -120), false], [Vector2(240, 0), false], [Vector2(60, 230), false], [Vector2(215, 86), true]]
	else:
		casos = [[Vector2(40, -120), false], [Vector2(40, 220), false], [Vector2(-120, 53), true]]
func _process(_d):
	f += 1
	if f < 40: return false
	var h = cena.heroi
	if etapa < casos.size() * 2:
		var c = casos[etapa / 2]
		if etapa % 2 == 0:
			h.global_position = Vector3(c[0].x, cena.altura(c[0].x, c[0].y) + 0.5, c[0].y)
			etapa += 1; f = 30
			return false
		var p: Vector3 = h.global_position
		var d: float = cena._dist_limite(p.x, p.z)
		var ok: bool = (d > cena.LIMITE_RAIO + 1.0) == c[1] or (c[1] and str(Engine.get_meta("teste_ir_para", "")) != "")
		printerr("TESTE %s %s -> (%.0f, %.0f) dist %.0f  %s" % [cena.AREA, str(c[0]), p.x, p.z, d, "ok" if ok else "FALHOU"])
		if not ok: falhas.append(str(c[0]))
		etapa += 1
		return false
	printerr("TESTE RESULTADO: ", "OK" if falhas.is_empty() else "FALHOU " + str(falhas))
	return true
