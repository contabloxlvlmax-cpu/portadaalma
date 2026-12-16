# Soulgate — Lore do jogo (até 15/12/2026)

> Arquivo para TODAS as IAs do projeto (Claude, ChatGPT/Codex, Gemini). Antes de escrever falas, missões ou áreas,
> leia isto. A versão original fica no documento "Soulgate — A Lore Completa" do Claude; este arquivo é a cópia
> oficial no repositório. Se mudar algo da lore, mude aqui também e anote no CONTEXTO.txt.

## Resumo em 10 linhas

- Mundo: **Valtheria**, vinte anos depois da **Queda**. Debaixo de Arinar existe um Portão que nunca pode abrir.
- Herói: **Thalion**, órfão criado em Arinar. Pai: **Kael** (o "Portador do Juramento", que o mundo acha que fugiu na
  Noite da Lua Azul). Mãe: **Maren** (morta naquela noite).
- Vilão: **Azrhael**, um Corvino que perdeu a filha **Lyra** e quer abrir o **Abismo do Véu** para trazê-la de volta.
- Missão: juntar os **3 Corações Caídos** para reforjar a espada **Juramento** (o cabo já está com Thalion, achado na cripta).
- Tom: colorido por fora, triste por dentro. Pergunta do jogo: *o que você faz com a dor de perder alguém?*

## O que já está no jogo

- **A Noite das Lanternas** começa à tarde. Carlota pede cinco lanternas, o pavio levado pela galinha e a cesta da padaria. Depois de falar com ela, Thalion espera no banco da praça até as 20h.
- **Prólogo inteiro em Arinar** (`aventura/prologo.gd`, `data/missoes.json`): Acordar, Javalis, Aparo (com Roderic),
  Noite das Lanternas, Noite em Chamas (Carrasco de Cinzas, Roderic ferido, fúria do Thalion), Cripta dos Guardiões
  (cabo da Juramento, `aventura/cripta.gd`), Partida ao amanhecer, "Fim do Prólogo" e "Ato 1: O Coração da Vida — em breve".
- **Estrada do Leste** (`aventura/estrada_leste.gd`): primeira área do Ato 1, aberta depois do prólogo pela estrada do
  leste de Arinar. Por enquanto é só passagem (sem missões). Tem: ponte de pedra, fazenda abandonada, moinho velho,
  carroça quebrada, torre de vigia em ruínas com bandeira vermelha, acampamento com fogueira e a carroça de um mercador,
  e a Mata de Aurelle gigante no horizonte. O leste (Vau das Garças) está fechado por uma árvore caída.
  Ideias de lore para ela (ainda não feitas, falta o usuário escolher): diário na fazenda (a corrupção vem da mata),
  quem troca a bandeira da torre (antiga guarda de Valtheria), o mercador (loja + boatos de Aurelle, conhece o Tomás),
  o cabo da Juramento brilha ao ver a mata pela primeira vez.

## Ordem do mapa e o que fica bloqueado

1. **Prólogo** em Arinar. Saídas fechadas: o leste só abre no fim do prólogo; neve ao norte; ponte quebrada a oeste.
2. **Ato 1 (leste)**: Estrada do Leste → Vau das Garças → Fronteira Verde → Bosque Inchado → Raiz-Funda → Jardim da
   Tecelã (Coração da Vida, Mata de Aurelle). Lumen fica fechada; os elfos dão o passe.
3. **Interlúdio em Lumen** (sul): capa de inverno + o guia Escamado com a bússola.
4. **Ato 2 (norte e oeste, em qualquer ordem)**: Terras do Sono (Coração do Esquecimento) e Estrada Partida (Coração do Caminho).
5. **Ato 3**: cripta → Escada dos Mil Nomes → Charneca Pálida → Abismo do Véu.

---



## O que os três Zeldas ensinam, e o tom do Soulgate

O Soulgate junta três ideias: a **estrutura** do Ocarina of Time, o **coração** do Majora's Mask e o **jeito de contar** do Breath of the Wild.

| Jogo | O que ele faz muito bem | Como isso entra no Soulgate |
|---|---|---|
| Ocarina of Time | Missão clara: juntar 3 pedras para abrir a porta da espada. No meio, o herói perde algo (7 anos da vida) e o mundo muda. A parte de criança faz a parte de adulto doer. | Thalion junta os **3 Corações Caídos** para reforjar a espada **Juramento**. Na metade, Arinar é atacada. A primeira hora na vila serve para o jogador gostar dela. |
| Majora's Mask | Mundo pequeno, mas cheio. Quase todo personagem tem uma dor, e as missões secundárias são pequenas histórias de perda e luto. O vilão é alguém solitário, não um monstro. | Missões secundárias = histórias curtas de quem perdeu alguém para a corrupção. O vilão, Azrhael, é um pai em luto. O tema do jogo inteiro é aceitar a perda. |
| Breath of the Wild | O passado aparece em lembranças espalhadas pelo mapa, em qualquer ordem. Ruínas e lugares contam história sem diálogo. | **Ecos de Lembrança**: 12 lugares no mundo onde Thalion vê cenas do passado do pai e do Azrhael. O mapa conta a história da guerra pelas ruínas. |

Um defeito comum dos três serve de aviso. No Breath of the Wild, a história de antes é forte, mas a de agora é fina: derrotar os 4 bichos gigantes quase não muda nada. No Soulgate, **cada Coração purificado muda o mundo**: uma área volta a ter cor, um personagem volta a lembrar, uma estrada volta a levar ao lugar certo.

### O tom

Colorido por fora, triste por dentro. A vila tem piada, galinha e padeiro reclamão. Por baixo, todo mundo enterrou alguém.

A pergunta do jogo inteiro: **o que você faz com a dor de perder alguém?**

- **Azrhael** se recusa a perder: quebra o mundo para trazer a filha de volta.
- **O pai de Thalion** aceita perder a própria vida para salvar o filho.
- **Thalion** precisa aprender a deixar ir, mesmo podendo trazer o pai de volta.

## Tempo para zerar

A história principal leva **cerca de 11 horas**; com as missões secundárias, **cerca de 17 horas**; fazendo tudo, **cerca de 21 horas**. É menos da metade de um Ocarina of Time (perto de 27 horas só na história) e combina com um jogo de celular, jogado em sessões curtas.

| Parte | Onde | Tempo (só história) |
|---|---|---|
| Prólogo | Vila de Arinar | 1h a 1h30 |
| Ato 1: O Coração da Vida | Mata de Aurelle (leste) | 2h30 |
| Interlúdio | Lumen, a cidade dos Luminaris (sul) | 1h |
| Ato 2: O Coração do Esquecimento | Terras do Sono (norte) | 2h30 |
| Ato 2: O Coração do Caminho | Estrada Partida (oeste) | 2h30 |
| Ato 3: O Portão | Charneca Pálida e o Portão sob Arinar | 1h30 |
| **Total** |  | **cerca de 11h** |

Os dois corações do Ato 2 podem ser feitos **em qualquer ordem**, como no Breath of the Wild. O que muda é qual lembrança e qual conversa você vê primeiro.

O tempo extra vem de:

- **3****8**** missões secundárias** de 10 a 15 minutos cada, umas 7 por região (cerca de 6h).
- **12 Ecos de Lembrança** espalhados pelo mundo (cerca de 1h).
- Segredos, baús escondidos, chefes opcionais e o final bom completo (cerca de 3h).

Regra para não ficar longo demais: **nenhuma área nova sem uma história nova**. Se uma área não tem uma pessoa com um problema, ela é cortada ou vira passagem.

## Origem do mundo: os Antigos, o Portão, a Juramento e a Queda

O mundo se chama **Valtheria** (nome novo proposto; antes era Aeldor). Toda alma que morre atravessa o **Entremundos** até o **Soulgate, o Portão das Almas**, esquece quem foi e renasce.

### Onde fica o portão

O portão fica no fundo do **Abismo do Véu**, uma fenda enorme nas montanhas ao norte de Arinar, onde nenhum mapa chega. Arinar não fica em cima dele: Arinar guarda **o caminho até ele**.

- Embaixo da Guilda existe a **Cripta dos Guardiões**, atrás de uma porta secreta no porão.
- Nas paredes da cripta está gravado o único caminho seguro até o fundo do Abismo: a **Escada dos Mil Nomes**, que começa nas ruínas do Salão do Uivo, depois do Mirante.
- Por isso a Ordem dos Guardiões nasceu em Arinar: para guardar o segredo do caminho, não o portão.

### Os três Antigos

Três deuses, os **Antigos**, deram a própria vida para virar o portão. O coração de cada um virou um **Selo**, e cada Selo faz um trabalho na passagem da alma.

| Antigo | O que o Selo faz | Onde o coração caiu na Queda | O que a corrupção faz lá |
|---|---|---|---|
| **Aurelle**, a Tecelã | Dá vida nova à alma | Leste: a **Mata de Aurelle** | A vida não para. Plantas engolem casas, bichos incham e se fundem com cristal, ferida não cicatriza: floresce. |
| **Velkar**, o Guardião do Sono | Faz a alma esquecer | Norte: as **Terras do Sono** | As pessoas esquecem nomes e rostos. Algumas dormem e não acordam mais. |
| **Ithra**, a Viajante | Mostra o caminho até o portão | Oeste: a **Estrada Partida** | Estradas dão voltas, bússolas giram, miragens mentem. Os mortos se perdem e viram Ecos. |

As almas perdidas no caminho viram **Ecos**: sombras que lembram pedaços de quem foram. Muitos monstros do jogo são Ecos.

### Por que a espada Juramento foi criada

Ithra, a Viajante, enxergava caminhos que ainda não existiam. Antes do sacrifício, ela viu um: um dia alguém ia se recusar a esquecer e ia quebrar o portão. Se isso acontecesse, os três corações cairiam e ninguém conseguiria juntá-los de volta.

Então os três Antigos deixaram um remédio. Cada um soltou o **último sopro** antes de virar portão, e os primeiros guardiões prenderam os três sopros numa lâmina: a **Juramento**.

- Ela faz o que o portão faz, em pequeno: **liberta a alma presa num corpo corrompido** e a manda em paz para o portão.
- É a única coisa capaz de **pegar um coração caído e devolvê-lo ao portão**.
- Como nasceu de três deuses que morreram pelos outros, só aceita quem a empunha **por alguém, nunca por si**. Na mão de quem luta por si mesmo, ela pesa como pedra.

O nome vem do juramento dos primeiros guardiões, o mesmo que Thalion faz no começo do jogo: "proteger quem não pode se proteger".

### Por que são precisos os três corações para refazer a espada

- A lâmina da Juramento **é feita dos três sopros**. O metal só segura os sopros juntos.
- Na Noite da Lua Azul, ela se partiu. Cada sopro voltou para o lugar de onde veio: **o coração do seu Antigo**. Sobrou só o cabo.
- Os corações estão caídos e corrompidos, em três cantos do mundo. Para pegar um sopro de volta, Thalion precisa chegar até o coração, vencer quem o guarda e **purificá-lo com o cabo**.
- Cada coração purificado devolve um sopro ao cabo, e um terço da lâmina renasce. A região daquele coração volta ao normal.
- Com os três sopros, a Juramento fica inteira de novo. Só ela consegue levar os três corações de volta ao portão e fechar a rachadura.

Resumo: a espada e os corações são a mesma coisa. Juntar os corações é refazer a espada, e refazer a espada é consertar o portão.

### A Queda

Há **20 anos**, Azrhael (o vilão) forçou o portão com magia negra para trazer a filha morta de volta. Os Selos racharam. Os três corações se soltaram e caíram em três cantos do mundo, e começaram a corromper tudo em volta. Foi o começo da **Guerra do Véu**.

### Linha do tempo

| Quando | O que aconteceu |
|---|---|
| Há muitos séculos | Os Antigos viram o portão. A Juramento é forjada. A Ordem dos Guardiões nasce em Arinar e grava o caminho na cripta. |
| Há 26 anos | A **Purga de Lumen**: Lyra, filha de Azrhael, morre. |
| De 26 a 20 anos atrás | Azrhael estuda magia negra e descobre o Portão das Almas. |
| Há 20 anos | **A Queda**: Azrhael força o portão, Lyra volta quebrada, os três corações caem. Começa a Guerra do Véu. |
| Há 15 anos | **A Noite da Lua Azul**: Thalion nasce no Abismo, a mãe morre, o pai dá a alma para salvá-lo, a Juramento se parte. Azrhael some ferido. A guerra para. |
| Hoje | Thalion faz 15 anos. Azrhael se recuperou e voltou atrás do resto da alma da filha. |

## O mundo hoje: Valtheria vinte anos depois da Queda

Valtheria não acabou: ela **encolheu**. As vilas viraram ilhas cercadas de terra corrompida, as estradas ficaram perigosas, e as pessoas criaram costumes novos para não perder os mortos nem a memória.

### Nomes para o mundo

| Nome | Como soa |
|---|---|
| **Valtheria** (recomendado) | Épico e fácil de falar em português |
| Aldaris | Mais curto, clássico de fantasia |
| Eryndor | Mais élfico |
| Aeldor | O nome que existe hoje |

### Os costumes dos vivos

- **Lanterna de Passagem.** Como o Selo do Caminho caiu, os mortos se perdem. Quando alguém morre, a família acende uma lanterna e canta o nome dele três vezes. Quem morre sem lanterna pode voltar como Eco.
- **Noite das Lanternas.** Uma vez por ano, no aniversário da Queda, cada vila solta lanternas no rio para os mortos daquele ano. É festa e velório ao mesmo tempo.
- **Paredes dos Nomes.** Como o Selo do Esquecimento caiu, todo mundo tem medo de esquecer. Os nomes dos mortos são gravados em paredes, e no jantar é costume dizer um nome em voz alta.
- **Ninguém sai sozinho.** Viaja-se em caravana, com escolta da Guilda.

### Por que Arinar ainda está de pé

Arinar fica longe dos três corações caídos, então a corrupção chega devagar: primeiro nos bichos do pasto, depois no rio, depois nas pessoas. No começo do jogo ela está chegando. Os javalis corrompidos são o primeiro sinal.

### Os cristais

Os cristais roxos são pedaços das almas dos Antigos. Valem muito e fazem mal.

