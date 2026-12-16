extends RefCounted
## Itens do Soulgate (etapa 8) — mesmas contas do HTML.
## Um item é um Dictionary: {s: tipo (w arma, h elmo, a armadura, r anel), r: raridade 0-4, l: nível,
## n: nome, a: ataque, d: defesa, h: vida, v: velocidade %, u: aprimoramento 0-10}

static var _d: Dictionary = {}


static func dados() -> Dictionary:
	if _d.is_empty():
		_d = JSON.parse_string(FileAccess.get_file_as_string("res://data/itens.json"))
	return _d


# gera um item aleatório (nível l, raridade mínima min_r, tipo s ou qualquer um)
static func gerar(l: int, min_r := 0, s := "") -> Dictionary:
	var D := dados()
	var x := randf()
	var r := 0 if x < 0.6 else (1 if x < 0.85 else (2 if x < 0.96 else (3 if x < 0.995 else 4)))
	r = maxi(r, min_r)
	if s == "":
		s = ["w", "h", "a", "r"].pick_random()
	var m: float = [1.0, 1.25, 1.6, 2.1, 3.0][r] * (1.0 + l * 0.3)
	var bases: Array = D["bases"][s]
	var n := "%s %s" % [str(bases.pick_random()), str((D["afixos"] as Array).pick_random())]
	return {
		"s": s, "r": r, "l": l, "n": n,
		"a": roundi(6 * m) if s == "w" else (roundi(2 * m) if s == "r" else 0),
		"d": roundi(3 * m) if s == "h" else (roundi(5 * m) if s == "a" else 0),
		"h": roundi(10 * m) if s != "w" else 0,
		"v": 0, "u": 0,
	}


static func fala_kit(classe := "g") -> String:
	var ks: Dictionary = dados().get("kits", {})
	return str(ks.get(classe, ks.get("g", {})).get("fala", ""))


static func kit(classe := "g") -> Array:
	var out: Array = []
	var ks: Dictionary = dados().get("kits", {})
	var lista: Array = ks[classe]["itens"] if ks.has(classe) else dados()["kit"]
	for k in lista:
		var i: Dictionary = (k as Dictionary).duplicate()
		i["r"] = 0
		i["l"] = 1
		i["u"] = 0
		out.append(i)
	return out


static func mult(i: Dictionary) -> float:
	return 1.0 + int(i.get("u", 0)) * 0.08


static func atk(i: Dictionary) -> float:
	return float(i.get("a", 0)) * mult(i)


static func defe(i: Dictionary) -> float:
	return float(i.get("d", 0)) * mult(i)


static func vida(i: Dictionary) -> float:
	return float(i.get("h", 0)) * mult(i)


static func texto_atributos(i: Dictionary) -> String:
	var p: Array = []
	if int(i.get("a", 0)) > 0:
		p.append(str(TranslationServer.translate("Atq %d")) % roundi(atk(i)))
	if int(i.get("d", 0)) > 0:
		p.append(str(TranslationServer.translate("Def %d")) % roundi(defe(i)))
	if int(i.get("h", 0)) > 0:
		p.append(str(TranslationServer.translate("Vida %d")) % roundi(vida(i)))
	if int(i.get("v", 0)) > 0:
		p.append(str(TranslationServer.translate("Vel +%d%%")) % int(i["v"]))
	return " · ".join(p)


# pontuação usada pra dizer se é melhor ou pior que o equipado
static func pontos(i) -> float:
	if i == null:
		return 0.0
	return (float(i.get("a", 0)) * 2 + float(i.get("d", 0)) * 2 + float(i.get("h", 0)) * 0.3 + float(i.get("v", 0)) * 2) * mult(i)


# ---------------------------------------------------------------- consumíveis e materiais (13/12/2026)
# Item de pilha na mochila: {s: "c" (consumível, dá para usar) ou "m" (material, só vende), id, n, q: quantidade, r: 0}
const PILHAS := {
	"ovos": {"s": "c", "n": "Ovos Cozidos", "cura": 0.15, "valor": 4, "desc": "Da Dona Carlota. Cura um pouco de vida."},
	"pao": {"s": "c", "n": "Pão do Anselmo", "cura": 0.25, "valor": 8, "desc": "Ainda quentinho. Cura um quarto da vida."},
	"carne": {"s": "c", "n": "Carne de Javali", "cura": 0.3, "valor": 10, "desc": "Assada na fogueira. Cura bastante, mas demora para comer."},
	"erva": {"s": "c", "n": "Erva-de-sangue", "cura": 0.1, "valor": 6, "desc": "Folha vermelha da beira do rio. Mastigar cura um pouco."},
	"couro": {"s": "m", "n": "Couro de Javali", "valor": 12, "desc": "Couro grosso. A Ilma paga bem, ou você vende."},
	"cristal": {"s": "m", "n": "Lasca de Cristal Roxo", "valor": 25, "desc": "Morna e viva. O Mestre Edgar gosta de estudar essas coisas."},
}

static func pilha(id: String, q := 1) -> Dictionary:
	var b: Dictionary = PILHAS.get(id, {})
	return {"s": str(b.get("s", "m")), "id": id, "n": str(b.get("n", id)), "q": q, "r": 0, "l": 1, "u": 0}


static func e_pilha(i: Dictionary) -> bool:
	return i.has("id")


static func descricao(i: Dictionary) -> String:
	return str(PILHAS.get(str(i.get("id", "")), {}).get("desc", ""))


static func cura(i: Dictionary) -> float:
	return float(PILHAS.get(str(i.get("id", "")), {}).get("cura", 0.0))


static func valor(i: Dictionary) -> int:
	if e_pilha(i):
		return int(PILHAS.get(str(i["id"]), {}).get("valor", 5))
	return roundi(10 * (1 + int(i["l"])) * (1 + int(i["r"]) * 1.5))


static func custo_aprimorar(i: Dictionary) -> int:
	return roundi(30 * (int(i.get("u", 0)) + 1) * (1 + int(i["l"]) / 2.0))


static func chance_aprimorar(i: Dictionary) -> float:
	return 1.0 - 0.08 * int(i.get("u", 0))


static func cor(i: Dictionary) -> Color:
	return Color.html(str(dados()["raridades"][int(i["r"])]["cor"]))


static func nome_raridade(i: Dictionary) -> String:
	return str(dados()["raridades"][int(i["r"])]["nome"])


static func nome_tipo(s: String) -> String:
	if s == "c":
		return "Consumível"
	if s == "m":
		return "Material"
	return str(dados()["tipos"].get(s, s))


static func nome(i: Dictionary) -> String:
	if e_pilha(i):
		return str(TranslationServer.translate(str(i["n"]))) + (" x%d" % int(i["q"]) if int(i.get("q", 1)) > 1 else "")
	var u := int(i.get("u", 0))
	return str(TranslationServer.translate(str(i["n"]))) + (" +%d" % u if u > 0 else "")


static func icone(i: Dictionary) -> Texture2D:
	if e_pilha(i):
		return load("res://ui/itens/c_%s.png" % str(i["id"]))
	var ic: Dictionary = dados()["icones"]
	var primeira := str(i["n"]).split(" ")[0]
	var kind := str(ic.get(primeira, {"w": "sword", "h": "helm", "a": "armor", "r": "ring"}[str(i["s"])]))
	return load("res://ui/itens/%s_%d.png" % [kind, clampi(int(i["r"]), 0, 4)])
