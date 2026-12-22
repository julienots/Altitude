"""Costumes des antagonistes : pièces moulées sur le corps, cuisson procédurale 3D vers l'atlas, mécanique et cristaux.
Le canal rouge de l'ORM porte ici 1 - lueur."""
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import map_coordinates, gaussian_filter as gf, distance_transform_edt
from scipy.spatial import cKDTree
from maillage import Surf, Tex, joint, normales, surf, composantes
from humain import NOMS, IDX
_vol = np.random.default_rng(7).random((64, 64, 64)).astype(np.float32)
def bruit(P, f, o=4):
    r = 0; a = 1; t = 0
    for i in range(o): r = r+a*map_coordinates(_vol, ((P*f*2**i+i*17.3)*1.).reshape(-1, 3).T, order=1, mode='grid-wrap').reshape(P.shape[:-1]); t += a; a *= .5
    return r/t
def cellules(P, pas, g=1, alea=.9):
    """(distance au bord de cellule, numéro) d'un pavage de Voronoï 3D de maille pas"""
    q = P.reshape(-1, 3)/pas; lo, hi = np.floor(q.min(0)).astype(int)-1, np.ceil(q.max(0)).astype(int)+2; G = np.stack(np.meshgrid(*[np.arange(a, b) for a, b in zip(lo, hi)], indexing='ij'), -1).reshape(-1, 3); r = np.random.default_rng(g); C = G+.5+(r.random(G.shape)-.5)*alea
    d, i = cKDTree(C).query(q, k=2); return ((d[:, 1]-d[:, 0])*pas).reshape(P.shape[:-1]), i[:, 0].reshape(P.shape[:-1])
def rampe(x, a, b): t = np.clip((x-a)/(b-a), 0, 1); return t*t*(3-2*t)
def cuire(s, fn, t=1024, relief=1.):
    """évalue fn(P, N, W) en chaque texel couvert -> Tex. fn renvoie albédo, hauteur (m), rugosité, métal, lueur."""
    uv = np.stack([s.uv[:, 0], 1-s.uv[:, 1]], 1)*t; im = Image.new('I', (t, t), -1); d = ImageDraw.Draw(im)
    for k, f in enumerate(s.t): d.polygon([tuple(uv[i]) for i in f], fill=k, outline=k)
    I = np.asarray(im); m = I >= 0; ix = distance_transform_edt(~m, return_distances=False, return_indices=True); y, x = np.nonzero(m); f = s.t[I[m]]; a, b, c = uv[f[:, 0]], uv[f[:, 1]], uv[f[:, 2]]; p = np.stack([x+.5, y+.5], 1)
    D = (b[:, 0]-a[:, 0])*(c[:, 1]-a[:, 1])-(c[:, 0]-a[:, 0])*(b[:, 1]-a[:, 1]); D = np.where(np.abs(D) < 1e-9, 1e-9, D); u = ((p[:, 0]-a[:, 0])*(c[:, 1]-a[:, 1])-(c[:, 0]-a[:, 0])*(p[:, 1]-a[:, 1]))/D; v = ((b[:, 0]-a[:, 0])*(p[:, 1]-a[:, 1])-(p[:, 0]-a[:, 0])*(b[:, 1]-a[:, 1]))/D; u, v = np.clip(u, -.5, 1.5), np.clip(v, -.5, 1.5); B = np.stack([1-u-v, u, v], 1)[..., None]
    al, h, ru, me, lu = fn((s.v[f]*B).sum(1), (s.n[f]*B).sum(1), (s.w[f]*B).sum(1))
    def carte(q, n): z = np.zeros((t, t, n), np.float32); z[m] = np.asarray(q, np.float32).reshape(len(f), -1); return z[ix[0], ix[1]]
    A = carte(al, 3); Hh = carte(h, 1)[..., 0]; Hh = gf(Hh, .6)
    e = np.linalg.norm(s.v[s.t[:, 1]]-s.v[s.t[:, 0]], axis=1).sum()/max(np.linalg.norm(uv[s.t[:, 1]]-uv[s.t[:, 0]], axis=1).sum(), 1e-6)   # mètres par texel
    gy, gx = np.gradient(Hh); n = np.stack([-gx/e*relief, gy/e*relief, np.ones_like(gx)], -1); n /= np.linalg.norm(n, axis=2, keepdims=True); O = np.stack([1-carte(lu, 1)[..., 0], carte(ru, 1)[..., 0], carte(me, 1)[..., 0]], -1); return Tex(np.clip(A, 0, 1), (n*.5+.5).astype(np.float32), np.clip(O, 0, 1))