- **Absorver** um cristal dá força e cura na hora, mas corrompe aos poucos: veias roxas, depois esquecimento, depois a pessoa vira outra coisa.
- **Cristaleiros** são contrabandistas que vendem pó de cristal para soldado, caçador e desesperado.
- Isso vira mecânica: Thalion pode absorver ou purificar cada cristal grande. Absorver deixa a luta mais fácil agora e empurra para o final corrompido.

### Quem manda: a igreja da Luz

O antigo reino caiu na Guerra do Véu, e a família real morreu com ele. Quem encheu o vazio foram os **Luminaris**, a igreja da Luz, com sede na cidade de **Lumen**.

- Pregam que a Queda foi castigo dos deuses pelos "impuros": **toda raça que não é humana**, e principalmente os demi-humanos.
- Fazem **Purgas**: expulsam, marcam e às vezes queimam bairros inteiros de demi-humanos, elfos, Corvinos e Escamados.
- Dizem que o herói da lenda vai "nascer da Luz, em Lumen, de sangue puro".
- A Guilda dos Aventureiros é o que sobrou da Ordem dos Guardiões. Trabalha para quem paga e esqueceu para que nasceu. A Anciã Mirtes é a última que sabe.

### Os povos de Valtheria

| Povo | Quem são | Onde vivem |
|---|---|---|
| **Humanos** | A maioria. Mandam nas cidades. | Arinar, Lumen, vilas do vale |
| **Demi-humanos** | Metade humano, metade demônio: chifres, olhos que brilham no escuro, às vezes cauda. Os demônios são almas antigas do fundo do Entremundos; os demi-humanos são filhos deles com humanos. Os mais perseguidos de todos. | Escondidos em bairros pobres, ou com os Profanados |
| **Elfos** | Vivem muito e lembram tudo; o Selo do Esquecimento caído dói mais neles. | Mata de Aurelle |
| **Escamados** | Povo-lagarto do deserto, guias de caravana. Sem as estradas certas, ficaram sem trabalho. | Estrada Partida |
| **Corvinos** | Meio humanos, meio corvo: penas negras, olhos de corvo. Eram os cantores dos funerais, os que ajudavam os mortos a partir. O vilão, Azrhael, é Corvino. | Bairro das Penas, em Lumen |
| **Orcs do Norte** | Expulsos das montanhas quando o Selo do Sono caiu sobre elas. Saqueiam para comer: estão com fome e sem casa. | Terras do Sono |
| **Profanados** | Não é um povo: são os seguidores de Azrhael, de todas as raças. Quase todos perderam alguém e ouviram a promessa dele: **"ninguém mais vai ser esquecido"**. | Onde Azrhael estiver |

### Por que Thalion volta quando morre

No jogo, o herói renasce na última lanterna acesa. Na lore, quem empurra a alma dele de volta é o pai, preso na fresta do portão desde a Noite da Lua Azul. Ninguém explica isso ao jogador até o Ato 3.

## A Lenda do Portador do Juramento

Todo mundo em Aeldor conhece a lenda do herói que, com a espada sagrada, vai domar a corrupção e salvar o mundo. Quase ninguém conhece o último verso, e é ele que decide o final do jogo.

### A lenda como as mães contam

> Quando o portão sangrar e os três corações caírem, a terra vai crescer sem parar, esquecer o próprio nome e perder o caminho. Então virá quem empunhe o Juramento por alguém, e nunca por si. Ele vai buscar a Vida que não morre, o Sono que não acorda e o Caminho que não leva a lugar nenhum. E com os três vai fechar a ferida do mundo.

A Mirtes contava essa história para Thalion dormir. Ele cresceu brincando de Portador com um graveto, "salvando" galinha e porco. A Vó Zefa lembra: "Esse menino matou mil dragões de mentira no meu quintal".

### O verso esquecido

A lenda tinha mais um verso. Quando o Selo do Esquecimento caiu, ele sumiu da memória das pessoas. Só existe gravado nas ruínas das Terras do Sono e na lembrança da Mirtes:

> Mas o Juramento cobra o que é dele:  
para fechar o portão, é preciso deixar ir.

O preço é este: para fechar o portão, o Portador precisa soltar a alma que mais ama. No final, essa alma é o pai de Thalion.

### As três versões da lenda

| Quem conta | O que muda | Por quê |
|---|---|---|
| As mães de Arinar | Sem o último verso | O Selo do Esquecimento apagou |
| A igreja dos Luminaris | O herói vai "nascer da Luz, em Lumen, de sangue puro" | Usam a lenda para culpar os demi-humanos e mandar no povo |
| A verdade (Ordem dos Guardiões) | O Portador é escolhido pela espada, e a lenda tem preço | A Mirtes esconde para proteger Thalion |

### A lenda tinha um rosto

A lenda não fala de um herói do futuro. Há 15 anos ela tinha nome e rosto: **o pai de Thalion**, o Portador escolhido pela Juramento. Ele não terminou a lenda. Thalion passou a infância brincando de ser o pai sem saber.

## Kael, o pai de Thalion (o segredo do jogo)

Kael era o **Portador da Juramento**, o herói da lenda. Na Noite da Lua Azul ele teve de escolher entre salvar a esposa ou o filho. A esposa, morrendo, pediu: "salva ele". Kael salvou o bebê, deu a própria alma para isso, e o mundo lembra dele como um covarde que fugiu.

### Quem ele era

- Órfão de Arinar, treinado pela Mirtes desde os 8 anos, junto com o melhor amigo, **Roderic**.
- Aos 17, a Juramento brilhou na mão dele quando ele pulou na frente de um javali para proteger o Roderic. A espada escolhe quem luta por alguém.
- Era o contrário do filho: sério, calado, acordava antes do sol. O único defeito, segundo a Mirtes: "carregava o mundo nas costas e não deixava ninguém ajudar".
- Na guerra, virou a esperança do povo: escoltava refugiados, defendia vilas, nunca abandonou ninguém.
- Conheceu **Maren**, uma curandeira, num hospital de campanha. Casaram no meio da guerra, sem festa, com o Roderic de padrinho.

### A Noite da Lua Azul (há 15 anos)

- Azrhael tinha descoberto o preço para trazer o resto da alma da filha: **uma alma por outra**. E não qualquer alma: a de um bebê nascido na beira do portão, numa noite de lua azul, quando o portão fica fino.
- Os Profanados sequestraram **Maren**, grávida de nove meses. Era o bebê que Azrhael queria, e de quebra tirava o Portador da guerra.
- Levaram Maren pela Escada dos Mil Nomes até o fundo do Abismo do Véu. Ali, na beira do portão, ela deu à luz.
- Kael e Roderic desceram atrás. Quando chegaram, Maren estava sangrando e Azrhael segurava o bebê diante do portão, com o ritual começado.
- Kael só podia salvar um. Se carregasse Maren para cima, o bebê seria levado pelo portão. Maren segurou a mão dele: **"Salva ele, Kael. Promete"**.
- Matar Azrhael não parava o ritual: o portão já tinha aceitado a troca e queria uma alma. Então Kael enfiou a Juramento na fresta do portão e **ofereceu a própria alma no lugar da do filho**.
- O portão aceitou. O ritual se desfez, Azrhael foi arremessado no Abismo com metade do rosto virando cristal, e a Juramento se partiu. Os três sopros voltaram para os três corações. Sobrou o cabo.
- Maren morreu ali, olhando o filho no colo do Roderic.
- O Roderic subiu a Escada a noite inteira com o bebê no colo e o cabo enrolado na capa de Kael, sob a lua azul, com Profanados atrás. Deixou o cesto na porta da Guilda e voltou correndo para atrair os inimigos para longe. É o sonho de Thalion: "uma lua azul, e alguém correndo comigo no colo".

