"""Modèle les pièces solides des effets dans Blender (module bpy) : python modeles.py sortie.glb
bloc_1..3 gravats, dalle éclat de chaussée, cristal, tesson, tole, poutrelle, tuyau, drone."""
import bpy, bmesh, sys, math, random
from mathutils import Vector, Matrix, noise
bpy.ops.wm.read_factory_settings(use_empty=True)
random.seed(5)
def objet(nom, bm, mat="matiere", lisse=False, teinte=(1, 1, 1, 1)):
    me = bpy.data.meshes.new(nom); 
    if not bm.loops.layers.color.get("Col"):
        c = bm.loops.layers.color.new("Col")
        for f in bm.faces:
            for l in f.loops: l[c] = teinte
    if not bm.loops.layers.uv: 
        u = bm.loops.layers.uv.new("UVMap")
        for f in bm.faces:
            n = f.normal; a = max(range(3), key=lambda i: abs(n[i])); i, j = [(1, 2), (0, 2), (0, 1)][a]
            for l in f.loops: l[u].uv = (l.vert.co[i], l.vert.co[j])
    bm.to_mesh(me); bm.free(); o = bpy.data.objects.new(nom, me); bpy.context.collection.objects.link(o)
    m = bpy.data.materials.get(mat) or bpy.data.materials.new(mat); m.use_nodes = True; me.materials.append(m)
    for p in me.polygons: p.use_smooth = lisse
    return o
def bloc(nom, plat=1., n=22, r=.5, graine=0):
    random.seed(graine); bm = bmesh.new()
    for _ in range(n):
        d = Vector([random.gauss(0, 1) for _ in range(3)]).normalized(); q = max(abs(c) for c in d); d = d*(.55+.45/q*.6)*r*random.uniform(.78, 1.06); d.z *= plat; bm.verts.new(d)
    h = bmesh.ops.convex_hull(bm, input=bm.verts); bmesh.ops.delete(bm, geom=list({v for v in h["geom_interior"] if isinstance(v, bmesh.types.BMVert)}), context="VERTS")
    bmesh.ops.dissolve_limit(bm, angle_limit=.18, verts=bm.verts, edges=bm.edges)
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=.022, segments=1, affect="EDGES", profile=.5)
    bmesh.ops.triangulate(bm, faces=bm.faces); bmesh.ops.subdivide_edges(bm, edges=[e for e in bm.edges if e.calc_length() > .30], cuts=1)
    for v in bm.verts: v.co += noise.noise_vector(v.co*5.3+Vector((graine,)*3))*.035*r*2*Vector((1, 1, plat)).length/1.7
    bmesh.ops.triangulate(bm, faces=bm.faces); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); return objet(nom, bm, "beton")
for i, g in enumerate((3, 14, 27)): bloc(f"bloc_{i+1}", 1. if i else .7, 18+4*i, graine=g)
# dalle brisée : dessus plan, tranche déchiquetée
random.seed(8); bm = bmesh.new(); k = 13; haut = []; bas = []
for i in range(k):
    a = i*2*math.pi/k; r = .5*random.uniform(.72, 1.05); haut.append(bm.verts.new((math.cos(a)*r, math.sin(a)*r, .06))); r *= random.uniform(.78, 1.08); bas.append(bm.verts.new((math.cos(a)*r, math.sin(a)*r, -.09*random.uniform(.6, 1.2))))
c = bm.verts.new((0, 0, -.12)); bm.faces.new(haut)
for i in range(k):
    j = (i+1) % k; m1 = bm.verts.new((haut[i].co+haut[j].co+bas[i].co+bas[j].co)/4*random.uniform(.9, 1.06))
    for a, b in ((haut[j], haut[i]), (haut[i], bas[i]), (bas[i], bas[j]), (bas[j], haut[j])): bm.faces.new((a, b, m1))
    bm.faces.new((bas[j], bas[i], c))
bmesh.ops.triangulate(bm, faces=bm.faces); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); objet("dalle", bm, "beton")
# cristal : prisme hexagonal irrégulier, pointe biseautée ; axe +Z blender = +Y Godot ; UV.y = hauteur
random.seed(3); bm = bmesh.new(); anneaux = []; k = 6
ra = [random.uniform(.78, 1.12) for _ in range(k)]; an = [i*2*math.pi/k+random.uniform(-.2, .2) for i in range(k)]
for z, s in ((-.05, 1.), (.30, .93), (.66, .72), (.84, .52)):
    anneaux.append([bm.verts.new((math.cos(an[i])*ra[i]*s, math.sin(an[i])*ra[i]*s, z+(.07*math.sin(i*2.1) if z > .5 else 0))) for i in range(k)])
