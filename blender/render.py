import bpy, math, sys
from mathutils import Vector
bpy.ops.wm.open_mainfile(filepath="/home/claude/blend/IslandModels.blend")
sc = bpy.context.scene
targets = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["MushroomTree", "SnowPine", "SnowRock1", "Volcano", "PalmTree", "Rock1"]
engines = [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties['engine'].enum_items]
print("engines", engines)
sc.render.engine = 'CYCLES' if 'CYCLES' in engines else engines[0]
if sc.render.engine == 'CYCLES':
    sc.cycles.samples = 24; sc.cycles.device = 'CPU'; sc.cycles.use_denoising = False
sc.render.resolution_x, sc.render.resolution_y = 520, 520
world = bpy.data.worlds.new("w"); sc.world = world; world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.72, 0.95, 1); world.node_tree.nodes["Background"].inputs[1].default_value = 0.9
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", 'SUN')); sc.collection.objects.link(sun)
sun.data.energy = 3.5; sun.rotation_euler = (math.radians(50), 0, math.radians(35))
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
for name in targets:
    root = bpy.data.objects[name]
    pts = [o.matrix_world @ Vector(c) for o in root.children for c in o.bound_box]
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    c = (lo + hi) / 2; size = (hi - lo).length
    for o in sc.objects:
        if o.type == 'MESH': o.hide_render = o.parent is not root
    d = Vector((1.0, -1.3, 0.55)).normalized()
    cam.location = c + d * size * 1.25
    cam.rotation_euler = (c - cam.location).to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = f"/home/claude/blend/prev_{name}.png"
    bpy.ops.render.render(write_still=True)
    print("rendered", name)