### Onde ele está agora

A alma de Kael ficou **presa na fresta do portão**, como tranca, segurando a rachadura há 15 anos. Isso explica duas coisas que o jogador vê sem entender:

- A porta secreta da cripta, no porão da Guilda, só se abre para o sangue do Portador.
- Quando Thalion morre, é o pai que empurra a alma dele de volta.

A alma de Maren passou pelo portão naquela noite, mas parou na beira do esquecimento e **ficou esperando por Kael**. No final bom, quando Kael finalmente atravessa, os dois se reencontram e renascem juntos.

### Por que o mundo acha que ele fugiu

O Portador sumiu na noite em que a guerra acabou, e ninguém viu o que aconteceu no fundo do Abismo. Os Luminaris espalharam que ele fugiu com medo, porque um herói de Arinar atrapalhava o herói "de sangue puro" deles. A Mirtes e o Roderic ficaram calados para esconder que o bebê tinha sobrevivido.

Resultado: Thalion cresceu ouvindo que "o Portador foi um covarde". No prólogo, ele mesmo diz: **"Eu nunca vou fugir igual o Portador fugiu"**. Quando a verdade aparece, essa frase volta para doer.

### O que Thalion leva do pai

- **O cabo da Juramento**, enrolado na capa do pai. A Mirtes guarda na cripta e só entrega no fim do prólogo.
- O jeito de segurar a espada: o Roderic ensina o aparo "do jeito que um amigo meu fazia".
- O sonho da lua azul.

## Thalion: passado e motivação

Thalion quer salvar o mundo porque acha que precisa merecer o lugar onde vive, e porque uma vez não conseguiu salvar um amigo. A jornada dele é descobrir que já era amado o bastante para alguém morrer por ele, e que salvar o mundo às vezes é deixar alguém ir.

### Quem ele é por fora

- 15 anos, criado na Guilda pela **Anciã Mirtes**, que é a mãe adotiva dele. Dorme no mezanino. "O menino do cesto" para a vila inteira.
- Dorminhoco, atrasado, bem-humorado, fala antes de pensar. Faz piada quando está com medo.
- Bom de coração: divide o pão, ajuda velhinha, apanha de galinha.

### Quem ele é por dentro

- **A ferida:** foi deixado num cesto. No fundo, acha que foi "devolvido" porque não valia a pena. Por isso quer ser o herói: um herói ninguém larga na porta.
- **A culpa:** aos 10 anos, desafiou o amigo **Teo** a ir "só até a árvore torta", fora da vila. Um bicho corrompido feriu o Teo, e a ferida floresceu em cristal. Teo morreu duas semanas depois. Teo era o irmão mais velho da **Nina**. Ela nunca culpou Thalion; ele nunca se perdoou.
- **O defeito:** não aceita perder. Quer consertar tudo e todo mundo, mesmo o que não tem conserto. É o mesmo defeito do vilão, e o jogo mostra isso de propósito.
- **A frase dele:** "Ninguém vai ficar para trás." No final, ele precisa deixar alguém para trás.

### Por que ele sempre quis salvar o mundo

- A Mirtes contava a lenda do Portador toda noite. Ele queria ser aquele herói.
- Ele viu o Teo morrer e jurou que nunca mais ia deixar a corrupção levar ninguém.
- Ele queria provar para a vila, e para quem largou o cesto, que valia alguma coisa.

### Como ele consegue a Juramento

Thalion **não tem a Juramento no começo do jogo**. Ele começa sem arma, ganha a Espada do Aventureiro no alistamento e usa espadas comuns até o fim do Ato 2.

- **Fim do prólogo:** a Mirtes abre a cripta e entrega o **cabo partido**, enrolado numa capa velha. Quando Thalion toca nele, o cabo brilha pela primeira vez. Ainda não é uma arma: é só o cabo, sem lâmina.
- **Ato 1:** ao purificar o primeiro coração, nasce um terço da lâmina. Vira uma lâmina curta de luz, usada como golpe especial para purificar cristais.
- **Ato 2:** com o segundo e o terceiro corações, a lâmina cresce. Com o terceiro, a Juramento fica inteira e vira a arma principal.
- **Ato 3:** com a espada inteira, ele pode descer ao portão.

### A mãe: Maren

Maren morreu na Noite da Lua Azul, no fundo do Abismo, logo depois de dar à luz. As últimas palavras dela foram para Kael: "Salva ele". Thalion descobre isso no Ato 2.

- A Mirtes canta para Thalion uma cantiga de ninar, a **Cantiga da Lua Azul**. Era a cantiga que Maren cantava para a barriga. O Roderic ensinou para a Mirtes.
- No final bom, quando Kael atravessa o portão, Maren está esperando por ele. Os dois renascem juntos.

### Como ele muda, ato por ato

| Parte | Como Thalion está | O que muda nele |
|---|---|---|
| Prólogo | Quer ser herói para provar que vale algo | Vence o primeiro inimigo de verdade e a Mirtes deixa ele partir |
| Ato 1 | Animado, acha que herói é bater em monstro | Vê que a corrupção é dor de gente, não só monstro |
| Interlúdio em Lumen | Acredita nos "mocinhos" | Vê a igreja perseguir demi-humanos e outras raças, e começa a duvidar |
| Ato 2 | Descobre quem eram o pai e a mãe e como morreram | Quebra: "eles morreram por minha causa", igual o Teo. Quase desiste |
| Ato 3 | Entende o vilão, porque sente a mesma vontade | Escolhe: trazer o pai de volta ou deixar ir |

## O vilão: Azrhael, o pai que não aceitou esquecer

Azrhael passou anos estudando magia negra para trazer a filha morta de volta, descobriu o Portão das Almas e o quebrou. A filha voltou viva, mas quebrada: só um pedaço da alma dela voltou. Depois de 15 anos se recuperando da última batalha, ele saiu atrás do resto.

Nome novo: **Azrhael** (diz-se "Az-ra-él"). O "-ael" no fim ecoa **Kael** de propósito: são os dois pais da história, e cada um fez uma escolha oposta.

### Quem ele era

- **Corvino**: meio humano, meio corvo. Penas negras no lugar do cabelo, olhos escuros e brilhantes, mãos finas como garras.
- Os Corvinos eram os **Cantores do Fim**: cantavam nos funerais para ajudar a alma a achar o portão. Azrhael tinha um dom raro: **ouvia as almas passando**.
- Era o cantor de funerais de Lumen. A igreja da Luz o tolerava porque precisava dele, mas nunca o deixou entrar na catedral pela porta da frente.
- Gentil, paciente, canta baixinho quando pensa. Nunca levanta a voz.
- A esposa, **Elenna**, era demi-humana (meio demônio). Morreu de febre quando a filha tinha 3 anos. Ele criou a filha sozinho.

