extends SceneTree
# Save à prova de falha: grava 2x (cria .bak), estraga o principal e confere que lê a cópia.
const SAVE := preload("res://aventura/save.gd")
func _initialize() -> void:
	var sl := 97
	var a := ConfigFile.new(); a.set_value("heroi", "nivel", 7); SAVE.gravar(sl, a)
	var b := ConfigFile.new(); b.set_value("heroi", "nivel", 8); SAVE.gravar(sl, b)
	var ok1: bool = int(SAVE.ler(sl).get_value("heroi", "nivel", 0)) == 8
	var f := FileAccess.open(SAVE.arquivo(sl), FileAccess.WRITE); f.store_string("[heroi\nlixo ==="); f.close()
	var c := SAVE.ler(sl)
	var ok2: bool = c != null and int(c.get_value("heroi", "nivel", 0)) == 7
	var sem_tmp := not FileAccess.file_exists(SAVE.arquivo(sl) + ".tmp")
	printerr("SAVE lê o novo: ", ok1, " | principal estragado -> lê a cópia: ", ok2, " | sem .tmp: ", sem_tmp)
	for fim in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(SAVE.arquivo(sl) + fim): DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE.arquivo(sl) + fim))
	printerr("TESTE SAVE OK" if ok1 and ok2 and sem_tmp else "TESTE SAVE FALHOU")
	quit()
