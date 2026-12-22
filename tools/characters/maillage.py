"""Assemblage d'un personnage : pièces -> atlas PBR, normales, simplification par niveau, écriture binaire lue par construire.gd."""
import json, os, struct
import numpy as np
from PIL import Image
import meshoptimizer as mo
from humain import NOMS, IDX, Piece
import squelette as S

import ctypes as _c
from meshoptimizer import simplifier as _ms
_z, _f, _u = _c.c_size_t, _c.POINTER(_c.c_float), _c.POINTER(_c.c_uint)
_ms.lib.meshopt_simplifyWithAttributes.argtypes = [_u, _u, _z, _f, _z, _z, _f, _z, _f, _z, _c.POINTER(_c.c_ubyte), _z, _c.c_float, _c.c_uint, _f]; _ms.lib.meshopt_simplifyWithAttributes.restype = _z

def tri(f):
    """Triangule en coupant la diagonale la plus courte n'est pas nécessaire : quads quasi plans."""
    f = np.asarray(f); return f if f.shape[1] == 3 else np.concatenate([f[:, [0, 1, 2]], f[:, [0, 2, 3]]])
def normales(v, t, lien=None):
    """Normales lisses ; lien regroupe les sommets dédoublés aux coutures UV."""
    n = np.cross(v[t[:, 1]]-v[t[:, 0]], v[t[:, 2]]-v[t[:, 0]]); k = lien if lien is not None else np.arange(len(v)); m = k.max()+1; a = np.zeros((m, 3))
    for c in range(3): np.add.at(a, k[t[:, c]], n)
    a = a[k]; l = np.linalg.norm(a, axis=1, keepdims=True); return a/np.maximum(l, 1e-12)
def soude(v, eps=1e-5):
    _, i = np.unique(np.round(v/eps).astype(np.int64), axis=0, return_inverse=True); return i.reshape(-1)

class Surf:
    """Triangles prêts à l'emploi. col : (peau, œil, libre, occultation)."""
    def __init__(s, v, n, uv, w, t, col=None, extra=None):
        s.v, s.n, s.uv, s.w, s.t = v, n, uv, w, np.asarray(t); s.col = col if col is not None else np.tile([0., 0, 0, 1], (len(v), 1)); s.extra = extra or {}
    def garde(s, faces):
        t = s.t[faces]; u, i = np.unique(t, return_inverse=True); return Surf(s.v[u], s.n[u], s.uv[u], s.w[u], i.reshape(-1, 3), s.col[u], {k: x[u] for k, x in s.extra.items()})
def joint(L):
    o = 0; T = []
    for s in L: T.append(s.t+o); o += len(s.v)
    ks = set().union(*[s.extra.keys() for s in L]); ex = {}
    for k in ks:
        d = next(s.extra[k] for s in L if k in s.extra); ex[k] = np.concatenate([s.extra.get(k, np.zeros((len(s.v),)+d.shape[1:])) for s in L])
    return Surf(np.concatenate([s.v for s in L]), np.concatenate([s.n for s in L]), np.concatenate([s.uv for s in L]), np.concatenate([s.w for s in L]), np.concatenate(T), np.concatenate([s.col for s in L]), ex)
def surf(p, col=(0, 0, 0, 1), extra=None):
    t = tri(p.f); return Surf(p.v, normales(p.v, t, p.lien), p.uv, p.w, t, np.tile(np.array(col, float), (len(p.v), 1)), extra)

