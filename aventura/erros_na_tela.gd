extends CanvasLayer
# Soulgate — mostra os ERROS do jogo na própria tela (caixa vermelha no alto), para o usuário mandar print
# quando algo trava no celular (no celular não dá para ver o depurador do Godot). Tocar na caixa esconde.
# Autoload "ErrosNaTela" (project.godot). Usa o Logger do Godot 4.5+.

const IGNORAR := ["UVs are required", "tangents", "ALSA", "audio driver"]

var caixa: PanelContainer
var texto: Label
var linhas: Array = []


class Ouvinte extends Logger:
	var dono: Node

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		var msg := rationale if rationale != "" else code
		var onde := "%s:%d" % [file.get_file(), line]
		dono.call_deferred("_mostrar", "%s  (%s %s)" % [msg, onde, function])

	func _log_message(_message: String, _error: bool) -> void:
		pass


func _init() -> void:
	layer = 128
	process_mode = Node.PROCESS_MODE_ALWAYS
	var o := Ouvinte.new()
	o.dono = self
	OS.add_logger(o)


func _ready() -> void:
	caixa = PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.45, 0.02, 0.02, 0.88)
	st.set_corner_radius_all(8)
	st.content_margin_left = 12
	st.content_margin_right = 12
	st.content_margin_top = 8
	st.content_margin_bottom = 8
	caixa.add_theme_stylebox_override("panel", st)
	caixa.position = Vector2(12, 60)
	caixa.custom_minimum_size = Vector2(500, 0)
	caixa.visible = false
	caixa.gui_input.connect(func(ev: InputEvent):
		if ev.is_pressed():
			caixa.visible = false
			linhas.clear())
	texto = Label.new()
	texto.add_theme_font_size_override("font_size", 15)
	texto.add_theme_color_override("font_color", Color(1, 0.95, 0.9))
	texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texto.custom_minimum_size = Vector2(760, 0)
	caixa.add_child(texto)
	add_child(caixa)


func _mostrar(msg: String) -> void:
	for ig in IGNORAR:
		if msg.contains(ig):
			return
	if caixa == null:
		return
	linhas.append(msg)
	while linhas.size() > 5:
		linhas.pop_front()
	texto.text = "ERRO (manda print pro Claude; toque para fechar):\n" + "\n".join(linhas)
	caixa.visible = true
