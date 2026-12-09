from reportlab.lib.pagesizes import A4
from reportlab.platypus import SimpleDocTemplate, Paragraph, Spacer, PageBreak, Table, TableStyle
from reportlab.lib.styles import ParagraphStyle
from reportlab.lib import colors
from reportlab.lib.units import cm
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont

F = "/home/claude/soulgate-offline/aventura/interface/fontes/"
pdfmetrics.registerFont(TTFont("Cinzel", F + "Cinzel.ttf"))
pdfmetrics.registerFont(TTFont("Alegreya", F + "AlegreyaSans-ExtraBold.ttf"))

TINTA = colors.HexColor("#2b1d12")
OURO = colors.HexColor("#8a5a1c")
FUNDO = colors.HexColor("#f6eedc")

st = {
    "capa": ParagraphStyle("capa", fontName="Cinzel", fontSize=40, leading=48, alignment=1, textColor=OURO),
    "sub": ParagraphStyle("sub", fontName="Cinzel", fontSize=15, leading=20, alignment=1, textColor=TINTA),
    "h1": ParagraphStyle("h1", fontName="Cinzel", fontSize=20, leading=26, textColor=OURO, spaceBefore=6, spaceAfter=8),
    "h2": ParagraphStyle("h2", fontName="Cinzel", fontSize=13.5, leading=18, textColor=TINTA, spaceBefore=10, spaceAfter=4),
    "p": ParagraphStyle("p", fontName="Helvetica", fontSize=11, leading=16, textColor=TINTA, spaceAfter=6),
    "cit": ParagraphStyle("cit", fontName="Helvetica-Oblique", fontSize=11, leading=16, textColor=colors.HexColor("#4a3522"),
                          leftIndent=18, rightIndent=18, spaceAfter=4),
    "nota": ParagraphStyle("nota", fontName="Helvetica-Oblique", fontSize=9.5, leading=13, textColor=colors.HexColor("#6b5640"), spaceAfter=6),
}


def P(t, s="p"):
    return Paragraph(t, st[s])


def fundo(c, d):
    c.saveState()
    c.setFillColor(FUNDO)
    c.rect(0, 0, A4[0], A4[1], fill=1, stroke=0)
    c.setStrokeColor(OURO)
    c.setLineWidth(1.2)
    c.rect(1.2 * cm, 1.2 * cm, A4[0] - 2.4 * cm, A4[1] - 2.4 * cm)
    if d.page > 1:
        c.setFont("Cinzel", 8.5)
        c.setFillColor(OURO)
        c.drawCentredString(A4[0] / 2, 1.5 * cm, "SOULGATE  ·  Livro da Lore  ·  %d" % d.page)
    c.restoreState()


PEQ = ParagraphStyle("peq", fontName="Helvetica", fontSize=8.5, leading=11, textColor=TINTA, alignment=1)


def tabela(linhas, larg, pequena=False):
    t = Table([[Paragraph(a, PEQ) if pequena else P(a) for a in l] for l in linhas], colWidths=larg)
    t.setStyle(TableStyle([("GRID", (0, 0), (-1, -1), 0.5, OURO), ("BACKGROUND", (0, 0), (-1, 0), colors.HexColor("#ead9b5")),
                           ("VALIGN", (0, 0), (-1, -1), "TOP"), ("LEFTPADDING", (0, 0), (-1, -1), 6)]))
    return t


s = []
s += [Spacer(1, 6 * cm), P("SOULGATE", "capa"), Spacer(1, 0.4 * cm), P("O Portão das Almas", "sub"), Spacer(1, 1.2 * cm),
      P("Livro da Lore", "sub"), Spacer(1, 0.3 * cm), P("tudo o que já existe da história do jogo · dezembro de 2026", "nota")]
s[-1].style = ParagraphStyle("c", parent=st["nota"], alignment=1)
s.append(PageBreak())