def simplifie(s, cible, verrou=None, err=1.0, poids_n=.35, poids_uv=.4, grossier=False):
    """meshoptimizer avec attributs ; ne crée aucun sommet, donc UV, poids et normales restent exacts."""
    if len(s.t) <= cible: return s
    v = np.ascontiguousarray(s.v, np.float32); ind = np.ascontiguousarray(s.t.reshape(-1), np.uint32); at = np.ascontiguousarray(np.concatenate([s.n, s.uv], 1), np.float32); out = np.zeros_like(ind)
    lk = None if verrou is None else np.ascontiguousarray(verrou, np.uint8)
    r = mo.simplify_with_attributes(out, ind, v, at, np.array([poids_n]*3+[poids_uv]*2, np.float32), vertex_lock=lk, target_index_count=cible*3, target_error=err)
    t = out[:int(r)].reshape(-1, 3).astype(int)
    if len(t) > cible*1.25:      # topologie trop morcelée : version libre
        r = mo.simplify_with_attributes(out, ind, v, at, np.array([.05]*3+[.0]*2, np.float32), target_index_count=cible*3, target_error=1.0, options=40); t2 = out[:int(r)].reshape(-1, 3).astype(int)
        if len(t2) > cible*.4: t = t2
        if len(t) > cible*1.6 and grossier: 
            _ms.lib.meshopt_simplifySloppy.argtypes = [_u, _u, _z, _f, _z, _z, _z, _c.c_float, _f]; _ms.lib.meshopt_simplifySloppy.restype = _z
            r = mo.simplify_sloppy(out, ind, v, target_index_count=cible*3, target_error=1.0); t3 = out[:int(r)].reshape(-1, 3).astype(int); t = t3 if len(t3) > cible*.3 else t
    k = np.zeros(len(s.t), bool); q = Surf(s.v, s.n, s.uv, s.w, t, s.col, s.extra); return q.garde(np.arange(len(t)))

# ---------------------------------------------------------------- atlas
def composantes(t, n):
    from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
    e = np.concatenate([t[:, [0, 1]], t[:, [1, 2]]]); return connected_components(coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (n, n)), directed=False)[1]
def range_boites(tailles, L):
    """Rangement « shelf-skyline » simple : tailles [(w,h)] -> positions ou None."""
    o = np.argsort([-h for w, h in tailles]); sky = np.zeros(L, int); pos = [None]*len(tailles)
    for i in o:
        w, h = tailles[i]; best = None
        if w > L: return None
        # positions candidates par pas de 4
        for x in range(0, L-w+1, 4):
            y = sky[x:x+w].max()
            if best is None or y < best[1]: best = (x, y)
        x, y = best
        if y+h > L: return None
        sky[x:x+w] = y+h; pos[i] = (x, y)
    return pos
class Tex:
    """Jeu de cartes d'une pièce (images flottantes 0..1, même taille) : a albédo sRVB, n normale, o ORM."""
    def __init__(s, a, n=None, o=None, rug=.8, met=0.): 
        s.a = a; h, w = a.shape[:2]; s.n = n if n is not None else np.tile(np.array([.5, .5, 1.], np.float32), (h, w, 1)); s.o = o if o is not None else np.tile(np.array([1., rug, met], np.float32), (h, w, 1))
def charge(p, taille=None, mode='RGB'):
    im = Image.open(p).convert(mode)
    if taille: im = im.resize((taille, taille), Image.LANCZOS)
    return np.asarray(im, np.float32)/255

