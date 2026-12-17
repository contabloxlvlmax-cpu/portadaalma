extends Node3D

const Esqueleto = preload("res://aventura/esqueleto.gd")
@onready var hud := self
var visivel := false


func mostrar_chefe(_nome, _vida) -> void:
	visivel = true


func esconder_chefe() -> void:
	visivel = false

class Alvo extends CharacterBody3D:
	var estado := "parado"
	var em_cena := false
	var dano := 0.0
	var aparar := false

	func receber_golpe(valor, _de, _tipo = "") -> String:
		if aparar:
			return "aparado"
		dano += valor
		return "atingido"


func _ready() -> void:
	var h := Alvo.new()
	add_child(h)
	h.add_to_group("heroi")
	var chefe := Esqueleto.new()
	add_child(chefe)
	chefe.set_physics_process(false)
	await get_tree().physics_frame
	h.position.z = 40
	chefe._physics_process(0.016)
	assert(chefe.estado == "vigia")
	h.position.z = 9
	chefe._physics_process(0.016)
	h.position.z = 55
	chefe._physics_process(0.016)
	assert(chefe.estado == "caça" and chefe.velocity.z > 4)
	chefe.position.z = 30
	h.position.z = 41
	chefe.recarga = 0
	chefe._physics_process(0.016)
	assert(chefe.estado == "magia" and visivel)
	h.estado = "morto"
	chefe._physics_process(0.016)
	assert(chefe.estado == "volta" and chefe.velocity.z < 0 and not visivel)
	var soldado := Esqueleto.new()
	soldado.posto = 1
	soldado.position.x = 8
	add_child(soldado)
	soldado.set_physics_process(false)
	assert(soldado.vida == 250)
	h.estado = "parado"
	h.position = Vector3(8, 0, 1.35)
	soldado.espera = 0
	soldado._physics_process(0.016)
	assert(soldado.estado == "ataque")
	soldado._physics_process(0.59)
	assert(h.dano == 62)
	h.aparar = true
	soldado._armar()
	soldado._physics_process(0.59)
	assert(soldado.estado == "tonto")
	print("TESTE OK — perseguição, magia, retorno, espadachim e aparo")
	get_tree().quit()
