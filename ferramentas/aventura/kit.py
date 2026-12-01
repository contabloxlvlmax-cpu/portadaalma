# Soulgate Aventura — biblioteca para montar construções com o kit "Medieval Village MegaKit"
# e o "Stylized Nature MegaKit" (Quaternius, CC0) dentro do Blender (bpy).
#
# Os kits NÃO ficam no git (são grandes). Baixe e descompacte com:
#   ferramentas/aventura/baixar_kits.sh   (coloca em ~/dl/x_*)
#
# Coordenadas: tudo aqui recebe posições no padrão do GODOT (x para a direita, y para cima,
# z para "baixo" no mapa). A função gb() converte para o Blender (x, -z, y).

import bpy, bmesh, os, math
from mathutils import Vector, Matrix

KITS = os.environ.get("SOULGATE_KITS", "/home/claude/dl")
VILA = os.path.join(KITS, "x_medieval_village_megakitstandard", "glTF")
NATUREZA = os.path.join(KITS, "x_stylized_nature_megakitstandard", "glTF")
PROPS = os.path.join(KITS, "x_fantasy_props_megakitstandard", "Exports", "glTF")

_cache = {}
_bib = None


def limpar():
    global _cache, _bib
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _cache = {}
    _bib = None


def _biblioteca():
    global _bib
    if _bib is None:
        _bib = bpy.data.collections.new("_biblioteca")
        bpy.context.scene.collection.children.link(_bib)
        _bib.hide_render = True
        _bib.hide_viewport = True
    return _bib


def _achar(nome):
    for pasta in (VILA, NATUREZA, PROPS):
        for ext in (".gltf", ".glb"):
            p = os.path.join(pasta, nome + ext)
            if os.path.exists(p):
                return p
    raise FileNotFoundError(nome)


def peca(nome):
    """Carrega uma peça do kit uma vez e devolve a malha (mesh data) já com as transformações aplicadas."""
    if nome in _cache:
        return _cache[nome]
    antes = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=_achar(nome))
    novos = [o for o in bpy.data.objects if o not in antes]
    malhas = [o for o in novos if o.type == 'MESH']
    for o in novos:
        for c in list(o.users_collection):
            c.objects.unlink(o)
        _biblioteca().objects.link(o)
    # junta tudo numa malha só, com as transformações aplicadas
    bpy.ops.object.select_all(action='DESELECT')
    for o in malhas:
        o.select_set(True)
        o.hide_set(False)
    ctx = bpy.context
    base = malhas[0]
    with ctx.temp_override(active_object=base, selected_objects=malhas, selected_editable_objects=malhas, object=base):
        if len(malhas) > 1:
            bpy.ops.object.join()
    base = [o for o in bpy.data.objects if o in novos and o.type == 'MESH' and o.name in bpy.data.objects][0]
    mw = base.matrix_world.copy()
    base.parent = None
    base.data.transform(mw)
    base.matrix_world = Matrix.Identity(4)
    for o in novos:
        try:
            vivo = o.name in bpy.data.objects
        except ReferenceError:      # já apagado pelo join
            continue
        if vivo and o != base:
            bpy.data.objects.remove(o)
    base.name = "_" + nome
    _dedup_materiais(base.data)
    _reduzir(base, nome)
    _cache[nome] = base.data
    return base.data


def _base(n):
    import re
    return re.sub(r"\.\d{3}$", "", n)


def _dedup_materiais(me):
    """Cada importação cria 'MI_Plaster.001', '.002'...: troca pelo material original para todas as
    construções dividirem os mesmos materiais (menos chamadas de desenho no celular)."""
    for i, m in enumerate(me.materials):
        if m is None:
            continue
        b = _base(m.name)
        if b != m.name and b in bpy.data.materials:
            me.materials[i] = bpy.data.materials[b]
        elif b != m.name:
            m.name = b
    for m in list(bpy.data.materials):
        if m.users == 0:
            bpy.data.materials.remove(m)
    for im in list(bpy.data.images):
        b = _base(im.name)
        if b != im.name and b in bpy.data.images:
            im.user_remap(bpy.data.images[b])
            bpy.data.images.remove(im)


# peças muito detalhadas para o celular: fica só esta fração dos triângulos
REDUCAO = [("Roof_RoundTiles", 0.33), ("Roof_Tower", 0.3), ("Roof_Dormer", 0.4), ("Lantern_Wall", 0.1),
           ("Stall_", 0.45), ("Barrel_Apples", 0.25), ("FarmCrate", 0.15), ("Crate_Wooden", 0.25),
           ("Barrel", 0.45), ("Bench", 0.6), ("Prop_Wagon", 0.45), ("Window_Thin_Round", 0.3),
           ("Window_Wide_Round", 0.35), ("WindowShutters", 0.5), ("Wall_Plaster_WoodGrid", 0.6), ("Door_", 0.45), ("Balcony", 0.45), ("Prop_Chimney", 0.45),
           ("Corner_Exterior_Brick", 0.1), ("Prop_MetalFence", 0.2), ("Torch_Metal", 0.2)]


