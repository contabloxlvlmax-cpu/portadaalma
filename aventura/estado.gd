extends RefCounted
# Soulgate Aventura — dados do herói (o mesmo personagem do jogo antigo).
# Lê o save do herói (aventura/save.gd: save próprio; na 1ª vez copia do Soulgate Online) e faz as mesmas contas do jogo antigo
# (main.gd _calcular). Salvar grava só os campos do herói, mantendo o resto do save.

const IT := preload("res://scripts/itens.gd")
const SAVE := preload("res://aventura/save.gd")

signal mudou

var slot := 0
var nome := "Thalion"
var classe_id := "g"
var faccao := "lum"
var nivel := 4                 # nível de alma (como no Dark Souls: o Guerreiro começa no 4)
var atributos: Dictionary = {}   # vit, sin, fol, for, des, res, int, fe
var pontos := 0                  # pontos ganhos ao subir de nível, ainda não gastos (Menu > Atributos)
var folego_max := 95.0
var xp := 0
var ouro := 0
var pocoes: Array = [0, 0]   # [vida, mana]; o kit da Mirtes dá 3 de vida
var missao := 0
var missao_estado := 0
var missao_prog := 0
var falou_missao := false
var mochila: Array = []
var equip: Dictionary = {}
var cartas: Dictionary = {}
var abates: Dictionary = {}
var marcos: Dictionary = {}     # o que já aconteceu na história ("acordou", "kit", ...)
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
var ordem_antiga: Array = []     # ordem das missões antes de 13/12 (saves antigos guardavam só o número)
var som_ligado := true


# ---------------------------------------------------------------- ATRIBUTOS (Dark Souls Remastered)
# [id, nome, o que faz]
const ATRIBUTOS := [
	["vit", "Vitalidade", "Vida máxima"],
	["sin", "Sintonia", "Mana (magias)"],
	["fol", "Fôlego", "Fôlego: golpear, rolar, correr e segurar o escudo"],
	["for", "Força", "Ataque com a arma (golpes pesados)"],
	["des", "Destreza", "Ataque com a arma (golpes rápidos)"],
	["res", "Resistência", "Defesa: apanha menos"],
	["int", "Inteligência", "Feitiços (em breve)"],
	["fe", "Fé", "Milagres (em breve)"],
]
# vida por Vitalidade e fôlego por Fôlego: as tabelas do Dark Souls (o meio é ligado em linha reta)
const VIDA_TAB := [[1, 400], [5, 471], [10, 572], [11, 594], [15, 682], [20, 792], [25, 938], [30, 1100],
	[35, 1216], [40, 1325], [45, 1424], [50, 1500], [60, 1588], [70, 1675], [80, 1758], [99, 1900]]
const FOLEGO_TAB := [[1, 80], [10, 91], [20, 110], [30, 133], [40, 160], [99, 160]]


static func tabela(tab: Array, x: float) -> float:
	if x <= float(tab[0][0]):
		return float(tab[0][1])
	for i in range(1, tab.size()):
		if x <= float(tab[i][0]):
			var a: Array = tab[i - 1]
			var b: Array = tab[i]
			return lerpf(float(a[1]), float(b[1]), (x - float(a[0])) / (float(b[0]) - float(a[0])))
	return float(tab.back()[1])


func atrib(id: String) -> int:
	return int(atributos.get(id, 10))


# gasta 1 ponto para subir um atributo (Menu > Atributos)
func subir_atributo(id: String) -> bool:
	if pontos <= 0 or atrib(id) >= 99:
		return false
	var hp_antes := hp_max
	var mp_antes := mp_max
	atributos[id] = atrib(id) + 1
	pontos -= 1
	calcular()
	hp = minf(hp + float(hp_max - hp_antes), float(hp_max))
	mp = minf(mp + float(mp_max - mp_antes), float(mp_max))
	salvar()
	mudou.emit()
	return true


