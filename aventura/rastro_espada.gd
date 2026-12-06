extends MeshInstance3D
# Soulgate Aventura — RASTRO DA ESPADA: uma faixa de luz que segue a lâmina durante o golpe.
# Guarda as últimas posições da base e da ponta da lâmina e desenha uma fita que vai sumindo.
# Uso (heroi.gd): rastro.base / rastro.ponta = Node3D presos no osso da mão; rastro.ligar(largura, cor) / desligar().
# Barato: uma malha só, ~30 vértices refeitos por quadro, só enquanto liga (e uns instantes depois, sumindo).

const PONTOS := 12
var base: Node3D
var ponta: Node3D
var ligado := false
var largura := 1.0
var cor := Color(1.0, 0.9, 0.7)
var forca := 0.75                  # brilho máximo (Dark Souls: fraco, quase só um borrão)
var _amostras: Array = []          # [base, ponta, idade]
var _im: ImmediateMesh
var _mat: StandardMaterial3D


func _ready() -> void:
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_im = ImmediateMesh.new()
	mesh = _im
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.vertex_color_use_as_albedo = true
	_mat.no_depth_test = false
	material_override = _mat
	extra_cull_margin = 4.0


func ligar(larg := 1.0, c := Color(1.0, 0.9, 0.7), brilho := 0.75) -> void:
	ligado = true
	forca = brilho
	largura = larg
	cor = c
	_amostras.clear()


func desligar() -> void:
	ligado = false


func _process(delta: float) -> void:
	global_transform = Transform3D.IDENTITY
	if base == null or ponta == null or not is_instance_valid(base):
		return
	for a in _amostras:
		a[2] += delta
	if ligado:
		var b := base.global_position
		var p := ponta.global_position
		# a fita fica mais larga para o lado da ponta (largura > 1 = golpe forte)
		p = b + (p - b) * largura
		_amostras.push_front([b, p, 0.0])
	while _amostras.size() > PONTOS or (_amostras.size() > 0 and _amostras.back()[2] > 0.14):
		_amostras.pop_back()
	_im.clear_surfaces()
	if _amostras.size() < 2:
		visible = false
		return
	visible = true
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _mat)
	var n := _amostras.size()
	for i in n:
		var a: Array = _amostras[i]
		var f := 1.0 - float(i) / float(n - 1)
		f *= clampf(1.0 - a[2] / 0.14, 0.0, 1.0)
		_im.surface_set_color(Color(cor.r, cor.g, cor.b, 0.0))
		_im.surface_add_vertex(a[0])
		_im.surface_set_color(Color(cor.r * 1.4, cor.g * 1.4, cor.b * 1.4, forca * f))
		_im.surface_add_vertex(a[1])
	_im.surface_end()