def soudes(v): return np.unique(np.round(v, 5), axis=0, return_inverse=True)[1].reshape(-1)
def os_(b, *cles): return b.w[:, [i for i, n in enumerate(NOMS) if any(c in n for c in cles)]].sum(1)
def lisser(v, t, n, k=.6):
    """lissage laplacien par positions soudées : efface l'anatomie sous un vêtement ample"""
    from scipy.sparse import coo_matrix
    u, i = np.unique(np.round(v, 5), axis=0, return_inverse=True); i = i.reshape(-1); f = i[t]; e = np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]); e = np.concatenate([e, e[:, ::-1]]); M = coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (len(u),)*2).tocsr(); M.data[:] = 1; d = np.asarray(M.sum(1)).ravel()[:, None]; x = u.copy()
    e1 = np.sort(np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]), 1); q, c = np.unique(e1, axis=0, return_counts=True); bord = np.zeros(len(u), bool); bord[q[c == 1].ravel()] = True
    for _ in range(n): y = (M@x)/np.maximum(d, 1); x = np.where(bord[:, None], x, x*(1-k)+y*k)
    return x[i]
def moule(b, masque, ep, hauteur=None, ample=0):
    """faces dont la moyenne de masque (par sommet) dépasse .5, poussées de ep(v) le long des normales"""
    f = masque[b.t].mean(1) > .5; s = b.garde(np.where(f)[0]); so = soudes(s.v); e = (ep(s.v, s.w) if callable(ep) else np.full(len(s.v), ep)); 
    if ample: v0 = s.v; s.v = lisser(v0, s.t, ample); n1 = normales(s.v, s.t, so); m = np.clip(((v0-s.v)*n1).sum(1), 0, .03); s.v = s.v+n1*(m*.8)[:, None]; s.n = n1
    s.v = s.v+s.n*e[:, None]; s.n = normales(s.v, s.t, so); s.col[:] = [0, 0, 0, 1]; s.extra = {}; return s
