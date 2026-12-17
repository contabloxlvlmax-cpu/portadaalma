extends Node
# Soulgate Aventura — ciclo de dia e noite (como no Valdora): sol e lua andam pelo céu, as cores do céu,
# da luz e da névoa mudam, à noite os lampiões e as janelas acendem e as chaminés soltam fumaça.
# Um dia inteiro dura DURACAO segundos de verdade. Tocar no relógio acelera o tempo (para testar).

signal hora_mudou(hora: float)

const DURACAO := 720.0          # 12 minutos por dia
var preparando_festa := false
var hora := 15.5                # começa no meio da tarde
var acelerado := false
var giro_sol := 0.0             # 15/12: a Estrada do Leste vira o sol para nascer no leste (fim da estrada)
var sol: DirectionalLight3D
var env: Environment
var ceu: ShaderMaterial
var vidro: Array = []           # materiais de janela (acendem à noite)
var luzes: Array = []           # OmniLight3D dos lampiões
var brilhos: Array = []         # brilhinho em volta dos lampiões
var fumacas: Array = []
var alcance_luz := 55.0
var _t_distancia := 0.0
var _t_ceu := 0.0
var _pulo := []                  # [hora de saída, quantas horas andar, tempo passado, duração] do botão dia/noite

# (hora, topo do céu, horizonte, cor da luz, força da luz, cor ambiente, força ambiente, névoa, nuvem, sombra da nuvem)
const CHAVES := [
	[0.0, Color(0.03, 0.05, 0.14), Color(0.09, 0.13, 0.27), Color(0.55, 0.65, 1.0), 0.28, Color(0.32, 0.4, 0.7), 0.42, Color(0.08, 0.11, 0.22), Color(0.22, 0.26, 0.4), Color(0.08, 0.1, 0.2)],
	[4.8, Color(0.05, 0.07, 0.18), Color(0.14, 0.16, 0.32), Color(0.55, 0.65, 1.0), 0.25, Color(0.34, 0.4, 0.7), 0.42, Color(0.1, 0.12, 0.25), Color(0.25, 0.27, 0.42), Color(0.1, 0.11, 0.22)],
	[6.0, Color(0.2, 0.3, 0.6), Color(0.98, 0.66, 0.5), Color(1.0, 0.7, 0.5), 0.6, Color(0.6, 0.58, 0.75), 0.5, Color(0.85, 0.65, 0.6), Color(1.0, 0.82, 0.78), Color(0.6, 0.5, 0.62)],
	[8.0, Color(0.28, 0.52, 0.88), Color(0.82, 0.86, 0.92), Color(1.0, 0.92, 0.8), 1.1, Color(0.72, 0.78, 0.93), 0.6, Color(0.72, 0.8, 0.92), Color(1.0, 1.0, 1.0), Color(0.68, 0.76, 0.9)],
	[12.0, Color(0.24, 0.5, 0.9), Color(0.74, 0.87, 0.97), Color(1.0, 0.96, 0.88), 1.25, Color(0.74, 0.8, 0.95), 0.62, Color(0.72, 0.82, 0.95), Color(1.0, 1.0, 1.0), Color(0.68, 0.76, 0.9)],
	[16.0, Color(0.27, 0.5, 0.88), Color(0.85, 0.84, 0.86), Color(1.0, 0.88, 0.7), 1.15, Color(0.75, 0.76, 0.9), 0.6, Color(0.82, 0.8, 0.85), Color(1.0, 0.96, 0.9), Color(0.72, 0.72, 0.85)],
	[17.6, Color(0.3, 0.42, 0.78), Color(1.0, 0.7, 0.45), Color(1.0, 0.7, 0.42), 1.0, Color(0.72, 0.62, 0.72), 0.55, Color(0.95, 0.7, 0.55), Color(1.0, 0.82, 0.62), Color(0.75, 0.52, 0.55)],
	[18.6, Color(0.22, 0.24, 0.52), Color(0.98, 0.48, 0.36), Color(1.0, 0.5, 0.32), 0.55, Color(0.55, 0.45, 0.65), 0.5, Color(0.7, 0.42, 0.42), Color(0.98, 0.6, 0.5), Color(0.45, 0.3, 0.45)],
	[19.6, Color(0.08, 0.1, 0.26), Color(0.28, 0.24, 0.45), Color(0.55, 0.62, 1.0), 0.25, Color(0.38, 0.4, 0.68), 0.45, Color(0.18, 0.18, 0.32), Color(0.35, 0.32, 0.5), Color(0.14, 0.13, 0.25)],
	[24.0, Color(0.03, 0.05, 0.14), Color(0.09, 0.13, 0.27), Color(0.55, 0.65, 1.0), 0.28, Color(0.32, 0.4, 0.7), 0.42, Color(0.08, 0.11, 0.22), Color(0.22, 0.26, 0.4), Color(0.08, 0.1, 0.2)],
]