### Lyra

Lyra era **meio humana, meio demônio**: puxou o sangue da mãe. Tinha dois chifrinhos que escondia debaixo de um capuz e olhos cor de brasa. Gostava de lanternas e de desenhar pássaros em tudo. Uma noite perguntou para onde iam as almas. Ele respondeu: "Elas esquecem a gente para poder ser felizes de novo". Ela disse:

> "Então eu não quero ir nunca. Eu não quero esquecer você."

Essa frase move o vilão do jogo inteiro.

### A Purga de Lumen (há 26 anos)

- Uma febre matou centenas em Lumen. O Inquisidor **Cassius Valt** pregou que a culpa era dos "impuros", e principalmente dos demi-humanos.
- Uma multidão queimou o bairro dos demi-humanos e dos Corvinos. Lyra, com 9 anos, estava lá, com os chifres à mostra.
- Azrhael estava do outro lado da cidade, cantando num funeral. Com o dom, **ouviu a alma da filha passar pelo portão**. Ouviu ela esquecer o nome dele.
- Ele pediu justiça à igreja. O conselho protegeu Cassius: "o fogo foi a vontade da Luz".

### Seis anos de magia negra

- As canções dos Corvinos ajudam a alma a ir, nunca a voltar. Então Azrhael foi atrás do que era proibido: livros de necromancia, pactos, a língua dos demônios.
- Cada ritual cobrava um pedaço dele: a voz ficou rouca, as penas ficaram cinzentas, os amigos foram embora.
- Num livro escrito na língua dos demônios, achou um nome que a Ordem dos Guardiões escondia há séculos: **Soulgate**. E o lugar: o fundo do Abismo do Véu.

### A Queda (há 20 anos)

Azrhael achou um caminho até o fundo do Abismo e fez o ritual: chamou a alma de Lyra de volta, com as lembranças, à força. O portão rachou e os três corações caíram.

Lyra **voltou à vida**, mas toda quebrada:

- O corpo se refez das cinzas, com rachaduras de cristal na pele.
- **Não fala.** Não reconhece o pai. Fica sentada olhando o nada, cantarolando uma única nota. Só existe.
- Só **um pedaço da alma** dela voltou. Quando o portão rachou, o resto se partiu e ficou preso dentro dos **três corações** que caíram.

### O plano, em três tentativas

| Quando | O que ele tentou | Por que deu errado |
|---|---|---|
| A Queda | Trazer Lyra com as lembranças | Só um pedaço da alma voltou |
| A Noite da Lua Azul | Trocar a alma do bebê Thalion pelo resto da alma dela | Kael deu a própria alma e desfez o ritual. Azrhael ficou entre a vida e a morte |
| Hoje | Recuperado depois de 15 anos, caçar os **três corações**, tirar deles os pedaços de Lyra e refazer o portão **sem o Selo do Esquecimento** | É o que o jogo inteiro tenta impedir |

O conflito com Thalion é direto: **quando Thalion purifica um coração, o pedaço de Lyra que estava nele é libertado e passa em paz pelo portão.** Para Azrhael, cada coração purificado é a filha morrendo de novo.

O mundo que ele promete: os mortos voltam lembrando de tudo, ninguém perde ninguém. O que ele não quer ver: sem esquecer, nenhuma alma renasce, e os vivos morrem devagar num mundo cheio de Ecos. Ele sabe disso. Acha que vale a pena: "Melhor um mundo de lembranças do que um mundo de esquecidos".

### Como ele é hoje

- Metade do rosto virou cristal na Noite da Lua Azul. Está cansado, grisalho, carrega Lyra nos braços ou pela mão para todo lado.
- Fala com Thalion com respeito, quase carinho. Sabe quem ele é: "o menino que eu quase tirei do mundo". Sente culpa e não quer matá-lo. Quer **convencê-lo**.
- A oferta dele no Ato 3: "Eu posso devolver o seu pai. E a sua mãe".

### Os três tenentes: três jeitos de não aceitar a perda

Cada coração tem um guardião que segue Azrhael. Cada um é uma forma de luto, como as regiões do Majora's Mask.

| Tenente | Coração | Quem é | O luto dele |
|---|---|---|---|
| **Mãe Sarça** (elfa) | Vida (leste) | Perdeu os três filhos na guerra. Com o poder de Aurelle, faz "filhos" de raiz e espinho | **Negação**: finge que os mortos não morreram |
| **Vorhal, o Cavaleiro Uivante** | Esquecimento (norte) | Ex-Guardião, amigo de Kael e Roderic. Na Noite da Lua Azul ficou para trás segurando a Escada e nunca se perdoou por não ter descido. Pediu ao Selo do Sono para esquecer a dor | **Fuga**: esquecer para não sofrer |
| **O Cartógrafo** (Escamado) | Caminho (oeste) | Pai que procura a alma do filho perdido nas estradas que dão voltas. Desenha mapas sem fim | **Barganha**: "só mais uma estrada e eu acho ele" |

Azrhael é os três ao mesmo tempo. Thalion, no final, é a **aceitação**.

### O fim de Azrhael

- **Final bom:** com a Juramento inteira, Thalion toca Lyra. Os pedaços da alma dela que já passaram pelo portão respondem, e por um instante ela fica inteira. Pela primeira e única vez, Lyra fala: **"Pai, me deixa ir"**. Azrhael canta a **Canção da Passagem**, o funeral que ele não pôde dar a ela há 26 anos. Depois entra na fresta do portão no lugar de Kael: vira a nova tranca, como castigo e como paz. Só assim Kael pode atravessar e reencontrar Maren.
- **Final corrompido:** Thalion fica com os corações para trazer os pais de volta. Azrhael, derrotado, sorri: "Agora você entende". Kael volta como Lyra voltou: vivo, quebrado, calado.

### O vilão humano: Cassius Valt

O homem que mandou queimar o bairro de Lyra hoje é Cardeal em Lumen e prega contra os demi-humanos e as outras raças. Ele é o vilão do Interlúdio, sem nada de trágico. Serve para o jogador entender a raiva de Azrhael antes de conhecê-lo de perto.

## Mapa em áreas

O mundo tem **5 regiões e ****16**** áreas**. Cada área é um bloco: ao chegar na borda, o jogo carrega a próxima, como nos Zeldas antigos e no Warspear. Arinar fica no meio, e as saídas dela são as mesmas do mapa de hoje.

Cada região tem uma vila (onde ficam as missões secundárias), áreas abertas (luta e segredos) e uma masmorra no fim. O Abismo do Véu, onde fica o portão, não é uma região do mapa: a Escada dos Mil Nomes começa nas ruínas do Salão do Uivo, depois do Mirante, e só abre no Ato 3. As outras regiões do plano antigo (pântano, cerejeiras, vulcão, cogumelos) ficam guardadas para depois do jogo principal.

## Vila de Arinar: todos os personagens

Todo morador de Arinar perdeu algo para a corrupção, e alguns guardam um pedaço do segredo de Thalion. Os nomes são os que já estão no jogo. O Rei Aldemar e a Rainha Isolda saem: a família real morreu na Guerra do Véu.

### Na Guilda