s += [P("1. O mundo: Aeldor e o Entremundos", "h1"),
      P("Aeldor é um mundo entre muitos outros. Entre todos os mundos existe um vazio, que os antigos chamavam de "
        "<b>Entremundos</b>. Toda alma que morre, em qualquer mundo, atravessa esse vazio até chegar ao <b>Soulgate, o Portão "
        "das Almas</b>. O portão é a passagem de todos os mundos; a porta dele que dá para Aeldor está enterrada sob uma "
        "pequena vila: <b>Arinar</b>."),
      P("Almas perdidas que se desviam no Entremundos viram <b>Ecos</b>, e é deles que vêm muitos dos monstros. Quando alguém "
        "morre e volta, é o portão que devolve a alma."),
      P("2. Os Antigos e os Selos", "h1"),
      P("Ninguém construiu o portão. Ele nasceu de um sacrifício: três <b>Antigos</b> entregaram a própria vida para se "
        "tornar o Soulgate."),
      tabela([["Antigo", "O que guarda"], ["<b>Aurelle</b>, a Tecelã", "A Vida"], ["<b>Velkar</b>, o Guardião do Sono", "O Esquecimento"],
              ["<b>Ithra</b>, a Viajante", "O Caminho"]], [7 * cm, 8 * cm]),
      Spacer(1, 6),
      P("Os corações deles viraram os <b>Selos</b>. Pelos Selos, cada alma esquece quem foi e renasce. Os Selos funcionam "
        "como um filtro: é por causa deles que ninguém lembra das vidas passadas."),
      P("3. Morvanth, Lyra e a Guerra do Véu", "h1"),
      P("Por eras, o portão guardou o equilíbrio, até que um homem se recusou a esquecer. <b>Morvanth</b>, sumo-sacerdote "
        "dos <b>Luminaris</b>, quis trazer de volta a filha, <b>Lyra</b>, com todas as lembranças. Então ele forçou o portão."),
      P("Os Selos racharam. O portão foi <b>profanado</b>: as almas dos Antigos se partiram e caíram sobre Aeldor como "
        "pedaços de cristal, e quem se alimentou dessas almas corrompidas virou <b>Profanado</b>. Foi a <b>Guerra do Véu</b>."),
      P("Os <b>Guardiões</b> venceram, a um preço alto. Esconderam os Selos pelos cantos de Aeldor e enterraram o portão sob "
        "Arinar. A antiga <b>Ordem dos Guardiões</b> virou, com o tempo, a <b>Guilda dos Aventureiros</b>."),
      P("4. A corrupção", "h1"),
      P("Os pedaços das almas dos Antigos continuam caídos pelo mundo em forma de <b>cristais violeta</b>. Tudo que toca "
        "esses cristais se corrompe: bichos mansos viram feras, com cristais nascendo das costas e olhos que brilham. A cada "
        "lua, as feras corrompidas chegam mais perto da vila. Quando uma delas morre, o cristal se quebra e uma luz sobe: é "
        "o pedaço de alma deixando o corpo."),
      PageBreak()]