# ------------------------------------------------------------- mécanique
class Forge:
    """pièces rigides ; chaque teinte est une case de palette avec grain brossé"""
    def __init__(s, teintes): s.T = teintes; s.L = []
    def ajoute(s, v, t, os, teinte, lisse=False):
        v = np.asarray(v, float); t = np.asarray(t)
        if not lisse: v = v[t].reshape(-1, 3); t = np.arange(len(v)).reshape(-1, 3)
        n = normales(v, t); k = list(s.T).index(teinte); w = np.zeros((len(v), len(NOMS))); w[:, IDX[os]] = 1
        r = np.random.default_rng(len(s.L)); e = np.ptp(v, 0); ax = np.argsort(-e)[:2]; q = (v[:, ax]-v[:, ax].min(0))/max(e.max(), 1e-6)*.8+.1; N = len(s.T); uv = np.stack([(k+q[:, 0].clip(.08, .92))/N, 1-(q[:, 1].clip(.05, .95))], 1); x = Surf(v, n, uv, w, t); x.extra['taille'] = np.full(len(v), float(np.linalg.norm(np.ptp(v, 0)))); s.L.append(x); return x
    def tube(s, P, r, os, teinte, n=8, bouts=True):
        """tube le long de la polyligne P, rayon r (scalaire ou liste)"""
        P = np.asarray(P, float); r = np.broadcast_to(r, len(P)); V = []; T = []; up = np.array([.31, .2, .93]); 
        for i in range(len(P)):
            d = P[min(i+1, len(P)-1)]-P[max(i-1, 0)]; d /= np.linalg.norm(d); a = np.cross(d, up); a /= np.linalg.norm(a); b = np.cross(d, a); an = np.arange(n)*2*np.pi/n; V.append(P[i]+r[i]*(np.outer(np.cos(an), a)+np.outer(np.sin(an), b)))
        for i in range(len(P)-1):
            for j in range(n): a, b = i*n+j, i*n+(j+1) % n; T += [[a, b, a+n], [b, b+n, a+n]]
        V = np.concatenate(V)
        if bouts:
            for i, o in ((0, 1), (len(P)-1, 0)): 
                c = len(V); V = np.concatenate([V, P[i:i+1]]); 
                for j in range(n): a, b = i*n+j, i*n+(j+1) % n; T.append([c, b, a] if o else [c, a, b])
        x = Surf(V, None, None, None, np.array(T)); return s.ajoute(V, s._ori(V, T), os, teinte, lisse=n >= 8 and not bouts)
    def _ori(s, V, T):
        T = np.array(T); V = np.asarray(V); c = V.mean(0); n = np.cross(V[T[:, 1]]-V[T[:, 0]], V[T[:, 2]]-V[T[:, 0]]); vol = np.sum(np.einsum('ij,ij->i', V[T[:, 0]]-c, n)); return T if vol > 0 else T[:, [0, 2, 1]]
    def boite(s, c, x, y, z, dims, os, teinte, bis=.18):
        """boîte biseautée d'axes x, y, z et demi-dimensions dims"""
        M = np.stack([np.asarray(a, float)/np.linalg.norm(a) for a in (x, y, z)]); d = np.asarray(dims, float); b = bis*d.min(); V = []; 
        for sz in (-1, 1):
            for e, zz in ((b, d[2]), (0, d[2]-b)) if sz > 0 else ((0, d[2]-b), (b, d[2])): 
                X, Y = d[0]-e, d[1]-e; k = b
                V.append(np.array([[X-k, Y], [-X+k, Y], [-X, Y-k], [-X, -Y+k], [-X+k, -Y], [X-k, -Y], [X, -Y+k], [X, Y-k]])@M[:2]+sz*zz*M[2]+c)
        R = [V[1], V[0], V[3], V[2]]; V = np.concatenate(R); T = []
        for i in range(3):
            for j in range(8): a, q = i*8+j, i*8+(j+1) % 8; T += [[a, q, a+8], [q, q+8, a+8]]
        for j in range(1, 7): T += [[0, j+1, j], [24, 24+j, 24+j+1]]
        # orientation face par face par rapport au centre
        T = np.array(T); n = np.cross(V[T[:, 1]]-V[T[:, 0]], V[T[:, 2]]-V[T[:, 0]]); m = np.einsum('ij,ij->i', V[T].mean(1)-c, n) < 0; T[m] = T[m][:, [0, 2, 1]]; return s.ajoute(V, T, os, teinte)
    def cristal(s, p, d, l, r, os, teinte, g=0):
        """prisme hexagonal irrégulier terminé en pointe"""
        q = np.random.default_rng(g); d = np.asarray(d, float)/np.linalg.norm(d); a = np.cross(d, [.3, .1, .95]); a /= np.linalg.norm(a); b = np.cross(d, a); an = np.arange(6)*np.pi/3+q.random()*2; rr = r*(1+.35*(q.random(6)-.5)); c = np.outer(np.cos(an)*rr, a)+np.outer(np.sin(an)*rr, b); dec = (q.random(6)-.5)*.22*l
        V = np.concatenate([p+c*.8-d*l*.12, p+c+d*l*.45*.6, p+c*.92+d*(l*.66+dec)[:, None], (p+d*l)[None]]); T = []
        for i in range(2):
            for j in range(6): A, B = i*6+j, i*6+(j+1) % 6; T += [[A, B, A+6], [B, B+6, A+6]]
        for j in range(6): T.append([12+j, 12+(j+1) % 6, 18])
        T = np.array(T); n = np.cross(V[T[:, 1]]-V[T[:, 0]], V[T[:, 2]]-V[T[:, 0]]); m = np.einsum('ij,ij->i', V[T].mean(1)-(p+d*np.dot(V[T].mean(1)-p, d)[:, None]), n) < 0; T[m] = T[m][:, [0, 2, 1]]; return s.ajoute(V, T, os, teinte)
    def fini(s):
        N = len(s.T); t = 128; A = np.zeros((t, t*N, 3), np.float32); O = np.zeros_like(A); r = np.random.default_rng(1); H = np.zeros((t, t*N), np.float32)
        for k, (n, (c, ru, me, lu)) in enumerate(s.T.items()):
            g = r.normal(size=(t, t)); br = gf(g, (.5, 9))*5; ta = gf(g, 7)*14; A[:, k*t:(k+1)*t] = np.array(c)*(1+.10*br+.10*ta)[..., None]; O[:, k*t:(k+1)*t] = np.stack([np.full((t, t), 1-lu), ru+.07*br+.08*ta, np.full((t, t), me)], -1)
        # carré exigé par l'atlas
        def ca(X): return np.tile(X, (N, 1, 1)) if X.ndim == 3 else X
        x = Tex(np.clip(ca(A), 0, 1), None, np.clip(ca(O), 0, 1)); x.bloc = True; return joint(s.L), x
# ------------------------------------------------------------- personnages
def axe(h, a, b, P):
    """abscisse 0..1 le long du segment d'articulations a-b"""
    A, B = h.joints[a], h.joints[b]; d = B-A; return (P-A)@d/(d@d)
def bandes_reflet(h, P, W, L):
    m = np.zeros(len(P)); 
    for a, b, t, e, cle in L:
        for c in ('Left', 'Right') if cle else ('',):
            l = np.linalg.norm(h.joints[c+b]-h.joints[c+a]); x = (axe(h, c+a, c+b, P)-t)*l; k = W[:, IDX[c+a]]+(W[:, IDX[c+b]] if b not in ('LowerLeg', 'LowerArm') else 0) if cle else np.ones(len(P)); m = np.maximum(m, (np.abs(x) < e)*(k > .5)*(1+(np.abs(x) < e*.45)))
    return m
