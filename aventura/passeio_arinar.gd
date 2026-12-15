extends Node3D
## Prévia independente. Execute esta cena com F6. Não abre nem escreve o save.
const VISTAS := [
	["Praça da Fonte", Vector3(58, 17.3, 72.5), Vector3(58, 16.3, 62)],
	["Mercado", Vector3(58, 18.2, 60), Vector3(51, 16.8, 57)],
	["Guilda", Vector3(32, 24.3, 38), Vector3(32, 25.3, 27)],
	["Ponte Velha", Vector3(58.15, 5.1, 143), Vector3(58.15, 3.4, 161)],
	["Vila de Arinar", Vector3(73, 41, 101), Vector3(55, 15, 57)]
]
const HORAS := [6.4, 12.0, 15.5, 17.5, 22.0]
var vila := preload("res://aventura/arinar.gd").new()
var cam := Camera3D.new()
var painel := CanvasLayer.new()
var vista := 0
var luz := 2
var nome: Button
var hora: Button

func _ready() -> void:
	vila.cinema = true
	add_child(vila)
	vila.ciclo.set_process(false)
	cam.far = 100.0
	cam.fov = 59.0
	add_child(cam)
	cam.make_current()
	add_child(painel)
	var fila := HBoxContainer.new()
	painel.add_child(fila)
	fila.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	fila.grow_horizontal = Control.GROW_DIRECTION_BOTH
	fila.grow_vertical = Control.GROW_DIRECTION_BEGIN
	fila.offset_top = -92
	fila.offset_bottom = -20
	fila.add_theme_constant_override("separation", 12)
	nome = _botao(fila, 295, _proxima)
	hora = _botao(fila, 210, _tempo)
	_botao(fila, 210, func(): painel.hide()).text = "Ocultar painel"
	_botao(fila, 155, _voltar).text = "Voltar"
	mostrar(0, 2)
	var n := preload("res://aventura/graficos.gd").nivel()
	vila.sol.shadow_enabled = n < 2
	get_viewport().scaling_3d_scale = preload("res://aventura/graficos.gd").ESCALA[n]
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED if n == 2 else Viewport.MSAA_2X

func _botao(fila: HBoxContainer, largura: int, acao: Callable) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(largura, 68)
	b.add_theme_font_size_override("font_size", 21)
	b.add_theme_color_override("font_color", Color("fff0bc"))
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color("182a32e8")
	estilo.set_corner_radius_all(14)
	estilo.border_color = Color("ceb373")
	estilo.set_border_width_all(2)
	b.add_theme_stylebox_override("normal", estilo)
	b.pressed.connect(acao)
	fila.add_child(b)
	return b

func mostrar(i: int, j: int) -> void:
	vista = i
	luz = j
	cam.global_position = VISTAS[i][1]
	cam.look_at(VISTAS[i][2])
	vila.ciclo.hora = HORAS[j]
	vila.ciclo.atualizar_agora()
	vila.brisa.atualizar(vila.ciclo.noite_fator())
	nome.text = str(VISTAS[i][0]) + "   ›"
	hora.text = "Hora   " + vila.ciclo.texto_hora() + "   ›"

func _proxima() -> void:
	mostrar((vista+1)%VISTAS.size(), luz)

func _tempo() -> void:
	mostrar(vista, (luz+1)%HORAS.size())

func _voltar() -> void:
	get_tree().change_scene_to_file("res://aventura/inicio.tscn")

func _unhandled_input(e: InputEvent) -> void:
	if not painel.visible and ((e is InputEventScreenTouch and e.pressed) or (e is InputEventMouseButton and e.pressed)):
		painel.show()
	if e.is_action_pressed("ui_cancel"):
		if painel.visible:
			_voltar()
		else:
			painel.show()
	elif e.is_action_pressed("ui_right"):
		_proxima()
	elif e.is_action_pressed("ui_up"):
		_tempo()
	elif e.is_action_pressed("ui_accept"):
		painel.visible = not painel.visible
