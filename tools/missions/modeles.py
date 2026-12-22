"""Accessoires de mission modelés par script (Blender en module python). Usage : python3 tools/missions/modeles.py missions/models
Repère de modélisation : X droite, Y profondeur (avant = +Y), Z haut ; l'export glTF donne l'avant en -Z dans Godot."""
import bpy, bmesh, math, sys, os, random
from mathutils import Vector, Matrix
OUT = os.path.abspath(sys.argv[1])
os.makedirs(OUT, exist_ok=True)
R = math.radians

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    MATS.clear()

MATS = {}
def mat(name, color, metal=0.0, rough=0.5, glow=None, strength=0.0, alpha=1.0):
    if name in MATS: return MATS[name]
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = (*color, 1)
    b.inputs['Metallic'].default_value = metal
    b.inputs['Roughness'].default_value = rough
    if glow:
        b.inputs['Emission Color'].default_value = (*glow, 1); b.inputs['Emission Strength'].default_value = strength
    MATS[name] = m
    return m

ACIER = lambda: mat('acier', (.33, .35, .38), .9, .42)
SOMBRE = lambda: mat('sombre', (.045, .05, .06), .55, .5)
NOIR = lambda: mat('noir', (.015, .016, .018), .0, .75)
BLANC = lambda: mat('blanc', (.72, .73, .71), .05, .38)
ORANGE = lambda: mat('orange', (.75, .19, .03), .05, .45)
LUEUR = lambda: mat('lueur', (.9, .35, .08), 0, .4, (1.0, .42, .1), 1.6)
BLEU = lambda: mat('lueur_bleue', (.2, .6, .9), 0, .4, (.25, .75, 1.0), 1.6)
VERRE = lambda: mat('verre', (.02, .028, .035), .3, .08)

def finish(o, m, bevel=.01, seg=2, smooth=True, sub=0):
    o.data.materials.clear(); o.data.materials.append(m)
    bpy.context.view_layer.objects.active = o
    if sub:
        s = o.modifiers.new('s', 'SUBSURF'); s.levels = sub
    if bevel:
        b = o.modifiers.new('b', 'BEVEL'); b.width = bevel; b.segments = seg; b.limit_method = 'ANGLE'; b.angle_limit = R(35); b.harden_normals = False
    if smooth:
        for p in o.data.polygons: p.use_smooth = True
        w = o.modifiers.new('w', 'WEIGHTED_NORMAL'); w.keep_sharp = True
    return o

def box(size, at, m, bevel=.012, rot=(0, 0, 0), taper=None, seg=2):
    bpy.ops.mesh.primitive_cube_add(size=1, location=at, rotation=[R(a) for a in rot])
    o = bpy.context.object
    for v in o.data.vertices:
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
        if taper and v.co.z > 0: v.co.x *= taper[0]; v.co.y *= taper[1]
    return finish(o, m, bevel, seg)

def cyl(r, h, at, m, axis='Z', r2=None, n=24, bevel=.006, rot=None):
    bpy.ops.mesh.primitive_cone_add(vertices=n, radius1=r, radius2=r if r2 is None else r2, depth=h, location=at)
    o = bpy.context.object
    if rot: o.rotation_euler = [R(a) for a in rot]
    elif axis == 'X': o.rotation_euler = (0, R(90), 0)
    elif axis == 'Y': o.rotation_euler = (R(-90), 0, 0)
    return finish(o, m, bevel, 2)

def ball(r, at, m, scale=(1, 1, 1), n=20):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=n, ring_count=n // 2, radius=r, location=at)
    o = bpy.context.object; o.scale = scale
    return finish(o, m, 0)

def torus(R1, r, at, m, rot=(0, 0, 0), n=32, k=10):
    bpy.ops.mesh.primitive_torus_add(major_radius=R1, minor_radius=r, major_segments=n, minor_segments=k, location=at, rotation=[R(a) for a in rot])
    return finish(bpy.context.object, m, 0)

