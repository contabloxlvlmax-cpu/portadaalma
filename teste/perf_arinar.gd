extends SceneTree
# Soulgate Aventura — MEDIDOR DE DESEMPENHO do Arinar (para achar o que pesa / trava).
#   godot --path . -s res://teste/perf_arinar.gd     (de preferência com tela: xvfb-run ... --rendering-driver opengl3)
# 1) põe o herói em vários pontos da vila e mede: tempo de quadro (média, p95, máximo), tempo dos scripts
#    (_process e _physics_process), chamadas de desenho, triângulos, objetos e luzes.
# 2) desliga um tipo de script por vez e vê quanto o tempo dos scripts cai (quem gasta mais).
# 3) esconde uma parte da cena por vez e vê quanto cai em chamadas de desenho / triângulos / tempo de quadro.
# env PERF_HORA=21 mede de noite. Resultado no terminal (linhas "PERF").

const PONTOS := {
	"praca": Vector3(58, 14.5, 58),
	"guilda": Vector3(32, 22.0, 33),
	"ribeira": Vector3(95, 2.3, 127),
	"mercado": Vector3(70, 14.6, 55),
}

var vila: Node


func _initialize() -> void:
	change_scene_to_file("res://aventura/arinar.tscn")
	await create_timer(8.0).timeout
	vila = current_scene
	if OS.get_environment("PERF_HORA") != "":
		vila.ciclo.hora = float(OS.get_environment("PERF_HORA"))
	print("PERF luzes OmniLight: ", root.find_children("*", "OmniLight3D", true, false).size(),
		" · com sombra: ", root.find_children("*", "OmniLight3D", true, false).filter(func(l): return l.shadow_enabled).size(),
		" · nós na cena: ", Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		" · corpos físicos: ", root.find_children("*", "CollisionObject3D", true, false).size())
	var modo := OS.get_environment("PERF_MODO")       # "" = tudo; "scripts"; "partes"
	for nome in (PONTOS if modo in ["", "pontos"] else {}):
		_por_heroi(PONTOS[nome])
		await create_timer(2.0).timeout
		var r: Dictionary = await _medir(3.0)
		print("PERF ponto %-8s %s" % [nome, _txt(r)])
	if modo == "partes":
		await _partes()
		quit()
		return
	if modo == "pontos":
		quit()
		return
	# ----- quem gasta nos scripts -----
	_por_heroi(PONTOS["praca"])
	await create_timer(1.5).timeout
	var base: Dictionary = await _medir(2.5)
	print("PERF base praça: ", _txt(base))
	var grupos := {}
	for n in root.find_children("*", "Node", true, false):
		if n.get_script() == null:
			continue
		if not (n.is_processing() or n.is_physics_processing()):
			continue
		var chave: String = n.get_script().resource_path.get_file()
		if not grupos.has(chave):
			grupos[chave] = []
		grupos[chave].append(n)
	var linhas := []
	for chave in grupos:
		var lista: Array = grupos[chave]
		var est := []
		for n in lista:
			est.append([n, n.is_processing(), n.is_physics_processing()])
			n.set_process(false)
			n.set_physics_process(false)
		await create_timer(0.5).timeout
		var r: Dictionary = await _medir(2.0)
		for e in est:
			if is_instance_valid(e[0]):
				e[0].set_process(e[1])
				e[0].set_physics_process(e[2])
		var ganho: float = (base["proc"] + base["fis"]) - (r["proc"] + r["fis"])
		linhas.append([ganho, "PERF script %-22s x%-3d gasta ~%.2f ms/quadro" % [chave, lista.size(), ganho]])
	linhas.sort_custom(func(a, b): return a[0] > b[0])
	for l in linhas:
		print(l[1])
	if modo == "":
		await _partes()
	quit()


# esconde um TIPO de coisa por vez (agrupado pelo nome) e conta quanto cai em desenhos e triângulos
func _partes() -> void:
	_por_heroi(PONTOS["praca"])
	await create_timer(1.5).timeout
	var base: Dictionary = await _medir(1.2)
	print("PERF base partes: ", _txt(base))
	var tipos := {}
	for c in vila.get_children():
		if not (c is Node3D) or not c.visible or c == vila.heroi:
			continue
		var nome := str(c.name).rstrip("0123456789_@").left(24)
		if c is MultiMeshInstance3D:
			nome = "MultiMesh:" + (c.multimesh.mesh.resource_name if c.multimesh and c.multimesh.mesh else "?").left(14)
		if not tipos.has(nome):
			tipos[nome] = []
		tipos[nome].append(c)
	var linhas := []
	for nome in tipos:
		for c in tipos[nome]:
			c.visible = false
		await process_frame
		await process_frame
		var r: Dictionary = await _medir(0.1)
		for c in tipos[nome]:
			c.visible = true
		linhas.append([base["draw"] - r["draw"], "PERF parte %-26s x%-4d -%4d desenhos  -%7d triângulos" % [
			nome, tipos[nome].size(), base["draw"] - r["draw"], base["tri"] - r["tri"]]])
	linhas.sort_custom(func(a, b): return a[0] > b[0])
	for l in linhas.slice(0, 25):
		print(l[1])


func _por_heroi(p: Vector3) -> void:
	var h: Node3D = vila.heroi
	h.global_position = p + Vector3(0, 0.6, 0)
	if h is CharacterBody3D:
		h.velocity = Vector3.ZERO


func _medir(seg: float) -> Dictionary:
	var dts := []
	var proc := 0.0
	var fis := 0.0
	var draw := 0.0
	var tri := 0.0
	var obj := 0.0
	var n := 0
	var t0 := Time.get_ticks_usec()
	var ult := t0
	while Time.get_ticks_usec() - t0 < seg * 1000000.0:
		await process_frame
		var agora := Time.get_ticks_usec()
		dts.append((agora - ult) / 1000.0)
		ult = agora
		proc += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		fis += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		draw += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		tri += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		obj += Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
		n += 1
	if dts.size() > 1:
		dts.pop_front()
	dts.sort()
	n = maxi(n, 1)
	var med := 0.0
	for d in dts:
		med += d
	med /= maxf(dts.size(), 1)
	return {"quadro": med, "p95": dts[int(dts.size() * 0.95)] if dts.size() > 0 else 0.0,
		"max": dts.back() if dts.size() > 0 else 0.0, "proc": proc / n, "fis": fis / n,
		"draw": int(draw / n), "tri": int(tri / n), "obj": int(obj / n), "n": n}


func _txt(r: Dictionary) -> String:
	return "quadro %.1f ms (p95 %.1f, máx %.1f) · scripts %.2f + física %.2f ms · %d desenhos · %d triângulos · %d objetos" % [
		r["quadro"], r["p95"], r["max"], r["proc"], r["fis"], r["draw"], r["tri"], r["obj"]]
