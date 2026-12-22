"""Add a scarf and a Santa hat to art/figure.blend.

Run:  blender -b art/figure.blend -P tools/add_santa_outfit.py
The previous version is in git; no backup file is written into art/ (Godot would
import it as a second scene).
Idempotent-ish: removes any previous scarf/hat part from the figure mesh by
dropping faces whose material is scarf / hat / hat_trim, then rebuilds them.
"""
import bpy, bmesh, math, os
from mathutils import Vector, Matrix

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BLEND = os.path.join(ROOT, "art", "figure.blend")

ob = bpy.data.objects["figure"]
me = ob.data

# ---------------------------------------------------------------- materials
def ensure_mat(name, rgb):
    m = bpy.data.materials.get(name)
    if m is None:
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        bsdf = m.node_tree.nodes.get("Principled BSDF")
        if bsdf:
            bsdf.inputs["Base Color"].default_value = (*rgb, 1.0)
    return m

MATS = {
    "scarf": (0.93, 0.85, 0.68),     # warm cream wool
    "hat": (0.78, 0.13, 0.12),       # santa red
    "hat_trim": (0.93, 0.92, 0.88),  # white fur trim
}
for name, rgb in MATS.items():
    ensure_mat(name, rgb)

# append to slots if missing
for name in MATS:
    if name not in [m.name for m in me.materials]:
        me.materials.append(bpy.data.materials[name])
slot = {m.name: i for i, m in enumerate(me.materials)}

bm = bmesh.new()
bm.from_mesh(me)

# drop any previous version of the outfit (faces using our 3 materials)
old_slots = {slot[n] for n in MATS if slot[n] < len(me.materials)}
old_faces = [f for f in bm.faces if f.material_index in old_slots]
if old_faces:
    bmesh.ops.delete(bm, geom=old_faces, context="FACES")
    print("removed old outfit faces:", len(old_faces))

dl = bm.verts.layers.deform.verify()
gi = {g.name: g.index for g in ob.vertex_groups}
gi_chest = gi["chest"]
gi_head = gi["head"]
n0 = len(bm.verts)      # new verts start here


def mark(verts, mat, group):
    """assign material + bone weight to fresh vertices/faces"""
    vs = set(verts)
    for v in vs:
        v[dl][group] = 1.0
    for f in bm.faces:
        if all(v in vs for v in f.verts):
            f.material_index = slot[mat]
            f.smooth = False


def ring_pts(cx, cy, cz, rx, ry, n, phase=0.0):
    return [(cx + math.cos(phase + 2 * math.pi * i / n) * rx,
             cy + math.sin(phase + 2 * math.pi * i / n) * ry,
             cz) for i in range(n)]


def add_torus(bm, center, rx, ry, minor, n=14, m=6, tilt=0.0, minor_var=0.0, phase=0.0):
    """low-poly torus around the Z axis, optional vertical tilt around the ring"""
    cx0, cy0, cz0 = center
    rings = []
    for i in range(n):
        a = phase + 2 * math.pi * i / n
        rr = minor + minor_var * math.sin(a * 2.0 + 0.6)
        ring = []
        for j in range(m):
            b = 2 * math.pi * j / m
            dx = math.cos(b) * rr
            dz = math.sin(b) * rr
            x = cx0 + math.cos(a) * rx + dx * math.cos(a)
            y = cy0 + math.sin(a) * ry + dx * math.sin(a)
            z = cz0 + tilt * math.sin(a) + dz
            ring.append(bm.verts.new((x, y, z)))
        rings.append(ring)
    faces = []
    for i in range(n):
        r0 = rings[i]; r1 = rings[(i + 1) % n]
        for j in range(m):
            a0 = r0[j]; a1 = r0[(j + 1) % m]; b0 = r1[j]; b1 = r1[(j + 1) % m]
            faces.append(bm.faces.new((a0, a1, b1, b0)))
    return faces, [v for r in rings for v in r]