func carregar() -> void:
	classes = JSON.parse_string(FileAccess.get_file_as_string("res://data/classes.json"))["classes"]
	var dm: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/missoes.json"))
	missoes = dm["missoes"]
	ordem_antiga = dm.get("ordem_antiga", [])
	SAVE.migrar()
	slot = int(Engine.get_meta("slot")) if Engine.has_meta("slot") else SAVE.escolher_slot()
	var cf: ConfigFile = SAVE.ler(slot)
	if cf != null:
		tem_save = true
		nome = str(cf.get_value("heroi", "nome", "Thalion"))
		marcos = cf.get_value("heroi", "marcos", {})
		classe_id = str(cf.get_value("heroi", "classe", "g"))
		faccao = str(cf.get_value("heroi", "faccao", "lum"))
		nivel = int(cf.get_value("heroi", "nivel", 4))
		atributos = cf.get_value("heroi", "atributos", {})
		pontos = int(cf.get_value("heroi", "pontos", 0))
		xp = int(cf.get_value("heroi", "xp", 0))
		ouro = int(cf.get_value("heroi", "ouro", 0))
		var pc = cf.get_value("heroi", "pocoes", [0, 0])
		pocoes = [int(pc[0]), int(pc[1])] if pc is Array and pc.size() >= 2 else [int(pc), 0]
		missao = int(cf.get_value("heroi", "missao", 0))
		# 13/12: a ordem das missões mudou; o save agora guarda o id. Save antigo (só número) -> acha pela ordem antiga
		var mid := str(cf.get_value("heroi", "missao_id", ""))
		if mid == "" and missao >= 0 and missao < ordem_antiga.size():
			mid = str(ordem_antiga[missao])
		if mid != "":
			var achou := false
			for i in missoes.size():
				if str(missoes[i].get("id", "")) == mid:
					missao = i
					achou = true
			# 15/12: "fim" = já terminou o prólogo (antes caía no "_resto" e voltava para as Lanternas!)
			if not achou and mid == "fim":
				missao = missoes.size()
				achou = true
			# 14/12: o prólogo novo tirou missões; quem estava numa delas vai para a missão certa do prólogo
			if not achou:
				var mapa: Dictionary = dm.get("mapa_saves", {})
				var novo_id := str(mapa.get(mid, mapa.get("_resto", "")))
				for i in missoes.size():
					if str(missoes[i].get("id", "")) == novo_id:
						missao = i
						cf.set_value("heroi", "missao_estado", 0)
						cf.set_value("heroi", "missao_prog", 0)
						cf.set_value("heroi", "falou_missao", false)
		missao_estado = int(cf.get_value("heroi", "missao_estado", 0))
		missao_prog = int(cf.get_value("heroi", "missao_prog", 0))
		falou_missao = bool(cf.get_value("heroi", "falou_missao", false))
		mochila = cf.get_value("heroi", "mochila", [])
		equip = cf.get_value("heroi", "equip", {})
		cartas = cf.get_value("heroi", "cartas", {})
		abates = cf.get_value("heroi", "abates", {})
		tem_cavalo = bool(cf.get_value("heroi", "cavalo", false))
	# o jogo só tem UM herói jogável: o Guerreiro (classe "g", Guardião de espada e escudo)
	classe_id = "g"
	if atributos.is_empty():      # herói novo: atributos do Guerreiro do Dark Souls
		var c: Dictionary = classes[classe_id]
		atributos = (c.get("atributos", {}) as Dictionary).duplicate()
		if not tem_save:
			nivel = int(c.get("nivel_inicial", 4))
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
	if atributos.is_empty():
		atributos = (classe.get("atributos", {}) as Dictionary).duplicate()
	# Dark Souls: Vitalidade -> vida, Fôlego -> fôlego, Força + Destreza -> ataque, Resistência -> defesa
	hp_max = roundi(tabela(VIDA_TAB, atrib("vit")))
	folego_max = tabela(FOLEGO_TAB, atrib("fol"))
	mp_max = 5 * atrib("sin")
	forca = float(classe.get("arma_base", 80)) + _escala(atrib("for")) + _escala(atrib("des"))
	defesa = 30.0 + float(nivel) + 2.0 * atrib("res")
	if faccao == "pro":
		forca *= 1.04
	else:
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


# quanto Força/Destreza somam no ataque: +2,2 por ponto acima de 10; depois de 40 rende metade (como no Dark Souls)
static func _escala(v: int) -> float:
	var x := float(v - 10)
	if x <= 0.0:
		return x * 1.0
	return 2.2 * minf(x, 30.0) + 1.1 * maxf(x - 30.0, 0.0)