var _acesa_ant := -1.0
var _fuma_ant: Variant = null


func _process(delta: float) -> void:
	if not _pulo.is_empty():
		# passando rápido até a hora escolhida (o céu, o sol e as luzes mudam no caminho)
		_pulo[2] += delta
		var f := smoothstep(0.0, 1.0, minf(_pulo[2] / _pulo[3], 1.0))
		hora = fmod(_pulo[0] + _pulo[1] * f, 24.0)
		if _pulo[2] >= _pulo[3]:
			_pulo = []
	else:
		hora = fmod(hora + delta * 24.0 / DURACAO * (30.0 if acelerado else 1.0), 24.0)
	if preparando_festa:
		hora = minf(hora, 18.5)
	aplicar()


func e_noite() -> bool:
	return hora >= 18.6 or hora < 5.6


# botão de dia/noite: de dia vai para a noite (21h30), de noite vai para a manhã (9h). Sempre para a frente.
func alternar() -> void:
	var alvo := 9.0 if e_noite() else 21.5
	pular_para(alvo, 3.0)


func pular_para(alvo: float, duracao := 3.0) -> void:
	var dist := fposmod(alvo - hora, 24.0)
	_pulo = [hora, dist, 0.0, duracao]
	acelerado = false


func noite_fator() -> float:
	# 0 de dia, 1 de noite (com transição no amanhecer e no anoitecer)
	if hora >= 5.0 and hora <= 19.0:
		return clampf((5.8 - hora) / 0.8, 0.0, 1.0) + clampf((hora - 18.2) / 0.8, 0.0, 1.0)
	return 1.0