p = [bm.verts.new((.12, .02, 1.)), bm.verts.new((-.10, -.05, .96))]
for a, b in zip(anneaux, anneaux[1:]):
    for i in range(k): bm.faces.new((a[i], a[(i+1) % k], b[(i+1) % k], b[i]))
h = anneaux[-1]
for i in range(k):
    q = p[0] if math.cos(an[i]+.5) > 0 else p[1]; q2 = p[0] if math.cos(an[(i+1) % k]+.5) > 0 else p[1]
    bm.faces.new((h[i], h[(i+1) % k], q2)) if q == q2 else (bm.faces.new((h[i], h[(i+1) % k], q2)), bm.faces.new((h[i], q2, q)))
bmesh.ops.bevel(bm, geom=[e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > .4], offset=.035, segments=1, affect="EDGES")
bmesh.ops.triangulate(bm, faces=bm.faces); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); u = bm.loops.layers.uv.new("UVMap")
for f in bm.faces:
    for l in f.loops: l[u].uv = (l.vert.co.x*.5+.5, 1-l.vert.co.z)
objet("cristal", bm, "glace")
# tesson
bm = bmesh.new(); v = [bm.verts.new(c) for c in ((-.5, -.3, .012), (.45, -.38, .012), (.18, .5, .012), (-.22, .32, .012))]; w = [bm.verts.new((q.co.x*.97, q.co.y*.97, -.012)) for q in v]
bm.faces.new(v); bm.faces.new(w[::-1]); [bm.faces.new((v[i], w[i], w[(i+1) % 4], v[(i+1) % 4])) for i in range(4)]
bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bmesh.ops.triangulate(bm, faces=bm.faces); objet("tesson", bm, "verre")
def solide(bm, e):
    g = bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=e); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
# tôle arrachée, pliée, bord déchiré, nervures
random.seed(12); bm = bmesh.new(); bmesh.ops.create_grid(bm, x_segments=13, y_segments=9, size=.5)
for q in bm.verts:
    x, y = q.co.x, q.co.y; bord = max(abs(x), abs(y)) > .49
    q.co.x = x*1.35; q.co.z = .16*math.sin(x*3.4+.6)*(1+.8*y)+.10*max(0, x-.18)**1.2*4*(y+.4)+.018*math.cos(y*44)*(1-abs(x))+.03*noise.noise(Vector((x*5, y*5, 1)))
    if bord: q.co.x *= random.uniform(.86, 1.03); q.co.y *= random.uniform(.84, 1.05); q.co.z += random.uniform(-.05, .05)
solide(bm, .012); bmesh.ops.triangulate(bm, faces=bm.faces); objet("tole", bm, "acier", False)
# poutrelle en I tordue
def profil(pts, z0, z1, n, tord, nom, mat="acier"):
    bm = bmesh.new(); an = []
    for i in range(n+1):
        t = i/n; z = z0+(z1-z0)*t; a = tord*(t-.5)**2*3; b = .16*(t-.5)**2*tord
        an.append([bm.verts.new((x*math.cos(a)-y*math.sin(a)+b, x*math.sin(a)+y*math.cos(a), z+(random.uniform(-.05, .05) if i in (0, n) else 0))) for x, y in pts])
    m = len(pts)
    for a, b in zip(an, an[1:]):
        for i in range(m): bm.faces.new((a[i], a[(i+1) % m], b[(i+1) % m], b[i]))
    for a in (an[0], an[-1]): bm.faces.new(a)
    bmesh.ops.triangulate(bm, faces=bm.faces); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); return objet(nom, bm, mat)
e, l, h = .012, .085, .12
profil([(-l, -h), (l, -h), (l, -h+2*e), (e, -h+2*e), (e, h-2*e), (l, h-2*e), (l, h), (-l, h), (-l, h-2*e), (-e, h-2*e), (-e, -h+2*e), (-l, -h+2*e)], -.75, .75, 9, .7, "poutrelle")
profil([(.055*math.cos(i*math.pi/5), .055*math.sin(i*math.pi/5)) for i in range(10)], -.6, .6, 8, 1.5, "tuyau")
# drone : cellule blindée, quatre tuyères carénées, tourelle à capteur, canon ; avant = +Y blender (= -Z Godot)
bm = bmesh.new(); col = bm.loops.layers.color.new("Col"); uv = bm.loops.layers.uv.new("UVMap"); uv2 = bm.loops.layers.uv.new("moyeu")
def peint(faces, c, moyeu=None):
    for f in faces:
        for q in f.loops: q[col] = c; q[uv].uv = (q.vert.co.x*2, q.vert.co.y*2); q[uv2].uv = moyeu or (0, 0)