s += [P("5. Thalion, o herói", "h1"),
      P("Quinze anos antes do começo do jogo, numa noite fria de lua azul, alguém deixou um cesto na porta da Guilda dos "
        "Aventureiros, com um bebê dentro, e sumiu na escuridão. Ninguém nunca descobriu de onde aquela criança veio. "
        "O bebê era <b>Thalion</b>, que cresceu na própria Guilda e dorme numa cama no mezanino."),
      P("Thalion é um pouco atrapalhado, dorminhoco e bem-humorado, mas tem bom coração. Ele sonha com frequência com "
        "aquela noite: <i>\"Uma lua azul, e alguém correndo comigo no colo.\"</i> A Mirtes desconversa: <i>\"Sonhos são só sonhos, menino.\"</i>"),
      P("Quem são os pais dele e por que ele foi deixado na Guilda é o grande mistério da história (ver capítulo 14).", "nota"),
      P("Atributos iniciais (Guerreiro)", "h2"),
      tabela([["Nível", "Vitalidade", "Sintonia", "Fôlego", "Força", "Destreza", "Resistência", "Inteligência", "Fé"],
              ["4", "11", "8", "12", "13", "13", "11", "9", "9"]], [1.3 * cm] + [1.78 * cm] * 8, True),
      P("Vida 594, fôlego 95. Kit de aventureiro: Espada do Aventureiro, Túnica da Guilda e 3 Poções de Vida.", "nota"),
      P("6. Personagens", "h1"),
      tabela([["Personagem", "Quem é"],
              ["<b>Anciã Mirtes</b>", "A última guardiã da antiga Ordem. Cuida da Guilda e do quadro de missões, criou Thalion e "
               "sabe mais do que conta sobre o portão sob a vila."],
              ["<b>Dutra</b>", "Cuida do bar da Guilda. É ela quem grita para acordar Thalion no dia do alistamento."],
              ["<b>Bárbara</b>", "A tesoureira da Guilda."],
              ["<b>Rei Aldemar e Rainha Isolda</b>", "Ficam perto da lareira da Guilda."],
              ["<b>Mago Orlan</b>", "Mago que se apresenta no palco da Guilda."],
              ["<b>Tomás</b>", "O ferreiro de Arinar."],
              ["<b>Morvanth</b>", "Ex-sumo-sacerdote dos Luminaris, que profanou o portão para trazer a filha de volta. O grande vilão."],
              ["<b>Lyra</b>", "A filha de Morvanth. Aparece como fantasma."]], [4.5 * cm, 11 * cm]),
      P("Outros heróis antigos do projeto (Mago, Oráculo e mais 5) vão voltar como NPCs no futuro.", "nota")]

s += [P("7. A Vila de Arinar", "h1"),
      P("Vila no vale verde, construída num morro e cortada por um rio. Lugares: a <b>Guilda dos Aventureiros</b> no alto, "
        "a <b>Praça</b> da fonte no meio, o <b>Empório</b>, a <b>Ferraria do Tomás</b>, o <b>Moinho</b>, a <b>Ribeira</b>, a "
        "<b>Ponte Velha</b>, o <b>Campo de treino</b> (Cavaleiros Sombrios), o <b>Pasto da Ribeira</b> (javalis corrompidos), "
        "o <b>Mirante</b> e, depois dele, ao norte, o portal para o <b>Salão do Uivo</b>, onde está o primeiro chefe."),
      P("Por dentro da Guilda: quadro de missões (Mirtes), balcão do bar (Dutra), tesouraria (Bárbara), lareira, palco do "
        "Mago Orlan, mesas e o mezanino com a cama de Thalion."),
      P("8. A abertura narrada (o texto do jogo)", "h1")]
for f in ["Entre todos os mundos existe um vazio. Os antigos o chamavam de Entremundos.",
          "Toda alma que morre atravessa esse vazio… até chegar ao Soulgate, o Portão das Almas.",
          "Ninguém construiu o portão. Ele nasceu de um sacrifício.",
          "Três Antigos entregaram a própria vida para se tornar o portão.",
          "Aurelle, a Vida. Velkar, o Esquecimento. Ithra, o Caminho.",
          "Seus corações viraram os Selos. Por eles, cada alma esquece quem foi… e renasce.",
          "Por eras, o portão guardou o equilíbrio. Até que um homem se recusou a esquecer.",
          "Morvanth, sumo-sacerdote dos Luminaris, quis trazer sua filha Lyra de volta… com todas as lembranças.",
          "Então ele forçou o portão.",
          "Os Selos racharam. Almas corrompidas caíram sobre o mundo, e quem se alimentou delas virou Profanado. Era a Guerra do Véu.",
          "Os Guardiões venceram, a um preço alto. Esconderam os Selos pelos cantos de Aeldor…",
          "…e enterraram o portão sob uma pequena vila.",
          "Muitos anos depois, numa noite fria, alguém deixou um bebê na porta da Guilda… e sumiu na escuridão.",
          "Ninguém nunca descobriu de onde aquela criança veio.",
          "Mas alguns segredos não ficam enterrados para sempre."]:
    s.append(P(f, "cit"))
