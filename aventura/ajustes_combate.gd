extends RefCounted
# Soulgate Aventura — PAINEL DE AJUSTES DO COMBATE (game feel). Tudo o que dá "peso" à luta fica aqui:
# mude um número, salve e rode de novo. Usado por heroi.gd, inimigo.gd, chefe.gd, camera.gd e efeitos.gd.
#   const AJ := preload("res://aventura/ajustes_combate.gd")   ->   AJ.HITSTOP_COMBO[2]
# Tempos em segundos (de tempo real). Tremor: 0 = nada, 1 = muito forte. Vibração em milissegundos.

# ---------------------------------------------------------------- ARMAS (cada arma golpeia do seu jeito)
# Como no Dark Souls: lança, espada, machado... cada uma tem animação e tempos próprios.
# Cada golpe é dividido em FASES pela posição da animação (0 = começo, 1 = fim): [até onde, velocidade].
#   preparo (lento, dá para ver a arma indo para trás) -> corte (rápido) -> recuperação.
#   No golpe pesado há uma fase "segura no alto" bem lenta antes de descer (o aviso de pancada).
# impacto = onde a lâmina acerta (medido na animação: pico de velocidade da mão).
# passo   = metros que o herói anda para a frente junto com o corte (a arma "leva" o corpo).
# encadeia = a partir daqui o próximo golpe do combo já sai; fim = o golpe acaba (corta o resto parado).
# Para criar outra arma: copie o bloco "espada", troque as animações e ajuste os números.
const ARMA_PADRAO := "espada"
const ARMAS := {
	"espada": {
		"nome": "Espada e escudo",
		"golpes": [
			{"anim": "av_golpe_a", "fases": [[0.33, 0.82], [0.56, 1.62], [1.0, 1.15]],
				"impacto": 0.52, "passo": 0.55, "encadeia": 0.74, "fim": 1.0},
			{"anim": "av_golpe_b", "fases": [[0.30, 0.87], [0.52, 1.65], [1.0, 1.15]],
				"impacto": 0.48, "passo": 0.6, "encadeia": 0.72, "fim": 1.0},
			{"anim": "av_golpe_c", "fases": [[0.26, 1.45], [0.31, 0.8], [0.37, 1.4], [0.72, 2.0]],
				"impacto": 0.345, "passo": 0.9, "encadeia": 0.66, "fim": 0.72},
		],
	},
	# "lanca": {"nome": "Lança", "golpes": [ {"anim": "av_lanca_a", ...}, ... ]},   <- quando tiver animação
}

# ---------------------------------------------------------------- golpes do herói ("modo Souls")
# Dark Souls quase não congela nem treme em golpe comum: o peso vem do preparo e do passo.
# Efeito forte só no golpe final do combo (o 3º), no contra-ataque e no aparo.
const DANO_COMBO := [1.0, 1.15, 1.6]          # multiplicador de dano de cada golpe do combo (o 3º fecha o combo)
const HITSTOP_COMBO := [0.0, 0.0, 0.07]       # congela o jogo no impacto: só no golpe pesado
const TREMOR_COMBO := [0.0, 0.0, 0.32]        # tremor da câmera em cada golpe que acerta
const SOCO_ZOOM_COMBO := [0.0, 0.0, 0.4]      # "soco" de zoom da câmera; 1 = forte
const EMPURRAO_COMBO := [0.9, 1.1, 3.5]       # quanto o inimigo é jogado para trás
const RASTRO_LARGURA := [1.0, 1.0, 1.2]       # largura do rastro da espada
const RASTRO_FORCA := [0.2, 0.2, 0.55]        # brilho do rastro (Dark Souls: quase só um borrão na lâmina)
const VIBRA_GOLPE_FINAL := 30
const ROLAR_DEPOIS_DO_IMPACTO := 0.06         # golpe não se cancela: só dá para rolar/aparar depois que acerta
const EMPURRAO_MORTE := 6.5                   # golpe que mata arremessa o corpo (~2 m) e ele cai solto
const ESTOCADA_DANO := 3.5                    # contra-ataque depois do aparo (x dano base)
const ESTOCADA_HITSTOP := 0.14
const ESTOCADA_TREMOR := 0.85
const ESTOCADA_VIBRA := 70

# ---------------------------------------------------------------- vigor (stamina)
const VIGOR_MAX := 95.0            # fôlego sem ficha (pista); com ficha vem do atributo Fôlego (Fôlego 12 = 95)
const DEFESA_BASE := 100.0         # dano recebido x 100/(100+defesa). Guerreiro novo: defesa ~57 -> recebe 64%
const BLOQUEIO_FOLEGO := 1.6       # escudo: fôlego gasto por cada 1% da vida que o golpe tiraria
const BLOQUEIO_FOLEGO_PESADO := 2.8
const CUSTO_GOLPE := 14.0
const CUSTO_ROLAR := 18.0
const CUSTO_APARAR := 8.0