def ajout(fn, mat, c, moyeu=None, chanf=0., **k):
    av = set(bm.faces); r = fn(bm, matrix=mat, **k); n = [f for f in bm.faces if f not in av]
    if chanf:
        ar = list({e for f in n for e in f.edges}); av2 = set(bm.faces)-set(n); bmesh.ops.bevel(bm, geom=ar, offset=chanf, segments=1, affect="EDGES"); n = [f for f in bm.faces if f not in av2]
    peint(n, c, moyeu); return n
T = Matrix.Translation; S = lambda x, y, z: Matrix.Diagonal((x, y, z, 1)); Rx = lambda a: Matrix.Rotation(a, 4, "X"); Rz = lambda a: Matrix.Rotation(a, 4, "Z"); Ry = lambda a: Matrix.Rotation(a, 4, "Y")
gris, sombre, jaune = (.17, .18, .20, 1), (.045, .047, .055, 1), (.55, .30, .05, 1)
cube = bmesh.ops.create_cube
corps = ajout(cube, S(.26, .44, .11), gris, chanf=.028, size=1)
for v in {v for f in corps for v in f.verts}:
    if v.co.y > .1: v.co.x *= .62; v.co.z = v.co.z*.72-.012
    if v.co.y < -.15: v.co.z *= .8
ajout(cube, T((0, -.04, .062)) @ S(.15, .24, .03), sombre, chanf=.01, size=1); ajout(cube, T((0, -.205, .02)) @ S(.17, .05, .07), sombre, chanf=.01, size=1)
for s in (-1, 1):
    ajout(cube, T((s*.075, -.02, .082)) @ S(.018, .17, .012), jaune, size=1)
    ajout(cube, T((s*.10, .06, -.065)) @ S(.05, .15, .03), sombre, chanf=.008, size=1)
    ajout(bmesh.ops.create_cone, T((s*.10, .20, -.066)) @ Rx(math.pi/2), sombre, cap_ends=True, segments=8, radius1=.013, radius2=.011, depth=.22)
    for d in (-1, 1):
        cx, cy = s*.30, .06+d*.22
        ajout(cube, T((s*.19, .03+d*.13, .012)) @ Rz(math.atan2(d*.17, s*.2)) @ S(.22, .035, .024), gris, chanf=.006, size=1)
        n = 18; R = [(.125, -.028), (.140, -.024), (.146, .012), (.136, .034), (.122, .028), (.118, .0)]; an = [[bm.verts.new((cx+math.cos(i*2*math.pi/n)*r, cy+math.sin(i*2*math.pi/n)*r, z)) for r, z in R] for i in range(n)]; f = []
        for i in range(n):
            for j in range(6): f.append(bm.faces.new((an[i][j], an[i][(j+1) % 6], an[(i+1) % n][(j+1) % 6], an[(i+1) % n][j])))
        peint(f, sombre)
        ajout(bmesh.ops.create_cone, T((cx, cy, 0)), gris, cap_ends=True, segments=8, radius1=.026, radius2=.018, depth=.05)
        for b in range(3): ajout(cube, T((cx, cy, .008)) @ Rz(b*2.094) @ T((.066, 0, 0)) @ Rx(.35) @ S(.10, .026, .003), (.02, .02, .022, .5), (cx, cy), size=1)
        for b in range(2): ajout(cube, T((cx, cy, -.018)) @ Rz(b*math.pi/2+.4) @ S(.25, .012, .008), sombre, size=1)
ajout(bmesh.ops.create_uvsphere, T((0, .235, -.025)), sombre, u_segments=14, v_segments=8, radius=.058)
ajout(bmesh.ops.create_cone, T((0, .287, -.027)) @ Rx(-math.pi/2), gris, cap_ends=True, segments=14, radius1=.040, radius2=.034, depth=.02)
ajout(bmesh.ops.create_cone, T((0, .296, -.027)) @ Rx(-math.pi/2), (1, .10, .04, 0), cap_ends=True, segments=14, radius1=.024, radius2=.020, depth=.012)
ajout(cube, T((0, -.10, .115)) @ S(.006, .006, .09), sombre, size=1)
bmesh.ops.triangulate(bm, faces=bm.faces); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); d = objet("drone", bm, "drone")
for m in bpy.data.meshes:
    if m.color_attributes: m.color_attributes.active_color_index = 0; m.color_attributes.render_color_index = 0
for o in bpy.data.objects: print(o.name, len(o.data.polygons), "tris")
bpy.ops.export_scene.gltf(filepath=sys.argv[1], export_format="GLB", export_yup=True, export_vertex_color="ACTIVE", export_all_vertex_colors=True, export_materials="EXPORT", export_tangents=False, export_animations=False)
