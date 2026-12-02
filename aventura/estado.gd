extends RefCounted
# Soulgate Aventura — dados do herói (o mesmo personagem do jogo antigo).
# Lê o save do herói (aventura/save.gd: save próprio; na 1ª vez copia do Soulgate Online) e faz as mesmas contas do jogo antigo
# (main.gd _calcular). Salvar grava só os campos do herói, mantendo o resto do save.

const IT := preload("res://scripts/itens.gd")
const SAVE := preload("res://aventura/save.gd")

signal mudou

var slot := 0
var nome := "Herói"
var classe_id := "g"
var faccao := "lum"
var nivel := 1
var xp := 0
var ouro := 0
var pocoes: Array = [0, 0]   # [vida, mana], igual ao jogo antigo
var missao := 0
var missao_estado := 0
var missao_prog := 0
var falou_missao := false
var mochila: Array = []
var equip: Dictionary = {}
var cartas: Dictionary = {}
var abates: Dictionary = {}
var tem_cavalo := false
var tem_save := false
# calculados
var hp := 100.0
var hp_max := 100
var mp := 40.0
var mp_max := 40
var forca := 10.0
var defesa := 10.0
var classe: Dictionary = {}
var classes: Dictionary = {}
var missoes: Array = []
var som_ligado := true


func carregar() -> void:
	classes = JSON.parse_string(FileAccess.get_file_as_string("res://data/classes.json"))["classes"]
	missoes = JSON.parse_string(FileAccess.get_file_as_string("res://data/missoes.json"))["missoes"]
	SAVE.migrar()
	slot = int(Engine.get_meta("slot")) if Engine.has_meta("slot") else SAVE.escolher_slot()
	var cf: ConfigFile = SAVE.ler(slot)
	if cf != null:
		tem_save = true
		nome = str(cf.get_value("heroi", "nome", "Herói"))
		classe_id = str(cf.get_value("heroi", "classe", "g"))
		faccao = str(cf.get_value("heroi", "faccao", "lum"))
		nivel = int(cf.get_value("heroi", "nivel", 1))
		xp = int(cf.get_value("heroi", "xp", 0))
		ouro = int(cf.get_value("heroi", "ouro", 0))
		var pc = cf.get_value("heroi", "pocoes", [0, 0])
		pocoes = [int(pc[0]), int(pc[1])] if pc is Array and pc.size() >= 2 else [int(pc), 0]
		missao = int(cf.get_value("heroi", "missao", 0))
		missao_estado = int(cf.get_value("heroi", "missao_estado", 0))
		missao_prog = int(cf.get_value("heroi", "missao_prog", 0))
		falou_missao = bool(cf.get_value("heroi", "falou_missao", false))
		mochila = cf.get_value("heroi", "mochila", [])
		equip = cf.get_value("heroi", "equip", {})
		cartas = cf.get_value("heroi", "cartas", {})
		abates = cf.get_value("heroi", "abates", {})
		tem_cavalo = bool(cf.get_value("heroi", "cavalo", false))
	var conf := ConfigFile.new()
	if conf.load("user://config.cfg") == OK:
		som_ligado = bool(conf.get_value("geral", "som", true))
	# o jogo só tem UM herói jogável: o Guerreiro (classe "g", Guardião de espada e escudo)
	classe_id = "g"
	calcular()
	hp = hp_max
	mp = mp_max


func cartas_unicas() -> int:
	var n := 0
	for k in cartas:
		if int(cartas[k]) > 0:
			n += 1
	return n


func calcular() -> void:
	classe = classes[classe_id]
	var l := float(nivel - 1)
	hp_max = roundi(float(classe["hp"]) * (1.0 + 0.2 * l))
	mp_max = roundi(float(classe["mp"]) * (1.0 + 0.1 * l))
	forca = float(classe["atk"]) * (1.0 + 0.16 * l)
	defesa = float(classe["df"]) * (1.0 + 0.16 * l)
	if faccao == "pro":
		forca *= 1.04
		mp_max = roundi(mp_max * 1.02)
	else:
		hp_max = roundi(hp_max * 1.02)
		defesa *= 1.04
	hp_max += cartas_unicas() * 4
	for k in equip:
		var it = equip[k]
		if it != null:
			forca += IT.atk(it)
			defesa += IT.defe(it)
			hp_max += roundi(IT.vida(it))
	hp = minf(hp, hp_max)
	mp = minf(mp, mp_max)


func xp_proximo() -> int:
	return int(floor(60.0 * pow(float(nivel), 2.1)))


func missao_atual() -> Dictionary:
	if missao >= 0 and missao < missoes.size():
		return missoes[missao]
	return {}


# para onde o guia da missão leva: "guilda", "ferraria", "campo", "salao" ou "" (nada a fazer)
func objetivo() -> String:
	var m := missao_atual()
	if m.is_empty():
		return ""
	if not falou_missao or missao_estado >= 1:
		return "guilda"
	match str(m.get("tipo", "")):
		"kit":
			return "ferraria"
		"boss":
			return "salao"
	return "campo"


func texto_objetivo() -> String:
	var m := missao_atual()
	if m.is_empty():
		return "Todas as missões cumpridas"
	if not falou_missao:
		return "Fale com a Guilda para receber a missão"
	if missao_estado >= 1:
		return "Volte à Guilda para entregar"
	var alvo := str(m.get("alvo", ""))
	if alvo != "":
		return "%s: %d/%d" % [alvo, missao_prog, int(m.get("qtd", 1))]
	return str(m.get("local", ""))


func equipar(i: int) -> void:
	if i < 0 or i >= mochila.size():
		return
	var it: Dictionary = mochila[i]
	var s := str(it["s"])
	var atual = equip.get(s)
	mochila.remove_at(i)
	if atual != null:
		mochila.append(atual)
	equip[s] = it
	calcular()
	mudou.emit()


func vender(i: int) -> void:
	if i < 0 or i >= mochila.size():
		return
	ouro += IT.valor(mochila[i])
	mochila.remove_at(i)
	mudou.emit()


func usar_pocao(i := 0) -> bool:
	if int(pocoes[i]) <= 0:
		return false
	if (i == 0 and hp >= hp_max) or (i == 1 and mp >= mp_max):
		return false
	pocoes[i] = int(pocoes[i]) - 1
	if i == 0:
		hp = minf(hp + hp_max * 0.4, hp_max)
	else:
		mp = minf(mp + mp_max * 0.4, mp_max)
	mudou.emit()
	return true


func alternar_som() -> void:
	som_ligado = not som_ligado
	AudioServer.set_bus_mute(0, not som_ligado)
	var conf := ConfigFile.new()
	conf.load("user://config.cfg")
	conf.set_value("geral", "som", som_ligado)
	conf.save("user://config.cfg")
	mudou.emit()


func salvar() -> void:
	var cf: ConfigFile = SAVE.ler(slot)
	if cf == null:
		cf = ConfigFile.new()
		cf.set_value("heroi", "nome", nome)
		cf.set_value("heroi", "classe", classe_id)
		cf.set_value("heroi", "faccao", faccao)
	for k in ["nivel", "xp", "ouro", "pocoes", "mochila", "equip"]:
		cf.set_value("heroi", k, get(k))
	SAVE.gravar(slot, cf)
	tem_save = true