# ---------------------------------------------------------------- comandos
const BUFFER := 0.28                 # toque guardado: apertou um pouco antes da hora, sai assim que der
const COMBO_ENCADEAR_A_PARTIR := 0.2 # apertar golpe depois dessa fração do golpe atual já engata o próximo
const COMBO_ESQUECE := 0.9           # segundos sem golpear: o combo volta para o 1º golpe

# ---------------------------------------------------------------- o herói apanhando / defendendo
const HITSTOP_APANHOU := 0.06
const HITSTOP_APANHOU_FORTE := 0.1   # golpe que derruba
const TREMOR_APANHOU := 0.5
const VIBRA_APANHOU := 55
const HITSTOP_BLOQUEIO := 0.03
const TREMOR_BLOQUEIO := 0.18
const HITSTOP_GUARDA_QUEBRADA := 0.09
const TREMOR_GUARDA_QUEBRADA := 0.6
const VIBRA_GUARDA_QUEBRADA := 80
const HITSTOP_APARO := 0.07          # antes da câmera lenta do aparo
const TREMOR_APARO := 0.35
const VIBRA_APARO := 40
const APARO_LENTO := 0.25            # câmera lenta do aparo: velocidade do jogo (0.25 = 4x mais lento)...
const APARO_LENTO_SEG := 0.32        # ...por quanto tempo (segundos reais)
const APARO_CLARAO_TELA := 0.35      # a tela pisca em branco no aparo (0 = não)
const BLOQUEIO_CLARAO := 0.7         # clarão azul-esverdeado no escudo ao bloquear (Dark Souls); 0 = não

# ---------------------------------------------------------------- DEFESA: rolamento e esquiva perfeita (etapa 2)
const ROLAR_INVENCIVEL := [0.03, 0.4]  # segundos do rolamento em que nada acerta o herói
const ESQUIVA_PERFEITA_ATE := 0.18     # o golpe chegou até aqui do rolamento = esquiva perfeita (no último instante)
const ESQUIVA_PERFEITA_LENTO := 0.3    # câmera lenta curta (velocidade do jogo)...
const ESQUIVA_PERFEITA_SEG := 0.4      # ...por quanto tempo (segundos reais)
const ESQUIVA_PERFEITA_CLARAO := 0.2   # tela pisca azul-clara (0 = não)
const ESQUIVA_PERFEITA_VIGOR := 35.0   # RECOMPENSA 1: devolve fôlego
const ESQUIVA_PERFEITA_BONUS := 1.5    # RECOMPENSA 2: o próximo golpe tem dano x1.5 e impacto forte...
const ESQUIVA_PERFEITA_BONUS_SEG := 1.6 # ...se sair em até tantos segundos
const ESQUIVA_PERFEITA_RECARGA := 0.8  # segundos até poder fazer outra
const POEIRA_ROLAR := 10               # poeira ao começar e ao terminar o rolamento

# ---------------------------------------------------------------- TELA (detalhes estilo Dark Souls)
const NUMERO_SOMA_SEG := 2.0         # o número de dano SOMA os golpes; some depois de tantos segundos sem acertar
const BARRA_ATRASO_SEG := 0.5        # o pedaço perdido da barra (vida/vigor/inimigo) fica amarelo esse tempo...
const BARRA_ATRASO_VEL := 1.1        # ...e depois desce nessa velocidade (barra inteira por segundo)
const CONTADOR_SEG := 0.7            # o ouro "sobe contando" nesse tempo

# ---------------------------------------------------------------- reação do inimigo
const FLASH_DUR := 0.12              # inimigo pisca em branco ao apanhar
const FLASH_FORCA := 0.45
const ESMAGAR := 0.05                # "amassa" o inimigo no impacto (0 = não)

# ---------------------------------------------------------------- efeitos (partículas)
const FAISCAS_ACERTO := 8
const FAISCAS_FINAL := 30
const SANGUE_ACERTO := 12
const CLARAO_FINAL := 1.5            # tamanho do clarão no golpe final (m)

# ---------------------------------------------------------------- MOVIMENTO E CÂMERA (etapa 4)
const ACEL_ARRANQUE := 24.0          # m/s² ao começar a andar (antes era 30 para tudo)
const FREIO := 36.0                  # m/s² ao soltar o joystick (para rápido, mas não seco)
const INCLINA_CURVA := 0.012         # quanto o corpo inclina para dentro da curva
const INCLINA_MAX := 0.16            # no máximo ~9 graus
const INCLINA_ACEL := 0.012          # inclina para a frente ao acelerar
const FOV_CORRIDA := 5.0             # graus a mais de visão correndo
const CAMERA_ADIANTE := 0.35         # a câmera olha um pouco para onde o herói corre (metros)

# ---------------------------------------------------------------- TELA (etapa 7)
const VIDA_BAIXA := 0.3              # abaixo disso: borda vermelha pulsando + coração
