extends RefCounted

# Manhã, tarde e noite. As falas de missão ficam no motor de missões.
const FALAS := {
	"Mestre Edgar": [
		"A luz da manhã atravessa este cristal e deixa duas sombras. Olhe aqui, na borda.",
		"Passei a tarde procurando uma página. Estava marcada com a minha própria letra.",
		"Já ouviu um cristal cantar? Espere a vila dormir. É bem baixinho."],
	"Guarda Roderic": [
		"De pé antes do sino? Quem é você e o que fez com o Thalion?",
		"O sol bate no rio e eu passo o turno inteiro vendo estrelas.",
		"Conheço o passo de todo mundo nesta ponte. O seu vem sempre correndo."],
	"Clone Orlan": [
		"Acordei primeiro. Hoje eu sou o original.",
		"O Orlan me deve um almoço. Ele diz que já comeu por nós dois.",
		"Se eu sonhar com a infância dele, de quem é a lembrança?"],
	"Mago Orlan": [
		"Deixei um bilhete pra mim mesmo. Já veio respondido.",
		"Meu outro eu diz que acordou primeiro. Pergunte quem deu corda no relógio.",
		"Escrevo meu nome antes de dormir. É uma precaução, Thalion."],
	"Doutor Cardo": [
		"Você já tomou água hoje? Café da Dutra não conta.",
		"Receitei descanso pro Tonho. Ele perguntou se podia descansar capinando.",
		"Tem noite em que eu ainda repasso cada curativo que fiz. Um por um."],
	"Anita": [
		"Corrida até a fonte? Já! Ah, era pra avisar antes?",
		"Escrevi pra minha irmã em Lumen. Falta criar coragem pra perguntar se tem lugar pra dois.",
		"De noite eu consigo imaginar a estrada inteira. De manhã mal passo da ponte."],
	"Dalva, a Feirante": [
		"Primeira venda do dia dá sorte. Quer dar uma forcinha?",
		"Essa maçã torta é a mais doce. Prova pelo lado que o sol pegou.",
		"As frutas que sobram eu deixo na porta. De manhã só encontro o cesto."],
	"Anselmo, o Padeiro": [
		"Vai com calma! O pão acabou de sair e eu só tenho dez dedos pra embrulhar tudo.",
		"A Pena fez um pão em forma de coelho. Escureceu um pouco. Virou javali.",
		"Minha mulher sabia a hora de tirar o pão só pelo cheiro. Eu ainda preciso contar."],
	"Ilma, a Tecelã": [
		"Segura essa ponta. A outra, menino! Pronto, agora somos dois enrolados.",
		"Olha esse vermelho no sol. Flor do Mirante. Uma pétala mancha a mão por dias.",
		"De noite eu remendo roupa pelo tato. Cada casa tem um jeito de gastar o tecido."],
	"Bóris, o Queijeiro": [
		"O queijo acordou antes de mim. Pelo cheiro, já deu duas voltas na praça.",
		"Anselmo chama isso de pão com queijo. Pra mim é queijo com alça.",
		"Escuta... Você também ouviu alguém cantando? Agora parou."],
	"Dona Carlota": [
		"Bento fez o café. Se a colher ficar em pé, põe mais água.",
		"Você veio ajudar ou só sentiu o cheiro do pão de mel?",
		"Às vezes conto as janelas acesas. É meu jeito de dar boa-noite pra vila."],
	"Tonho, o Lavrador": [
		"Fui arrancar um matinho no leste. A raiz já tinha passado por baixo da cerca.",
		"Falei pra minha coluna que era só mais um canteiro. Ela sabe que é mentira.",
		"Ouvi galho estalando no campo. Estranho é que hoje não ventou."],
	"Nina": [
		"O Teo sabia imitar esse passarinho. Eu só consigo fazer a segunda parte.",
		"Essa pedrinha pulou quatro vezes no rio. Pode ficar com ela. Já bati meu recorde.",
		"Se a gente ficar bem quietinho, dá pra ouvir o rio daqui."],
	"Vó Zefa": [
		"Senta aqui no sol. Mais um pouquinho e ele passa pro banco de lá.",
		"Já te contei essa história? Ótimo. Agora você me conta o fim.",
		"Quando esqueço uma voz, digo o nome em voz alta. Às vezes ajuda."],
	"Anciã Mirtes": [
		"Hoje você chegou antes do meu segundo chá. Estamos progredindo.",
		"Leia até a última linha do pedido, Thalion. É onde costumam pôr o tamanho do bicho.",
		"Uma lanterna cabe na palma da mão. E ainda assim leva uma vida inteira."],
	"Tomás, o Ferreiro": [
		"A primeira martelada acorda a rua. A segunda acorda o ferreiro.",
		"Meu mestre dizia que há lâmina que pede mais do que fogo. Três sopros, ele dizia.",
		"A forja já esfriou e eu ainda ouço o martelo dele."],
	"Dutra": [
		"Você desceu sozinho? E eu aqui poupando a voz pra te acordar.",
		"Quem pediu a sopa sem cebola pode vir pescar uma por uma.",
		"Lembro direitinho da risada dele. O rosto anda ficando difícil."],
	"Bárbara, a Tesoureira": [
		"Bom dia. Se veio pedir adiantamento, volte amanhã. Amanhã eu digo o mesmo.",
		"Essa coluna aqui? Despesas com pão. Criança cresce depressa.",
		"As contas fecharam. Agora falta convencer minha cabeça a fechar também."],
	"Viajante": [
		"Cheguei cedo pra pegar um lugar perto da janela. O gato chegou antes.",
		"A sombra da torre parece bem menor vista daqui.",
		"Até o vento parece bater mais baixo nessa porta depois que escurece."],
	"Visitante": [
		"O cheiro de café me trouxe até aqui. Ainda bem que errei a rua.",
		"Ouvi duas versões da mesma história. As duas contadas pelo Orlan, eu acho.",
		"Deixei o banco perto do fogo pra quem ainda vem da estrada."]
}

const SAUDADE := [
	"Eu sinto tanta falta dela... Desculpe, Thalion. Você estava dizendo alguma coisa?",
	"Hoje pus duas xícaras na mesa de novo. Faz tempo que só preciso de uma.",
	"Ela dobrava o cantinho das páginas. Eu reclamava tanto... Agora não desdobro nenhuma."
]

var ultima := {}
var sorteio := RandomNumberGenerator.new()

func fala(nome: String, hora: float, especial := "") -> String:
	var periodo := 2 if hora >= 18.6 or hora < 5.6 else (0 if hora < 12 else 1)
	var normal: String = FALAS[nome][periodo]
	var anterior: String = ultima.get(nome, "")
	var texto := normal
	if nome == "Mestre Edgar" and not anterior in SAUDADE and sorteio.randf() < 0.3:
		texto = SAUDADE[sorteio.randi_range(0, SAUDADE.size() - 1)]
	elif especial != "" and anterior != especial:
		texto = especial
	ultima[nome] = texto
	return texto
