extends Node
# Teste: fica na raiz depois da troca de cena e vê se o guia continua na cena nova (guilda/salão).
var pasta := ""

func _ready() -> void:
	await get_tree().create_timer(2.5).timeout
	var c = get_tree().current_scene
	print("TESTE cena nova: ", c.name if c else "nenhuma")
	var g = c.get("guia") if c else null
	if g == null:
		print("TESTE cena nova sem guia")
		get_tree().quit()
		return
	print("TESTE guia na cena nova: ativo=%s destino=%s" % [g.ativo, g.nome_destino])
	var tt := 0.0
	var foto := false
	while g != null and is_instance_valid(g) and g.ativo and tt < 40.0:
		await get_tree().physics_frame
		tt += 1.0 / Engine.physics_ticks_per_second
		if not foto and tt > 1.5 and pasta != "":
			foto = true
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/guia_dentro.png" % pasta)
	if is_instance_valid(g):
		print("TESTE guia na cena nova terminou em %.0f s, herói em %s" % [tt, c.heroi.global_position.snapped(Vector3.ONE * 0.1)])
	await RenderingServer.frame_post_draw
	if pasta != "":
		get_viewport().get_texture().get_image().save_png("%s/guia_fim_dentro.png" % pasta)
	get_tree().quit()
