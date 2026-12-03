extends RefCounted
# Soulgate Aventura — PAINEL DE AJUSTES DO COMBATE (game feel). Tudo o que dá "peso" à luta fica aqui:
# mude um número, salve e rode de novo. Usado por heroi.gd, inimigo.gd, chefe.gd, camera.gd e efeitos.gd.
#   const AJ := preload("res://aventura/ajustes_combate.gd")   ->   AJ.HITSTOP_COMBO[2]
# Tempos em segundos (de tempo real). Tremor: 0 = nada, 1 = muito forte. Vibração em milissegundos.

# ---------------------------------------------------------------- golpes do herói (combo de 3)
const DANO_COMBO := [1.0, 1.15, 1.6]          # multiplicador de dano de cada golpe do combo (o 3º fecha o combo)
const HITSTOP_COMBO := [0.045, 0.055, 0.115]  # congela o jogo no impacto (Hollow Knight): mais forte no último
const TREMOR_COMBO := [0.16, 0.2, 0.55]       # tremor da câmera em cada golpe que acerta
const SOCO_ZOOM_COMBO := [0.0, 0.0, 0.7]      # "soco" de zoom da câmera (God of War); 1 = forte
const EMPURRAO_COMBO := [1.8, 2.2, 6.0]       # quanto o inimigo é jogado para trás
const RASTRO_LARGURA := [1.0, 1.0, 1.45]      # largura do rastro da espada
const VIBRA_GOLPE_FINAL := 35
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
const FLASH_FORCA := 0.85
const ESMAGAR := 0.12                # "amassa" o inimigo no impacto (0 = não)

# ---------------------------------------------------------------- efeitos (partículas)
const FAISCAS_ACERTO := 14
const FAISCAS_FINAL := 30
const SANGUE_ACERTO := 10
const CLARAO_FINAL := 1.5            # tamanho do clarão no golpe final (m)