| Personagem | Quem é | O que sente ou esconde | Missão secundária |
|---|---|---|---|
| **Anciã Mirtes** | A última Guardiã da Ordem. **Mãe adotiva** de Thalion. | Treinou Kael e o mandou para a guerra. Guarda o cabo da Juramento na cripta. Canta a Cantiga da Lua Azul. Tem medo de perder Thalion como perdeu Kael. | **O Diário da Ordem**: achar páginas do diário dela pelo mundo (conta a juventude de Kael e Roderic). |
| **Dutra** | Cuida do bar. É quem grita para Thalion acordar. | Perdeu o marido na guerra e está esquecendo o rosto dele. | **O Rosto na Parede**: achar o retrato do marido no quartel abandonado, antes que ela esqueça de vez. |
| **Bárbara** | Tesoureira da Guilda. | Tem pavor de pobreza. Em segredo, paga comida dos órfãos. | **Contas que Não Fecham**: alguém rouba da Guilda. É um guarda jovem viciado em pó de cristal. Entregar ou ajudar? |
| **Mago Orlan** (e o **Clone Orlan**, lá fora) | Mago que estuda o portão como ciência. | Tem tanto medo de esquecer quem é que fez um clone como "cópia de segurança". Os dois brigam para saber quem é o original. | **Qual Orlan É o Verdadeiro?**: missão de comédia com uma resposta triste. |
| **Tomás, o Ferreiro** | Ferreiro da vila. | O mestre dele tentou consertar a Juramento e falhou. Ele sabe que só os três sopros refazem a lâmina. | **Aço para o Norte**: forja a espada de aço que Thalion usa até a Juramento voltar. |

### Na vila

| Personagem | Quem é | O que sente ou esconde | Missão secundária |
|---|---|---|---|
| **Guarda Roderic** | Guarda da porta da Guilda. Ensina Thalion a aparar. | Era o melhor amigo de Kael. Foi ele quem subiu o Abismo com o bebê no colo. Nunca tira o elmo: esconde uma cicatriz de cristal daquela noite. | **O Elmo do Roderic**: no Ato 3, ele tira o elmo e conta tudo. |
| **Mestre Edgar** | Intendente da Guilda, estudioso de cristais. | Perdeu a esposa e aceitou a promessa de Azrhael. É o **traidor** do fim do prólogo: abre o portão da vila para os Profanados. | Não tem: ele é a virada da história. |
| **Nina** | Menina de 12 anos, quieta, observa tudo. | Irmã do Teo, o amigo que Thalion não salvou. | **A Lanterna do Teo**: na Noite das Lanternas, ela e Thalion acendem a lanterna do irmão juntos. |
| **Vó Zefa** | A mais velha da vila. Conta histórias. | A memória dela está falhando. É a única do povo que lembrava o último verso da lenda. | **O Verso Que Faltava**: no Ato 2, ajudar a Zefa a lembrar o verso. |
| **Doutor Cardo** | Curandeiro. Vende poções. | Tratou a ferida do Teo e não conseguiu salvar. Esconde um menino demi-humano ferido no quarto dos fundos. | **O Paciente do Quarto dos Fundos**: contar ao Roderic ou guardar o segredo. |
| **Anselmo, o Padeiro** | Padeiro reclamão. | A esposa dele, já morta, era demi-humana. A filha, **Pena**, esconde dois chifrinhos debaixo do gorro. | **O Pão das Lanternas**: o primeiro contato do jogador com o preconceito contra demi-humanos. |
| **Ilma, a Tecelã** | Tece mortalhas e papel de lanterna. | Borda o nome de cada morto da vila num manto enorme, o **Manto dos Nomes**. | **Os Nomes que Faltam**: achar nomes de mortos que ninguém lembra mais. |
| **Bóris, o Queijeiro** | Cura queijo no porão da Guilda. | Jura que ouve alguém cantando atrás da parede do porão de madrugada. É a Mirtes, que visita a cripta escondida. | **Os Barulhos do Porão**: comédia com arrepio, e a primeira pista da porta secreta. |
| **Dona Carlota** | Fala pelos cotovelos, organiza a Noite das Lanternas. | É o coração da vila: sabe o aniversário de todo mundo. O marido, Bento, cozinha mal. | **A Noite das Lanternas**: ajudar a preparar a festa (lanternas, pão, música). |
| **Dalva, a Feirante** | Barraca da praça. | Depende das caravanas, e elas estão sumindo na Estrada Partida. | **A Caravana Atrasada**: primeira saída pela estrada. |
| **Tonho, o Lavrador** | Lavrador do moinho. | Foi o primeiro a ver os javalis corrompidos. | **O Espantalho que Anda**: um Eco preso num espantalho. |
| **Anita** | Amiga e rival de Thalion, da mesma idade. | Quer sair de Arinar, mas não tem coragem. A irmã mora em Lumen. | **Carta para Lumen**: entregar a carta no Interlúdio. |

**Teo** não aparece vivo: o nome dele está na Parede dos Nomes da praça, e Thalion passa por ela toda vez que sai da Guilda.

## Arinar: missões que ficam, que saem, e por que Thalion parte

O prólogo fica com **5 missões e cerca de 1h a 1h30**: as 3 que já funcionam e 2 novas. A última termina com Thalion vencendo um mini-chefe; só então a Mirtes, a mãe adotiva, deixa ele partir. O chefe Vorhal sai de Arinar e vira o guardião do Coração do Esquecimento, no Ato 2.

### O que fica e o que sai

| Missão de hoje | Decisão | Motivo |
|---|---|---|
| Atrasado de Novo | **Fica** | O começo: acordar, Mirtes, juramento, kit. Ganha a lenda e a frase "eu nunca vou fugir igual o Portador". |
| Javalis Corrompidos | **Fica** | Primeira luta e primeira vez que se vê a corrupção. |
| Treino de Aparo | **Fica** | O Roderic ensina "do jeito que um amigo meu fazia". |
| O Pastor Ferido, Fuga das Galinhas, Luz Roxa no Pasto, Ervas para o Doutor, Sombras no Campo de Treino, Couro Para a Ilma, O Que a Nina Viu, A Noite da Lua Azul, Aço para o Norte | **Saem** | Não levavam a história para frente. Personagens e ideias boas voltam como missões secundárias. |
| O Uivo do Salão (chefe Vorhal) | **Sai de Arinar** | Um chefe gigante logo no começo não faz sentido. Vorhal vira tenente de Azrhael nas Terras do Sono. |

### As 2 missões novas

**4. A Noite das Lanternas**

- É o aniversário da Queda. A vila inteira está na praça com lanternas. As missões secundárias de Arinar se abrem aqui.
- Thalion e Nina soltam a lanterna do Teo no rio. Ele pede desculpa pela primeira vez. Ela diz: "Ele escolheu ir, Thalion. Não foi você".
- Depois do rio, Thalion volta à festa. Bóris conta que ouviu alguém cantando atrás da parede do porão. Thalion entra na Guilda e encontra Mirtes com os olhos vermelhos.
- Durante a conversa, explosões sacodem o salão. Os dois ouvem gritos e o sino da torre. Ao sair, Thalion vê os meteoros negros invocados pelo Carrasco de Cinzas atingirem as casas de Arinar.

