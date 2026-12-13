extends Node
# Soulgate Aventura — SOM AMBIENTE (13/12/2026): sons de fundo em loop (pássaros, vento, rio, lareira...).
# Cada cena cria um destes e liga as "camadas" que quer. Cada camada tem um alvo de 0 a 1 e sobe/desce
# devagar até ele, então as trocas (vila -> campo, dia -> noite, chegar perto do rio) são sempre suaves.
#   var amb := preload("res://aventura/ambiente.gd").new(); add_child(amb)
#   amb.camada("vila", -14.0)     # arquivo aventura/sons/amb_vila.ogg, volume máximo em dB
#   amb.alvo("vila", 1.0)         # 0 = mudo, 1 = volume cheio
# Tudo toca no canal "Ambiente" (barra própria no menu Som).

var camadas := {}          # nome -> {p: AudioStreamPlayer, db: float, alvo: float, atual: float}
var velocidade := 0.4      # quanto o volume anda por segundo (0 -> 1 em 2,5 s)


func camada(nome: String, db_max: float, alvo_inicial := 0.0) -> void:
	var caminho := "res://aventura/sons/amb_%s.ogg" % nome
	if camadas.has(nome) or not ResourceLoader.exists(caminho):
		return
	var st: AudioStreamOggVorbis = load(caminho)
	st.loop = true
	var p := AudioStreamPlayer.new()
	p.stream = st
	p.bus = "Ambiente"
	p.volume_db = -80.0
	add_child(p)
	# cada camada começa num ponto diferente do loop, para não soarem sempre iguais ao entrar na cena
	p.play(randf() * st.get_length() * 0.8)
	camadas[nome] = {"p": p, "db": db_max, "alvo": alvo_inicial, "atual": 0.0}


func alvo(nome: String, v: float) -> void:
	if camadas.has(nome):
		camadas[nome]["alvo"] = clampf(v, 0.0, 1.0)


# some com tudo devagar (ao sair da cena)
func calar(seg := 1.5) -> void:
	velocidade = 1.0 / maxf(seg, 0.05)
	for n in camadas:
		camadas[n]["alvo"] = 0.0


func _process(delta: float) -> void:
	for n in camadas:
		var c: Dictionary = camadas[n]
		c["atual"] = move_toward(c["atual"], c["alvo"], velocidade * delta)
		var p: AudioStreamPlayer = c["p"]
		var a: float = c["atual"]
		# curva suave (seno) para a subida não parecer "degrau"
		var g := sin(a * PI * 0.5)
		p.volume_db = -80.0 if g < 0.001 else c["db"] + linear_to_db(g)
