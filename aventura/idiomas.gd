extends Node

const ARQUIVO := "user://idioma.cfg"
const CODIGOS := ["pt_BR", "en", "es"]
var atual := "pt_BR"
var catalogos: Array[Translation] = []

func _enter_tree() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(ARQUIVO) == OK:
		atual = str(cfg.get_value("interface","idioma","pt_BR"))
	if atual not in CODIGOS:
		atual = "pt_BR"
	var dados = JSON.parse_string(FileAccess.get_file_as_string("res://data/idiomas.json"))
	if dados is Dictionary:
		for i in 3:
			var tabela := Translation.new()
			tabela.locale = CODIGOS[i]
			for chave in dados:
				tabela.add_message(chave,chave if i == 0 else dados[chave][i-1])
			TranslationServer.add_translation(tabela)
			catalogos.append(tabela)
	TranslationServer.set_locale(atual)

func escolher(codigo: String) -> void:
	if codigo not in CODIGOS:
		return
	atual = codigo
	TranslationServer.set_locale(atual)
	var cfg := ConfigFile.new()
	cfg.set_value("interface","idioma",atual)
	if cfg.save(ARQUIVO) != OK:
		push_warning("Não foi possível guardar o idioma.")