def braise(h, b):
    cou = h.joints['Neck'][1]; tete = os_(b, 'Head'); main = os_(b, 'Hand', 'Thumb', 'Index', 'Middle', 'Ring', 'Little'); pied = os_(b, 'Foot', 'Toes'); corps = (tete < .5)*(main < .5)*(b.v[:, 1] < cou+.015)*(pied < .6)
    def ep(v, w): 
        pl = bruit(v*np.array([1, .45, 1]), 9, 3)-.5; j = sum(w[:, IDX[c+n]] for c in ('Left', 'Right') for n in ('LowerArm', 'LowerLeg')); return .017+.024*pl+.007*j
    comb = moule(b, corps, ep, ample=14); gant = moule(b, main, .0035)
    fo = lambda x, a, b_: np.clip((x-a)/(b_-a), 0, 1)
    mt = os_(b, 'UpperChest', 'Chest', 'Shoulder', 'Neck', 'UpperArm')*fo(b.v[:, 1], h.joints['UpperChest'][1]+.02, h.joints['UpperChest'][1]+.10)*fo(np.abs(b.v[:, 0]), .34, .25)*fo(b.v[:, 1], cou+.045, cou+.02); mb = os_(b, 'LowerArm')*fo(os_(b, 'Hand', 'Thumb', 'Index', 'Middle', 'Ring', 'Little'), .5, .2)*fo(os_(b, 'LowerArm'), .55, .95)
    b.extra['mt'] = mt; b.extra['mb'] = mb
    def plaque(m, e, f): s = b.garde(np.where(m[b.t].min(1) > .02)[0]); so = soudes(s.v); k = rampe(s.extra['mt' if m is mt else 'mb'], .05, .55); s.v = lisser(s.v, s.t, 6)+s.n*(.012+(e-.012+.018*(bruit(s.v, f, 2)-.4))*k-.010*(1-k))[:, None]; s.n = normales(s.v, s.t, so); s.col[:] = [0, 0, 0, 1]; s.extra = {}; return s
    crou = plaque(mt, .044, 20); br = plaque(mb, .034, 24)
    ch = h.joints['UpperChest']+np.array([0, .13, .1])
    def lave(P, pas, larg, chaleur, g=1):
        Q = P+(np.stack([bruit(P+k, 14, 3) for k in (0, 3.1, 7.7)], -1)-.5)*.05; d, i = cellules(Q, pas, g); d2, _ = cellules(Q*1.0+.3, pas*.42, g+5); l = np.exp(-(d/(larg*(.25+chaleur)))**2)*chaleur; l = np.maximum(l, np.exp(-(d2/(larg*.45))**2)*np.clip(chaleur-.6, 0, 1)*1.1); return np.clip(l, 0, 1), d, i
    def f_comb(P, N, W):
        r = np.linalg.norm((P-ch)*np.array([1, .8, 1]), axis=1); bras = W[:, [IDX[c+n] for c in ('Left', 'Right') for n in ('UpperArm', 'LowerArm', 'Hand')]].sum(1); av = np.clip(np.maximum(axe(h, 'LeftUpperArm', 'LeftHand', P)*(P[:, 0] > 0), axe(h, 'RightUpperArm', 'RightHand', P)*(P[:, 0] < 0)), 0, 1)
        ch_ = np.clip(1.05-r*2.3+bras*(.25+.75*av), 0, 1)*(.55+.9*bruit(P, 6, 2)); ch_ = np.clip(ch_-.12, 0, 1); l, d, i = lave(P, .085, .0022, ch_)
        tr = (np.sin(P[:, 1]*1900)*np.sin((P[:, 0]+P[:, 2])*1900))*.5; g = bruit(P, 30, 4); base = np.array([.115, .105, .10])*(.75+.6*g)[:, None]; brul = rampe(ch_, .1, .6)[:, None]; base = base*(1-brul)+np.array([.045, .038, .036])*(.7+.6*g)[:, None]*brul
        bn = bandes_reflet(h, P, W, [('UpperLeg', 'LowerLeg', .62, .033, 1), ('LowerLeg', 'Foot', .58, .033, 1), ('UpperArm', 'LowerArm', .62, .028, 1)]); bn = np.maximum(bn, np.where(np.abs(P[:, 1]-(h.joints['Chest'][1]+.03)) < .032, 1+(np.abs(P[:, 1]-(h.joints['Chest'][1]+.03)) < .014), 0)*(bras < .3)); use = (g > .36)
        ja = ((bn == 1) & use)[:, None]; ar = ((bn == 2) & use)[:, None]; base = np.where(ja, np.array([.72, .60, .10])*(.7+.4*g)[:, None], base); base = np.where(ar, np.array([.66, .67, .68])*(.75+.35*g)[:, None], base)
        zip_ = (np.abs(P[:, 0]) < .010)*(N[:, 2] > .3)*(P[:, 1] > h.joints['Hips'][1]); base = np.where(zip_[:, None] > 0, np.array([.30, .22, .12]), base); ru = np.where(ar[:, 0], .32, .86-.1*brul[:, 0]); me = np.where(zip_ > 0, .9, np.where(ar[:, 0], .35, 0)); base = base*(1-l[:, None])+np.array([1., .45, .12])*l[:, None]
        ht = tr*.00018+(bn > 0)*.0012+zip_*.0015-np.exp(-(d/.006)**2)*.0035*rampe(ch_, .05, .3)+g*.002; return base, ht, ru, me, l
    def f_crou(P, N, W):
        c = np.clip(1.05-np.linalg.norm(P-ch, axis=1)*2.6, .22, 1); g = bruit(P, 40, 4); l, d, i = lave(P, .060, .0028, c*(.45+.8*bruit(P, 8, 2)), 3); base = np.array([.075, .062, .058])*(.55+.9*g)[:, None]*(1+.35*((i*7919 % 13)/13-.5))[:, None]; return base*(1-l[:, None])+np.array([1., .5, .15])*l[:, None], rampe(d, 0, .010)*.006+g*.003, .78-.2*g, np.zeros(len(P)), l
    def f_gant(P, N, W):
        g = bruit(P, 50, 3); l, d, i = lave(P, .030, .0021, .45+.6*bruit(P, 14, 2), 9); base = np.array([.07, .055, .05])*(.6+.8*g)[:, None]; return base*(1-l[:, None])+np.array([1., .55, .2])*l[:, None], rampe(d, 0, .005)*.002, .75-.2*g, np.zeros(len(P)), l
    return [(comb, cuire(comb, f_comb)), (crou, cuire(crou, f_crou, relief=.8)), (br, cuire(br, f_crou, relief=.8)), (gant, cuire(gant, f_gant))], corps*(b.v[:, 1] < cou-.04)+main > .5
