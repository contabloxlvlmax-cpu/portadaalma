extends RefCounted
# Soulgate Aventura — SAVE próprio (projeto separado do Soulgate Online desde 01/12/2026).
# Mesmo formato do jogo antigo: user://personagens/p<slot>.cfg (seção [heroi]) + user://config.cfg.
# Na 1ª vez, se não houver herói aqui, COPIA os saves do Soulgate Online deste celular
# (pasta app_userdata/Soulgate Online, ao lado da deste projeto). Depois disso os dois jogos são independentes.

const PASTA := "user://personagens"
const ONLINE := "Soulgate Online"


static func arquivo(slot: int) -> String:
	return "%s/p%d.cfg" % [PASTA, slot]


static func slots() -> Array:
	var r: Array = []
	var d := DirAccess.open(PASTA)
	if d == null:
		return r
	for f in d.get_files():
		if f.begins_with("p") and f.ends_with(".cfg") and f.substr(1, f.length() - 5).is_valid_int():
			r.append(int(f.substr(1, f.length() - 5)))
	r.sort()
	return r


static func migrar() -> void:
	if not slots().is_empty():
		return
	var outra := OS.get_user_data_dir().get_base_dir().path_join(ONLINE)
	var d := DirAccess.open(outra.path_join("personagens"))
	if d == null:
		return
	DirAccess.make_dir_recursive_absolute(PASTA)
	var n := 0
	for f in d.get_files():
		if f.ends_with(".cfg"):
			if DirAccess.copy_absolute(outra.path_join("personagens").path_join(f), ProjectSettings.globalize_path(PASTA).path_join(f)) == OK:
				n += 1
	# opções (som etc.) só se ainda não houver as daqui
	if not FileAccess.file_exists("user://config.cfg") and FileAccess.file_exists(outra.path_join("config.cfg")):
		DirAccess.copy_absolute(outra.path_join("config.cfg"), ProjectSettings.globalize_path("user://config.cfg"))
	print("save: %d herói(s) copiado(s) do Soulgate Online" % n)


static func escolher_slot() -> int:
	var lista := slots()
	if lista.is_empty():
		return 0
	var conf := ConfigFile.new()
	conf.load("user://config.cfg")
	var s := int(conf.get_value("aventura", "slot", -1))
	if s in lista:
		return s
	# o herói de nível mais alto
	var melhor: int = lista[0]
	var nv := -1
	for sl in lista:
		var cf := ler(sl)
		if cf != null and int(cf.get_value("heroi", "nivel", 1)) > nv:
			nv = int(cf.get_value("heroi", "nivel", 1))
			melhor = sl
	return melhor


static func ler(slot: int) -> ConfigFile:
	var cf := ConfigFile.new()
	if cf.load(arquivo(slot)) != OK:
		return null
	return cf


static func gravar(slot: int, cf: ConfigFile) -> void:
	DirAccess.make_dir_recursive_absolute(PASTA)
	cf.save(arquivo(slot))
	var conf := ConfigFile.new()
	conf.load("user://config.cfg")
	conf.set_value("aventura", "slot", slot)
	conf.save("user://config.cfg")