func aplicar() -> void:
	var a: Array = CHAVES[0]
	var b: Array = CHAVES[1]
	for i in CHAVES.size() - 1:
		if hora >= CHAVES[i][0] and hora <= CHAVES[i + 1][0]:
			a = CHAVES[i]
			b = CHAVES[i + 1]
			break
	var t := (hora - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.001)
	t = smoothstep(0.0, 1.0, t)
	var noite := noite_fator()
	# sol de dia, lua de noite (uma luz só: mais leve)
	var ang: float
	if noite < 0.5:
		ang = (hora - 6.0) / 12.0 * PI          # 0 no nascer, PI no pôr do sol
	else:
		ang = fmod(hora + 6.0, 24.0) / 12.0 * PI  # a lua faz o mesmo caminho à noite
	var elev := maxf(sin(ang), 0.0) * 51.0 + 12.0
	var azim := -100.0 + rad_to_deg(ang) * 1.1 + giro_sol
	sol.rotation_degrees = Vector3(-elev, azim, 0.0)
	sol.light_color = (a[3] as Color).lerp(b[3], t)
	sol.light_energy = lerpf(a[4], b[4], t)
	env.ambient_light_color = (a[5] as Color).lerp(b[5], t)
	env.ambient_light_energy = lerpf(a[6], b[6], t)
	# Luz âmbar no fim da tarde e preenchimento frio nas sombras.
	var dia := smoothstep(5.9, 8.0, hora) * (1.0 - smoothstep(16.0, 18.0, hora))
	var ouro := smoothstep(14.0, 16.8, hora) * (1.0 - smoothstep(17.6, 18.8, hora))
	sol.light_energy *= 1.0 + 0.14 * dia + 0.12 * ouro
	sol.light_color = sol.light_color.lerp(Color("ffcb87"), 0.42 * ouro)
	env.ambient_light_color = env.ambient_light_color.lerp(Color("99cbd7"), 0.44 * dia)
	env.ambient_light_energy *= 1.0 - 0.11 * dia
	env.fog_light_color = (a[7] as Color).lerp(b[7], t).lerp(Color("9bd6d8"), 0.53 * dia)
	_t_ceu -= get_process_delta_time()
	if _t_ceu <= 0.0:
		# o céu é redesenhado só de vez em quando (no celular, redesenhar todo quadro pesa)
		_t_ceu = 0.4
		ceu.set_shader_parameter("topo", (a[1] as Color).lerp(b[1], t).lerp(Color("358cbf"), 0.58 * dia))
		ceu.set_shader_parameter("horizonte", (a[2] as Color).lerp(b[2], t).lerp(Color("c7efde"), 0.56 * dia))
		ceu.set_shader_parameter("cor_nuvem", (a[8] as Color).lerp(b[8], t))
		ceu.set_shader_parameter("sombra_nuvem", (a[9] as Color).lerp(b[9], t))
		ceu.set_shader_parameter("chao", ((a[2] as Color).lerp(b[2], t)).darkened(0.35))
		ceu.set_shader_parameter("noite", noite)
		ceu.set_shader_parameter("cor_sol", sol.light_color)
		ceu.set_shader_parameter("dir_lua", sol.global_transform.basis.z)
	# lampiões, janelas e fumaça
	# só mexe nas luzes/janelas/fumaça quando muda de verdade (antes era todo quadro: 31 luzes + materiais)
	var acesa := clampf((noite - 0.15) / 0.5, 0.0, 1.0)
	if absf(acesa - _acesa_ant) > 0.004 or (acesa != _acesa_ant and (acesa == 0.0 or acesa == 1.0)):
		_acesa_ant = acesa
		for l in luzes:
			l.light_energy = acesa * 1.6
		_t_distancia = 0.0
		for g in brilhos:
			g.visible = acesa > 0.01
			g.transparency = 1.0 - acesa
		for m in vidro:
			m.emission_energy_multiplier = acesa * 1.4
	var fuma := hora > 5.5 and hora < 9.5 or hora > 16.5 or hora < 1.0
	if fuma != _fuma_ant:
		_fuma_ant = fuma
		_t_distancia = 0.0
	_t_distancia -= get_process_delta_time()
	if _t_distancia <= 0.0:
		_t_distancia = 0.2
		_filtrar_efeitos(acesa > 0.01, fuma)
	hora_mudou.emit(hora)


func _filtrar_efeitos(acesos: bool, fuma: bool) -> void:
	if luzes.is_empty() and fumacas.is_empty():
		return
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	# O brilho continua visível ao longe. Desliga a luz real após o fim da transição.
	var limite := (alcance_luz + 2.0) * (alcance_luz + 2.0)
	for l in luzes:
		var perto: bool = acesos and (not cam or cam.global_position.distance_squared_to(l.global_position) < limite)
		if l.visible != perto:
			l.visible = perto
	for f in fumacas:
		# Não reativa chaminés escondidas pelas ruínas. Deixa a fumaça existente se dissipar.
		var emitir: bool = fuma and f.visible and (not cam or cam.global_position.distance_squared_to(f.global_position) < 38.0 * 38.0)
		if f.emitting != emitir:
			f.emitting = emitir


func texto_hora() -> String:
	var h := int(hora)
	var m := int((hora - h) * 60.0)
	return "%02d:%02d" % [h, m]


# Cinemáticas e fotos podem congelar o relógio antes do próximo recálculo do céu.
func atualizar_agora() -> void:
	_t_distancia = 0.0
	_t_ceu = 0.0
	aplicar()
