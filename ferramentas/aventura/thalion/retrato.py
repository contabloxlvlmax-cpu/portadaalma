import bpy, math, sys
bpy.ops.wm.open_mainfile(filepath=sys.argv[sys.argv.index("--") + 1])
sc = bpy.context.scene
arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
if arm.animation_data: arm.animation_data.action = None
for o in bpy.data.objects:
    if o.type == "MESH" and (o.name.startswith("Icosphere") or o.name.startswith("espada")): o.hide_render = True
sc.render.engine = "CYCLES"; sc.cycles.samples = 48; sc.cycles.use_denoising = True
sc.render.resolution_x = 256; sc.render.resolution_y = 256
w = bpy.data.worlds.new("w"); sc.world = w
bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND"); bg.inputs[0].default_value = (0.04, 0.09, 0.32, 1); bg.inputs[1].default_value = 0.12
for nome, rot, en, cor in (("key", (math.radians(55), 0, math.radians(-40)), 3.2, (1, 0.93, 0.85)), ("fill", (math.radians(80), 0, math.radians(10)), 1.4, (1, 0.9, 0.82)), ("rim", (math.radians(70), 0, math.radians(160)), 1.6, (0.6, 0.75, 1.0))):
    l = bpy.data.lights.new(nome, "SUN"); l.energy = en; l.color = cor
    ob = bpy.data.objects.new(nome, l); ob.rotation_euler = rot; sc.collection.objects.link(ob)
cam = bpy.data.cameras.new("c"); cam.lens = 85
co = bpy.data.objects.new("c", cam); sc.collection.objects.link(co); sc.camera = co
a = math.radians(-22)
co.location = (math.sin(a) * -1.3, -1.3 * math.cos(a), 1.66)
co.rotation_euler = (math.radians(91), 0, -a * -1 if False else a * -1)
import mathutils
d = mathutils.Vector((0, -0.01, 1.645)) - co.location
co.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
sc.render.filepath = "/tmp/retrato.png"
bpy.ops.render.render(write_still=True)
