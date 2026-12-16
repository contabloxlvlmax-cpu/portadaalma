extends "res://aventura/chefe.gd"
# Soulgate Aventura — MINI-CHEFE DO PRÓLOGO: O CARRASCO DE CINZAS (14/12/2026).
# Um soldado que absorveu tanto cristal que virou uma montanha de armadura e brasa. Veio buscar "o menino do cesto".
# Usa a luta do chefe (chefe.gd) com outro nome, outra cor (cinza e brasa), mais pesado e sem o "poder" de ajoelhar.
# Ele NÃO morre: com pouca vida, foge (sinal "fugiu"). Com pouco mais da metade da vida avisa ("meio") para a cena
# do Roderic entrar na frente do golpe (prologo.gd cuida das cenas).

signal meio
signal fugiu

const ESCALA_C := 1.45
var avisou_meio := false
var fugindo := false
const Magia := preload("res://aventura/magia_sombria.gd")
var magia := Magia.new()
var recarga_espadas := 0.0


func _init() -> void:
	nome = "Carrasco de Cinzas"
	nivel = 8
	vida_max = 1700.0
	dano = 135.0
	xp = 900
	ouro = 150
	raio_despertar = 11.0
	raio_corpo = 0.5
	poder_usado = 2              # sem a fase de ajoelhar e juntar poder (a "fúria" aqui é a do Thalion)


func _carregar_modelo() -> void:
	super._carregar_modelo()
	modelo.scale = Vector3.ONE * ESCALA_C
	# cinza de carvão com veias de brasa (o modelo base é a armadura do Vorhal, tingida)
	for n in modelo.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for s in mi.get_surface_override_material_count():
			var m := mi.get_surface_override_material(s) as StandardMaterial3D
			if m == null:
				continue
			if m in _mat_runas:
				m.albedo_color = Color(1.0, 0.36, 0.08)
			else:
				m.albedo_color = Color(0.55, 0.5, 0.47)
				m.metallic = 0.35
				m.roughness = 0.7


func _ready() -> void:
	super._ready()
	add_child(magia)
	var brasa := OmniLight3D.new()
	brasa.light_color = Color(1.0, 0.42, 0.12)
	brasa.light_energy = 3.2
	brasa.omni_range = 6.5
	brasa.position = Vector3(0.0, 2.0, 1.8)
	add_child(brasa)


func _andar(para_heroi: Vector3, d: float, frente: Vector3, delta: float) -> Vector3:
	if recarga_espadas <= 0 and d > 0.1 and d < 15 and not heroi.em_cena and seq.is_empty():
		rumo = atan2(para_heroi.x,para_heroi.z)
		magia.rotation.y = rumo
		velocity.x = 0
		velocity.z = 0
		_mudar("espadas")
		magia.iniciar()
		_tocar("ch_explodir", _dur("ch_explodir") / Magia.FIM, 0.15, true)
		recarga_espadas = 12.0
		return Vector3.ZERO
	return super._andar(para_heroi,d,frente,delta)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	recarga_espadas -= delta
	if fugindo or not is_instance_valid(heroi) or heroi.em_cena or heroi.estado == "morto":
		if estado == "espadas" or magia.lancadas > 0:
			_interromper_magia()
		return
	if magia.voar(delta,heroi):
		_ser_aparado()
	elif estado == "espadas":
		magia.invocar(t_estado,heroi.global_position)
		if t_estado >= Magia.FIM:
			_mudar("andar")
			t_pensar = 0.65


func _interromper_magia() -> void:
	magia.cancelar()
	if estado == "espadas":
		_mudar("andar")
		t_pensar = 0.65


func _mult_vel() -> float:
	return super._mult_vel() * 0.88       # pesado: um pouco mais lento que o Vorhal


func receber_dano(valor: float, de: Node3D, golpe := -1) -> void:
	if fugindo:
		return
	if vida - valor <= vida_max * 0.12:
		vida = vida_max * 0.12
		_fugir()
		return
	super.receber_dano(valor, de, golpe)
	if not avisou_meio and fracao_vida() <= 0.55:
		avisou_meio = true
		_interromper_magia()
		meio.emit()


func levar_estocada(valor: float, de: Node3D) -> void:
	if fugindo:
		return
	if vida - valor <= vida_max * 0.12:
		vida = vida_max * 0.12
		_fugir()
		return
	super.levar_estocada(valor, de)
	if not avisou_meio and fracao_vida() <= 0.55:
		avisou_meio = true
		_interromper_magia()
		meio.emit()


func _fugir() -> void:
	fugindo = true
	_interromper_magia()
	seq.clear()
	_rastro_ligado = false
	_mudar("fuga")                        # estado sem cérebro: fica parado, ajoelhado (a cena da fuga cuida do resto)
	_tocar("ch_ajoelhar", 0.8, 0.1, true)
	collision_layer = 0
	if hud and hud.has_method("esconder_chefe"):
		hud.esconder_chefe()
	fugiu.emit()


func _renascer() -> void:
	if fugindo:
		return
	avisou_meio = false
	_interromper_magia()
	recarga_espadas = 0
	super._renascer()
	poder_usado = 2


func _atualizar_tela() -> void:
	if fugindo:
		return
	super._atualizar_tela()


# some numa nuvem de brasa (chamado pela cena da fuga)
func sumir() -> void:
	_faiscas_em(global_position + Vector3.UP * 1.4, Color(1.0, 0.45, 0.12), 70)
	_aura.emitting = true
	var tw := create_tween()
	tw.tween_property(visual, "scale", Vector3(1.0, 0.05, 1.0), 0.6).set_delay(0.5)
	tw.tween_callback(func(): visible = false)
