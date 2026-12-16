@tool
extends EditorPlugin

var dados := Dados.new()

func _enter_tree() -> void:
	add_export_plugin(dados)

func _exit_tree() -> void:
	remove_export_plugin(dados)

class Dados extends EditorExportPlugin:
	func _get_name() -> String:
		return "DadosSoulgate"

	func _export_begin(_recursos: PackedStringArray, _depuracao: bool, _saida: String, _opcoes: int) -> void:
		# O jogo lê estes arquivos diretamente com FileAccess.
		for pasta in ["res://aventura/dados", "res://data"]:
			for nome in DirAccess.get_files_at(pasta):
				if nome.get_extension() in ["bin", "json"]:
					var caminho: String = pasta.path_join(nome)
					var bytes := FileAccess.get_file_as_bytes(caminho)
					if bytes.is_empty():
						push_error("Dados ausentes ou vazios: " + caminho)
					else:
						add_file(caminho, bytes, false)

	func _export_file(caminho: String, _tipo: String, _recursos: PackedStringArray) -> void:
		# Evita cópia dupla quando o filtro manual já inclui estes arquivos.
		if caminho.get_base_dir() in ["res://aventura/dados", "res://data"] and caminho.get_extension() in ["bin", "json"]:
			skip()
