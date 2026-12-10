# Wooden rowboat like Nihal's reference: clinker-built hull (overlapping planks), transom stern,
# floor boards, ribs, two benches, gunwale rail, oars and a lantern. Exports models/RowBoat.fbx.
# Object names -> Roblox part look (set in Models.luau): Hull, Gunwale, Floor, Ribs, Benches, Transom, Oars,
# LanternFrame, LanternGlass, LanternFlame, plus markers Bow and SeatSpot (invisible, used to place the boat).
import bpy, bmesh, math, sys
from mathutils import Vector, Matrix

OUT = sys.argv[-1] if sys.argv[-1].endswith(".fbx") else "/home/claude/roblox-game/models/RowBoat.fbx"
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

def mat(name, rgb):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.diffuse_color = (*[(c / 255) ** 2.2 for c in rgb], 1)
    return m

def obj(name, bm, material, parent, smooth=False):
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    for p in me.polygons: p.use_smooth = smooth
    o = bpy.data.objects.new(name, me); scene.collection.objects.link(o); o.parent = parent
    me.materials.append(material)
    return o

def box(bm, center, size, rot=Matrix.Identity(4)):
    r = bmesh.ops.create_cube(bm, size=1)
    bmesh.ops.transform(bm, matrix=Matrix.Translation(center) @ rot @ Matrix.Diagonal((*size, 1)), verts=r["verts"])

root = bpy.data.objects.new("RowBoat", None); scene.collection.objects.link(root)

# ---- hull shape: Y = length (bow at +Y), X = width, Z = up ----
L = 16.0            # stern at y = -L/2, bow tip at y = +L/2
D = 2.6             # depth keel -> gunwale
def half_width(t):  # t: 0 stern .. 1 bow
    if t < 0.62: return 3.1 - 0.35 * (1 - t / 0.62) ** 2      # stern a bit narrower (transom)
    u = (t - 0.62) / 0.38
    return 3.1 * math.cos(u * math.pi / 2) ** 0.85              # rounds in to a point at the bow
def sheer(t):       # gunwale height rises toward the bow
    return D + 0.55 * t ** 2.2
STRAKES = 5          # planks per side (clinker steps)
def section(t, inset=0.0):
    """points from port gunwale -> keel -> starboard gunwale for station t"""
    hw = max(half_width(t) - inset, 0.05)
    top = sheer(t) - inset * 0.2
    keel = 0.0 + inset
    pts = []
    for s in range(STRAKES + 1):            # port side, top to bottom, with a small step per plank
        f = s / STRAKES                       # 0 at gunwale .. 1 at keel
        z = top - (top - keel) * f
        x = hw * (1 - 0.55 * f ** 1.6)        # flare: wide at top, narrow at the bottom
        pts.append(Vector((-x, 0, z)))
        if 0 < s < STRAKES and inset == 0:    # clinker lap: tiny outward step
            pts.append(Vector((-x - 0.09, 0, z - 0.02)))
    bottom = [p.copy() for p in pts]
    star = [Vector((-p.x, 0, p.z)) for p in reversed(pts)]
    return pts + star[1:]

N = 26
def hull_surface(bm, inset, flip):
    rows = []
    for i in range(N + 1):
        t = i / N
        y = -L / 2 + t * L
        rows.append([bm.verts.new(p + Vector((0, y, 0))) for p in section(t, inset)])
    for i in range(N):
        a, b = rows[i], rows[i + 1]
        for k in range(len(a) - 1):
            q = (a[k], a[k + 1], b[k + 1], b[k])
            bm.faces.new(tuple(reversed(q)) if flip else q)
    return rows

bm = bmesh.new()
outer = hull_surface(bm, 0.0, False)
inner = hull_surface(bm, 0.22, True)
# close the top edge (gunwale) and the transom (stern board) between outer and inner skins
def ring_top(rows, side):
    return [r[0] if side < 0 else r[-1] for r in rows]
for side in (-1, 1):
    o, n = ring_top(outer, side), ring_top(inner, side)
    for i in range(N):
        q = (o[i], o[i + 1], n[i + 1], n[i])
        bm.faces.new(q if side > 0 else tuple(reversed(q)))
bm.faces.new(list(reversed(outer[0])))   # transom outside face
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
obj("Hull", bm, mat("HullWood", (92, 60, 40)), root)

# gunwale rail on top of both sides
bm = bmesh.new()
for side in (-1, 1):
    for i in range(N):
        t0, t1 = i / N, (i + 1) / N
        p0 = Vector((side * half_width(t0), -L / 2 + t0 * L, sheer(t0) + 0.08))
        p1 = Vector((side * half_width(t1), -L / 2 + t1 * L, sheer(t1) + 0.08))
        d = p1 - p0
        if d.length < 1e-3: continue
        rot = d.normalized().to_track_quat('Y', 'Z').to_matrix().to_4x4()
        box(bm, (p0 + p1) / 2, (0.34, d.length + 0.05, 0.22), rot)
obj("Gunwale", bm, mat("RailWood", (120, 82, 55)), root)

# floor boards (along the length) sitting a bit above the keel
bm = bmesh.new()
for k in range(-3, 4):
    x = k * 0.62
    ys = [y for y in [-L / 2 + 0.4 + j * 0.2 for j in range(int((L - 0.8) / 0.2))] if half_width((y + L / 2) / L) * 0.62 > abs(x) + 0.3]
    if ys: box(bm, Vector((x, (ys[0] + ys[-1]) / 2, 0.62)), (0.56, ys[-1] - ys[0], 0.12))