s += [P("Fim: SOULGATE — Prólogo · O Dia do Juramento", "nota"), PageBreak()]

s += [P("9. Prólogo: O Dia do Juramento", "h1"),
      P("Missão 1 — Atrasado de Novo", "h2"),
      P("<i>Quinze anos depois...</i> É a manhã do alistamento e Thalion caiu da cama de novo. O sino toca e a Dutra grita lá "
        "de baixo: <i>\"THALION!!! O sol já está lá no alto! Hoje você faz quinze anos, menino... é o dia do alistamento!\"</i> "
        "Ele desce e fala com a Anciã Mirtes, que conta do cesto deixado na porta e explica a profanação do portão e a "
        "corrupção."),
      P("Thalion faz o juramento:", "p"),
      P("\"Juro proteger Arinar e quem não pode se proteger.\"", "cit"),
      P("<i>\"Bem-vindo à Guilda dos Aventureiros, Thalion.\"</i> Ele recebe o kit de aventureiro e é mandado ao Quadro de Missões."),
      P("Missão 2 — Javalis Corrompidos", "h2"),
      P("No quadro há um panfleto: <i>\"PROCURA-SE: javalis com cristais nas costas estão destruindo as hortas perto do Pasto "
        "da Ribeira e já feriram um pastor. Derrote 5 deles.\"</i> Dica da Guilda: quando o javali raspa a pata no chão, ele vai "
        "investir; saia da frente e bata enquanto ele estiver cansado. Recompensa: 60 de ouro e 300 XP."),
      P("Na volta, Thalion conta que os javalis tinham cristais roxos e que, quando morriam, o cristal quebrava e subia uma luz. "
        "A Mirtes, preocupada: <i>\"Pedaços de alma. Então já chegaram no Pasto da Ribeira.\"</i>"),
      P("Panfletos trancados no quadro (próximas missões)", "h2"),
      tabela([["Missão", "Rank", "Resumo"],
              ["Escolta até Luminaris", "Bronze", "Proteger uma caravana de mercadores pela Estrada Velha."],
              ["O Uivo do Norte", "Prata", "Algo enorme uiva no Salão depois do Mirante. Ninguém que subiu voltou igual."],
              ["Ervas para a Anciã", "Em breve", "Folhas de Lunária que só brotam na margem do rio."]], [4.5 * cm, 2.2 * cm, 8.8 * cm]),
      P("10. Bestiário", "h1"),
      tabela([["Criatura", "Onde", "Descrição"],
              ["<b>Javali Corrompido</b>", "Pasto da Ribeira", "Javali com presas, crina de espinhos e cristais violeta nas costas. "
               "Cava o chão antes de investir; se errar, fica cansado."],
              ["<b>Cavaleiro Sombrio</b>", "Campo de treino", "Guerreiro de espada que golpeia com aviso; pode ser aparado."],
              ["<b>Chefe do Salão do Uivo</b>", "Salão do Uivo", "Chefe com espadão; junta poder com 60% de vida, entra em fúria e, "
               "com 40%, muda de fase com o espadão em chamas."]], [4 * cm, 3.3 * cm, 8.2 * cm])]

