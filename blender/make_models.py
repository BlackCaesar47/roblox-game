# Builds Nihal's island models in Blender and exports one FBX (IslandModels.fbx).
# Each model is an Empty (becomes a Model in Roblox) with named mesh children (become MeshParts):
#   MushroomTree: Stem, Ring, Gills, Cap, Spots
#   SnowPine:     Trunk, Leaves, Snow
#   Rock1-3:      Rock          SnowRock1-3: Rock, Snow
#   Volcano:      Rock, Lava, LavaPool
#   PalmTree:     Trunk, Leaves, Coconuts
import bpy, bmesh, math, random, sys
from mathutils import Vector, Matrix, noise

random.seed(7)
OUT = sys.argv[-1] if sys.argv[-1].endswith(".fbx") else "/home/claude/blend/IslandModels.fbx"

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

MATS = {}
def mat(name, rgb):
    if name in MATS: return MATS[name]
    m = bpy.data.materials.new(name)
    m.diffuse_color = (*rgb, 1)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    if bsdf: bsdf.inputs["Base Color"].default_value = (*rgb, 1); bsdf.inputs["Roughness"].default_value = 0.8
    MATS[name] = m
    return m

def srgb(r, g, b):  # 0-255 sRGB -> linear
    f = lambda c: (c / 255) ** 2.2
    return (f(r), f(g), f(b))

def new_obj(name, bm, parent, material, smooth=True):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me); bm.free()
    for p in me.polygons: p.use_smooth = smooth
    ob = bpy.data.objects.new(name, me)
    scene.collection.objects.link(ob)
    ob.parent = parent
    me.materials.append(material)
    return ob

def empty(name, x):
    e = bpy.data.objects.new(name, None)
    scene.collection.objects.link(e)
    e.location = (x, 0, 0)
    return e

def lathe(profile, segs, wobble=0.0, seed=0.0):
    """profile = [(radius, z), ...] bottom->top; returns bmesh of a revolved surface (closed top/bottom if radius 0)."""
    bm = bmesh.new()
    rings = []
    for (r, z) in profile:
        ring = []
        for k in range(segs):
            a = k / segs * 2 * math.pi
            rr = r * (1 + wobble * noise.noise(Vector((math.cos(a) * 2 + seed, math.sin(a) * 2, z * 0.7))))
            ring.append(bm.verts.new((math.cos(a) * rr, math.sin(a) * rr, z)))
        rings.append(ring)
    for i in range(len(rings) - 1):
        for k in range(segs):
            k2 = (k + 1) % segs
            bm.faces.new((rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k]))
    if profile[0][0] > 0: bm.faces.new(list(reversed(rings[0])))
    if profile[-1][0] > 0: bm.faces.new(rings[-1])
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm

def ico(radius, subdiv):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=radius)
    return bm

def uvsphere(radius, u=16, v=10):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=u, v_segments=v, radius=radius)
    return bm

def transform(bm, m): bmesh.ops.transform(bm, matrix=m, verts=bm.verts)

def join_bms(parts):
    out = bmesh.new()
    for bm in parts:
        me = bpy.data.meshes.new("tmp"); bm.to_mesh(me); bm.free()
        out.from_mesh(me); bpy.data.meshes.remove(me)
    return out