def tube(points, r, m, k=8, closed=False):
    c = bpy.data.curves.new('t', 'CURVE'); c.dimensions = '3D'; c.bevel_depth = r; c.bevel_resolution = max(1, k // 4); c.resolution_u = 6; c.use_fill_caps = True
    s = c.splines.new('BEZIER'); s.bezier_points.add(len(points) - 1); s.use_cyclic_u = closed
    for p, q in zip(s.bezier_points, points): p.co = q; p.handle_left_type = p.handle_right_type = 'AUTO'
    o = bpy.data.objects.new('t', c); bpy.context.collection.objects.link(o)
    bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active = o
    bpy.ops.object.convert(target='MESH'); o = bpy.context.object
    return finish(o, m, 0)

def loft(rings, m, bevel=.0, caps=True, closed=True, sub=0, name='l'):
    """rings : liste d'anneaux de points (même nombre)."""
    bm = bmesh.new(); vs = [[bm.verts.new(p) for p in r] for r in rings]; n = len(rings[0])
    for a, b in zip(vs, vs[1:]):
        for i in range(n if closed else n - 1):
            j = (i + 1) % n; bm.faces.new((a[i], a[j], b[j], b[i]))
    if caps: bm.faces.new(vs[0][::-1]); bm.faces.new(vs[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o)
    return finish(o, m, bevel, 2, sub=sub)

def squircle(w, h, k=4.0, n=24, y=0.0, z=0.0):
    out = []
    for i in range(n):
        a = 2 * math.pi * i / n; c, s = math.cos(a), math.sin(a)
        out.append((w / 2 * math.copysign(abs(c) ** (2 / k), c), y, z + h / 2 * math.copysign(abs(s) ** (2 / k), s)))
    return out

def cut(o, size, at, rot=(0, 0, 0), cylr=None):
    if cylr: bpy.ops.mesh.primitive_cylinder_add(radius=cylr, depth=size[2], vertices=28, location=at, rotation=[R(a) for a in rot])
    else:
        bpy.ops.mesh.primitive_cube_add(size=1, location=at, rotation=[R(a) for a in rot]); bpy.context.object.scale = size
    c = bpy.context.object
    b = o.modifiers.new('c', 'BOOLEAN'); b.object = c; b.operation = 'DIFFERENCE'; b.solver = 'EXACT'
    bpy.context.view_layer.objects.active = o
    while o.modifiers[0].name != b.name: bpy.ops.object.modifier_move_up(modifier=b.name)
    bpy.ops.object.modifier_apply(modifier=b.name)
    bpy.data.objects.remove(c)
    return o

def save(name, parts=None):
    """parts : objets gardés séparés (pour l'animation), sous leur nom."""
    parts = parts or {}
    keep = {id(o): n for n, o in parts.items()}
    bpy.ops.object.select_all(action='DESELECT')
    rest = []
    for o in list(bpy.context.scene.objects):
        if o.type != 'MESH': continue
        bpy.context.view_layer.objects.active = o; o.select_set(True)
        for md in list(o.modifiers): bpy.ops.object.modifier_apply(modifier=md.name)
        o.select_set(False)
        if id(o) in keep: o.name = keep[id(o)]
        else: rest.append(o)
    for o in rest: o.select_set(True)
    bpy.context.view_layer.objects.active = rest[0]
    bpy.ops.object.join(); base = bpy.context.object; base.name = name
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    tris = sum(len(p.vertices) - 2 for o in bpy.context.scene.objects if o.type == 'MESH' for p in o.data.polygons)
    bpy.ops.export_scene.gltf(filepath=f'{OUT}/{name}.glb', export_format='GLB', export_yup=True, export_apply=True, export_tangents=False, export_texcoords=False)
    print(f'{name}: {tris} triangles')

# ------------------------------------------------------------------ armes et exosquelette
def fusil():
    reset()
    box((.045, .34, .075), (0, .1, .03), SOMBRE(), .008)
    box((.036, .2, .05), (0, .34, .035), NOIR(), .008)
    cyl(.012, .22, (0, .52, .042), ACIER(), 'Y', n=14, bevel=.002)
    cyl(.02, .06, (0, .6, .042), SOMBRE(), 'Y', n=14, bevel=.003)
    box((.03, .05, .13), (0, -.0, -.06), NOIR(), .008, (12, 0, 0))
    box((.028, .06, .15), (0, .16, -.06), SOMBRE(), .006, (-10, 0, 0))
    box((.032, .19, .05), (0, -.16, .025), NOIR(), .01)
    box((.034, .03, .12), (0, -.26, .0), NOIR(), .01)
    cyl(.016, .12, (0, .1, .095), NOIR(), 'Y', n=14, bevel=.003)
    box((.012, .1, .02), (0, .1, .078), ACIER(), .002)
    box((.047, .1, .012), (0, .15, .055), LUEUR(), .002)
    save('fusil')

def pistolet():
    reset()
    box((.028, .19, .034), (0, .06, .035), SOMBRE(), .005)
    box((.026, .15, .02), (0, .055, .012), NOIR(), .004)
    box((.026, .045, .11), (0, -.012, -.045), NOIR(), .006, (14, 0, 0))
    cyl(.008, .03, (0, .165, .038), ACIER(), 'Y', n=12, bevel=.001)
    tube([(0, .02, -.005), (0, .035, -.03), (0, .06, -.03), (0, .072, -.002)], .003, NOIR(), 4)
    save('pistolet')

def casque():
    reset()
    rings = []
    for i in range(11):
        t = i / 10; z = -.135 + .275 * t
        w = .148 * math.sin(math.pi * (.25 + .75 * t) ** .9) ** .55 if t < 1 else .02
        w = max(w, .02)
        rings.append([(w * math.cos(a) * .92, w * math.sin(a) * 1.12 - .008, z) for a in [2 * math.pi * k / 28 for k in range(28)]])
    loft(rings, SOMBRE())
    v = []
    for z, k in ((-.028, 1.0), (.0, 1.05), (.03, 1.03), (.052, .97)):
        v.append([(math.sin(a) * .148 * k * .95, math.cos(a) * .167 * k - .008, z - .012 * math.cos(a)) for a in [R(-72 + 144 * i / 18) for i in range(19)]] +
                 [(math.sin(a) * .134 * .92, math.cos(a) * .146 - .008, z) for a in [R(72 - 144 * i / 18) for i in range(19)]])
    loft(v, VERRE())
    tube([(math.sin(R(a)) * .152, math.cos(R(a)) * .173 - .008, -.032 - .012 * math.cos(R(a))) for a in range(-66, 67, 12)], .0035, LUEUR(), 4)
    for s in (-1, 1): cyl(.035, .03, (s * .138, 0, -.02), ACIER(), 'X', n=20); cyl(.02, .012, (s * .156, 0, -.02), NOIR(), 'X', n=16)
    box((.09, .05, .05), (0, .138, -.095), NOIR(), .014)
    save('casque')

def exo_torse():
    reset()
    # plastron galbé
    rows = []
    for z, w, d in ((.17, .15, .1), (.11, .185, .13), (.02, .18, .142), (-.08, .145, .132), (-.16, .12, .12)):
        out = [(math.sin(R(a)) * w, math.cos(R(a)) * d, z) for a in range(-70, 71, 14)]
        rows.append(out + [(x * .88, y * .86, zz) for x, y, zz in out[::-1]])
    loft(rows, SOMBRE(), .004)
    box((.11, .02, .035), (0, .145, .06), LUEUR(), .006)
    for s in (-1, 1):
        # épaulières
        rg = []
        for i in range(6):
            t = i / 5; x = s * (.15 + .11 * t); r = .095 * math.sqrt(max(.04, 1 - (t * .92) ** 2)) 
            rg.append([(x, math.sin(R(a)) * r * 1.05, .13 - .05 * t + math.cos(R(a)) * r * .85) for a in range(-100, 101, 20)] + [(x, math.sin(R(a)) * r * .9, .13 - .05 * t + math.cos(R(a)) * r * .7) for a in range(100, -101, -20)])
        loft(rg, BLANC(), .003)
        cyl(.018, .3, (s * .09, -.135, .02), ACIER(), n=14)
        tube([(s * .09, -.14, -.1), (s * .14, -.1, -.17), (s * .15, 0, -.2)], .012, NOIR(), 6)
    box((.2, .09, .27), (0, -.15, .03), SOMBRE(), .025)
    cyl(.05, .03, (0, -.2, .07), ACIER(), 'Y'); cyl(.034, .036, (0, -.2, .07), LUEUR(), 'Y')
    box((.12, .02, .05), (0, -.2, -.05), NOIR(), .006)
    save('exo_torse')

def exo_gant():
    reset()
    # avant-bras : axe Z, main vers le bas
    rows = []
    for z, r in ((.0, .046), (.05, .052), (.14, .06), (.2, .052)):
        rows.append([(math.cos(a) * r, math.sin(a) * r, z) for a in [2 * math.pi * k / 18 for k in range(18)]])
    loft(rows, SOMBRE(), .003)
    torus(.055, .009, (0, 0, .05), ACIER(), n=22, k=8); torus(.06, .009, (0, 0, .15), ACIER(), n=22, k=8)
    box((.05, .03, .11), (0, .055, .1), BLANC(), .01); box((.018, .012, .06), (0, .072, .1), LUEUR(), .003)
    save('exo_gant')

def exo_botte():
    reset()
    # tibia : axe Z, pied à l'origine
    rows = []
    for z, r in ((.09, .058), (.16, .066), (.3, .074), (.38, .062)):
        rows.append([(math.cos(a) * r, math.sin(a) * r * 1.08, z) for a in [2 * math.pi * k / 18 for k in range(18)]])
    loft(rows, SOMBRE(), .003)
    box((.075, .035, .22), (0, .075, .25), BLANC(), .014, (-4, 0, 0))
    for s in (-1, 1): cyl(.03, .024, (s * .072, 0, .1), ACIER(), 'X', n=18); cyl(.01, .26, (s * .078, -.02, .24), ACIER(), n=10)
    save('exo_botte')

# ------------------------------------------------------------------ drone
def drone():
    reset()
    rg = []
    for y, w, h, z in ((-.3, .06, .05, .02), (-.24, .17, .1, .02), (-.05, .25, .15, .01), (.12, .22, .14, 0), (.24, .13, .09, -.012), (.3, .05, .04, -.02)):
        rg.append(squircle(w, h, 3.0, 24, y, z))
    loft(rg, SOMBRE())
    box((.1, .26, .02), (0, -.04, .085), BLANC(), .008)
    ball(.06, (0, .2, -.07), NOIR()); cyl(.034, .03, (0, .255, -.075), ACIER(), 'Y', n=20); cyl(.024, .034, (0, .257, -.075), LUEUR(), 'Y', n=20)
    parts = {}
    for i, (sx, sy) in enumerate(((1, 1), (-1, 1), (1, -1), (-1, -1))):
        c = (sx * .37, sy * .3, .04)
        tube([(sx * .1, sy * .1, .02), (sx * .23, sy * .2, .05), c], .017, ACIER(), 8)
        torus(.17, .014, c, SOMBRE(), n=32, k=8)
        cyl(.03, .07, (c[0], c[1], .035), NOIR(), n=16)
        bl = []
        for k in range(3):
            a = 2 * math.pi * k / 3
            o = box((.145, .026, .003), (.08, 0, 0), NOIR(), 0); o.rotation_euler = (R(14), 0, 0)
            bpy.context.view_layer.update()
            o.matrix_world = Matrix.Translation(Vector((c[0], c[1], .075))) @ Matrix.Rotation(a, 4, 'Z') @ o.matrix_world
            bl.append(o)
        bpy.ops.object.select_all(action='DESELECT')
        for o in bl: o.select_set(True)
        bpy.context.view_layer.objects.active = bl[0]; 
        for o in bl: o.modifiers.clear()
        bpy.ops.object.join(); o = bpy.context.object
        bpy.context.scene.cursor.location = (c[0], c[1], .075); bpy.ops.object.origin_set(type='ORIGIN_CURSOR')
        parts[f'helice_{i}'] = o
    for s in (-1, 1): cyl(.013, .2, (s * .06, .2, -.045), ACIER(), 'Y', n=12); tube([(s * .1, -.1, -.05), (s * .15, -.12, -.16), (s * .15, .06, -.17)], .008, NOIR(), 6)
    box((.02, .03, .012), (0, -.31, .03), LUEUR(), .003)
    save('drone', parts)

# ------------------------------------------------------------------ fourgon blindé d'Hélion
def fourgon():
    reset()
    W = 2.02
    # profil latéral lofté en largeur : (y, z)
    prof = [(-2.62, .42), (-2.66, .8), (-2.62, 2.2), (-2.5, 2.42), (-2.2, 2.5), (.9, 2.5), (1.18, 2.42), (1.42, 2.2), (1.86, 1.42), (2.0, 1.3), (2.56, 1.12), (2.7, .98), (2.74, .6), (2.66, .4)]
    xs = [(-.5, .93, .02), (-.492, .97, .01), (-.46, 1, 0), (0, 1.0, 0), (.46, 1, 0), (.492, .97, .01), (.5, .93, .02)]
    rows = []
    for x, k, dz in xs:
        rows.append([(x * W * (1 if z < 1.3 else 1 - .10 * (z - 1.3) / 1.2), y * (1 if abs(x) < .47 else .985), z - (dz * 2 if z > 2.3 else 0)) for y, z in prof])
    b = loft(rows, SOMBRE())
    for sy in (-1.62, 1.72):
        cut(b, (.45, .45, W + .5), (0, sy, .42), (0, 90, 0), .47)
    b.modifiers.clear(); finish(b, b.data.materials[0], .02, 2)
    # vitrages
    def quad(p, m, off=.012):
        me = bpy.data.meshes.new('q'); me.from_pydata(p, [], [list(range(len(p)))]); o = bpy.data.objects.new('q', me); bpy.context.collection.objects.link(o)
        s = o.modifiers.new('e', 'SOLIDIFY'); s.thickness = off * 2; s.offset = 0; return finish(o, m, 0, smooth=False)
    quad([(-.8, 1.86, 1.46), (.8, 1.86, 1.46), (.74, 1.45, 2.16), (-.74, 1.45, 2.16)], VERRE(), .02)
    for s in (-1, 1):
        x = s * (W / 2 + .0)
        quad([(x * .985, 1.72, 1.45), (x * .92, 1.36, 2.13), (x * .92, .72, 2.13), (x * .985, .72, 1.45)], VERRE(), .02)
        box((.02, .02, 1.75), (s * W / 2 * .98, .6, 1.35), NOIR(), .0)                              # joint de porte
        box((.03, 3.0, .07), (s * W / 2 * 1.0, -.95, 1.12), ORANGE(), .008)                          # filet Hélion
        box((.035, .16, .035), (s * W / 2 * 1.0, .82, 1.28), ACIER(), .01)
        box((.14, .1, .2), (s * (W / 2 + .13), 1.62, 1.58), NOIR(), .03); tube([(s * .97, 1.6, 1.5), (s * 1.1, 1.62, 1.52)], .018, NOIR(), 6)
        box((.34, .05, .14), (s * .72, 2.7, .9), mat('phare', (.9, .9, .85), .1, .1, (1, .94, .8), 2.5), .025, (0, 0, s * -9))
        box((.13, .03, .3), (s * .9, -2.655, .95), mat('feu', (.5, .01, .01), .0, .25, (1, .05, .03), 1.5), .012)
        box((.1, 2.6, .06), (s * .98, .05, .37), NOIR(), .02)
    box((1.1, .05, .2), (0, 2.72, .74), NOIR(), .02)
    for i in range(4): box((1.02, .03, .014), (0, 2.75, .67 + i * .045), ACIER(), .003)
    box((1.96, .16, .22), (0, 2.68, .47), NOIR(), .05); box((1.96, .14, .2), (0, -2.66, .46), NOIR(), .05)
    box((.018, .03, 1.75), (0, -2.66, 1.4), NOIR(), 0); box((.05, .04, .5), (.1, -2.68, 1.25), ACIER(), .01)
    box((1.3, 1.6, .1), (0, -.9, 2.53), NOIR(), .04); cyl(.24, .12, (0, .3, 2.54), ACIER())
    for s in (-1, 1): box((.3, .14, .08), (s * .4, 1.0, 2.52), LUEUR(), .03)
    save('fourgon_caisse')
    # roue séparée
    reset()
    rg = []
    for x, r in ((-.13, .3), (-.13, .36), (-.11, .4), (-.07, .415), (.07, .415), (.11, .4), (.13, .36), (.13, .3)):
        rg.append([(x, math.cos(a) * r, math.sin(a) * r) for a in [2 * math.pi * k / 32 for k in range(32)]])
    loft(rg, NOIR(), caps=False)
    cyl(.27, .2, (0, 0, 0), ACIER(), 'X', n=28)
    for s in (-1, 1):
        cyl(.07, .03, (s * .115, 0, 0), SOMBRE(), 'X')
        for k in range(8):
            a = 2 * math.pi * k / 8; cyl(.035, .012, (s * .101, math.cos(a) * .18, math.sin(a) * .18), NOIR(), 'X', n=12, bevel=0)
    save('fourgon_roue')

# ------------------------------------------------------------------ décors de mission
def caisse():
    reset()
    b = box((1.1, .72, .62), (0, 0, .34), SOMBRE(), .05, seg=3)
    for s in (-1, 1):
        box((.09, .76, .66), (s * .34, 0, .34), ACIER(), .02)
        tube([(s * .56, -.14, .4), (s * .62, -.12, .42), (s * .62, .12, .42), (s * .56, .14, .4)], .014, NOIR(), 6)
        for t in (-1, 1): box((.1, .1, .06), (s * .44, t * .26, .03), NOIR(), .015)
    box((.5, .03, .1), (0, .37, .42), ORANGE(), .01); box((.3, .02, .02), (0, .39, .28), LUEUR(), .004); box((.3, .02, .02), (0, -.37, .28), LUEUR(), .004)
    box((1.0, .02, .012), (0, .362, .5), NOIR(), 0)
    save('caisse')

def terminal():
    reset()
    box((.62, .4, .06), (0, 0, .03), NOIR(), .02)
    box((.44, .24, .9), (0, 0, .5), SOMBRE(), .04, taper=(.9, .85))
    box((.66, .06, .42), (0, .06, 1.14), SOMBRE(), .03, (22, 0, 0))
    box((.58, .012, .34), (0, .098, 1.15), mat('ecran', (.02, .1, .14), 0, .2, (.12, .55, .75), .55), .006, (22, 0, 0))
    box((.5, .2, .03), (0, .19, .93), NOIR(), .01, (-10, 0, 0))
    for i in range(3): cyl(.02, .02, (-.15 + i * .15, .23, .945), LUEUR(), n=14)
    tube([(.15, -.1, .2), (.3, -.2, .06), (.5, -.3, .03)], .02, NOIR(), 8)
    save('terminal')

def vanne():
    reset()
    box((.9, .22, 1.5), (0, 0, .75), mat('gris', (.3, .32, .33), .3, .55), .04)
    parts = {}
    for x in (-.25, .25): cyl(.07, 1.7, (x, .2, .85), ACIER(), n=20); torus(.085, .02, (x, .2, 1.3), SOMBRE()); torus(.085, .02, (x, .2, .4), SOMBRE())
    cyl(.09, .22, (0, .22, .95), SOMBRE(), 'Y'); tube([(-.25, .2, .95), (.25, .2, .95)], .05, ACIER(), 8)
    cyl(.05, .1, (.0, .16, 1.32), BLANC(), 'Y'); 
    w = torus(.17, .02, (0, .4, .95), ORANGE(), (90, 0, 0)); ob = [w]
    for k in range(3):
        a = math.pi * k / 3; o = cyl(.012, .34, (0, .4, .95), ORANGE(), rot=(0, math.degrees(a), 0), n=10, bevel=0); ob.append(o)
    ob.append(cyl(.03, .1, (0, .37, .95), ACIER(), 'Y', n=16))
    bpy.ops.object.select_all(action='DESELECT')
    for o in ob:
        bpy.context.view_layer.objects.active = o; o.select_set(True)
        for md in list(o.modifiers): bpy.ops.object.modifier_apply(modifier=md.name)
    bpy.ops.object.join(); o = bpy.context.object
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    bpy.context.scene.cursor.location = (0, .4, .95); bpy.ops.object.origin_set(type='ORIGIN_CURSOR')
    parts['volant'] = o
    save('vanne', parts)

def relais():
    reset()
    cyl(.55, .12, (0, 0, .06), SOMBRE(), n=36, bevel=.02)
    for k in range(3):
        a = 2 * math.pi * k / 3; c, s = math.cos(a), math.sin(a)
        tube([(c * .5, s * .5, .1), (c * .3, s * .3, .9), (c * .16, s * .16, 2.0)], .035, ACIER(), 8)
    cyl(.13, 1.9, (0, 0, 1.05), SOMBRE(), n=24, r2=.09)
    for i in range(5): torus(.17 - i * .012, .018, (0, 0, .6 + i * .28), BLEU() if i % 2 else ACIER(), n=28)
    ball(.2, (0, 0, 2.25), VERRE()); ball(.12, (0, 0, 2.25), BLEU())
    for k in range(3):
        a = 2 * math.pi * k / 3 + .5; tube([(math.cos(a) * .1, math.sin(a) * .1, 2.0), (math.cos(a) * .3, math.sin(a) * .3, 2.2), (math.cos(a) * .2, math.sin(a) * .2, 2.55)], .018, ACIER(), 6)
    save('relais')

def refroidisseur():
    reset()
    box((1.5, 1.5, .16), (0, 0, .08), NOIR(), .05)
    cyl(.55, 1.5, (0, 0, .95), BLANC(), n=40, bevel=.05)
    for z in (.4, .95, 1.5): torus(.57, .035, (0, 0, z), ACIER(), n=40)
    for k in range(4):
        a = math.pi / 2 * k + math.pi / 4; c, s = math.cos(a), math.sin(a)
        cyl(.1, 1.2, (c * .78, s * .78, .75), ACIER(), n=18, bevel=.03)
        tube([(c * .78, s * .78, 1.35), (c * .75, s * .75, 1.6), (c * .5, s * .5, 1.65)], .035, NOIR(), 8)
    cyl(.42, .35, (0, 0, 1.85), SOMBRE(), n=32, r2=.3); cyl(.27, .06, (0, 0, 2.04), BLEU(), n=32)
    for k in range(6): a = math.pi / 3 * k; box((.05, .03, .5), (math.cos(a) * .56, math.sin(a) * .56, .95), BLEU(), .01, (0, 0, math.degrees(a) + 90))
    save('refroidisseur')

def generatrice():
    reset()
    box((2.4, 1.2, .18), (0, 0, .12), NOIR(), .04)
    box((1.5, 1.1, 1.05), (-.38, 0, .75), ORANGE(), .07, seg=3)
    for i in range(7): box((1.1, .02, .05), (-.38, .555, .45 + i * .09), NOIR(), .008); box((1.1, .02, .05), (-.38, -.555, .45 + i * .09), NOIR(), .008)
    cyl(.42, .72, (.78, 0, .72), ACIER(), 'X', n=32, bevel=.03)
    for i in range(5): torus(.43, .018, (.55 + i * .11, 0, .72), SOMBRE(), (0, 90, 0))
    tube([(-.8, .3, 1.25), (-.8, .3, 1.65), (-.95, .3, 1.8)], .06, ACIER(), 10)
    box((.4, .06, .34), (-.0, .57, .95), SOMBRE(), .02); box((.24, .02, .12), (0, .61, 1.0), mat('ecran', (.02, .1, .14), 0, .2, (.2, .9, .5), .55), .004)
    save('generatrice')

def etai():
    reset()
    box((.5, .5, .05), (0, 0, .025), ACIER(), .01); cyl(.085, 1.7, (0, 0, .9), ORANGE(), n=24); cyl(.06, 1.5, (0, 0, 2.3), ACIER(), n=24)
    torus(.1, .03, (0, 0, 1.72), SOMBRE()); tube([(-.24, 0, 1.6), (.24, 0, 1.6)], .016, ACIER(), 6); box((.6, .36, .07), (0, 0, 3.06), ACIER(), .012)
    for s in (-1, 1): box((.02, .2, .22), (s * .1, 0, .15), ACIER(), .004)
    save('etai')

def poutrelles():
    reset()
    random.seed(4)
    for i in range(6):
        x = (i % 3 - 1) * .34; z = .17 + (i // 3) * .34
        for dz in (-.12, .12): box((.28, 5.0 + random.uniform(-.2, .2), .03), (x, random.uniform(-.1, .1), z + dz), mat('rouille', (.24, .1, .05), .5, .7), .005)
        box((.025, 5.0, .22), (x, 0, z), mat('rouille', (.24, .1, .05), .5, .7), .004)
    for y in (-1.6, 1.6): tube([(-.56, y, .0), (-.56, y, .7), (.56, y, .7), (.56, y, .0)], .025, NOIR(), 6, True); tube([(0, y, .7), (0, 0, 2.6)], .018, ACIER(), 6)
    torus(.13, .03, (0, 0, 2.7), ACIER(), (90, 0, 0))
    save('poutrelles')

def fragment():
    reset()
    random.seed(9)
    pts = [(-.13, .0, -.2), (.12, -.02, -.16), (.17, .03, .04), (.05, .01, .22), (-.12, .03, .13)]
    front = [(x, y + .045 - .9 * (x * x + z * z) * .6, z) for x, y, z in pts]; mid = [(x * .8, y + .06, z * .8) for x, y, z in pts]
    loft([[(x, y, z) for x, y, z in pts], front, mid], SOMBRE(), .006)
    tube([(-.09, .062, -.12), (-.02, .075, .0), (-.05, .066, .1)], .006, BLEU(), 6); tube([(-.02, .075, .0), (.09, .06, .03)], .006, BLEU(), 6)
    save('fragment')

def tablette():
    reset()
    box((.2, .02, .28), (0, 0, 0), NOIR(), .01); box((.18, .006, .24), (0, .011, .004), mat('ecran', (.03, .12, .16), 0, .15, (.2, .7, .85), 1.8), .003)
    box((.21, .026, .03), (0, 0, -.128), ORANGE(), .006)
    save('tablette')

def chat():
    reset()
    f = mat('poil', (.42, .19, .07), 0, .95); w = mat('poil_clair', (.75, .66, .55), 0, .95); eye = mat('oeil', (.35, .6, .1), 0, .1); n = NOIR()
    # chat assis : corps en anneaux
    rg = []
    for t, y, z, rx, ry in ((0, -.05, .01, .085, .11), (.2, -.05, .06, .1, .125), (.45, -.02, .14, .088, .1), (.7, .02, .22, .066, .07), (.9, .045, .28, .05, .052), (1, .05, .31, .044, .045)):
        rg.append([(math.cos(a) * rx, y + math.sin(a) * ry, z) for a in [2 * math.pi * k / 20 for k in range(20)]])
    loft(rg, f, sub=1)
    ball(.06, (0, .075, .345), f, (1.05, 1.0, .92)); ball(.03, (0, .125, .325), w, (1.1, .9, .75)); ball(.045, (0, .085, .2), w, (.8, .5, 1.5))
    ball(.007, (0, .153, .333), mat('nez', (.5, .16, .14), 0, .5))
    for s in (-1, 1):
        cyl(.024, .055, (s * .037, .065, .41), f, r2=.003, n=10, bevel=0, rot=(0, s * 14, 0))
        ball(.0115, (s * .026, .124, .355), eye); ball(.006, (s * .027, .1335, .355), n, (.6, .6, 1.2))
        tube([(s * .04, .055, .2), (s * .042, .085, .1), (s * .042, .1, .02)], .02, f, 8); ball(.024, (s * .042, .115, .014), w, (1, 1.4, .6))
        ball(.055, (s * .075, -.03, .06), f, (.7, 1.3, 1.0)); ball(.024, (s * .09, .05, .014), w, (1, 1.7, .6))
        for k in (-1, 0, 1): tube([(s * .02, .145, .325), (s * .085, .15, .325 + k * .014)], .0008, w, 4)
    tube([(0, -.16, .03), (.11, -.17, .025), (.17, -.07, .025), (.15, .04, .03)], .017, f, 8)
    save('chat')

def bombonne():
    reset()
    cyl(.16, .7, (0, 0, .42), ORANGE(), n=28, bevel=.06); cyl(.05, .1, (0, 0, .82), ACIER(), n=18); torus(.17, .02, (0, 0, .06), NOIR()); torus(.09, .012, (0, 0, .86), ACIER())
    save('bonbonne')

def extincteur_prise():
    reset()
    # console de badge : borne murale
    box((.16, .06, .26), (0, 0, 0), SOMBRE(), .02); box((.12, .012, .1), (0, .033, .05), mat('ecran', (.02, .1, .14), 0, .2, (.12, .55, .75), .55), .004)
    box((.1, .012, .05), (0, .034, -.06), LUEUR(), .004)
    save('borne')

for f in (fusil, pistolet, casque, exo_torse, exo_gant, exo_botte, drone, fourgon, caisse, terminal, vanne, relais, refroidisseur, generatrice, etai, poutrelles, fragment, tablette, chat, bombonne, extincteur_prise):
    if len(sys.argv) < 3 or f.__name__ in sys.argv[2:]: f()