# XP para o PRÓXIMO nível = almas do Dark Souls para chegar nele (673 no nível 2 ... fórmula a partir do 13)
func xp_proximo() -> int:
	var l := float(nivel + 1)
	if l <= 12.0:
		return roundi(673.0 + 17.4 * (l - 2.0))
	return roundi(0.02 * l * l * l + 3.06 * l * l + 105.6 * l - 895.0)


func missao_atual() -> Dictionary:
	if missao >= 0 and missao < missoes.size():
		return missoes[missao]
	return {}


# ---------------------------------------------------------------- MISSÕES (13/12/2026: 10 missões em passos)
# Cada missão tem "passos" (falar, ir, coletar, caca, evento). missao_estado = índice do passo atual,
# missao_prog = contador do passo (abates, aparos, fragmentos). Missão de quadro precisa ser aceita antes.
# Mantém o índice zero até o banco. Saves que já chegaram à Parede seguem direto.
const POSTES := 31
const PAVIO := 32
const CESTA := 64
const MESA := 128
const AJUDANDO := 256
const BANCO := 512

func _preparativos(passo: Dictionary) -> Dictionary:
	if missao_prog & BANCO:
		return {"tipo": "evento", "lugar": "Banco da praça", "obj": "Espere a noite no banco da praça"}
	var postes := 0
	for i in 5:
		if missao_prog & (1 << i):
			postes += 1
	var feitas := int(postes == 5) + int(bool(missao_prog & PAVIO)) + int(bool(missao_prog & MESA))
	if feitas == 3:
		return {"tipo": "falar", "quem": "Dona Carlota", "obj": "Preparativos: 3/3 • Volte à Carlota",
			"fala": passo.volta, "ganha": "Lanterna de Passagem", "banco": true}
	var dica := "Leve a cesta à mesa" if missao_prog & CESTA else "Cesta na padaria"
	if not (missao_prog & PAVIO):
		dica = "Pegue a galinha"
	if postes < 5:
		dica = tr("Lanternas %d/5") % postes
	return {"tipo": "evento", "lugar": "Preparativos da festa", "obj": tr("Preparativos: %d/3 • %s") % [feitas, tr(dica)]}


func passo_atual() -> Dictionary:
	var m := missao_atual()
	var ps: Array = m.get("passos", [])
	if missao_estado >= 0 and missao_estado < ps.size():
		var passo: Dictionary = ps[missao_estado]
		if passo.has("preparar") and missao_prog > 0:
			return _preparativos(passo)
		return passo
	return {}


# a missão ainda não foi aceita? (no Quadro, ou falando com quem dá: "dado_por" fica com a "?" amarela)
# Missão já começada em save antigo (passo > 0 ou progresso) conta como aceita.
func precisa_quadro() -> bool:
	var m := missao_atual()
	if m.is_empty() or falou_missao or missao_estado > 0 or missao_prog > 0:
		return false
	return bool(m.get("quadro", false)) or m.has("dado_por")


func quem_da() -> String:
	var m := missao_atual()
	return "quadro" if bool(m.get("quadro", false)) else str(m.get("dado_por", ""))


# para onde o guia leva: "mirtes", "quadro", "npc:<nome>", "lugar:<nome>" ou "" (nada a fazer)
func objetivo() -> String:
	var m := missao_atual()
	if m.is_empty():
		return ""
	if precisa_quadro():
		var q := quem_da()
		if q == "quadro":
			return "quadro"
		return "mirtes" if q == "Anciã Mirtes" else "npc:" + q
	var p := passo_atual()
	match str(p.get("tipo", "")):
		"falar":
			var q := str(p.get("quem", ""))
			return "mirtes" if q == "Anciã Mirtes" else "npc:" + q
		"ir", "coletar", "caca", "evento":
			var l := str(p.get("lugar", ""))
			if l == "Salão do Uivo":
				return "salao"
			return "lugar:" + l
	return ""


func texto_objetivo() -> String:
	var m := missao_atual()
	if m.is_empty():
		return "Prólogo concluído — o Ato 1 chega em breve..."
	if precisa_quadro():
		var q := quem_da()
		if q == "quadro":
			return "Escolha uma missão no Quadro de Missões"
		return tr("Fale com %s para receber a missão") % tr("a Anciã Mirtes" if q == "Anciã Mirtes" else q)
	var p := passo_atual()
	var o := tr(str(p.get("obj", "")))
	match str(p.get("tipo", "")):
		"caca":
			if o == "":
				o = tr(str(p.get("alvo", ""))) + ": %d/%d"
			if "%d" in o:
				return o % [missao_prog, int(p.get("qtd", 1))]
			return o
		"coletar", "evento":
			if "%d" in o:
				return o % [missao_prog, int(p.get("qtd", 1))]
	return o if o != "" else str(m.get("local", ""))