# ---------------- MushroomTree (like Nihal's picture) ----------------
def mushroom(x):
    root = empty("MushroomTree", x)
    stem = lathe([(1.05, 0), (0.95, 0.6), (0.8, 2.5), (0.72, 4.5), (0.7, 6.0), (0.75, 6.6)], 20, 0.04)
    new_obj("Stem", stem, root, mat("StemMat", srgb(232, 222, 200)))
    ring = lathe([(0.72, 4.35), (1.45, 4.05), (1.5, 3.95), (0.72, 4.2)], 24, 0.06, 3)
    new_obj("Ring", ring, root, mat("StemMat", srgb(232, 222, 200)))
    gills = lathe([(0.7, 6.2), (2.7, 6.45), (3.05, 6.6), (0.7, 6.75)], 28)
    new_obj("Gills", gills, root, mat("GillsMat", srgb(214, 200, 178)))
    # dome cap: half-ellipsoid with a slightly rolled rim
    prof = []
    for i in range(13):
        t = i / 12
        ang = t * math.pi / 2
        prof.append((3.25 * math.cos(ang) + (0.12 if i == 0 else 0), 6.5 + 2.6 * math.sin(ang)))
    prof[-1] = (0, prof[-1][1])
    cap = lathe(prof, 32, 0.03, 5)
    new_obj("Cap", cap, root, mat("CapMat", srgb(220, 40, 40)))
    spots = []
    for k in range(14):
        ang = random.uniform(0, 2 * math.pi); t = random.uniform(0.12, 0.85)
        el = t * math.pi / 2
        p = Vector((3.25 * math.cos(el) * math.cos(ang), 3.25 * math.cos(el) * math.sin(ang), 6.5 + 2.6 * math.sin(el)))
        nrm = Vector((math.cos(el) * math.cos(ang) / 3.25, math.cos(el) * math.sin(ang) / 3.25, math.sin(el) / 2.6)).normalized()
        s = random.uniform(0.28, 0.48)
        bm = uvsphere(1, 12, 6)
        rot = nrm.to_track_quat('Z', 'Y').to_matrix().to_4x4()
        transform(bm, Matrix.Translation(p + nrm * 0.02) @ rot @ Matrix.Diagonal((s, s * random.uniform(0.8, 1.2), s * 0.25, 1)))
        spots.append(bm)
    new_obj("Spots", join_bms(spots), root, mat("SpotMat", srgb(255, 255, 255)))
    return root

# ---------------- SnowPine (low-poly snowy pine like the Frostpeak picture) ----------------
def pine(x):
    root = empty("SnowPine", x)
    trunk = lathe([(0.55, 0), (0.45, 2.5), (0.3, 9)], 8)
    new_obj("Trunk", trunk, root, mat("TrunkMat", srgb(95, 68, 48)), smooth=False)
    leaves, snow = [], []
    tiers = 5
    for k in range(tiers):
        f = 1 - k / (tiers + 0.8)
        y0 = 1.8 + k * 1.75
        R = 3.6 * f + 0.4
        H = 3.0 * f + 0.9
        segs = 9
        # green tier: cone with a drooping, zig-zag bottom edge
        bm = bmesh.new()
        top = bm.verts.new((0, 0, y0 + H))
        ring, ring2 = [], []
        rot = random.uniform(0, 1)
        for j in range(segs * 2):
            a = (j / (segs * 2) + rot / segs) * 2 * math.pi
            r = R * (1.0 if j % 2 == 0 else 0.82)
            z = y0 + (-0.25 if j % 2 == 0 else 0.15)
            ring.append(bm.verts.new((math.cos(a) * r, math.sin(a) * r, z)))
            ring2.append(bm.verts.new((math.cos(a) * r * 0.25, math.sin(a) * r * 0.25, y0 + 0.35)))
        n = len(ring)
        for j in range(n):
            j2 = (j + 1) % n
            bm.faces.new((ring[j], ring[j2], top))
            bm.faces.new((ring2[j2], ring2[j], ring[j], ring[j2]))
        bm.faces.new(ring2)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        leaves.append(bm)
        # snow layer: same cone shape, smaller, sitting on top, with a wavy bottom edge
        bm = bmesh.new()
        top = bm.verts.new((0, 0, y0 + H + 0.12))
        ring = []
        for j in range(segs * 2):
            a = (j / (segs * 2) + rot / segs) * 2 * math.pi
            r = R * (0.86 if j % 2 == 0 else 0.7) * random.uniform(0.95, 1.05)
            z = y0 + H * random.uniform(0.18, 0.34) + (0.0 if j % 2 == 0 else 0.25)
            ring.append(bm.verts.new((math.cos(a) * r, math.sin(a) * r, z)))
        n = len(ring)
        for j in range(n):
            bm.faces.new((ring[j], ring[(j + 1) % n], top))
        bm.faces.new(list(reversed(ring)))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        snow.append(bm)
    new_obj("Leaves", join_bms(leaves), root, mat("PineMat", srgb(46, 108, 70)), smooth=False)
    new_obj("Snow", join_bms(snow), root, mat("SnowMat", srgb(242, 247, 252)), smooth=False)
    return root

