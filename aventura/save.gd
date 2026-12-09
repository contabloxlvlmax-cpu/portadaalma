extends RefCounted
# Soulgate Aventura — SAVE próprio (projeto separado do Soulgate Online desde 01/12/2026).
# user://herois/p<slot>.cfg (seção [heroi]) + user://config.cfg.
# 09/12/2026: save ZERADO. Os heróis antigos (user://personagens, copiados do Soulgate Online, nível 50 etc.)
# ficam lá mas NÃO são mais lidos: o herói começa do zero com os atributos do Dark Souls.
# Não copia mais nada do Soulgate Online.

const PASTA := "user://herois"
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
	pass          # desligado: o save novo começa do zero (não copia mais do Soulgate Online)


# apaga o herói (botão "Novo jogo" da tela inicial)
static func apagar_tudo() -> void:
	for sl in slots():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(arquivo(sl)))
	var conf := ConfigFile.new()
	conf.load("user://config.cfg")
	if conf.has_section_key("aventura", "slot"):
		conf.erase_section_key("aventura", "slot")
	conf.save("user://config.cfg")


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


# para onde o "Jogar" leva: herói novo (ainda não acordou no prólogo) começa na Guilda; os outros, na vila
static func cena_de_jogo() -> String:
	var cf := ler(escolher_slot())
	if cf == null:
		return "res://aventura/guilda.tscn"
	var marcos = cf.get_value("heroi", "marcos", {})
	if int(cf.get_value("heroi", "missao", 0)) == 0 and not bool((marcos as Dictionary).get("acordou", false)):
		return "res://aventura/guilda.tscn"
	return "res://aventura/arinar.tscn"