# aceitou a missão no Quadro de Missões
func aceitar_missao() -> void:
	falou_missao = true
	missao_prog = 0
	missao_estado = 0
	salvar()
	mudou.emit()


# passa para o próximo passo. Devolve true se a missão acabou (a recompensa é dada pela tela: hud.concluir_missao)
func avancar_passo() -> bool:
	missao_estado += 1
	missao_prog = 0
	var fim := passo_atual().is_empty()
	salvar()
	mudou.emit()
	return fim


# soma 1 no contador do passo (abates, aparos, fragmentos). Devolve o texto do progresso ("" se não conta)
func _contar() -> String:
	var p := passo_atual()
	missao_prog = mini(missao_prog + 1, int(p.get("qtd", 1)))
	var txt := texto_objetivo()
	if missao_prog >= int(p.get("qtd", 1)):
		missao_estado += 1
		missao_prog = 0
	return txt


func _passo_vale(tipo: String) -> bool:
	return not missao_atual().is_empty() and not precisa_quadro() and str(passo_atual().get("tipo", "")) == tipo


# um inimigo morreu: conta para a missão. Devolve o texto do progresso ("" se não conta)
func abateu(tipo: String) -> String:
	abates[tipo] = int(abates.get(tipo, 0)) + 1
	var txt := ""
	if _passo_vale("caca") and str(passo_atual().get("alvo_tipo", "")) == tipo:
		txt = _contar()
	salvar()
	mudou.emit()
	return txt


# algo que o herói fez (por enquanto: "aparo"). Devolve o texto do progresso ("" se não conta)
func evento(nome: String) -> String:
	if not (_passo_vale("evento") and str(passo_atual().get("evento", "")) == nome):
		return ""
	var txt := _contar()
	salvar()
	mudou.emit()
	return txt


# fragmentos já pegos no passo "coletar" (índices dos pontos)
func coletados() -> Array:
	return marcos.get("col_" + str(missao_atual().get("id", "")), [])


func coletou(i: int) -> String:
	if not _passo_vale("coletar"):
		return ""
	var lista: Array = coletados().duplicate()
	if i in lista:
		return ""
	lista.append(i)
	marcos["col_" + str(missao_atual().get("id", ""))] = lista
	var txt := _contar()
	salvar()
	mudou.emit()
	return txt


# entregou a missão: dá os itens/poções dela e passa para a próxima. Devolve a missão entregue
func concluir_missao() -> Dictionary:
	var m := missao_atual()
	for it in m.get("itens", []):
		var i: Dictionary = (it as Dictionary).duplicate()
		i["r"] = int(i.get("r", 1))
		i["l"] = int(i.get("l", 1))
		i["u"] = 0
		var s := str(i["s"])
		if equip.get(s) != null:
			mochila.append(equip[s])
		equip[s] = i
	pocoes[0] = int(pocoes[0]) + int(m.get("pocoes", 0))
	var cs: Dictionary = m.get("consumiveis", {})
	for id in cs:
		dar_item(str(id), int(cs[id]))
	missao += 1
	falou_missao = false
	missao_prog = 0
	missao_estado = 0
	calcular()
	salvar()
	mudou.emit()
	return m


# o kit de aventureiro que a Mirtes entrega no dia do alistamento
# já tem espada e escudo? (kit da Mirtes; saves antigos que já passaram do juramento também)
func tem_kit() -> bool:
	return bool(marcos.get("kit", false)) or missao >= 1


func receber_kit() -> Array:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/missoes.json"))
	var k: Dictionary = d.get("kit_aventureiro", {})
	var nomes: Array = []
	for it in k.get("itens", []):
		var i: Dictionary = (it as Dictionary).duplicate()
		i["r"] = 0
		i["l"] = 1
		i["u"] = 0
		equip[str(i["s"])] = i
		nomes.append(str(i["n"]))
	var np := int(k.get("pocoes", 3))
	pocoes[0] = int(pocoes[0]) + np
	nomes.append(tr("%d Poções de Vida") % np)
	marcos["kit"] = true
	calcular()
	hp = hp_max
	salvar()
	mudou.emit()
	return nomes