def jupe(h, b, y0, y1, ampli, n=40, m=9, ouvert=.35):
    """pan de blouse : anneau de la taille aux genoux, ouvert devant, porté par bassin et cuisses"""
    V = []; W = []; UV = []; yj = h.joints['LeftUpperLeg'][1]; T = []; pts = b.v[(os_(b, 'Hips', 'Spine', 'UpperLeg', 'Chest') > .5)]
    for i in range(m):
        u = i/(m-1); y = y0+(y1-y0)*u; s = pts[np.abs(pts[:, 1]-max(y, yj-.14)) < .035]; rx, rz = np.abs(s[:, 0]).max(), (s[:, 2].max()-s[:, 2].min())/2; cz = (s[:, 2].max()+s[:, 2].min())/2
        for j in range(n):
            a = ouvert+(2*np.pi-2*ouvert)*j/(n-1); pli = 1+.05*u*np.sin(a*9)+.03*u*np.sin(a*17+1); r = np.array([np.sin(a)*(rx+.022+ampli*u), np.cos(a)*(rz+.022+ampli*1.15*u)])*pli; V.append([r[0], y, cz+r[1]]); k = rampe(u, .05, .8)*.85; g = rampe(np.sin(a)*rx, -.07, .07); w = np.zeros(len(NOMS)); w[IDX['Hips']] = 1-k; w[IDX['LeftUpperLeg']] = k*g; w[IDX['RightUpperLeg']] = k*(1-g); W.append(w); UV.append([j/(n-1), 1-u*.75])
    for i in range(m-1):
        for j in range(n-1): a = i*n+j; T += [[a, a+n, a+1], [a+1, a+n, a+n+1]]
    V = np.array(V); T = np.array(T); no = normales(V, T); T = T if (no*(V-V.mean(0))*[1, 0, 1]).sum() > 0 else T[:, [0, 2, 1]]; no = normales(V, T)
    # doublure : même pan retourné, 3 mm à l'intérieur
    k = len(V); V2 = np.concatenate([V, V-no*.003]); T2 = np.concatenate([T, T[:, [0, 2, 1]]+k]); return Surf(V2, np.concatenate([no, -no]), np.array(UV+UV)*[1, .5]+np.repeat([[0, .5], [0, 0]], k, 0), np.array(W+W), T2)