obj("Floor", bm, mat("FloorWood", (150, 108, 70)), root)

# ribs (frames) up the inside of the hull
bm = bmesh.new()
for i in range(2, N - 3, 2):
    t = i / N; y = -L / 2 + t * L
    pts = section(t, 0.24)
    for k in range(len(pts) - 1):
        a, b = pts[k] + Vector((0, y, 0)), pts[k + 1] + Vector((0, y, 0))
        d = b - a
        if d.length < 0.05: continue
        rot = d.normalized().to_track_quat('Z', 'Y').to_matrix().to_4x4()
        box(bm, (a + b) / 2, (0.16, 0.16, d.length + 0.04), rot)
obj("Ribs", bm, mat("RibWood", (80, 52, 34)), root)

# two benches (thwarts) across the boat + a small stern seat
bm = bmesh.new()
seat_spot = None
for t, w in ((0.34, 1.0), (0.62, 1.0), (0.08, 0.9)):
    y = -L / 2 + t * L
    hw = half_width(t) * 0.94
    z = sheer(t) - 0.95
    box(bm, Vector((0, y, z)), (hw * 2 * w, 1.15, 0.2))
    box(bm, Vector((0, y, z - 0.55)), (0.25, 0.25, 1.0))     # support post
    if t == 0.34: seat_spot = Vector((0, y, z + 0.1))
obj("Benches", bm, mat("BenchWood", (135, 95, 60)), root)

# oars resting along the sides
bm = bmesh.new()
for side in (-1, 1):
    a = Vector((side * 2.2, -3.2, 2.35)); b = Vector((side * 2.6, 4.4, 2.75))
    d = b - a; rot = d.normalized().to_track_quat('Y', 'Z').to_matrix().to_4x4()
    box(bm, (a + b) / 2, (0.16, d.length, 0.16), rot)
    blade_c = b + d.normalized() * 0.9
    box(bm, blade_c, (0.08, 1.8, 0.55), rot)
obj("Oars", bm, mat("OarWood", (160, 120, 80)), root)

# lantern on the bow-side gunwale (right side), like the reference
lt = 0.82; ly = -L / 2 + lt * L; lx = half_width(lt) * 0.82; lz = sheer(lt) + 0.2
bm = bmesh.new()
box(bm, Vector((lx, ly, lz)), (0.8, 0.8, 0.14))                    # base
box(bm, Vector((lx, ly, lz + 1.25)), (0.7, 0.7, 0.14))             # top plate
for dx in (-0.3, 0.3):
    for dy in (-0.3, 0.3): box(bm, Vector((lx + dx, ly + dy, lz + 0.62)), (0.08, 0.08, 1.2))
cone = bmesh.ops.create_cone(bm, cap_ends=True, segments=8, radius1=0.42, radius2=0.08, depth=0.45)
bmesh.ops.translate(bm, verts=cone["verts"], vec=Vector((lx, ly, lz + 1.55)))
tor = bmesh.ops.create_circle(bm, segments=10, radius=0.22)
handle = bmesh.ops.create_cube(bm, size=1)
bmesh.ops.transform(bm, matrix=Matrix.Translation((lx, ly, lz + 1.95)) @ Matrix.Diagonal((0.4, 0.06, 0.06, 1)), verts=handle["verts"])
bmesh.ops.delete(bm, geom=tor["verts"], context='VERTS')
obj("LanternFrame", bm, mat("Iron", (40, 38, 36)), root)
bm = bmesh.new()
g = bmesh.ops.create_cone(bm, cap_ends=True, segments=10, radius1=0.33, radius2=0.33, depth=1.05)
bmesh.ops.translate(bm, verts=g["verts"], vec=Vector((lx, ly, lz + 0.62)))
obj("LanternGlass", bm, mat("Glass", (255, 220, 150)), root, smooth=True)
bm = bmesh.new()
fl = bmesh.ops.create_uvsphere(bm, u_segments=8, v_segments=6, radius=0.16)
bmesh.ops.transform(bm, matrix=Matrix.Translation((lx, ly, lz + 0.55)) @ Matrix.Diagonal((1, 1, 1.6, 1)), verts=fl["verts"])
obj("LanternFlame", bm, mat("Flame", (255, 190, 90)), root, smooth=True)

# markers (tiny, invisible in game): bow tip and where the driver sits
bm = bmesh.new(); box(bm, Vector((0, L / 2 - 0.2, sheer(1) - 0.3)), (0.1, 0.1, 0.1)); obj("Bow", bm, mat("Marker", (255, 0, 255)), root)
bm = bmesh.new(); box(bm, seat_spot, (0.1, 0.1, 0.1)); obj("SeatSpot", bm, mat("Marker", (255, 0, 255)), root)

bpy.ops.wm.save_as_mainfile(filepath="/home/claude/blend/RowBoat.blend")
bpy.ops.export_scene.fbx(filepath=OUT, use_selection=False, object_types={'EMPTY', 'MESH'}, axis_forward='-Z', axis_up='Y',
                         apply_scale_options='FBX_SCALE_ALL', mesh_smooth_type='FACE')
for o in scene.objects:
    if o.type == 'MESH': print(o.name, len(o.data.polygons))
print("saved", OUT)
