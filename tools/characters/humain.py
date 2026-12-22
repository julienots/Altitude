"""Corps humains paramétriques MakeHuman (CC0) : morphologie, squelette canonique, poids, vêtements ajustés.
Lit les données déjà converties de NastyFFM/HumanGenWeb (maillage, cibles, vêtements : CC0). Rien n'est exécuté depuis ce dépôt."""
import json, os, struct
import numpy as np
DATA = os.environ.get('ALT_HUMAINS', '/tmp/claude-0/s/270480241889/scratchpad/persos/HumanGenWeb/data')
SCALE = 0.1
# os MPFB « game_engine » -> noms SkeletonProfileHumanoid de Godot
OS = {'pelvis': 'Hips', 'spine_01': 'Spine', 'spine_02': 'Chest', 'spine_03': 'UpperChest', 'neck_01': 'Neck', 'head': 'Head'}
for s, S in (('l', 'Left'), ('r', 'Right')):
    OS.update({f'clavicle_{s}': S+'Shoulder', f'upperarm_{s}': S+'UpperArm', f'lowerarm_{s}': S+'LowerArm', f'hand_{s}': S+'Hand',
               f'thigh_{s}': S+'UpperLeg', f'calf_{s}': S+'LowerLeg', f'foot_{s}': S+'Foot', f'ball_{s}': S+'Toes'})
    for f, F in (('index', 'Index'), ('middle', 'Middle'), ('ring', 'Ring'), ('pinky', 'Little')):
        for k, K in (('01', 'Proximal'), ('02', 'Intermediate'), ('03', 'Distal')): OS[f'{f}_{k}_{s}'] = S+F+K
    for k, K in (('01', 'Metacarpal'), ('02', 'Proximal'), ('03', 'Distal')): OS[f'thumb_{k}_{s}'] = S+'Thumb'+K
# Hiérarchie canonique (parents d'abord) : 52 os du corps, sans Root/yeux/mâchoire (portés par la tête).
CANON = [('Hips', None), ('Spine', 'Hips'), ('Chest', 'Spine'), ('UpperChest', 'Chest'), ('Neck', 'UpperChest'), ('Head', 'Neck')]
for S in ('Left', 'Right'):
    CANON += [(S+'Shoulder', 'UpperChest'), (S+'UpperArm', S+'Shoulder'), (S+'LowerArm', S+'UpperArm'), (S+'Hand', S+'LowerArm')]
    CANON += [(S+'ThumbMetacarpal', S+'Hand'), (S+'ThumbProximal', S+'ThumbMetacarpal'), (S+'ThumbDistal', S+'ThumbProximal')]
    for F in ('Index', 'Middle', 'Ring', 'Little'):
        CANON += [(S+F+'Proximal', S+'Hand'), (S+F+'Intermediate', S+F+'Proximal'), (S+F+'Distal', S+F+'Intermediate')]
for S in ('Left', 'Right'):
    CANON += [(S+'UpperLeg', 'Hips'), (S+'LowerLeg', S+'UpperLeg'), (S+'Foot', S+'LowerLeg'), (S+'Toes', S+'Foot')]
NOMS = [n for n, _ in CANON]; IDX = {n: i for i, n in enumerate(NOMS)}; PAR = [IDX[p] if p else -1 for _, p in CANON]
MACROS = ['gender', 'age', 'muscle', 'weight', 'height', 'proportions', 'cupsize', 'firmness']
RACES = ['african', 'asian', 'caucasian']

_mi = json.load(open(DATA+'/mesh.json')); _b = open(DATA+'/mesh.bin', 'rb').read(); _o = 0
def _take(t, n):
    global _o
    a = np.frombuffer(_b, t, n, _o); _o += a.nbytes; return a
BASE = _take(np.float32, _mi['vertexCount']*3).reshape(-1, 3).astype(float)
RV = _take(np.uint32, _mi['renderCount']).astype(int); RUV = _take(np.float32, _mi['renderCount']*2).reshape(-1, 2)
QUADS = _take(np.uint32, _mi['quadCornerCount']).reshape(-1, 4).astype(int)
META = json.load(open(DATA+'/targets.json'))
_rig = json.load(open(DATA+'/rigs/game_engine.json'))['bones']
_rb = np.frombuffer(open(DATA+'/rigs/game_engine.bin', 'rb').read(), np.uint8).reshape(-1, 8)
WBASE = np.zeros((len(BASE), len(NOMS)))
for k in range(4):
    for bi, b in enumerate(_rig):
        n = OS.get(b['name'], 'Hips'); m = _rb[:, k] == bi
        WBASE[m, IDX[n]] += _rb[m, 4+k]
WBASE /= np.maximum(WBASE.sum(1, keepdims=True), 1e-9)