func equipar(i: int) -> void:
	if i < 0 or i >= mochila.size():
		return
	var it: Dictionary = mochila[i]
	var s := str(it["s"])
	if s == "c" or s == "m":
		return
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
	# pilha (ovos, couro...): vende um de cada vez
	if IT.e_pilha(mochila[i]) and int(mochila[i].get("q", 1)) > 1:
		mochila[i]["q"] = int(mochila[i]["q"]) - 1
	else:
		mochila.remove_at(i)
	mudou.emit()


# tira uma peça (elmo, armadura, anel) e guarda na mochila. A espada fica (sem ela não dá para lutar).
func desequipar(s: String) -> bool:
	if s == "w" or equip.get(s) == null or mochila.size() >= MOCHILA_MAX:
		return false
	mochila.append(equip[s])
	equip.erase(s)
	calcular()
	salvar()
	mudou.emit()
	return true


# ---------------------------------------------------------------- itens de pilha (comida, ervas, couro...) 13/12/2026
const MOCHILA_MAX := 24

# põe na mochila (junta com a pilha que já existe). Devolve false se a mochila estiver cheia.
func dar_item(id: String, q := 1) -> bool:
	for it in mochila:
		if str(it.get("id", "")) == id:
			it["q"] = int(it.get("q", 1)) + q
			mudou.emit()
			return true
	if mochila.size() >= MOCHILA_MAX:
		return false
	mochila.append(IT.pilha(id, q))
	mudou.emit()
	return true


func quantos(id: String) -> int:
	for it in mochila:
		if str(it.get("id", "")) == id:
			return int(it.get("q", 1))
	return 0


# usa um consumível da mochila (cura). Devolve quanto curou (0 = não deu)
func usar_item(i: int) -> float:
	if i < 0 or i >= mochila.size():
		return 0.0
	var it: Dictionary = mochila[i]
	if str(it.get("s", "")) != "c" or hp >= hp_max:
		return 0.0
	var antes := hp
	hp = minf(hp + hp_max * IT.cura(it), hp_max)
	if int(it.get("q", 1)) > 1:
		it["q"] = int(it["q"]) - 1
	else:
		mochila.remove_at(i)
	mudou.emit()
	return hp - antes


# o que um monstro derrotado deixa cair (além de ouro e XP). Devolve os nomes para mostrar na tela.
func espolio(tipo: String) -> Array:
	var nomes: Array = []
	var tabela: Array = {
		"javali": [["carne", 0.35], ["couro", 0.3]],
		"cavaleiro": [["cristal", 0.3], ["pao", 0.2]],
	}.get(tipo, [])
	for t in tabela:
		if randf() < float(t[1]) and dar_item(str(t[0]), 1):
			nomes.append(str(IT.PILHAS[t[0]]["n"]))
	# cavaleiro às vezes deixa cair uma peça de equipamento de verdade
	if tipo == "cavaleiro" and randf() < 0.18 and mochila.size() < MOCHILA_MAX:
		var peca := IT.gerar(nivel, 0)
		mochila.append(peca)
		nomes.append(str(peca["n"]))
	if not nomes.is_empty():
		mudou.emit()
	return nomes


# loja (Doutor Cardo): poção de vida por ouro
const PRECO_POCAO := 30

func comprar_pocao() -> bool:
	if ouro < PRECO_POCAO:
		return false
	ouro -= PRECO_POCAO
	pocoes[0] = int(pocoes[0]) + 1
	salvar()
	mudou.emit()
	return true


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


# (13/12) o liga/desliga do som virou o menu de volumes: Efeitos.mudar_volume


func salvar() -> void:
	var cf: ConfigFile = SAVE.ler(slot)
	if cf == null:
		cf = ConfigFile.new()
		cf.set_value("heroi", "nome", nome)
		cf.set_value("heroi", "classe", classe_id)
		cf.set_value("heroi", "faccao", faccao)
	for k in ["nivel", "xp", "ouro", "pocoes", "mochila", "equip", "atributos", "pontos",
			"missao", "missao_estado", "missao_prog", "falou_missao", "abates", "marcos"]:
		cf.set_value("heroi", k, get(k))
	cf.set_value("heroi", "missao_id", str(missao_atual().get("id", "fim")))
	SAVE.gravar(slot, cf)
	tem_save = true