def atlas(L, taille, densites, marge=6, fusion=.012):
    """L : [(Surf, Tex)] -> surfaces avec UV d'atlas + cartes assemblées. densites : échelle relative de texels par pièce (ou fonction(surf, sommets)->échelle)."""
    boites = []
    for k, (s, tx) in enumerate(L):
        c = composantes(s.t, len(s.v)); uv = s.uv.copy(); uv[:, 1] = 1-uv[:, 1]; s._c = c; s._uv = uv
        if getattr(tx, 'bloc', False): c[:] = 0      # palette : une seule case
        g = []
        for i in np.unique(c[s.t[:, 0]]):
            m = c == i; b = [*uv[m].min(0), *uv[m].max(0)]; g.append([b, [i]])
        # fusionne les îlots dont les boîtes se recouvrent
        ch = True
        while ch:
            ch = False
            for a in range(len(g)):
                for b in range(a+1, len(g)):
                    A, B = g[a][0], g[b][0]; ix = min(A[2], B[2])-max(A[0], B[0]); iy = min(A[3], B[3])-max(A[1], B[1]); mn = min((A[2]-A[0])*(A[3]-A[1]), (B[2]-B[0])*(B[3]-B[1]))
                    if ix > 0 and iy > 0 and ix*iy > .6*mn: g[a] = [[min(A[0], B[0]), min(A[1], B[1]), max(A[2], B[2]), max(A[3], B[3])], g[a][1]+g[b][1]]; del g[b]; ch = True; break
                if ch: break
        for b, ids in g:
            m = np.isin(c, ids); d = densites[k](s, m) if callable(densites[k]) else densites[k]
            boites.append([k, b, ids, d, np.array([(b[2]-b[0]), (b[3]-b[1])])*max(tx.a.shape[:2])*d])
    lo, hi = .02, 3.
    for _ in range(18):
        e = (lo*hi)**.5; r = range_boites([(max(int(np.ceil(b[4][0]*e)), 1)+2*marge, max(int(np.ceil(b[4][1]*e)), 1)+2*marge) for b in boites], taille)
        if r is None: hi = e
        else: lo = e; pos = r; ech = e
    A = np.zeros((taille, taille, 3), np.float32); N = np.tile(np.array([.5, .5, 1.], np.float32), (taille, taille, 1)); O = np.tile(np.array([1., .8, 0.], np.float32), (taille, taille, 1)); 
    A[:] = np.mean([tx.a.reshape(-1, 3).mean(0) for _, tx in L], 0); sor = [Surf(s.v, s.n, s._uv.copy(), s.w, s.t, s.col, s.extra) for s, _ in L]
    for (k, b, ids, d, wh), (x, y) in zip(boites, pos):
        s, tx = L[k]; H, W = tx.a.shape[:2]; w, h = int(np.ceil(wh[0]*ech)), int(np.ceil(wh[1]*ech)); w = max(w, 1); h = max(h, 1)
        # échantillonnage avec marge pour les mipmaps
        m2 = marge; bx = (b[0]*W-m2*(b[2]-b[0])*W/w, b[1]*H-m2*(b[3]-b[1])*H/h, b[2]*W+m2*(b[2]-b[0])*W/w, b[3]*H+m2*(b[3]-b[1])*H/h)
        for D, X in ((A, tx.a), (N, tx.n), (O, tx.o)):
            if X.shape[:2] != (H, W): X = np.stack([np.asarray(Image.fromarray(X[..., c]).resize((W, H), Image.BILINEAR)) for c in range(3)], -1)
            pad = int(max(0, np.ceil(max(-bx[0], -bx[1], bx[2]-W, bx[3]-H))))+1; Y = np.pad(X, ((pad, pad), (pad, pad), (0, 0)), 'edge') if pad > 1 else X; pp = pad if pad > 1 else 0
            z = np.stack([np.asarray(Image.fromarray(Y[..., c]).resize((w+2*m2, h+2*m2), Image.BOX if W*(b[2]-b[0]) > 1.6*w else Image.BICUBIC, box=tuple(q+pp for q in bx))) for c in range(3)], -1)
            D[y:y+h+2*m2, x:x+w+2*m2] = z
        m = np.isin(s._c, ids); uv = s._uv[m]; sor[k].uv[m] = np.stack([(x+m2+(uv[:, 0]-b[0])/max(b[2]-b[0], 1e-9)*w)/taille, (y+m2+(uv[:, 1]-b[1])/max(b[3]-b[1], 1e-9)*h)/taille], 1)
    print('   atlas', taille, 'îlots', len(boites), 'échelle %.3f' % ech); N = N*2-1; N /= np.linalg.norm(N, axis=2, keepdims=True); return sor, np.clip(A, 0, 1), N*.5+.5, np.clip(O, 0, 1)
def enregistre(a, p, q=92):
    os.makedirs(os.path.dirname(p), exist_ok=True); im = Image.fromarray((np.clip(a, 0, 1)*255+.5).astype(np.uint8)); im.save(p, quality=q, method=6) if p.endswith('.webp') else im.save(p)

