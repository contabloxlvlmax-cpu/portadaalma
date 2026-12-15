extends RefCounted
# Soulgate Aventura — QUALIDADE GRÁFICA (Menu > Opções > "Gráficos"). Salvo em user://config.cfg [geral] graficos.
#   0 Alto : 3D na resolução cheia da tela, sombras, MSAA 2x
#   1 Médio: 3D a 80% da tela (padrão; alivia muito a placa do celular), sombras, MSAA 2x
#   2 Leve : 3D a 67%, sem sombra do sol, sem MSAA
# Chamado pelo hud.gd ao abrir cada cena (Arinar, Guilda, Salão) e ao trocar no menu.

const NOMES := ["Alto", "Médio", "Leve"]
const ESCALA := [1.0, 0.8, 0.67]


static func nivel() -> int:
	var conf := ConfigFile.new()
	conf.load("user://config.cfg")
	return clampi(int(conf.get_value("geral", "graficos", 1)), 0, 2)


static func trocar() -> int:
	var n := (nivel() + 1) % 3
	var conf := ConfigFile.new()
	conf.load("user://config.cfg")
	conf.set_value("geral", "graficos", n)
	conf.save("user://config.cfg")
	return n


# ---------------------------------------------------------------- ESTILO (13/12/2026): "Normal" ou "Desenho" (cartoon)
const ESTILOS := ["Normal", "Desenho"]

static func estilo() -> int:
	var conf := ConfigFile.new()
	conf.load("user://config.cfg")
	return clampi(int(conf.get_value("geral", "estilo", 0)), 0, 1)


static func trocar_estilo() -> int:
	var n := (estilo() + 1) % ESTILOS.size()
	var conf := ConfigFile.new()
	conf.load("user://config.cfg")
	conf.set_value("geral", "estilo", n)
	conf.save("user://config.cfg")
	return n


# põe (ou tira) o quadrado com o filtro na frente da câmera da cena
static func _aplicar_estilo(arvore: SceneTree) -> void:
	var cam := arvore.root.get_camera_3d()
	if cam == null:
		return
	var velho := cam.get_node_or_null("filtro_desenho")
	if estilo() == 0:
		if velho:
			velho.queue_free()
		return
	if velho:
		return
	var mi := MeshInstance3D.new()
	mi.name = "filtro_desenho"
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	mi.mesh = q
	var m := ShaderMaterial.new()
	m.shader = load("res://aventura/filtro_desenho.gdshader")
	m.render_priority = 100
	if arvore.current_scene != null and arvore.current_scene.has_method("ajustar_paisagem"):
		# Desenhar antes da transparência da água, pétalas e efeitos do jogador.
		m.render_priority = -120
		m.set_shader_parameter("arinar", true)
		m.set_shader_parameter("saturacao", 1.15)
		m.set_shader_parameter("forca_faixas", 0.47)
		m.set_shader_parameter("grossura", 1.12)
		m.set_shader_parameter("cor_contorno", Color("192734a3"))
	mi.material_override = m
	mi.extra_cull_margin = 16384.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(0, 0, -1.0)
	cam.add_child(mi)


static func aplicar(arvore: SceneTree) -> void:
	_aplicar_estilo(arvore)
	var n := nivel()
	var vp := arvore.root
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = ESCALA[n]
	vp.msaa_3d = Viewport.MSAA_DISABLED if n == 2 else Viewport.MSAA_2X
	var cena := arvore.current_scene
	if cena == null:
		return
	if cena.has_method("ajustar_paisagem"):
		cena.call("ajustar_paisagem", n)
	for l in cena.find_children("*", "DirectionalLight3D", true, false):
		(l as DirectionalLight3D).shadow_enabled = n < 2
