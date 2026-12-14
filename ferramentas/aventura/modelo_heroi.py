# Exporta o modelo do Tripo (FBX, esqueleto Mixamo "mixamorig:*") com o PRÓPRIO esqueleto para o jogo:
# armadura "Heroi", ossos sem o prefixo, escala com a bacia na altura do herói antigo (0.963 m), pés no chão.
# Também separa a espada do guardiao.glb num arquivo próprio (malha parada, no lugar da mão antiga).
# blender -b --factory-startup -P modelo_heroi.py -- modelo.fbx guardiao.glb SAIDA_MODELO.glb SAIDA_ESPADA.glb
import bpy, sys
a = sys.argv[sys.argv.index("--") + 1:]
FBX, GUARDIAO, SAIDA, ESPADA = a
ALTURA_BACIA = 0.963
bpy.ops.wm.read_factory_settings(use_empty=True)
# --- espada
bpy.ops.import_scene.gltf(filepath=GUARDIAO)
esp = bpy.data.objects["espada"]
dg = bpy.context.evaluated_depsgraph_get()
me = bpy.data.meshes.new_from_object(esp.evaluated_get(dg), depsgraph=dg)
me.transform(esp.matrix_world)
nova = bpy.data.objects.new("espada", me)
for o in [o for o in bpy.data.objects if o != nova]:
    bpy.data.objects.remove(o, do_unlink=True)
bpy.context.scene.collection.objects.link(nova)
nova.data.name = "espada"
bpy.ops.export_scene.gltf(filepath=ESPADA, export_format="GLB", export_yup=True, export_animations=False)
print("ESPADA", tuple(round(x, 3) for x in nova.dimensions))
bpy.ops.wm.read_factory_settings(use_empty=True)
# --- modelo
bpy.ops.import_scene.fbx(filepath=FBX)
arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
malha = next(o for o in bpy.data.objects if o.type == "MESH")
for o in list(bpy.data.objects):
    if o not in (arm, malha):
        bpy.data.objects.remove(o, do_unlink=True)
for b in arm.data.bones:
    b.name = b.name.replace("mixamorig:", "")
arm.animation_data_clear()
bpy.context.view_layer.update()
hips = (arm.matrix_world @ arm.data.bones["Hips"].head_local)
pe = min((malha.matrix_world @ v.co).z for v in malha.data.vertices)
s = ALTURA_BACIA / (hips.z - pe)
arm.scale = arm.scale * s
bpy.context.view_layer.update()
arm.location.z -= pe * s
bpy.context.view_layer.update()
with bpy.context.temp_override(active_object=arm, object=arm, selected_objects=[arm, malha], selected_editable_objects=[arm, malha]):
    r = bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
print("APPLY", r)
arm.name = "Heroi"
arm.data.name = "Heroi"
malha.name = "heroi_malha"
bpy.context.view_layer.update()
print("ESCALA", round(s, 3), "DIM", tuple(round(x, 3) for x in malha.dimensions),
      "HIPS", tuple(round(x, 3) for x in (arm.matrix_world @ arm.data.bones["Hips"].head_local)),
      "OSSOS", len(arm.data.bones), "MW", [round(x, 3) for x in arm.matrix_world.to_scale()])
bpy.ops.export_scene.gltf(filepath=SAIDA, export_format="GLB", export_yup=True, export_animations=False)
print("OK", SAIDA)