def givre(h, b):
    cou = h.joints['Neck'][1]; tete = os_(b, 'Head'); main = os_(b, 'Hand', 'Thumb', 'Index', 'Middle', 'Ring', 'Little'); pied = os_(b, 'Foot', 'Toes'); corps = (tete < .5)*(main < .5)*(b.v[:, 1] < cou+.03)*(pied < .6)
    comb = moule(b, corps, lambda v, w: .013+.014*(bruit(v*np.array([1, .5, 1]), 9, 3)-.5), ample=8); gant = moule(b, main, .004); yj = h.joints['LeftUpperLeg'][1]
    ouv = lambda y: .028+.075*np.clip((y-h.joints['Chest'][1])/.32, 0, 1); dev = b.v[:, 2] > h.joints['Chest'][2]+.02
    haut = moule(b, corps*(b.v[:, 1] > yj+.03)*(b.v[:, 1] < cou+.012)*(os_(b, 'LowerArm') < 1.1)*((np.abs(b.v[:, 0]) > ouv(b.v[:, 1])-.018) | ~dev), lambda v, w: .027+.022*(bruit(v*np.array([1, .5, 1]), 8, 3)-.5), ample=16)
    o = ouv(haut.v[:, 1]); k = (haut.v[:, 2] > h.joints['Chest'][2]+.02) & (np.abs(haut.v[:, 0]) < o+.004); haut.v[k, 0] = (np.where(haut.v[k, 0] >= 0, 1, -1)*o[k]); haut.v[:, 1] = np.maximum(haut.v[:, 1], yj+.055*(np.abs(haut.v[:, 0]) < .3)*(haut.v[:, 1] < yj+.06)); fx = haut.v[haut.t]; haut = haut.garde(np.where(~((fx[..., 0].min(1) < -.004) & (fx[..., 0].max(1) > .004) & (fx[..., 2].mean(1) > h.joints['Chest'][2]+.02)))[0]); haut.n = normales(haut.v, haut.t, soudes(haut.v))
    # revers relevés : bande le long de l'ouverture, repliée vers l'extérieur
    bas = jupe(h, b, yj+.10, h.joints['LeftLowerLeg'][1]+.02, .075)
    def gel(P, W):
        ex = np.clip(np.maximum(axe(h, 'LeftUpperArm', 'LeftHand', P)*(P[:, 0] > .12), axe(h, 'RightUpperArm', 'RightHand', P)*(P[:, 0] < -.12)), 0, 1.2); j = np.clip((h.joints['LeftLowerLeg'][1]+.10-P[:, 1])*2.2, 0, 1); e = np.clip((P[:, 1]-(cou-.12))*5, 0, 1)*.7; return np.clip(np.maximum(np.maximum(ex, j), e)*1.15-.25+.9*(bruit(P, 11, 4)-.5), 0, 1)
    def givrer(base, ru, P, W, l=0):
        g = gel(P, W); f = bruit(P, 90, 3); k = rampe(g+.35*(f-.5), .45, .80)[:, None]*.85; return base*(1-k)+np.array([.80, .90, .97])*(.82+.3*f)[:, None]*k, ru*(1-k[:, 0])+(.38+.35*f)*k[:, 0], k[:, 0], f
    def f_comb(P, N, W):
        a = P[:, 0]+P[:, 2]*.6; l1 = np.abs(((P[:, 1]+a)*13) % 1-.5)*2; l2 = np.abs(((P[:, 1]-a)*13) % 1-.5)*2; q = np.minimum(l1, l2); g = bruit(P, 30, 3); base = np.array([.17, .23, .30])*(.8+.4*g)[:, None]; tb = bandes_reflet(h, P, W, [('UpperLeg', 'LowerLeg', .55, .012, 1), ('LowerLeg', 'Foot', .30, .012, 1)]) > 0; base = np.where(tb[:, None], np.array([.45, .75, .9]), base); b2, ru, k, f = givrer(base, np.full(len(P), .62), P, W); return b2, rampe(q, 0, .5)*.0042+k*f*.004, ru, np.zeros(len(P)), tb*.8*(1-k)
    def f_blouse(P, N, W):
        g = bruit(P, 18, 4); tr = np.sin(P[:, 1]*1700)*np.sin((P[:, 0]+P[:, 2])*1700)*.5; base = np.array([.74, .77, .79])*(.82+.28*g)[:, None]; sale = rampe(bruit(P+5, 5, 4), .52, .72)[:, None]; base = base*(1-.35*sale*np.array([.6, .5, .35])); po = (np.abs(np.abs(P[:, 0])-.125) < .06)*(np.abs(P[:, 1]-(yj+.02)) < .003)*(N[:, 2] > .1); b2, ru, k, f = givrer(base, np.full(len(P), .84), P, W); b2 = np.where(po[:, None] > 0, .25, b2); return b2, tr*.00015+g*.004+k*f*.004-po*.002, ru, np.zeros(len(P)), np.zeros(len(P))
    def f_gant(P, N, W): g = bruit(P, 40, 3); b2, ru, k, f = givrer(np.array([.10, .14, .19])*(.8+.4*g)[:, None], np.full(len(P), .5), P, W); return b2, k*f*.003, ru, np.zeros(len(P)), np.zeros(len(P))
    F = Forge({'glace': ((.62, .84, .97), .10, .0, .16), 'coeur': ((.35, .75, 1.), .15, .0, .75), 'acier': ((.42, .46, .50), .34, .95, 0.), 'caout': ((.05, .06, .07), .6, 0., 0.)}); r = np.random.default_rng(5); J = h.joints
    def grappe(p, d, n, l, os, et=.55):
        for i in range(n): q = np.asarray(d, float)+(r.random(3)-.5)*2*et; F.cristal(np.asarray(p)+(r.random(3)-.5)*.055, q, l*(.45+.75*r.random()), l*(.10+.05*r.random()), os, 'glace' if i % 4 else 'coeur', int(r.integers(1e6)))
    for s, c in ((1, 'Left'), (-1, 'Right')):
        ep = J[c+'UpperArm']; grappe(ep+[s*.0, .055, -.01], [s*.75, 1., -.1], 9, .17, c+'UpperArm'); grappe(ep+[s*.02, .03, -.05], [s*.8, .5, -.6], 5, .12, c+'UpperArm'); a, e = J[c+'LowerArm'], J[c+'Hand']; di = (e-a)/np.linalg.norm(e-a); o = np.cross(di, [0, 0, 1.]); o = o*np.sign(o[0]*s)
        for t in (.25, .5, .75): grappe(a+(e-a)*t+o*.035, o-di*.6, 3, .10, c+'LowerArm', .35)
    for t in range(5): grappe(J['Spine']+(J['Neck']-J['Spine'])*(t/4.4)+[0, 0, -.125], [0, .55, -1], 3, .13, 'UpperChest' if t > 1 else 'Spine', .4)
    do = J['UpperChest']+np.array([0, .10, -.175])
    for x in (-.062, .062): F.tube([do+[x, -.16, 0], do+[x, -.14, 0], do+[x, .13, 0], do+[x, .16, 0]], [.034, .05, .05, .028], 'UpperChest', 'acier', 10); F.tube([do+[x, .16, 0], do+[x*1.6, .23, .03], J['Neck']+[x*1.35, .0, .02], J['Neck']+[x*1.2, -.045, .085]], .011, 'UpperChest', 'caout', 6)
    F.boite(do+[0, 0, .03], [1, 0, 0], [0, 1, 0], [0, 0, 1], [.085, .10, .022], 'UpperChest', 'acier'); F.tube([do+[0, -.06, -.045], do+[0, .06, -.045]], .012, 'UpperChest', 'coeur', 6)
    return [(comb, cuire(comb, f_comb)), (haut, cuire(haut, f_blouse)), (bas, cuire(bas, f_blouse, 512)), (gant, cuire(gant, f_gant)), F.fini()], corps*(b.v[:, 1] < cou-.02)+main > .5
