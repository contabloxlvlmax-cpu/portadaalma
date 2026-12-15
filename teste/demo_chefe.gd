extends Node
# Vídeo de demonstração da luta contra o Vorhal (o herói é controlado por um "robô" simples).
# Rodar com o Movie Maker do Godot:
#   godot --path . --write-movie /tmp/luta.avi --fixed-fps 30 res://teste/demo_chefe.tscn
var p
var h
var c
var t := 0.0
var fase := 0
var reagiu := ""                # golpe ao qual o robô já reagiu
var t_atacar := 0.0
var lado := 1.0
var foco_ok := false


func _ready() -> void:
	OS.set_environment("CHEFE_SALAO", "1")      # 14/12: o Vorhal só aparece no Salão com isto
	p = load("res://aventura/salao.tscn").instantiate()
	add_child(p)
	h = p.heroi
	c = p.chefe
	h.ficha.hp_max = 1500
	h.ficha.hp = 1500
	c.vida_max = 1600.0
	c.vida = 1600.0


func _physics_process(delta: float) -> void:
	t += delta
	if h == null:
		return
	# não deixa o herói morrer no vídeo
	if h.ficha.hp < h.ficha.hp_max * 0.35:
		h.ficha.hp = h.ficha.hp_max * 0.8
	h.vigor = maxf(h.vigor, 35.0)
	if t < 4.2:
		# entra pelo portão andando
		h.entrada = Vector2(0, 1.0) if t > 0.8 else Vector2.ZERO
		return
	if not foco_ok and c.vivo() and c.estado != "despertar":
		foco_ok = h.focar()
	if c.estado == "despertar":
		h.entrada = Vector2.ZERO
		return
	# roteiro: aos 32 s ele vai juntar poder; aos 52 s está quase morto
	if t > 32.0 and c.poder_usado == 0 and c.fracao_vida() > 0.6:
		c.vida = c.vida_max * 0.6
	if t > 54.0 and c.vida > c.vida_max * 0.06 and c.estado != "morto":
		c.vida = c.vida_max * 0.05
	if c.estado == "morto":
		h.entrada = Vector2.ZERO
		h.defender(false)
		if t > _t_morte() + 5.5:
			get_tree().quit()
		return
	_robo(delta)


var _morte := -1.0
func _t_morte() -> float:
	if _morte < 0.0:
		_morte = t
	return _morte


func _robo(delta: float) -> void:
	var v: Vector3 = c.global_position - h.global_position
	v.y = 0.0
	var d := v.length()
	t_atacar -= delta
	# distância: fica a uns 3 m, andando de lado
	var frente := 0.0
	if d > 4.2:
		frente = 1.0
	elif d < 2.4:
		frente = -0.6
	# anda de lado; perto do muro, de lado para o meio da arena
	var direita := Vector3(-v.z, 0.0, v.x).normalized()
	var pos: Vector3 = h.global_position
	pos.y = 0.0
	if pos.length() > 7.5:
		lado = 1.0 if direita.dot(-pos) > 0.0 else -1.0
	elif int(t / 4.0) % 2 == 0:
		lado = 1.0
	else:
		lado = -1.0
	h.entrada = Vector2(lado * 0.5, frente)
	if c.estado == "golpe":
		var g: Dictionary = c.golpe
		var nome: String = g["nome"]
		var f: float = c.anim.current_animation_position / c._dur(g["anim"])
		var chave := nome + str(c.batidas.size()) + str(c.mortais)
		if reagiu != chave:
			var js: Array = g["janelas"]
			var inicio: float = float(js[0][0]) if not js.is_empty() else 1.0
			if g.has("mortal") or g.has("salto"):
				inicio = float(js[0][0]) - 0.06
			if nome == "brasas":
				inicio = float(g["joga"]) + 0.02
			var perto: bool = d < float(g.get("alcance", 3.0)) + 1.6 or g.has("mortal") or g.has("salto") or nome == "brasas" or nome == "estocada_desliza" or nome == "corte_arrastado"
			var vel: float = float(g["v"]) * c._mult_vel()
			var falta: float = (inicio - f) * c._dur(g["anim"]) / maxf(vel, 0.1)
			if perto and f >= float(g["prep"]) - 0.02 and falta <= 0.11 and falta > -0.05:
				reagiu = chave
				if g["aparavel"] and randf() < 0.7:
					h.aparar()
				else:
					h.entrada = Vector2(lado, 0.0)
					h.rolar()
		return
	if c.estado == "tonto" and d < 3.8:
		h.entrada = Vector2(0, 1.0 if d > 2.2 else 0.0)
		h.atacar()          # contra-ataque
		return
	if c.estado in ["recuperar", "poder", "dor", "caido"] and d < 3.4 and t_atacar <= 0.0:
		h.atacar()
		t_atacar = 0.42 if c.estado == "poder" else 0.55
	elif c.estado in ["recuperar", "poder"] and d >= 3.4:
		h.entrada = Vector2(0, 1.0)