# ---------------- Rocks (rounded low-poly boulders, optional snow cap) ----------------
def rock_bm(seed, sx, sy, sz):
    bm = ico(1, 2)
    for v in bm.verts:
        p = v.co.copy()
        d = 1 + 0.22 * noise.noise(p * 1.3 + Vector((seed, seed * 2, seed * 3))) + 0.1 * noise.noise(p * 3 + Vector((seed, 0, 0)))
        v.co = Vector((p.x * sx * d, p.y * sy * d, max(p.z, -0.45) * sz * d))
    # flatten the bottom so it sits on the ground
    zmin = min(v.co.z for v in bm.verts)
    for v in bm.verts: v.co.z -= zmin
    return bm

def rock(name, x, seed, snowy):
    root = empty(name, x)
    sx, sy, sz = random.uniform(1.0, 1.4), random.uniform(0.8, 1.1), random.uniform(0.7, 0.95)
    bm = rock_bm(seed, sx, sy, sz)
    h = max(v.co.z for v in bm.verts)
    if snowy:
        # snow = the top part of the rock, pushed out a bit, with a soft wavy edge
        snow = rock_bm(seed, sx, sy, sz)
        cut = h * 0.7
        dele = [f for f in snow.faces if all(v.co.z < cut + 0.08 * h * noise.noise(Vector((v.co.x * 2, v.co.y * 2, seed))) for v in f.verts)]
        bmesh.ops.delete(snow, geom=dele, context='FACES')
        bmesh.ops.delete(snow, geom=[v for v in snow.verts if not v.link_faces], context='VERTS')
        for v in snow.verts:
            n = v.normal.copy()
            v.co += n * 0.07 + Vector((0, 0, 0.04))
        bmesh.ops.solidify(snow, geom=snow.faces[:], thickness=-0.06)
        new_obj("Snow", snow, root, mat("SnowMat", srgb(242, 247, 252)), smooth=False)
    new_obj("Rock", bm, root, mat("RockMat", srgb(120, 122, 128)), smooth=False)
    return root

# ---------------- Volcano (cone, crater, lava rivers like the reference) ----------------
def volcano(x):
    root = empty("Volcano", x)
    segs, rings = 40, 14
    H, R, rimR, craterD = 12.0, 9.0, 1.8, 1.3
    bm = bmesh.new()
    vr = []
    for i in range(rings + 1):
        t = i / rings
        ring = []
        for k in range(segs):
            a = k / segs * 2 * math.pi
            base = R * (1 - t) ** 1.35 + rimR * t
            n = noise.noise(Vector((math.cos(a) * 1.7, math.sin(a) * 1.7, t * 3)))
            ridge = 0.35 * abs(math.sin(a * 5 + t * 2)) * (1 - t)
            r = base * (1 + 0.13 * n) + ridge
            z = H * t + 0.35 * noise.noise(Vector((math.cos(a) * 3, math.sin(a) * 3, t * 5))) * (1 - t) * 2
            ring.append(bm.verts.new((math.cos(a) * r, math.sin(a) * r, max(0, z if i > 0 else 0))))
        vr.append(ring)
    # crater: rim goes inward and down
    inner = []
    for k in range(segs):
        a = k / segs * 2 * math.pi
        inner.append(bm.verts.new((math.cos(a) * rimR * 0.7, math.sin(a) * rimR * 0.7, H - craterD)))
    vr.append(inner)
    faces_by_ring = []
    for i in range(len(vr) - 1):
        row = []
        for k in range(segs):
            k2 = (k + 1) % segs
            row.append(bm.faces.new((vr[i][k], vr[i][k2], vr[i + 1][k2], vr[i + 1][k])))
        faces_by_ring.append(row)
    bm.faces.new(list(reversed(vr[0])))
    bm.faces.new(inner)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    # lava rivers: winding bands of faces from the rim down the side, wider near the bottom
    lava_faces = set()
    for start in (3, 13, 22, 31):
        k = start
        for i in range(rings - 1, -1, -1):
            width = 0 if i > rings * 0.3 else 1
            for d in range(-width, width + 1):
                lava_faces.add(faces_by_ring[i][(k + d) % segs])
            if i % 3 == 0: k = (k + random.choice((-1, 0, 1))) % segs
    lava_bm = bmesh.new()
    vmap = {}
    for f in lava_faces:
        vs = []
        for v in f.verts:
            if v.index not in vmap or True:
                nv = lava_bm.verts.new(v.co + v.normal * 0.06)
            vs.append(nv)
        lava_bm.faces.new(vs)
    bmesh.ops.remove_doubles(lava_bm, verts=lava_bm.verts, dist=1e-3)
    bmesh.ops.recalc_face_normals(lava_bm, faces=lava_bm.faces)
    new_obj("Rock", bm, root, mat("VolcanoMat", srgb(70, 58, 56)), smooth=False)
    new_obj("Lava", lava_bm, root, mat("LavaMat", srgb(255, 110, 25)), smooth=False)
    pool = lathe([(rimR * 0.95, H - craterD + 0.25), (0, H - craterD + 0.3)], segs)
    new_obj("LavaPool", pool, root, mat("LavaMat", srgb(255, 110, 25)))
    return root

