"""Ajustement de la tenue : peau couverte supprimée, tissu décollé du corps, épaules tombantes, ourlets préservés."""
import numpy as np
from scipy.spatial import cKDTree
from humain import NOMS, IDX, PAR
from sources import qmul, qrot, qinv
from maillage import Surf, normales, soude
import squelette as S

def echantillons(s, pas=.008):
    """points répartis sur les triangles, avec la normale lissée"""
    v, n = s.v[s.t], s.n[s.t]; a = np.linalg.norm(np.cross(v[:, 1]-v[:, 0], v[:, 2]-v[:, 0]), axis=1)/2; k = np.maximum(1, np.ceil(np.sqrt(a)*1.5/pas)).astype(int).clip(1, 12); P, N = [], []
    for q in np.unique(k):
        i = np.where(k == q)[0]
        for x in range(q):
            for y in range(q-x):
                b = np.array([(x+1/3)/q, (y+1/3)/q]); b = np.array([b[0], b[1], 1-b.sum()]); P.append(np.einsum('j,ijk->ik', b, v[i])); N.append(np.einsum('j,ijk->ik', b, n[i]))
    P, N = np.concatenate(P), np.concatenate(N); return P, N/np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
def bords(s):
    """sommets des bords libres (coutures UV exclues)"""
    k = soude(s.v); t = k[s.t]; e = np.sort(np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]), 1); u, c = np.unique(e, axis=0, return_counts=True); m = np.zeros(k.max()+1, bool); m[u[c == 1].reshape(-1)] = True; return m[k]
def couverture(b, L, marge=.022, portee=.05, dessous=-.012):
    """(couvert, bien couvert) par sommet du corps : un tissu passe devant lui, à distance des ouvertures (cols, manches, ourlets)"""
    P = np.concatenate([echantillons(s)[0] for s in L]); B = np.concatenate([echantillons_bord(s) for s in L]); t = cKDTree(P); d, i = t.query(b.v, k=24, distance_upper_bound=portee); ok = np.isfinite(d); q = P[np.where(ok, i, 0)]-b.v[:, None]
    h = np.einsum('ijk,ik->ij', q, b.n); l = np.linalg.norm(q-h[..., None]*b.n[:, None], axis=2); c = (ok & (h > dessous) & (l < .010)).any(1); db, _ = cKDTree(B).query(b.v) if len(B) else (np.full(len(b.v), 9.), 0); return c, c & (db > marge)
def echantillons_bord(s):
    k = soude(s.v); t = k[s.t]; e = np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]); r = np.sort(e, 1); u, i, c = np.unique(r, axis=0, return_index=True, return_counts=True); f = np.zeros((k.max()+1, 3)); f[k] = s.v; e = u[c == 1]
    return np.concatenate([f[e[:, 0]]*(1-x)+f[e[:, 1]]*x for x in (0, .33, .66)]) if len(e) else np.zeros((0, 3))
def habille(b, plein, L, jeu=.0045):
    """corps b sans ses parties cachées ; pièces de tissu L écartées de la peau d'au moins jeu"""
    for s in L:
        p, n = echantillons(plein, .010); k = soude(s.v); tr = cKDTree(p); d, i = tr.query(s.v, k=4); h = np.einsum('ijk,ijk->ij', s.v[:, None]-p[i], n[i]); l = np.linalg.norm(s.v[:, None]-p[i]-h[..., None]*n[i], axis=2); h = np.where((l < .02) & (h > -.02), h, 9.).min(1)
        e = np.clip(jeu-h, 0, .012); m = np.zeros(k.max()+1); np.maximum.at(m, k, e); s.v = s.v+n[i[:, 0]]*m[k][:, None]
    c, cc = couverture(b, L); col = (b.w[:, IDX['Neck']] > .12) & couverture(b, L, .05)[1]; cc &= (b.w[:, IDX['Neck']] <= .12) | col; vis = (b.w[:, IDX['Head']] > .6); c &= ~vis; cc &= ~vis; b.v = b.v-b.n*(.0055*c)[:, None]; return b.garde(np.where(~cc[b.t].all(1))[0])

def bras_bas(T, angle=1.52):
    """pose neutre bras le long du corps"""
    G, P = S.fk(S.LR[None], T); G = G[0].copy()
    for c, sg in (('Left', -1), ('Right', 1)):
        q = np.array([0, 0, np.sin(sg*angle/2), np.cos(angle/2)]); sh = np.array([0, 0, np.sin(sg*.05), np.cos(.05)])
        for i, n in enumerate(NOMS):
            if n == c+'Shoulder': G[i] = qmul(sh, G[i])
            elif n.startswith(c) and not any(x in n for x in ('Leg', 'Foot', 'Toes', 'Eye')): G[i] = qmul(q, G[i])
    return S.fk(S.local(G[None]), T)