**5. A Noite em Chamas** (última missão do prólogo)

- O **Mestre Edgar** abriu o portão da vila para os Profanados. Azrhael prometeu devolver a esposa dele.
- Profanados e feras corrompidas entram em Arinar. Thalion atravessa a vila em chamas salvando moradores: a Carlota presa na padaria, a Nina escondida no poço.
- Na praça, o mini-chefe: o **Carrasco de Cinzas**, um soldado que absorveu tanto cristal que virou uma montanha de armadura e brasa, com um machado enorme. Ele veio buscar "o menino do cesto".
- O Roderic entra na frente de um golpe que era para Thalion, como fez 15 anos antes, e cai muito ferido.
- **Thalion entra em fúria.** Na luta, a tela fica vermelha, os golpes dele ficam mais fortes e ele não recua mais. No fim, por um segundo, os olhos dele brilham roxo: a primeira pista de que a raiva também corrompe.
- Thalion vence. O Carrasco foge ferido, os Profanados recuam: "Ainda não, menino da lua azul".

### A cena final: O Cabo e a Cripta

- A Mirtes viu a luta inteira. "Você lutou por alguém, e não por você. Está pronto."
- Ela leva Thalion ao porão da Guilda e abre a **porta secreta** atrás das prateleiras de queijo do Bóris. Embaixo fica a **Cripta dos Guardiões**: paredes cobertas pela lenda e por um caminho gravado na pedra, que ela não explica ainda.
- Ela entrega o **cabo partido da Juramento**, enrolado numa capa velha: "Estava no seu cesto". Não diz de quem era. Quando Thalion toca nele, o cabo brilha pela primeira vez.
- Ela conta a lenda inteira, menos o último verso, e diz que os Profanados vão voltar maiores enquanto os três corações estiverem corrompidos.
- O Tomás diz que o coração mais perto caiu no leste, na Mata de Aurelle.
- Despedidas ao amanhecer: a Carlota dá pão, a Nina dá o estilingue do Teo, a Anita quer ir junto e o Roderic, enfaixado na cama, manda ela ficar e treinar para proteger a vila. A Mirtes só diz: "Vai. Mas volta".
- Thalion atravessa a Ponte Velha. Tela: **"Fim do Prólogo"**.

### Por que ele parte

- **O juramento:** "proteger Arinar e quem não pode se proteger". Os Profanados vão voltar, e só os três corações acabam com a força deles.
- **A culpa:** o Roderic quase morreu por causa dele, como o Teo. Ele não aguenta ficar parado.
- **O cabo brilhou na mão dele.** A espada escolhe, e escolheu ele.
- **A pergunta:** quem deixou o cabo de uma espada lendária no cesto de um bebê? E por que os Profanados vieram atrás dele?

## História principal, ato por ato

Thalion junta os três sopros dos Antigos para refazer a Juramento e descobre, no caminho, que a lenda era do pai. No fim, descobre também que Azrhael o deixou viver de propósito: só o sangue do Portador, com a Juramento inteira, abre o caminho até o portão.

### Ato 1: O Coração da Vida (Mata de Aurelle, leste)

- **Raiz-Funda**, uma vila de elfos que mora na copa das árvores porque o chão virou espinho. Aqui ninguém morre direito: o avô de uma menina virou árvore e continua falando.
- **Mãe Sarça**, uma elfa, rouba crianças para fazer delas "filhos" de raiz.
- Masmorra: **Jardim da Tecelã**. Chefe: Mãe Sarça. Quando perde, ela solta os "filhos" e chora os de verdade pela primeira vez.
- Primeiro encontro com **Azrhael**. Ele chega ao coração ao mesmo tempo que Thalion, com Lyra pela mão, calada. Não luta: tenta pegar o coração primeiro.
- Thalion purifica o coração com o cabo. Nasce **um terço da lâmina** e a mata volta a ter cor. No mesmo instante, Lyra solta uma lágrima: o pedaço da alma dela que estava no coração acabou de partir. Azrhael, baixinho: "Você não sabe o que acabou de fazer".

### Interlúdio: Lumen, a cidade da Luz (sul)

- Cidade rica, catedral enorme, bairros de demi-humanos e outras raças cercados por muro. Os Luminaris chamam o Portador de covarde e querem o cabo: "o herói é nosso".
- O **Cardeal Cassius Valt** tenta prender Thalion. Quem salva é o povo do bairro murado: Corvinos, demi-humanos, Escamados.
- A velha Corvina **Odília** conta quem Azrhael era: o cantor de funerais gentil, o pai da Lyra. Thalion vê as ruínas queimadas da Purga. Primeira vez que o jogador vê o vilão como gente.
- Thalion entrega a carta da Anita, vê crianças escondendo chifres e penas e começa a duvidar dos "mocinhos".
- Daqui em diante, o jogador escolhe a ordem: **norte** ou **oeste**.

### Ato 2: O Coração do Esquecimento (Terras do Sono, norte)

- **Passo dos Uivos**: chefe **Vorhal**, o Cavaleiro Uivante (o chefe que hoje está em Arinar). No meio da luta ele confunde Thalion: "Kael?". Derrotado, lembra: "Seu pai não fugiu". E morre antes de explicar.
- **Nevária**, a cidade dos que dormem. As pessoas esquecem Thalion quando ele sai da sala.
- Masmorra: **Mosteiro do Silêncio**, onde o último verso da lenda está gravado na parede.
- Velkar é o Antigo da memória. Ao purificar o coração dele, Thalion **vê a Noite da Lua Azul inteira**: a mãe dando à luz na beira do portão, "Salva ele, Kael", o pai entregando a própria alma. **É a grande revelação.** Segundo terço da lâmina.
- Thalion quebra: "Eles morreram por minha causa". É o Teo de novo.

### Ato 2: O Coração do Caminho (Estrada Partida, oeste)

- **Oásis da Miragem** e o **Mar Seco**, um deserto cheio de barcos parados: aqui havia um lago que "perdeu o caminho" e sumiu. Os Escamados, guias de caravana, estão sem trabalho.
- **O Cartógrafo**, um Escamado, desenha mapas sem fim atrás da alma do filho. Thalion ajuda a achar o Eco do menino, e o pai finalmente se despede.
- Masmorra: **Torre do Caminho**, onde as escadas levam para o lugar errado até você parar de lutar contra elas.
- Com o coração purificado, as estradas voltam ao normal e as caravanas chegam de novo a Arinar. Terceiro terço da lâmina.
- Se o jogador fez o norte antes, Thalion chega aqui perdido por dentro. A região do Caminho é onde ele acha o rumo de novo.

### Ato 3: O Portão (Arinar, a Escada e o Abismo)