def _interp(name, v):
    out = []
    for p in META['macro'][name]['parts']:
        if p['lowest'] < v < p['highest']:
            t = (v-p['lowest'])/(p['highest']-p['lowest'])
            if p.get('low'): out.append((p['low'], 1-t))
            if p.get('high'): out.append((p['high'], t))
    return out

def cibles(macro, details, expr):
    m = {k: .5 for k in MACROS}; m.update({r: 0. for r in RACES}); m.update(macro)
    s = sum(m[r] for r in RACES) or 1
    R = [(r, m[r]/s) for r in RACES]; C = {k: _interp(k, min(max(m[k], .0001), .9999)) for k in MACROS}; out = []
    for r, rw in R:
        for a, aw in C['age']:
            for g, gw in C['gender']: out.append((f'macrodetails/{r}-{g}-{a}', rw*gw*aw))
    for g, gw in C['gender']:
        for a, aw in C['age']:
            for mu, uw in C['muscle']:
                for w, ww in C['weight']:
                    b = f'{g}-{a}-{mu}-{w}'; bw = gw*aw*uw*ww; out.append((f'macrodetails/universal-{b}', bw))
                    for h, hw in C['height']: out.append((f'macrodetails/height/{b}-{h}', bw*hw))
                    for p, pw in C['proportions']: out.append((f'macrodetails/proportions/{b}-{p}', bw*pw))
                    if g == 'female':
                        for cu, cw in C['cupsize']:
                            for f, fw in C['firmness']:
                                if (cu, f) != ('averagecup', 'averagefirmness'): out.append((f'breast/{b}-{cu}-{f}', bw*cw*fw))
    for n, v in details.items(): out.append((n, v))
    for u, v in expr.items():
        for r, rw in R: out.append((f'expression/units/{r}/{u}', v*rw))
    return [(n, w) for n, w in out if abs(w) > 1e-3]

def morphe(macro, details={}, expr={}):
    v = BASE.copy()
    for n, w in cibles(macro, details, expr):
        p = f'{DATA}/targets/{n}.bin'
        if not os.path.exists(p): print('cible absente', n); continue
        b = open(p, 'rb').read(); k = struct.unpack('I', b[:4])[0]
        i = np.frombuffer(b, np.uint16, k, 4).astype(int); d = np.frombuffer(b, np.int16, k*3, 4+2*k).reshape(-1, 3)
        v[i] += d*(w*1e-3)
    return v

class Piece:
    """v (n,3) positions ; f (m,4) quads ; uv par sommet ; w (n,52) poids ; tex chemins."""
    def __init__(s, nom, v, f, uv, w, tex=None, nrm=None, lien=None): s.nom, s.v, s.f, s.uv, s.w, s.tex, s.nrm, s.lien = nom, v, f, uv, w, tex, nrm, lien

class Humain:
    def __init__(s, macro, details={}, expr={}):
        s.brut = morphe(macro, details, expr); s.cache = np.zeros(len(BASE), bool)
        used = np.unique(RV[QUADS]); s.sol = s.brut[used, 1].min(); s.taille = (s.brut[used, 1].max()-s.sol)*SCALE
        s.joints = {OS[b['name']]: s.m(s.brut[b['head']].mean(0)) for b in _rig if b['name'] in OS}
    def m(s, p): return (np.asarray(p)-[0, s.sol, 0])*SCALE
    def ajuste(s, kind, nom, garde_uv=True):
        p = f'{DATA}/eye.json' if kind == 'eye' else f'{DATA}/proxies/{kind}/{nom}.json'
        d = json.load(open(p)); fit = np.array(d['fit']); ids = fit[:, :3].astype(int); ws = fit[:, 3:6]; off = fit[:, 6:9]; sc = np.ones(3)
        for ax, (a, b, ref) in d['scale'].items(): k = 'xyz'.index(ax); sc[k] = abs(s.brut[a, k]-s.brut[b, k])/ref
        v = (s.brut[ids]*ws[:, :, None]).sum(1)+off*sc; mp = np.array(d['map'])
        cw = np.maximum(ws, 0); cw /= np.maximum(cw.sum(1, keepdims=True), 1e-9)
        w = (WBASE[ids]*cw[:, :, None]).sum(1); base = p[:-5]
        for i in range(0, len(d.get('hide') or []), 2): s.cache[d['hide'][i]:d['hide'][i+1]+1] = True
        q = np.array(d['quads']).reshape(-1, 4)
        return Piece(nom, s.m(v)[mp], q, np.array(d['uv']).reshape(-1, 2), w[mp], base+'.webp', base+'_normal.webp' if d.get('normal') else None, mp)
    def corps(s, cache=True):
        q = QUADS
        if cache: q = q[~s.cache[RV[q]].all(1)]
        return Piece('corps', s.m(s.brut)[RV], q, RUV.copy(), WBASE[RV], lien=RV)