s += [P("11. O mapa do mundo (planejado)", "h1"),
      P("Ainda é planejamento: as áreas foram desenhadas em quadrados, cada bioma ocupando vários quadrados, separados por água.", "nota"),
      tabela([["Bioma", "Áreas"],
              ["Vale verde (Luminaris)", "Arinar (cidade inicial), Floresta, Bosque Dourado, Ruínas, Picos Gelados"],
              ["Terras sombrias (Profanados)", "Cidadela de Morvanth, Charneca Pálida, Bosque Morto, Cemitério Antigo"],
              ["Pântano", "Lodaçal, Alagado das Lanternas, Brejo dos Afogados"],
              ["Vale das cerejeiras", "Kazehana (cidade), Bambuzal Encantado, Colinas de Pétalas"],
              ["Deserto", "Oásis da Miragem, Cemitério de Navios, Areias de Zahar, Porto Maré-Alta"],
              ["Vulcão", "Campo de Obsidiana, Muralha Partida (PvP), Fornalha de Ignar (raide)"],
              ["Selva de cogumelos", "Margem dos Esporos, Selva Micélia, Toca da Rainha-Fungo (masmorra)"],
              ["Neve", "Nevária (cidade), Passo dos Uivos, Planalto Branco, Mar Congelado"]], [5 * cm, 10.5 * cm]),
      P("12. A história em três atos (rumo planejado)", "h1"),
      P("<b>Ato 1 — Arinar:</b> o prólogo, a corrupção chegando à vila e o segredo da porta selada sob Arinar.<br/>"
        "<b>Ato 2 — Luminaris:</b> a jornada pelas terras da luz atrás dos Selos escondidos.<br/>"
        "<b>Ato 3 — Profanados:</b> as terras de Morvanth, Lyra e a verdade sobre o pai de Thalion."),
      P("13. Pontos ainda em aberto", "h1"),
      P("• O nome do pai de Thalion e que tipo de demi-humano é o Morvanth.<br/>• As próximas missões do quadro.<br/>• A porta selada sob Arinar que "
        "brilha para Thalion (ideia guardada para o Ato 1).<br/>• Os outros heróis antigos como NPCs.")]

s += [PageBreak(), P("14. Ideias em desenvolvimento (propostas, ainda não decididas)", "h1"),
      P("O pai era o Escolhido", "h2"),
      P("O pai de Thalion era o <b>Escolhido</b>, o último campeão dos Guardiões. Na noite da lua azul em que Thalion nasceu, "
        "os Selos estavam fracos, e Morvanth veio atrás do bebê. O pai lutou para ganhar tempo, deixou o cesto na porta da "
        "Guilda e morreu na escuridão: morreu por causa do filho. A verdade aparece no Ato 2: <i>\"O Escolhido não falhou. "
        "Ele escolheu você.\"</i> (Ainda falta decidir por que Morvanth queria o bebê.)"),
      P("Morvanth, o vilão demi-humano", "h2"),
      P("Morvanth é demi-humano. Mesmo assim chegou a sumo-sacerdote dos Luminaris, tolerado por ser poderoso. Os Luminaris "
        "faziam expurgos contra demi-humanos, e <b>Lyra morreu num deles</b>. O motivo dele é a morte da filha, misturado com ódio. "
        "Os Profanados passam a ser também os demi-humanos que o seguiram. Morvanth e Thalion são espelhos: os dois perderam a "
        "família, mas um se recusou a aceitar a morte e o outro teve um pai que aceitou morrer por ele."),
      P("Dois finais", "h2"),
      P("Durante o jogo, os cristais de alma podem ser <b>absorvidos</b> (mais força agora, mais corrupção) ou <b>purificados</b> "
        "na Guilda. No fim, no Soulgate, Thalion pode usar o portão para trazer o pai de volta, como Morvanth tentou com Lyra.<br/>"
        "<b>Final bom:</b> deixa o pai descansar, fecha o portão com os Selos (talvez salvando Morvanth) e volta a Arinar como Guardião.<br/>"
        "<b>Final corrompido:</b> força o portão e vira o novo Morvanth; a Mirtes olha para ele como olhava para Morvanth.<br/>"
        "Com corrupção alta demais, a opção do final bom não aparece.")]

doc = SimpleDocTemplate("/home/claude/soulgate-offline/referencias/Soulgate_Lore.pdf", pagesize=A4, leftMargin=2.2 * cm, rightMargin=2.2 * cm,
                        topMargin=2.2 * cm, bottomMargin=2.2 * cm, title="Soulgate — Livro da Lore", author="Soulgate")
doc.build(s, onFirstPage=fundo, onLaterPages=fundo)
print("ok")