- Thalion volta a Arinar com a Juramento inteira. A vila está cercada por Profanados.
- O Roderic tira o elmo e conta a Noite da Lua Azul do ponto de vista dele: a subida da Escada com o bebê no colo.
- Na Cripta dos Guardiões, com a Juramento inteira, o caminho gravado na parede se acende. A Mirtes explica: é a **Escada dos Mil Nomes**, que começa nas ruínas do Salão do Uivo.
- Masmorra final: a Escada desce o Abismo do Véu. Cada degrau tem o nome de um morto. Perto do fim, Thalion acha os nomes **Kael** e **Maren**.
- No fundo, o portão. A alma do pai segura a rachadura há 15 anos: uma figura de luz, cansada, que reconhece o filho e não pode falar.
- **A virada:** Azrhael desce logo atrás, com Lyra. Desde a Noite da Lua Azul, o portão está trancado pela alma de Kael, e só o sangue do Portador com a Juramento inteira abre a tranca. Ele deixou Thalion viver para isso. Os pedaços de Lyra que os corações soltaram estão do outro lado, e agora ele pode ir buscá-los.
- Luta final no Entremundos, em três fases (uma por Antigo: vida, esquecimento, caminho).
- Com a Juramento, Thalion toca Lyra. Por um instante ela fica inteira e fala pela primeira vez: "Pai, me deixa ir".
- **A escolha** (ver abaixo).

### Os dois finais

A escolha só aparece se o jogador purificou cristais suficientes durante o jogo. Quem absorveu demais só tem o final corrompido.

|  | Final bom: Deixar Ir | Final corrompido: Trazer de Volta |
|---|---|---|
| O que Thalion faz | Fecha o portão com a Juramento e deixa a alma do pai partir | Usa o portão aberto para tirar o pai (e a mãe) de lá |
| Azrhael | Canta a Canção da Passagem para Lyra e entra na fresta no lugar de Kael, como nova tranca | Sorri derrotado: "Agora você entende" |
| Os pais | Kael toca o rosto do filho e atravessa. Do outro lado, Maren está esperando. Os dois renascem juntos | Voltam como Lyra voltou: vivos, quebrados, calados |
| Arinar | O nome "Kael, o Portador, que não fugiu" entra na Parede dos Nomes, ao lado de "Maren" | A Mirtes olha para Thalion como olhava para Azrhael |
| Última cena | Thalion, Guardião da Ordem, acorda atrasado de novo. A Dutra grita | Thalion senta ao lado dos pais, que não sabem quem ele é |

## Missões secundárias e segredos

O jogo tem **38 missões secundárias**, todas anotadas no **Caderno do Thalion** (como o caderno do Majora's Mask): cada morador com um problema ganha uma página, e a página ganha um carimbo quando o problema se resolve. Quase todas são sobre alguém que perdeu algo.

### Como uma missão secundária nasce

- **Falar com qualquer pessoa** pode abrir uma: ninguém tem "!" na cabeça antes de você conversar.
- **Achar um lugar estranho** abre outra: um espantalho que se mexe, uma porta trancada, um desenho de passarinho num muro.
- **Algumas só aparecem depois** de um coração purificado, porque o mundo mudou (ex.: as caravanas voltam depois do Caminho).

### Quantas por região

| Região | Quantas | Exemplos |
|---|---|---|
| Arinar | 16 | As da tabela de personagens (Lanterna do Teo, Paciente do Quarto dos Fundos, O Elmo do Roderic...) |
| Mata de Aurelle | 6 | O Avô Árvore (ajudar um velho elfo que virou árvore a morrer em paz); Sementes Roubadas; Os Filhos de Raiz |
| Lumen | 5 | Carta para Lumen; Os Chifres Escondidos (ajudar uma família demi-humana a fugir); A Confissão do Guarda da Purga |
| Terras do Sono | 6 | O Homem que Esqueceu a Filha; Nomes na Neve; O Orc que Dormiu (Grumbak procura o povo dele) |
| Estrada Partida | 5 | A Caravana da Dalva; O Navio que Quer o Mar; A Bússola do Cartógrafo |

### Segredos

- **A Árvore Torta.** Depois do Ato 1, a árvore onde o Teo se feriu, fora de Arinar, tem uma flor de cristal. À noite, o Eco do Teo aparece e se despede: "Valeu por me chamar. Foi divertido". Não tem marcador no mapa.
- **Corvos de Pedra.** 30 estatuetas de corvo escondidas no mundo, como as sementes Korok do Breath of the Wild. A Odília troca por versos da Canção da Passagem, e a canção completa melhora o final bom.
- **Os nove Cristais Grandes.** Três por região. Em cada um, Thalion escolhe **absorver** (fica mais forte na hora) ou **purificar** (ajuda o mundo). A soma decide se o final bom aparece.
- **O Primeiro Eco.** Chefe opcional no Entremundos depois do final: a alma do primeiro Guardião, que forjou a Juramento.

### Os 12 Ecos de Lembrança

Lugares onde Thalion vê uma cena do passado, como as lembranças do Breath of the Wild. Seis contam a vida de Kael, seis a de Azrhael, e um espelha o outro.

| # | Onde | De Kael |  | # | Onde | De Azrhael |
|---|---|---|---|---|---|---|
| 1 | Arinar, arena de treino | A Juramento brilha na mão dele pela primeira vez |  | 7 | Lumen, bairro murado | Ensina a Lyra pequena a cantar para os mortos |
| 2 | Mata de Aurelle | Pede Maren em casamento num hospital de campanha |  | 8 | Lumen, porta dos fundos da catedral | Canta num funeral enquanto Lyra dorme no banco |
| 3 | Estrada Velha | Ele e Roderic carregando refugiados nas costas |  | 9 | Lumen, cais | "Eu não quero esquecer você" |
| 4 | Passo dos Uivos | Salva Vorhal numa avalanche |  | 10 | Lumen, ruínas da Purga | Ouve a alma da filha passar e esquecer o nome dele |
| 5 | Nevária | Maren conta que está grávida |  | 11 | Biblioteca proibida | Acha o nome "Soulgate" num livro escrito na língua dos demônios |
| 6 | Porto do Mar Seco | Escreve uma carta para o filho que ainda não nasceu |  | 12 | Beira do Abismo | Lyra abre os olhos depois da Queda e não diz nada |

A carta do Eco 6 só é lida inteira no final bom, na voz de Kael.

## Perguntas em aberto

Nada disto mudou o jogo ainda. Já decidido por você: o pai se chama **Kael**; a mãe, Maren, morreu na Noite da Lua Azul e reencontra Kael no final bom; demi-humano é meio humano, meio demônio; o vilão é meio humano, meio corvo; a filha dele é meio humana, meio demônio. Ainda falta confirmar:

- **Nome do vilão:** Azrhael. Outras opções: Corvalis, Varnoth.
- **Nome do mundo:** Valtheria. Outras opções: Aldaris, Eryndor, ou manter Aeldor.
- **Onde fica o portão:** no fundo do Abismo do Véu, ao norte; o caminho está gravado na Cripta dos Guardiões, atrás de uma porta secreta no porão da Guilda.
- **Edgar como traidor** do fim do prólogo.
- **Teo**, o amigo que morreu, como a culpa de Thalion e irmão da Nina.
- **Vorhal** sai de Arinar e vira o chefe do Passo dos Uivos.
- **Ordem do Ato 2 livre** (norte ou oeste primeiro) ou fixa (norte antes, para a revelação ficar no meio).
- **Outros moradores**: só o rei e a rainha saíram. Se a ideia era tirar mais gente da vila, falta dizer quem.
- **Abertura do jogo:** o texto narrado ainda fala em Morvanth e em portão sob Arinar. Precisa ser reescrito quando a lore for aprovada.
