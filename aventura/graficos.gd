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


static func aplicar(arvore: SceneTree) -> void:
	var n := nivel()
	var vp := arvore.root
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = ESCALA[n]
	vp.msaa_3d = Viewport.MSAA_DISABLED if n == 2 else Viewport.MSAA_2X
	var cena := arvore.current_scene
	if cena == null:
		return
	for l in cena.find_children("*", "DirectionalLight3D", true, false):
		(l as DirectionalLight3D).shadow_enabled = n < 2