def aiguilleur(h, b):
    J = h.joints; F = Forge({'acier': ((.30, .31, .33), .30, .97, 0.), 'noir': ((.055, .058, .065), .42, .85, 0.), 'cuivre': ((.72, .40, .22), .28, 1., 0.), 'lueur': ((.35, .85, 1.), .3, 0., 1.), 'ambre': ((1., .62, .2), .3, 0., .9)})
    U = lambda v: np.asarray(v, float)/np.linalg.norm(v)
    # colonne : vertèbres métalliques et câbles
    dos = lambda n, k=0.: J[n]+np.array([0, k, -.118])
    P = [dos('Hips', .02), dos('Spine', .01), dos('Chest', .0), dos('UpperChest', .02), dos('UpperChest', .12)+[0, 0, -.012], dos('UpperChest', .22)+[0, 0, .0], J['Neck']+[0, .0, -.085]]
    for i, (p, o) in enumerate(zip(P, ['Hips', 'Spine', 'Chest', 'UpperChest', 'UpperChest', 'UpperChest', 'Neck'])): l = .040-.012*abs(i-4)/4; F.boite(p, [1, 0, 0], [0, 1, 0], [0, 0, 1], [l, .024, .020], o, 'acier'); F.boite(p+[0, 0, -.022], [1, 0, 0], [0, 1, 0], [0, 0, 1], [.010, .017, .005], o, 'lueur')
    for x in (-.026, .026): F.tube([p+[x, 0, .004] for p in P[1:6]], .007, 'UpperChest', 'cuivre', 6)
    uc = J['UpperChest']
    # harnais du torse
    for s, c in ((1, 'Left'), (-1, 'Right')):
        ep = J[c+'UpperArm']; F.tube([P[4]+[s*.03, .02, 0], P[4]+[s*.10, .075, .012], ep+[-s*.045, .085, -.05], ep+[-s*.055, .085, .02], uc+[s*.095, .10, .128], uc+[s*.05, .01, .148]], .011, 'UpperChest', 'acier', 8); F.tube([uc+[s*.05, .01, .148], uc+[s*.115, -.09, .10], uc+[s*.165, -.13, .0], P[3]+[s*.05, -.02, .0]], .008, 'UpperChest', 'cuivre', 6)
        # épaule : trois lames en éventail
        for k in range(3): a = .25+.42*k; F.boite(ep+[s*(.036+.064*np.sin(a)), .088-.036*k, -.005], [0, 0, 1], [s*np.cos(a), -np.sin(a), 0], [s*np.sin(a), np.cos(a), 0], [.082-.008*k, .042, .009], c+('UpperArm' if k else 'Shoulder'), 'acier' if k != 1 else 'noir')
        F.boite(ep+[s*.075, .052, -.005], [0, 0, 1], [0, 1, 0], [1, 0, 0], [.038, .004, .007], c+'UpperArm', 'lueur')
        # bras : longerons, coude, manchon à bobines
        for a, z, r in ((c+'UpperArm', c+'LowerArm', .062), (c+'LowerArm', c+'Hand', .052)):
            d = U(J[z]-J[a]); o = np.cross(d, [0, 0, 1.]); o = U(o*np.sign(o[0]*s)); l = np.linalg.norm(J[z]-J[a]); F.tube([J[a]+d*l*.14+o*r, J[a]+d*l*.2+o*(r+.012), J[a]+d*l*.8+o*(r+.012), J[a]+d*l*.95+o*r], [.007, .011, .011, .008], a, 'acier', 8)
            for q in (.3, .68): F.boite(J[a]+d*l*q+o*(r+.004), o, d, np.cross(o, d), [.013, .013, .022], a, 'noir')
        d = U(J[c+'Hand']-J[c+'LowerArm']); o = np.cross(d, [0, 0, 1.]); o = U(o*np.sign(o[0]*s)); e = J[c+'LowerArm']; F.tube([e+o*.036, e+o*.064], [.030, .026], c+'LowerArm', 'cuivre', 10); F.tube([e+o*.064, e+o*.069], [.014, .012], c+'LowerArm', 'lueur', 8); l = np.linalg.norm(J[c+'Hand']-e); av = np.cross(o, d)
        for q in np.linspace(.42, .84, 5): F.tube([e+d*l*q+(np.cos(x)*o+np.sin(x)*av)*(.054-.012*q) for x in np.linspace(-1.9, 1.9, 10)], .0065, c+'LowerArm', 'cuivre' if int(q*50) % 2 else 'acier', 6)
        # jambes
        for a, z, r in ((c+'UpperLeg', c+'LowerLeg', .100), (c+'LowerLeg', c+'Foot', .094)):
            d = U(J[z]-J[a]); l = np.linalg.norm(J[z]-J[a]); o = np.array([s, 0, 0.]); F.tube([J[a]+d*l*.06+o*r, J[a]+d*l*.16+o*(r+.016), J[a]+d*l*.82+o*(r+.010), J[a]+d*l*.97+o*(r-.012)], [.010, .014, .013, .010], a, 'acier', 8)
            for q in (.32, .72): F.boite(J[a]+d*l*q+o*(r-.002), o, d, [0, 0, 1], [.016, .014, .045], a, 'noir')
            F.boite(J[a]+d*l*.52+o*(r+.026), d, [0, 0, 1], o, [.055, .004, .004], a, 'lueur')
        k = J[c+'LowerLeg']; F.tube([k+[s*.062, 0, 0], k+[s*.110, 0, 0]], [.042, .037], c+'LowerLeg', 'cuivre', 12); F.tube([k+[s*.110, 0, 0], k+[s*.117, 0, 0]], [.018, .016], c+'LowerLeg', 'ambre', 8); F.boite(J[c+'Foot']+[s*.052, -.01, .0], [1, 0, 0], [0, 1, 0], [0, 0, 1], [.010, .032, .03], c+'Foot', 'acier')
    # bassin
    hi = J['LeftUpperLeg'][1]+.055; F.tube([[np.sin(x)*.182, hi, .012+np.cos(x)*.142] for x in np.linspace(.32, 2*np.pi-.32, 20)], .012, 'Hips', 'acier', 6)
    # noyau de poitrine et couronne d'antennes
    c0 = uc+np.array([0, .012, .158]); F.tube([c0+[0, 0, -.018], c0, c0+[0, 0, .008]], [.042, .042, .034], 'UpperChest', 'acier', 12); F.tube([c0+[0, 0, .008], c0+[0, 0, .013]], [.026, .022], 'UpperChest', 'lueur', 12)
    yx = h.ajuste('eye', '').v; ey = yx[yx[:, 0] > 0].mean(0); ey[2] = yx[:, 2].max(); t = np.array([0, ey[1]+.045, J['Head'][2]-.0]); F.tube([t+[np.sin(x)*.098, .01+.012*np.cos(x), .012+np.cos(x)*.112] for x in np.linspace(.95, 2*np.pi-.95, 16)], .0055, 'Head', 'acier', 6)
    for s in (-1, 1): F.boite(t+[s*.099, .0, .02], [0, 0, 1], [0, 1, 0], [1, 0, 0], [.030, .017, .008], 'Head', 'noir'); F.boite(t+[s*.108, .0, .02], [0, 0, 1], [0, 1, 0], [1, 0, 0], [.018, .003, .003], 'Head', 'lueur'); F.tube([t+[s*.102, .01, .0], t+[s*.112, .09, -.05], t+[s*.108, .17, -.085]], [.0045, .003, .0012], 'Head', 'cuivre', 5)
    ey = ey+[0, 0, .016]; F.tube([ey+[.055, .004, -.055], ey+[.044, .004, -.012], ey+[.018, .010, .012]], .0035, 'Head', 'acier', 5); F.tube([ey+[0, 0, .006]+np.array([np.cos(x)*.019, np.sin(x)*.019, 0]) for x in np.linspace(0, 2*np.pi, 13)], .0028, 'Head', 'cuivre', 5, bouts=False)
    return [F.fini()], None
