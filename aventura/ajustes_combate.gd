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
			{"anim": "av_golpe_a", "fases": [[0.33, 0.55], [0.56, 1.3], [1.0, 1.15]],
				"impacto": 0.52, "passo": 0.55, "encadeia": 0.74, "fim": 1.0},
			{"anim": "av_golpe_b", "fases": [[0.30, 0.55], [0.52, 1.3], [1.0, 1.15]],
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
const VIGOR_MAX := 100.0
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

# ---------------------------------------------------------------- reação do inimigo
const FLASH_DUR := 0.12              # inimigo pisca em branco ao apanhar
const FLASH_FORCA := 0.45
const ESMAGAR := 0.05                # "amassa" o inimigo no impacto (0 = não)

# ---------------------------------------------------------------- efeitos (partículas)
const FAISCAS_ACERTO := 8
const FAISCAS_FINAL := 30
const SANGUE_ACERTO := 12
const CLARAO_FINAL := 1.5            # tamanho do clarão no golpe final (m)