def add_cone_rings(bm, sections, seg=10):
    """sections: [(cx, cy, cz, r), ...] from base to tip; returns faces/verts"""
    rings = []
    for (cx, cy, cz, r) in sections:
        ring = [bm.verts.new((cx + math.cos(2 * math.pi * i / seg) * r,
                              cy + math.sin(2 * math.pi * i / seg) * r,
                              cz)) for i in range(seg)]
        rings.append(ring)
    faces = []
    for k in range(len(rings) - 1):
        r0 = rings[k]; r1 = rings[k + 1]
        for i in range(seg):
            faces.append(bm.faces.new((r0[i], r0[(i + 1) % seg],
                                       r1[(i + 1) % seg], r1[i])))
    # close the base with a fan
    c = bm.verts.new((sections[0][0], sections[0][1], sections[0][2]))
    z0 = rings[0]
    for i in range(seg):
        faces.append(bm.faces.new((c, z0[(i + 1) % seg], z0[i])))
    # tip cap
    tip = sections[-1]
    ct = bm.verts.new((tip[0], tip[1], tip[2]))
    zl = rings[-1]
    for i in range(seg):
        faces.append(bm.faces.new((ct, zl[i], zl[(i + 1) % seg])))
    return faces, [v for r in rings for v in r] + [c, ct]


def add_ribbon(bm, path, half_w=0.042, half_t=0.012):
    """hanging scarf tail: section path [(x,y,z)...]; returns faces/verts"""
    rings = []
    for (x, y, z) in path:
        rings.append([bm.verts.new((x - half_w, y - half_t, z)),
                      bm.verts.new((x + half_w, y - half_t, z)),
                      bm.verts.new((x + half_w, y + half_t, z)),
                      bm.verts.new((x - half_w, y + half_t, z))])
    faces = []
    for k in range(len(rings) - 1):
        a = rings[k]; b = rings[k + 1]
        for i in range(4):
            faces.append(bm.faces.new((a[i], a[(i + 1) % 4], b[(i + 1) % 4], b[i])))
    # caps
    faces.append(bm.faces.new(tuple(reversed(rings[0]))))
    faces.append(bm.faces.new(tuple(rings[-1])))
    return faces, [v for r in rings for v in r]


# ---------------------------------------------------------------- SCARF
# chunky cowl sitting on the shoulders, a bit higher at the back
fs, vs = add_torus(bm, (0.0, 0.0, 1.045), 0.104, 0.101, 0.044,
                   n=14, m=6, tilt=0.012, minor_var=0.006)
mark(vs, "scarf", gi_chest)

# hanging tail at the front-left (front is -Y)
tail_path = [(-0.062, -0.096, 1.02), (-0.069, -0.114, 0.955),
             (-0.077, -0.124, 0.885), (-0.082, -0.121, 0.805),
             (-0.085, -0.114, 0.735)]
fs, vs = add_ribbon(bm, tail_path, half_w=0.043, half_t=0.012)
mark(vs, "scarf", gi_chest)

# short second tail (other side, behind)
tail2 = [(-0.030, -0.104, 1.02), (-0.033, -0.121, 0.965),
         (-0.037, -0.126, 0.90)]
fs, vs = add_ribbon(bm, tail2, half_w=0.036, half_t=0.011)
mark(vs, "scarf", gi_chest)

# ---------------------------------------------------------------- HAT
# white fur brim around the head (tilted so the back sits a touch higher)
fs, vs = add_torus(bm, (0.0, 0.004, 1.362), 0.126, 0.132, 0.034,
                   n=14, m=6, tilt=0.008)
mark(vs, "hat_trim", gi_head)

# red cone leaning back-right with a floppy tip
sections = [(0.0, 0.006, 1.360, 0.150),
            (0.004, 0.012, 1.452, 0.112),
            (0.016, 0.030, 1.522, 0.080),
            (0.042, 0.060, 1.578, 0.052),
            (0.082, 0.096, 1.608, 0.028),
            (0.118, 0.128, 1.598, 0.012)]
hat_fs, vs = add_cone_rings(bm, sections, seg=10)
mark(vs, "hat", gi_head)

# pom-pom
res = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.05,
                                 matrix=Matrix.Translation(Vector((0.128, 0.140, 1.596))))
pom_verts = res["verts"]
mark(pom_verts, "hat_trim", gi_head)

# normals
bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
# recalc picked the inward orientation for the closed cone shell; the outer wall
# must face out or it gets back-face culled. Flip that part back.
for f in hat_fs:
    f.normal_flip()
bm.to_mesh(me)
bm.free()
me.update()

# flat shading on the whole mesh (was already flat for the old parts)
for p in me.polygons:
    p.use_smooth = False

print("NEW VERTS since", n0, "-> total", len(me.vertices), "faces", len(me.polygons))
print("MATERIALS", [m.name for m in me.materials])
bpy.ops.wm.save_mainfile()
print("SAVED", BLEND)