# ---------------------------------------------------------------- écriture
def tangentes(s):
    v, uv, t = s.v, s.uv, s.t; e1 = v[t[:, 1]]-v[t[:, 0]]; e2 = v[t[:, 2]]-v[t[:, 0]]; d1 = uv[t[:, 1]]-uv[t[:, 0]]; d2 = uv[t[:, 2]]-uv[t[:, 0]]; r = d1[:, 0]*d2[:, 1]-d2[:, 0]*d1[:, 1]; r = np.where(np.abs(r) < 1e-12, 1e-12, r)
    T = (e1*d2[:, 1:2]-e2*d1[:, 1:2])/r[:, None]; B = (e2*d1[:, :1]-e1*d2[:, :1])/r[:, None]; a = np.zeros_like(v); b = np.zeros_like(v); ar = np.linalg.norm(np.cross(e1, e2), axis=1)[:, None]
    T = T/np.maximum(np.linalg.norm(T, axis=1, keepdims=True), 1e-12)*ar; B = B/np.maximum(np.linalg.norm(B, axis=1, keepdims=True), 1e-12)*ar
    for c in range(3): np.add.at(a, t[:, c], T); np.add.at(b, t[:, c], B)
    a = a-s.n*np.sum(a*s.n, 1, keepdims=True); l = np.linalg.norm(a, axis=1, keepdims=True); alt = np.cross(s.n, [0, 1., .01]); a = np.where(l > 1e-9, a/np.maximum(l, 1e-12), alt/np.maximum(np.linalg.norm(alt, axis=1, keepdims=True), 1e-9)); h = np.sign(np.sum(np.cross(s.n, a)*b, 1)); h[h == 0] = 1; return np.concatenate([a, h[:, None]], 1)
class Ecrivain:
    """un .bin (flottants/entiers) + un .json décrivant maillages, squelette et liaisons."""
    def __init__(s): s.b = bytearray(); s.d = {'maillages': []}
    def pose(s, a, t):
        o = len(s.b); a = np.ascontiguousarray(a, t); s.b += a.tobytes(); return [o, int(a.size)]
    def maillage(s, nom, lod, surfs, noms, bind, formes=()):
        """surfs : [(matériau, Surf)] ; noms : os utilisés dans l'ordre ; bind : inverses des poses de liaison (n,3,4)."""
        M = {'nom': nom, 'lod': lod, 'os': noms, 'bind': s.pose(bind, np.float32), 'formes': list(formes), 'surfaces': []}
        for mat, q in surfs:
            o = np.argsort(-q.w, axis=1)[:, :4]; w = np.take_along_axis(q.w, o, 1); w[w < .004] = 0; w /= w.sum(1, keepdims=True); D = {'mat': mat, 'n': len(q.v), 'v': s.pose(q.v, np.float32), 'no': s.pose(q.n, np.float32), 'ta': s.pose(tangentes(q), np.float32), 'uv': s.pose(q.uv, np.float32), 'co': s.pose(q.col, np.float32), 'os': s.pose(o, np.int32), 'po': s.pose(w, np.float32), 't': s.pose(q.t[:, [0, 2, 1]], np.int32)}
            if 'repos' in q.extra: D['repos'] = s.pose(q.extra['repos'], np.float32)
            D['formes'] = [[s.pose(q.v+q.extra[f], np.float32), s.pose(q.n+q.extra.get(f+'_n', 0), np.float32)] for f in formes if f in q.extra]
            M['surfaces'].append(D)
        s.d['maillages'].append(M); print('   ', nom, 'lod', lod, [(m, len(q.t), len(q.v)) for m, q in surfs])
    def fin(s, p):
        os.makedirs(os.path.dirname(p), exist_ok=True); open(p+'.bin', 'wb').write(s.b); json.dump(s.d, open(p+'.json', 'w'))
def liaisons(J, F, noms):
    """Inverse de la pose de liaison de chaque os (3x4, lignes)."""
    o = []
    for n in noms:
        R = S.q2m(F[IDX[n]][None])[0] if n in IDX else np.eye(3); p = J[n]; o.append(np.concatenate([R.T, (-R.T@p)[:, None]], 1))
    return np.array(o)