def _planar(obj):
    """Junta faces planas vizinhas (sem mudar a aparência)."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
    bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(0.5), verts=bm.verts, edges=bm.edges,
                             delimit={'MATERIAL', 'SEAM', 'UV'})
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bm.to_mesh(obj.data)
    bm.free()


def _reduzir(obj, nome):
    _planar(obj)
    for prefixo, frac in REDUCAO:
        if nome.startswith(prefixo):
            m = obj.modifiers.new("dec", 'DECIMATE')
            m.ratio = frac
            m.use_collapse_triangulate = True
            temp = bpy.data.objects.new("_tmp", obj.data)
            temp.modifiers.new("dec", 'DECIMATE').ratio = frac
            bpy.context.scene.collection.objects.link(temp)
            dg = bpy.context.evaluated_depsgraph_get()
            dg.update()
            ev = temp.evaluated_get(dg)
            novo = bpy.data.meshes.new_from_object(ev)
            bpy.data.objects.remove(temp)
            obj.modifiers.remove(m)
            velho = obj.data
            obj.data = novo
            novo.name = velho.name
            return


def gb(x, y, z):
    """Godot (x, y, z) -> Blender (x, -z, y)"""
    return Vector((x, -z, y))


def por(nome, x, y, z, giro=0.0, escala=(1, 1, 1), colecao=None):
    """Põe uma peça na posição do Godot (x, y, z), girada 'giro' graus em volta do eixo vertical.
    giro = 0: a peça fica como no kit; o Godot gira no sentido anti-horário visto de cima."""
    me = peca(nome)
    o = bpy.data.objects.new(nome, me)
    o.location = gb(x, y, z)
    o.rotation_euler = (0, 0, math.radians(giro))
    o.scale = escala
    (colecao or bpy.context.scene.collection).objects.link(o)
    return o


def juntar(objs, nome):
    """Junta objetos numa malha só (por construção), aplicando transformações."""
    objs = [o for o in objs if o.type == 'MESH']
    for o in objs:
        o.data = o.data.copy()
    bpy.ops.object.select_all(action='DESELECT')
    base = objs[0]
    with bpy.context.temp_override(active_object=base, selected_objects=objs, selected_editable_objects=objs, object=base):
        if len(objs) > 1:
            bpy.ops.object.join()
    base.name = nome
    base.data.name = nome
    base.data.transform(base.matrix_world)
    base.matrix_world = Matrix.Identity(4)
    # junta vértices repetidos das peças encostadas (menos vértices no celular)
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(base.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
    bm.to_mesh(base.data)
    bm.free()
    return base


def materiais_leves():
    """Tira o mapa de rugosidade (pesa e quase não aparece) e deixa rugosidade fixa alta."""
    for m in bpy.data.materials:
        if not m.use_nodes:
            continue
        nt = m.node_tree
        for n in nt.nodes:
            if n.type == 'BSDF_PRINCIPLED':
                for nome in ("Roughness", "Metallic"):
                    s = n.inputs.get(nome)
                    if s and s.is_linked:
                        for l in list(s.links):
                            nt.links.remove(l)
                n.inputs["Roughness"].default_value = 0.9
                n.inputs["Metallic"].default_value = 0.0


def vidro_opaco():
    """O vidro do kit é transparente; nas casas ocas isso mostra o vazio de dentro.
    Fica opaco e escuro-azulado (de noite o jogo acende)."""
    m = bpy.data.materials.get("MI_WindowGlass")
    if m and m.use_nodes:
        for n in m.node_tree.nodes:
            if n.type == 'BSDF_PRINCIPLED':
                n.inputs["Base Color"].default_value = (0.16, 0.2, 0.27, 1.0)
                n.inputs["Alpha"].default_value = 1.0
                n.inputs["Roughness"].default_value = 0.25
        m.blend_method = 'OPAQUE' if hasattr(m, "blend_method") else None
        try:
            m.surface_render_method = 'DITHERED'
        except Exception:
            pass


def exportar(caminho, objs):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.hide_set(False)
        o.select_set(True)
    os.makedirs(os.path.dirname(caminho), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=caminho, export_format='GLB', use_selection=True,
                              export_apply=True, export_yup=True, export_animations=False,
                              export_image_format='AUTO', export_materials='EXPORT')
