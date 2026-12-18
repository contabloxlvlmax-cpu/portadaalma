extends SceneTree
# Mede o peso de uma cena (15/12 -> 17/12/2026, otimização). Env: CENA (res://...), MISSAO (id ou "fim"), POS "x,z;x,z",
# QUADROS (por ponto). Imprime: desenhos, triângulos, objetos, tempo de script (process/physics), nós.
const SAVE := preload("res://aventura/save.gd")
var cena: Node
var pontos: Array = []
var k := -1
var f := 0
var acum := {}
var quadros := 40
var esperar := 0
var t_ant := 0
var aplicou := false

func _desligar() -> void:
	var off := OS.get_environment("OFF").split(",", false)
	for o in off:
		match o.get_slice(":", 0):
			"sombra":
				for l in cena.find_children("*", "DirectionalLight3D", true, false):
					l.shadow_enabled = false
			"luzes":
				for l in cena.find_children("*", "OmniLight3D", true, false):
					l.visible = false
			"msaa":
				root.msaa_3d = Viewport.MSAA_DISABLED
			"escala":
				root.scaling_3d_scale = float(o.get_slice(":", 1))
			"glow", "nevoa", "ssao":
				for we in cena.find_children("*", "WorldEnvironment", true, false):
					var env: Environment = we.environment
					if o == "glow": env.glow_enabled = false
					if o == "nevoa": env.fog_enabled = false
					if o == "ssao": env.ssao_enabled = false
			"grama", "plantas", "casas", "terreno", "agua", "particulas":
				for n in cena.find_children("*", "GeometryInstance3D", true, false):
					var nm := String(n.name).to_lower() + " " + String(n.get_parent().name).to_lower()
					var mm = n is MultiMeshInstance3D
					var grama: bool = mm and n.multimesh and n.multimesh.instance_count > 400
					if o == "grama" and grama: n.visible = false
					elif o == "plantas" and mm and not grama: n.visible = false
					elif o == "particulas" and (n is GPUParticles3D or n is CPUParticles3D): n.visible = false
	printerr("DESLIGADO ", off)

func _initialize() -> void:
	SAVE.apagar_tudo()
	var e = preload("res://aventura/estado.gd").new()
	e.carregar()
	e.marcos["acordou"] = true
	e.receber_kit()
	e.nivel = 6
	var mid := OS.get_environment("MISSAO")
	if mid == "" or mid == "fim":
		e.missao = e.missoes.size()
	else:
		for i in e.missoes.size():
			if e.missoes[i]["id"] == mid:
				e.missao = i
	e.salvar()
	quadros = int(OS.get_environment("QUADROS")) if OS.get_environment("QUADROS") != "" else 40
	for p in OS.get_environment("POS").split(";", false):
		var xz := p.split(",")
		pontos.append(Vector2(float(xz[0]), float(xz[1])))
	cena = load(OS.get_environment("CENA")).instantiate()
	root.add_child(cena)
	current_scene = cena

func _process(_d: float) -> bool:
	f += 1
	if f < 30:
		return false
	if not aplicou:
		aplicou = true
		_desligar()
	var h = cena.get("heroi")
	if k == -1 or (f - esperar) >= quadros:
		if k >= 0:
			_relatorio()
			if OS.get_environment("FOTO") != "":
				root.get_texture().get_image().save_png("%s_%d.png" % [OS.get_environment("FOTO"), k])
		k += 1
		if k >= pontos.size() and not (pontos.is_empty() and k == 0):
			printerr("NOS ", Performance.get_monitor(Performance.OBJECT_NODE_COUNT), " MEMORIA_MB ", int(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0),
				" VIDEO_MB ", int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0))
			return true
		if k < pontos.size() and h:
			var p: Vector2 = pontos[k]
			h.global_position = Vector3(p.x, cena.altura(p.x, p.y) + 0.3, p.y)
		acum = {"dc": 0.0, "tri": 0.0, "obj": 0.0, "proc": 0.0, "fis": 0.0, "n": 0}
		esperar = f + 8
		t_ant = 0
		return false
	if f < esperar:
		return false
	acum["dc"] += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	acum["tri"] += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	acum["obj"] += Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
	acum["proc"] += Performance.get_monitor(Performance.TIME_PROCESS)
	acum["fis"] += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
	acum["n"] += 1
	var agora := Time.get_ticks_usec()
	if t_ant > 0:
		acum["ms"] = acum.get("ms", 0.0) + (agora - t_ant) / 1000.0
	t_ant = agora
	return false

func _relatorio() -> void:
	var n: float = maxf(1.0, acum["n"])
	var p: Vector2 = pontos[k] if k < pontos.size() else Vector2.ZERO
	printerr("QUADRO %.0f ms" % (acum.get("ms", 0.0) / maxf(1.0, n - 1)))
	printerr("PERF %s ponto %s  desenhos %d  triangulos %dk  objetos %d  script %.1f ms  fisica %.1f ms" % [
		OS.get_environment("CENA").get_file(), str(p), acum["dc"] / n, acum["tri"] / n / 1000.0, acum["obj"] / n,
		acum["proc"] / n * 1000.0, acum["fis"] / n * 1000.0])