def depeau(p, w, J, F, G, P):
    """inverse exact de la peau linéaire, sommet par sommet"""
    from scipy.spatial.transform import Rotation as R
    A = np.zeros((len(p), 3, 3)); o = np.zeros((len(p), 3))
    for i, n in enumerate(NOMS):
        M = R.from_quat(qmul(G[i], qinv(F[i]))).as_matrix(); A += w[:, i, None, None]*M; o += w[:, i, None]*(P[i]-M@J[n])
    return np.linalg.solve(A, (p-o)[..., None])[..., 0]
def epaules(L, J, F, T, plein):
    """arrondit le deltoïde dans la pose que l'on voit vraiment (bras baissés), puis reporte la forme dans la pose de liaison"""
    G, P = bras_bas(T); G, P = G[0], P[0]; pb = S.peau(plein.v, plein.w, J, F, G, P); lim = {}
    for c, sg in (('Left', 1), ('Right', -1)):
        a = P[IDX[c+'UpperArm']]; m = (np.abs(pb[:, 1]-a[1]+.075) < .02) & (np.abs(pb[:, 2]-a[2]) < .05) & (plein.w[:, IDX[c+'UpperArm']] > .3); lim[c] = np.quantile((pb[m, 0]-a[0])*sg, .97)
    for s in L:
        p = S.peau(s.v, s.w, J, F, G, P); q = p.copy()
        for c, sg in (('Left', 1), ('Right', -1)):
            a = P[IDX[c+'UpperArm']]; x, y, z = (p[:, 0]-a[0])*sg, p[:, 1]-a[1], p[:, 2]-a[2]; r = np.sqrt(x*x+y*y+.35*z*z); an = np.degrees(np.arctan2(y, x)); R = lim[c]*.98
            k = np.clip((an+35)/35, 0, 1)*np.clip((125-an)/50, 0, 1)*np.clip((.16-np.abs(z))/.05, 0, 1); k = k*k*(3-2*k); e = np.maximum(r-R, 0)*np.where(r < .17, 1, np.clip((.21-r)/.04, 0, 1)); f = 1-k*.84*e/np.maximum(r, 1e-6)
            q[:, 0] = np.where(k > 0, a[0]+x*f*sg, q[:, 0]); q[:, 1] = np.where(k > 0, a[1]+y*f, q[:, 1])
        m = np.abs(q-p).max(1) > 1e-6
        if m.any(): s.v[m] = depeau(q[m], s.w[m], J, F, G, P); s.n = normales(s.v, s.t, soude(s.v))
def pose_sur(x, tissu, jeu=.012):
    """repousse les mèches longues au-dessus du vêtement"""
    p, n = echantillons(tissu, .010); d, i = cKDTree(p).query(x.v, k=3); h = np.einsum('ijk,ijk->ij', x.v[:, None]-p[i], n[i]).min(1); e = np.where((d[:, 0] < .06), np.clip(jeu-h, 0, .06), 0); m = n[i[:, 0]]; k = soude(x.v); q = np.zeros((k.max()+1, 3)); c = np.zeros(k.max()+1); np.add.at(q, k, m*e[:, None]); np.add.at(c, k, 1); x.v = x.v+(q/c[:, None])[k]
def couches(s):
    """vêtement à plusieurs épaisseurs : ce qui passe sous une autre pièce est supprimé, sauf près des ouvertures"""
    from maillage import composantes
    k = soude(s.v); c = composantes(k[s.t], k.max()+1)[k]; ids = [i for i in np.unique(c[s.t[:, 0]]) if (c[s.t[:, 0]] == i).sum() > 60]
    if len(ids) < 2: return s
    f = np.ones(len(s.t), bool); P = {i: s.garde(np.where(c[s.t[:, 0]] == i)[0]) for i in ids}
    for a in ids:
        for b in ids:
            if a >= b: continue
            r = {}
            for x, y in ((a, b), (b, a)): u, w = couverture(P[x], [P[y]], .012, .06, .0002); r[x] = (u.mean(), w)
            x = a if r[a][0] > r[b][0] else b; y = b if x == a else a
            if r[x][0] < .03: continue
            _, w = couverture(P[x], [P[y]], .003, .06, -.014); g = np.where(c[s.t[:, 0]] == x)[0]; f[g[w[P[x].t].all(1)]] = False
    return s.garde(np.where(f)[0])
def sous(x, L, marge=.012):
    """retire de x ce qui disparaît sous L (chaussette sous le pantalon)"""
    _, w = couverture(x, L, marge, .06, -.015); return x.garde(np.where(~w[x.t].all(1))[0])