# ---------------- PalmTree ----------------
def palm(x):
    root = empty("PalmTree", x)
    # trunk: rings along a gentle curve
    segs, n = 10, 12
    bm = bmesh.new()
    prev = None
    pts = [Vector((0.9 * (i / n) ** 2 * 3, 0, i / n * 10)) for i in range(n + 1)]
    for i, p in enumerate(pts):
        r = 0.55 - 0.2 * i / n + (0.06 if i % 2 == 0 else 0)
        ring = [bm.verts.new(p + Vector((math.cos(a) * r, math.sin(a) * r, 0))) for a in [k / segs * 2 * math.pi for k in range(segs)]]
        if prev:
            for k in range(segs): bm.faces.new((prev[k], prev[(k + 1) % segs], ring[(k + 1) % segs], ring[k]))
        prev = ring
    bm.faces.new(prev)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    new_obj("Trunk", bm, root, mat("PalmTrunkMat", srgb(150, 115, 75)), smooth=True)
    top = pts[-1]
    fronds = []
    for k in range(8):
        a = k / 8 * 2 * math.pi + random.uniform(-0.15, 0.15)
        d = Vector((math.cos(a), math.sin(a), 0))
        side = Vector((-d.y, d.x, 0))
        f = bmesh.new()
        L, steps = random.uniform(4.2, 5.2), 6
        left, right, mid = [], [], []
        for s in range(steps + 1):
            t = s / steps
            c = top + d * (L * t) + Vector((0, 0, 0.9 * math.sin(t * math.pi * 0.7) - 2.2 * t * t))
            w = 0.9 * math.sin(t * math.pi) + 0.05
            mid.append(f.verts.new(c + Vector((0, 0, 0.12))))
            left.append(f.verts.new(c + side * w - Vector((0, 0, 0.15 * w))))
            right.append(f.verts.new(c - side * w - Vector((0, 0, 0.15 * w))))
        for s in range(steps):
            f.faces.new((left[s], left[s + 1], mid[s + 1], mid[s]))
            f.faces.new((mid[s], mid[s + 1], right[s + 1], right[s]))
        fronds.append(f)
    new_obj("Leaves", join_bms(fronds), root, mat("PalmLeafMat", srgb(70, 150, 60)), smooth=False)
    nuts = []
    for k in range(3):
        a = k / 3 * 2 * math.pi
        bm = uvsphere(0.32, 10, 6); transform(bm, Matrix.Translation(top + Vector((math.cos(a) * 0.4, math.sin(a) * 0.4, -0.35))))
        nuts.append(bm)
    new_obj("Coconuts", join_bms(nuts), root, mat("CoconutMat", srgb(90, 62, 40)))
    return root

mushroom(0)
pine(12)
for i in range(3): rock(f"Rock{i + 1}", 22 + i * 5, i * 3.1 + 1, False)
for i in range(3): rock(f"SnowRock{i + 1}", 22 + i * 5, i * 2.3 + 9, True).location.y = 6
volcano(55)
palm(-10)

# solid faces for both sides (Roblox meshes are one-sided; these models are closed or thick enough)
bpy.ops.wm.save_as_mainfile(filepath="/home/claude/blend/IslandModels.blend")
bpy.ops.export_scene.fbx(filepath=OUT, use_selection=False, object_types={'EMPTY', 'MESH'}, axis_forward='-Z', axis_up='Y',
                         apply_scale_options='FBX_SCALE_ALL', use_mesh_modifiers=True, mesh_smooth_type='FACE', bake_space_transform=False)
for o in scene.objects:
    if o.type == 'MESH': print(o.parent.name if o.parent else "-", o.name, len(o.data.polygons))
print("saved", OUT)
