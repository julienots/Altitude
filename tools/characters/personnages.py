"""Fabrique les personnages. usage : python personnages.py dossier_intermédiaire look…"""
import os, sys, json
import numpy as np
from PIL import Image
import humain as H, squelette as S
from humain import NOMS, IDX, PAR, CANON
from maillage import *
from reciblage import Ref
import noctis as N, costumes as C, tenue as TN
from garderobe import recolore as R, rayures, usure, salopette
RAC = N.RAC; TEX = RAC+'/characters/textures'; SK = H.DATA+'/skins/'; PX = H.DATA+'/proxies/'
from mouvements import NOE

def tex_vet(nom, rug=.82, met=0., recolore=None, t=1024):
    p = f'{PX}clothes/{nom}'; a = charge(p+'.webp', t).copy(); n = charge(p+'_normal.webp', t) if os.path.exists(p+'_normal.webp') else None
    if recolore: a = recolore(a)
    return Tex(a, n, None, rug, met)
def lum(a): return a@np.array([.3, .59, .11], np.float32)
def tex_peau(nom, rug=.52):
    a = charge(SK+nom+'.jpg').copy(); g = lum(a); from scipy.ndimage import gaussian_filter as gf
    h = g-gf(g, 6); gy, gx = np.gradient(gf(h, .8)); k = 1.3; n = np.stack([-gx*k*8, gy*k*8, np.ones_like(g)], -1); n /= np.linalg.norm(n, axis=2, keepdims=True)
    o = np.stack([np.ones_like(g), np.clip(rug-.6*(g-gf(g, 25)), .35, .75), np.zeros_like(g)], -1); return Tex(a, (n*.5+.5).astype(np.float32), o.astype(np.float32))
def squelette_json(e, h, extra=()):
    F = S.reperes(h.joints); T = S.decalages(h.joints, F); r = Ref(h.joints); L = []
    for i, n in enumerate(NOMS): L.append(dict(nom=n, parent=PAR[i], q=S.LR[i].tolist(), t=T[i].tolist()))
    for n, p, q, t in extra: L.append(dict(nom=n, parent=[b['nom'] for b in L].index(p), q=list(q), t=list(t)))
    e.d['squelette'] = L; e.d['echelle'] = float(r.jambe/REF.jambe); s = r.sole
    e.d['meta'] = dict(taille=float(h.taille), cheville=float(r.cheville), hanches=float(h.joints['LeftUpperLeg'][1]), l1=float(np.linalg.norm(T[IDX['LeftLowerLeg']])), l2=float(np.linalg.norm(T[IDX['LeftFoot']])), pied=float(np.linalg.norm(T[IDX['LeftToes']])))
    return F, T
REF = Ref(H.Humain(*NOE).joints)
def composante(s, f):
    """retire les morceaux pour lesquels f(sommets) est vrai"""
    c = composantes(s.t, len(s.v)); k = np.ones(len(s.t), bool)
    for i in np.unique(c[s.t[:, 0]]):
        if f(s, c == i): k &= c[s.t[:, 0]] != i
    return s.garde(np.where(k)[0])
IRIS = {'brun': (.30, .17, .09), 'noisette': (.42, .29, .14), 'bleu': (.27, .42, .58), 'gris': (.42, .48, .52), 'vert': (.30, .40, .25), 'noir': (.16, .09, .06), 'glace': (.55, .80, .95), 'ambre': (.85, .42, .10)}
def yeux(h, couleur):
    e = h.ajuste('eye', ''); s = surf(e, (0, 1, 0, 1)); s = composante(s, lambda s, m: s.uv[m][:, 0].min() > .85 and s.uv[m][:, 1].max() < .15)
    a = charge(H.DATA+'/textures/eye_brown.png', 512, 'RGB').copy(); y, x = np.mgrid[0:512, 0:512]/512.; g = lum(a)
    for cx, cy in ((.2925, .71), (.706, .297)):
        r = np.hypot(x-cx, y-cy); m = np.clip((.119-r)/.012, 0, 1)[..., None]; pup = np.clip((r-.036)/.006, 0, 1)[..., None]; lim = np.clip((.119-r)/.03, 0, 1)[..., None]
        d = g[..., None]/max(g[(r > .05) & (r < .1)].mean(), .01); iris = np.array(IRIS[couleur])*np.clip(.35+.75*d, 0, 2.2)*(.35+.65*lim)*(1+.5*np.clip((.075-r)/.03, 0, 1)[..., None])*pup; a = a*(1-m)+np.clip(iris, 0, 1)*m
    a = np.clip(a, 0, 1)*.94; return s, Tex(a.astype(np.float32), None, None, .08)
def gfl(l, m):
    """moyenne locale de la luminance dans la chevelure"""
    from scipy.ndimage import gaussian_filter as gf
    k = l.shape[0]/1024; return gf(l*m, 14*k)/np.maximum(gf(m.astype(np.float32), 14*k), .02)
def meches(a):
    """bouche les petits trous à l'intérieur de la chevelure sans épaissir les pointes, et prolonge les mèches dans ces trous"""
    from scipy.ndimage import grey_closing, gaussian_filter as gf
    k = a.shape[0]/1024; n = max(3, int(17*k))|1; al = a[..., 3]; pl = grey_closing(al, (n, n)); dens = gf((al > 90).astype(np.float32), 7*k); t = np.clip((dens-.55)/.2, 0, 1); w = (al/255.)**2+1e-4; c = np.stack([gf(a[..., i]*w, (6*k, 1.2*k)) for i in range(3)], -1)/gf(w, (6*k, 1.2*k))[..., None]
    m = np.clip(al/160., 0, 1)[..., None]; a[..., :3] = a[..., :3]*m+c*(1-m); a[..., 3] = al*(1-t)+np.maximum(al, pl)*t; return a
def chevelure(s, c):
    """normales arrondies : la lumière glisse sur la masse au lieu d'accrocher chaque facette"""
    n = normales(s.v, s.t, soude(s.v)); r = s.v-c; r /= np.linalg.norm(r, axis=1, keepdims=True); f = np.sign((n*r).sum(1, keepdims=True)); n = n*np.where(f == 0, 1, f)*.45+r*.55; s.n = n/np.linalg.norm(n, axis=1, keepdims=True); return s
def cheveux(h, nom, sourcil='eyebrow001', cil='eyelashes01', t=(512, 1024), teinte=(1, 1, 1), poil=(1, 1, 1)):
    """Une seule texture : chevelure à gauche… sourcils et cils dessous. Renvoie Surf fusionnée + image RGBA."""
    P = []; 
    for kind, n, box in (('hair', nom, (0, 0, 1, .75)), ('eyebrows', sourcil, (0, .75, .5, 1)), ('eyelashes', cil, (.5, .75, 1, 1))):
        if not n: continue
        p = h.ajuste(kind, n); s = surf(p, (0, 0, 0, 1)); u = s.uv.copy(); u[:, 1] = 1-u[:, 1]; u = np.clip(u, 0, 1); s.uv = np.stack([box[0]+u[:, 0]*(box[2]-box[0]), box[1]+u[:, 1]*(box[3]-box[1])], 1); s.kind = kind; P.append((s, f'{PX}{kind}/{n}.webp', box))
    W = 1024; Hh = 1024; im = Image.new('RGBA', (W, Hh))
    for s, f, b in P:
        i = Image.open(f).convert('RGBA'); a = np.asarray(i, np.float32).copy(); a = meches(a) if '/hair/' in f else a; a[..., 3] = np.clip((a[..., 3]-70)*1.25, 0, 255) if 'lashes' in f else a[..., 3]*.92 if 'brows' in f else a[..., 3]; m = a[..., 3] > 40; c = a[..., :3][m].mean(0) if m.any() else np.zeros(3); a[..., :3][~m] = c; tc = teinte if '/hair/' in f else poil if 'brows' in f else None; lu_ = a[..., :3].mean(-1); a[..., :3] = np.clip(np.maximum(np.array(tc), .165 if '/hair/' in f else (.24, .185, .155))*255*np.clip(((lu_-gfl(lu_, m))/max((lu_-gfl(lu_, m))[m].std(), 1)*.30+gfl(lu_, m)/max(lu_[m].mean(), 1)*.5+.5), .35, 2.2)[..., None], 0, 255) if tc and m.any() and tc != (1, 1, 1) else a[..., :3]; i = Image.fromarray(a.astype(np.uint8)); im.paste(i.resize((int(W*(b[2]-b[0])), int(Hh*(b[3]-b[1]))), Image.LANCZOS), (int(W*b[0]), int(Hh*b[1])))
    return [s for s, _, _ in P], im
def ecrit_tex(nom, A, Nn, O, om=512):
    for k, x in (('a', A), ('n', Nn)): enregistre(x, f'{TEX}/{nom}_{k}.png' if k == 'n' else f'{TEX}/{nom}_{k}.webp', 93)
    o = Image.fromarray((np.clip(O, 0, 1)*255).astype(np.uint8)).resize((om, om), Image.BOX); o.save(f'{TEX}/{nom}_o.png')
def mat(nom, shader='corps', **v): return dict(shader=shader, textures={'texture_albedo': f'res://characters/textures/{nom}_a.webp', 'texture_normal': f'res://characters/textures/{nom}_n.png', 'texture_orm': f'res://characters/textures/{nom}_o.png'}, valeurs=v)
def interne(s, m):
    """globes oculaires d'origine, pieds sous les chaussures"""
    n = NOMS[s.w[m].mean(0).argmax()]; e = np.ptp(s.v[m], 0); return (n == 'Head' and e.max() < .045 and s.v[m][:, 2].min() > .1) or 'Toes' in n or 'Foot' in n
def dens_peau(s, m): 
    if np.ptp(s.v[m], 0).max() < .12 and s.w[m].mean(0)[IDX['Head']] > .5: return .2   # cavité de la bouche
    w = s.w[m].mean(0); t = w[IDX['Head']]+w[IDX['Neck']]; hd = sum(w[i] for i, n in enumerate(NOMS) if any(k in n for k in ('Hand', 'Thumb', 'Index', 'Middle', 'Ring', 'Little'))); return 1.6 if t > .4 else .9 if hd > .4 else .45
def morceau(b, sel, ep, uv=None):
    """pièce de costume moulée sur le corps : faces choisies par sel(centres), gonflées de ep m (fonction ou valeur)"""
    c = b.v[b.t].mean(1); s = b.garde(np.where(sel(c, b))[0]); e = ep(s.v) if callable(ep) else ep; s.v = s.v+s.n*np.asarray(e).reshape(-1, 1); s.n = normales(s.v, s.t); return s
def tete_fine(b, n, F, h):
    """le visage et les oreilles gardent les deux tiers des triangles de peau ; la couture tête/corps est verrouillée"""
    m = b.w[b.t].mean(1)[:, [IDX['Head'], IDX['Neck']]].sum(1) > .55; o = [b.garde(np.where(m)[0]), b.garde(np.where(~m)[0])]; q = int(n*.68)
    return joint([simplifie(x, k, verrou=TN.bords(x)) for x, k in zip(o, (q, n-q)) if len(x.t)])
def loin(corps, poils, im, n, J, **o_):
    """dernier niveau : corps et chevelure sous une même peau fermée, puis séparés par matériau"""
    L = [corps]+poils
    for k, x in enumerate(L):
        x.extra['poil'] = np.full(len(x.v), float(k > 0))
        if k: x.extra['piece'] = np.full(len(x.v), 99.)
    s = enveloppe(joint(L), n, **{'part_tete': .24, **o_}, zone=lambda v: (v[:, 1] > J['Head'][1]-.03).astype(float)); g = s.extra.pop('poil')[s.t].mean(1) > .5; s.extra.pop('piece', 0); c = s.garde(np.where(~g)[0]); o = [('corps', c)]
    for x in L: x.extra.pop('poil')
    if g.any():      # teinte médiane des mèches, prise au cœur d'une zone opaque
        a = np.asarray(im.convert('RGBA').resize((256, 256)), np.float32); from scipy import ndimage as nd
        pl = nd.minimum_filter(a[..., 3], 5) > 235; pl = pl if pl.any() else a[..., 3] >= a[..., 3].max()-1; q = np.argwhere(pl); f = np.stack([nd.uniform_filter(a[..., i], 5) for i in range(3)], -1)[pl]; y, x = q[np.linalg.norm(f-np.median(f, axis=0), axis=1).argmin()]
        h = s.garde(np.where(g)[0]); h.uv[:] = [(x+.5)/256, (y+.5)/256]; o.append(('cheveux', h))
    return o
def qbet(a, b):
    """quaternions menant a vers b, ligne à ligne"""
    q = np.concatenate([np.cross(a, b), 1+np.sum(a*b, 1, keepdims=True)], 1); return q/np.maximum(np.linalg.norm(q, axis=1, keepdims=True), 1e-9)
def tuiles(s):
    s.extra['piece'] = np.floor(s.uv[:, 0]*16); return s
def allege(c, n, k):
    if 'taille' not in c.extra: return simplifie(c, n, poids_n=.2, poids_uv=.6, grossier=k == 1)
    t = c.extra['taille'][c.t[:, 0]]; m = t > 0; a = simplifie(c.garde(np.where(~m)[0]), n, poids_n=.2, poids_uv=.6); g = np.where(t > (.11, .24)[k])[0]
    return joint([a, simplifie(c.garde(g), (1500, 260)[k], poids_n=.05, poids_uv=.0)]) if len(g) else a
def humain(out, nom, macro, details, expr, peau, yeux_c, hab, chaussures, coiffe, sourcil='eyebrow001', recolore=None, chaus=None, ton=None, plus=None, teinte=(1, 1, 1), poil=(1, 1, 1), tri0=(2500, 1950, 420, 1300), lods=(1700, 560), extra=None, atl=1024, civil=False, couvert=True, boss=None, orm=512, valeurs={}, nbp=None, denp=None):
    print('==', nom); h = H.Humain(macro, details, expr); L = []
    vt = [(surf(h.ajuste('clothes', chaussures)), tex_vet(chaussures, .55, recolore=chaus, t=512))] if not hab else [(surf(h.ajuste('clothes', hab)), tex_vet(hab, recolore=recolore)), (surf(h.ajuste('clothes', chaussures)), tex_vet(chaussures, .55, recolore=chaus, t=512))] if chaussures else [(surf(h.ajuste('clothes', hab)), tex_vet(hab, recolore=recolore))]
    FO = {'cligne': {'eye-left-closure': 1., 'eye-right-closure': 1.}, 'bouche': {'mouth-open': .9}}; H2 = {k: H.Humain(macro, details, {**expr, **x}) for k, x in FO.items()}
    ey = yeux(h, yeux_c); ch, im = cheveux(h, coiffe, sourcil, teinte=teinte, poil=poil); b = surf(h.corps(not boss or bool(hab)), (1, 0, 0, 1))
    for k, q in H2.items():
        q.cache = h.cache; b2 = surf(q.corps(not boss or bool(hab))); b.extra[k] = b2.v-b.v; b.extra[k+'_n'] = b2.n-b.n
        for s in ch:
            if s.kind != 'hair': s.extra[k] = q.ajuste(s.kind, sourcil if s.kind == 'eyebrows' else 'eyelashes01').v-s.v
    bplein = b; b.extra['ix'] = np.arange(len(b.v)).astype(float); b = composante(b, interne)
    COR = b
    cb = composantes(b.t, len(b.v))
    for i in np.unique(cb[b.t[:, 0]]):      # la cavité, dépliée à part, est assombrie
        q = cb == i
        if np.ptp(b.v[q], 0).max() < .12 and b.w[q].mean(0)[IDX['Head']] > .35: b.col[q, 2] = 1.15
    if couvert: jm = [i for i, n in enumerate(NOMS) if 'Leg' in n or 'Foot' in n or 'Toes' in n]; b = b.garde(np.where(b.w[b.t].mean(1)[:, jm].sum(1) < .5)[0])
    hs = [s for s in ch if s.kind == 'hair']
    if tissu_long := [x for x in hs if x.v[:, 1].min() < h.joints['UpperChest'][1]]:   # cheveux longs posés sur le vêtement, jamais dedans
        for x in tissu_long: TN.pose_sur(x, vt[0][0])
    for x in hs: chevelure(x, h.joints['Head']+[0, .075, .02])
    if hs:   # cuir chevelu : rentré et assombri sous la chevelure
        from scipy.spatial import cKDTree
        P_, _ = TN.echantillons(hs[0], .008); d, i_ = cKDTree(P_).query(b.v, k=16, distance_upper_bound=.085); q_ = P_[np.where(np.isfinite(d), i_, 0)]-b.v[:, None]; h_ = np.einsum('ijk,ik->ij', q_, b.n); l_ = np.linalg.norm(q_-h_[..., None]*b.n[:, None], axis=2)
        sous = (np.isfinite(d) & (h_ > -.004) & (l_ < .016)).mean(1); vis = (b.v[:, 2] > h.joints['Head'][2]+.02) & (b.v[:, 1] < h.joints['Head'][1]+.12); oreille = (np.abs(b.v[:, 0]) > np.quantile(np.abs(b.v[b.w[:, IDX['Head']] > .9][:, 0]), .93)) & (b.v[:, 1] < h.joints['Head'][1]+.10); m = np.clip(sous*3, 0, 1)*(b.w[:, IDX['Head']] > .5)*~vis*~oreille; b.v = b.v-b.n*(m*.009)[:, None]; b.col[:, 2] = np.maximum(b.col[:, 2], m)
    tp = tex_peau(peau); tp.a = np.clip(tp.a*np.array(ton), 0, 1).astype(np.float32) if ton else tp.a
    if plus: vt += plus(h, b)
    F = S.reperes(h.joints); T = S.decalages(h.joints, F); tis = [x for x, _ in vt[:1]] if hab else []
    if hab == 'female_elegantsuit01':   # ourlet de jupe droit
        v = tis[0].v; bas = v[:, 1].min(); r = TN.bords(tis[0]) & (v[:, 1] < bas+.09); y = np.median(v[r, 1]); v[r, 1] = y; q = (v[:, 1] < y) & ~r; v[q, 1] = y+.004
        # l'étoffe tendue suit les deux cuisses à la fois : pas de fente entre les jambes, un peu d'aisance devant
        W = tis[0].w; hy = h.joints['LeftUpperLeg'][1]; k = np.clip((hy+.02-v[:, 1])/.12, 0, 1); jb = [i for i, n in enumerate(NOMS) if 'Leg' in n]; tot = W[:, jb].sum(1); g = .5+.5*np.tanh(v[:, 0]/.13)*.72; t_ = np.maximum(tot, k*.88); W *= ((1-t_)/np.maximum(1-tot, 1e-6))[:, None]*(k > 0)[:, None]+(k <= 0)[:, None]; W[np.ix_(k > 0, jb)] = 0; W[k > 0, IDX['LeftUpperLeg']] = (t_*g)[k > 0]; W[k > 0, IDX['RightUpperLeg']] = (t_*(1-g))[k > 0]; W /= W.sum(1, keepdims=True); av_ = k*np.clip(v[:, 2]/.08, 0, 1); v[:, 2] += .018*av_
    if tis: vt[0] = (TN.couches(tis[0]), vt[0][1]); tis = [vt[0][0]]; b = TN.habille(b, bplein, tis)
    if tis and chaussures: vt[1] = (TN.sous(vt[1][0], tis), vt[1][1])
    if not boss or hab: TN.epaules([b]+[x for x, _ in vt], h.joints, F, T, bplein)
    if boss: bp, cv = boss(h, bplein); vt += bp; b = b.garde(np.where(~cv[b.extra['ix'][b.t].round().astype(int)].all(1))[0]) if cv is not None else b
    dt = surf(h.ajuste('teeth', 'teeth_base'), (0, .25, 0, .8)); k_ = soude(dt.v); dt.extra['bouche'] = H2['bouche'].ajuste('teeth', 'teeth_base').v-dt.v; cd = composantes(k_[dt.t], k_.max()+1)[k_]; dt = dt.garde(np.where(np.isin(cd, [4, 5, 7, 9, 11, 13, 15, 17, 20, 22, 24, 25, 27, 29])[dt.t].all(1))[0]); dt.v[:, 2] -= .002; dt = simplifie(dt, 380, poids_n=.05, poids_uv=0.); dt.uv = dt.uv*0+.5; dt.col[:, 3] = .45
    vt.append((dt, Tex(np.tile(np.array([.60, .56, .49], np.float32), (16, 16, 1)), None, None, .3)))
    if nbp: nbp = nbp[:-1]+[450]+nbp[-1:]
    if denp: denp = list(denp)+[.1]
    sf, A, Nn, O = atlas([(b, tp)]+vt+[ey], atl, [dens_peau]+([1.] if hab else [])+([.9] if chaussures else [])+(denp or [.6]*(len(vt)-bool(hab)-bool(chaussures)))+[.25]); ecrit_tex(nom, A, Nn, O, orm); im.save(f'{TEX}/{nom}_h.webp', quality=92)
    e = Ecrivain(); F, T = squelette_json(e, h, extra or []); J = h.joints; bd = liaisons(J, F, NOMS)
    e.d['materiaux'] = {'corps': mat(nom, **valeurs), 'cheveux': dict(shader='cheveux', textures={'texture_albedo': f'res://characters/textures/{nom}_h.webp'}, valeurs={})}
    nb = nbp or [tri0[0]]+[tri0[1]]+([tri0[2]] if chaussures else [])+[700]*(len(sf)-2-(2 if chaussures else 1)+0)+[300]; c0 = [tete_fine(x, n, F, h) if k == 0 and not boss else simplifie(x, n, verrou=TN.bords(x) if 0 < k <= (1 if hab else 0) else None) for k, (x, n) in enumerate(zip(sf, nb))]; h0 = joint([simplifie(s, tri0[3]) if s.kind == 'hair' else s if s.kind != 'eyelashes' else simplifie(s, 120) for s in ch]); 
    for k, x in enumerate(c0): x.extra['piece'] = np.full(len(x.v), float(k))
    corps = joint(c0)
    pre = 'Civil_' if civil else ''
    tq = corps.w[corps.t].mean(1)[:, [IDX['Head'], IDX['Neck']]].sum(1) > .55; tq &= np.abs(corps.extra['bouche'])[corps.t].sum((1, 2)) >= 0; 
    if civil:
        G_, P_ = S.fk(S.LR[None], T)
        for x in (corps, h0): x.extra['repos'] = S.peau(x.v, x.w, J, F, G_[0], P_[0])
    tete = corps.garde(np.where(tq)[0]); reste = corps.garde(np.where(~tq)[0])
    e.maillage(pre+'Corps0', 0, [('corps', reste)], NOMS, bd); e.maillage(pre+'Tete0', 0, [('corps', tete), ('cheveux', h0)], NOMS, bd, ('cligne', 'bouche'))
    e.maillage(pre+'Corps1', 1, [('corps', allege(corps, lods[0], 0)), ('cheveux', simplifie(h0, 420 if tri0[3] < 1500 else 600, poids_n=.05, poids_uv=.1))], NOMS, bd)
    e.maillage(pre+'Corps2', 2, loin(corps, [x for x in ch if x.kind == 'hair'], im, lods[1], J), NOMS, bd)
    return e, h, F, T
def armure_brute(noe, F, T):
    """Noctis lié au squelette de Noé : surfaces par matériau, dans la pose de liaison de l'armure."""
    parts, g = N.lire(); J = N.articulations(noe); Fa = S.reperes(J); a_ = np.radians(11.)/2; Fa[IDX['Head']] = S.qmul(np.array([np.sin(a_), 0, 0, np.cos(a_)]), Fa[IDX['Head']])   # le casque d'origine est modelé tête penchée de 11°
    b = noe.corps(False); cv = S.peau(b.v, b.w, noe.joints, F, Fa, np.array([J[n] for n in NOMS])); cape = N.rig_cape(g); return parts, J, Fa, cv, b.w, cape
def noctis(out):
    macro, det, exp = NOE; h = H.Humain(*NOE)
    e, h, F, T = humain(out, 'noe', macro, det, exp, 'young_caucasian_male', 'noisette', 'male_casualsuit05', 'shoes05', 'short02', civil=True, teinte=(.27, .18, .12), poil=(.2, .14, .1), tri0=(5200, 6200, 1500, 2200), lods=(3000, 700), extra=cape_extra(h))
    parts, J, Fa, cv, cw, cape = armure_brute(h, F, T); noms = NOMS+N.CAPE; J2 = dict(J); J2.update(cape); bd = liaisons(J2, Fa, noms)
    # palette provisoire : un texel par matériau
    mats = {}; L = []; C = []
    toile = np.concatenate([p['v'] for p in parts if p['groupe'] == 'Cape'])
    for p in parts:
        if p['groupe'] == 'Mains': continue
        if p['groupe'] == 'Cape':
            v_ = N.recentre_cape(p['v'], toile); n0, n1 = (normales(x, p['t'], soude(p['v'])) for x in (p['v'], v_)); d_ = qbet(n0, n1); p['n'] = S.qrot(d_, p['n']); p['v'] = v_
        k = mats.setdefault(p['mat'], len(mats)); v = p['v']; w = np.zeros((len(v), len(noms)))
        if p['groupe'] == 'Cape':
            for j in range(4):
                for bi, n in enumerate(p['os']):
                    m = p['j'][:, j] == bi; m &= p['w'][:, j] > 0
                    if not m.any(): continue
                    t = next((f'Cape_{l}{n[-1]}' for c, l in (('Mid', 'M'), ('Left', 'L'), ('Right', 'R')) if n.startswith(c) and n[-1].isdigit()), 'UpperChest'); w[m, noms.index(t)] += p['w'][m, j]
            w /= w.sum(1, keepdims=True)
        else: w[:, :len(NOMS)] = N.poids(v, p['groupe'], cv, cw)
        s = Surf(v, p['n'], np.tile([(k+.5)/16, .5], (len(v), 1)), w, p['t']); s.gr = p['groupe']; s.col[:, 3] = p['ao']; C.append((k, p)); (L).append(s)
    E = np.zeros(16); A = np.zeros((16, 16, 3)); O = np.zeros((16, 16, 3)); 
    for k, p in C: A[:, k] = np.clip(np.array(p['couleur']), 0, 1)**(1/2.2); O[:, k] = [.33 if p['metal'] > .3 else 1. if ('maille' in p['mat'] or 'panneaux' in p['mat'] or 'microfibre' in p['mat']) else .66, p['rug'], p['metal']]; E[k] = float(bool(p['emis']))
    enregistre(np.concatenate([A, 1-np.tile(E[None, :, None], (16, 1, 1))], 2), TEX+'/noctis_a.png'); enregistre(O, TEX+'/noctis_o.png')
    arm = joint([s for s in L if s.gr != 'Cape']); cp = joint([s for s in L if s.gr == 'Cape'])
    Gp, Pp = S.fk(S.LR[None], T); 
    def repos(s): return S.peau(s.v, np.concatenate([s.w[:, :len(NOMS)]], 1)+0, J, Fa, Gp[0], Pp[0])
    arm.extra['repos'] = repos(arm); w2 = cp.w.copy(); q = cp.w[:, :len(NOMS)].copy(); q[:, IDX['UpperChest']] = 1-q.sum(1)+q[:, IDX['UpperChest']]; cp.extra['repos'] = S.peau(cp.v, q, J, Fa, Gp[0], Pp[0])
    def cape_ds(s): return s
    a0 = simplifie(arm, 21000, poids_n=.5); c0 = simplifie(cp, 6000, poids_n=.4); e.d['materiaux']['armure'] = dict(shader='armure', textures={'texture_albedo': 'res://characters/textures/noctis_a.png', 'texture_orm': 'res://characters/textures/noctis_o.png', 'detail': 'res://characters/textures/detail_armure.png'}, valeurs={})
    # mains : gantelets issus des mains du corps
    mb = h.corps(False); ms = surf(mb); hd = [i for i, n in enumerate(NOMS) if any(k in n for k in ('Hand', 'Thumb', 'Index', 'Middle', 'Ring', 'Little'))]; k = ms.w[ms.t][:, :, hd].sum(2).min(1) > .25; ms = ms.garde(np.where(k)[0]); ms = Surf(ms.v+ms.n*.0025, ms.n, np.tile([(mats['Cuir pleine fleur']+.5)/16, .5], (len(ms.v), 1)), ms.w, ms.t); ms.extra['repos'] = S.peau(ms.v, ms.w, h.joints, F, Gp[0], Pp[0]); m0 = simplifie(ms, 2600)
    bm = liaisons(h.joints, F, NOMS)
    e.maillage('Armure0', 0, [('armure', a0)], noms, bd); e.maillage('Cape0', 0, [('armure', c0)], noms, bd); e.maillage('Gants0', 0, [('armure', m0)], NOMS, bm)
    e.maillage('Armure1', 1, [('armure', joint([simplifie(a0, 3200), simplifie(c0, 900)]))], noms, bd); e.maillage('Gants1', 1, [('armure', simplifie(m0, 400))], NOMS, bm)
    ma = Surf(S.peau(m0.v, m0.w, h.joints, F, Fa, np.array([J[n] for n in NOMS])), m0.n, m0.uv, np.concatenate([m0.w, np.zeros((len(m0.v), len(noms)-len(NOMS)))], 1), m0.t, m0.col, {'repos': m0.extra['repos']}); ma.n = normales(ma.v, ma.t, soude(ma.v))   # gantelets dans la pose de l'armure
    e.maillage('Armure2', 2, [('armure', joint([enveloppe(tuiles(joint([a0, ma])), 800, part_tete=.2, zone=lambda v: (v[:, 1] > J['Head'][1]-.03).astype(float)), simplifie(c0, 240)]))], noms, bd)
    e.fin(out+'/noctis')
def cape_extra(h):
    parts, g = N.lire(); cape = N.rig_cape(g); J = N.articulations(h); Fa = S.reperes(J); iu = IDX['UpperChest']; out = []
    for c in 'MLR':
        for k in range(7):
            n = f'Cape_{c}{k}'
            if k == 0: out.append((n, 'UpperChest', S.qinv(Fa[iu]), S.qrot(S.qinv(Fa[iu]), cape[n]-J['UpperChest'])))
            else: out.append((n, f'Cape_{c}{k-1}', (0, 0, 0, 1), cape[n]-cape[f'Cape_{c}{k-1}']))
    return out
G_ = {'gender': 1.}; F_ = {'gender': 0.}
def M(g, age, mu, we, he, cau=0., afr=0., asi=0., pr=.5): return dict(gender=g, age=age, muscle=mu, weight=we, height=he, caucasian=cau, african=afr, asian=asi, proportions=pr)
def uni(c, k=1.):
    def f(a): l = lum(a); return np.clip(np.array(c)*(l/max(l[l > .03].mean(), .02))[..., None]**k, 0, 1).astype(np.float32)
    return f
def foulard(c1, c2):
    def f(h, b):
        nz = h.joints['Head']; ym = nz[1]+.045; fo = lambda q: ym-.25*np.maximum(nz[2]+.06-q[:, 2], 0)
        s = morceau(b, lambda c, b: (b.w[b.t].mean(1)[:, IDX['Head']]+b.w[b.t].mean(1)[:, IDX['Neck']] > .55) & (c[:, 1] < fo(c)+.010) & (c[:, 1] > nz[1]-.075) & (np.abs(c[:, 0]) < .1), .0085); s.v[:, 1] = np.minimum(s.v[:, 1], fo(s.v)); s.n = normales(s.v, s.t)
        v = s.v; s.uv = np.stack([.5+np.arctan2(v[:, 0], v[:, 2]-nz[2])/6.3, (v[:, 1]-nz[1]+.09)/.16], 1).clip(0, 1); y, x = np.mgrid[0:256, 0:256]/256.; k = ((np.sin(x*120)*np.sin(y*60)) > .35)[..., None]; a = np.where(k, c2, c1).astype(np.float32); s.col[:, 0] = 0; return [(s, Tex(a, None, None, .9))]
    return f
def bonnet(c):
    def f(h, b):
        nz = h.joints['Head']; bo = lambda q: nz[1]+.108-.42*np.clip(nz[2]+.06-q[:, 2], 0, .14)
        s = morceau(b, lambda q, b: q[:, 1] > bo(q)-.012, .010); s.v[:, 1] = np.maximum(s.v[:, 1], bo(s.v)); s.n = normales(s.v, s.t)
        v = s.v; s.uv = np.stack([.5+np.arctan2(v[:, 0], v[:, 2]-nz[2])/6.3, (v[:, 1]-nz[1])/.2], 1).clip(0, 1); y, x = np.mgrid[0:256, 0:256]/256.; k = (.72+.28*np.abs(np.sin(x*150)))[..., None]*np.where((y > .55) & (y < .72), .85, 1.)[..., None]; s.col[:, 0] = 0; return [(s, Tex((np.array(c)*k).astype(np.float32), None, None, .95))]
    return f
def collant(c):
    def f(h, b):
        jm = [i for i, n in enumerate(NOMS) if 'Leg' in n or 'Hips' in n]; s = morceau(surf(h.corps(False)), lambda q, b: (b.w[b.t].mean(1)[:, jm].sum(1) > .9) & (q[:, 1] < h.joints['LeftUpperLeg'][1]-.12) & (q[:, 1] > .075), .0022); y, x = np.mgrid[0:128, 0:128]/128.; s.uv = s.uv*0+.5; s.col[:, 0] = 0
        return [(s, Tex(np.tile(np.array(c, np.float32), (32, 32, 1)), None, None, .62))]
    return f
def ens(*fs): return lambda h, b: sum((f(h, b) for f in fs), [])
NOIRC = (.35, .33, .33); BRUNC = (.8, .7, .6)
TAILLES = dict(braise=1.76, givre=1.81, aiguilleur=1.86, voyou_1=1.80, voyou_2=1.88, voyou_3=1.77, voyou_4=1.71, civil_h_1=1.80, civil_h_2=1.84, civil_h_3=1.67, civil_h_4=1.77, civil_h_5=1.86, civil_h_6=1.71, civil_f_1=1.68, civil_f_2=1.74, civil_f_3=1.56, civil_f_4=1.65, civil_f_5=1.63, civil_f_6=1.71)
def a_la_taille(macro, t):
    """règle la morphologie pour atteindre la taille voulue (m)"""
    a, b = .02, .98
    for _ in range(9):
        m = (a+b)/2
        if H.Humain({**macro, 'height': m}, {}, {}).taille < t: a = m
        else: b = m
    return {**macro, 'height': (a+b)/2}
LOOKS = {
 'braise': dict(macro=M(0, .5, .8, .46, .66, cau=.75, afr=.25), peau='middleage_caucasian_female', ton=(.88, .76, .66), yeux_c='ambre', hab=None, chaussures='shoes02', chaus=uni((.10, .085, .08)), coiffe='ponytail01', boss=C.braise, orm=1024, atl=1024, couvert=False, valeurs={'lueur': [1., .33, .06], 'lueur_force': 3.2}, nbp=[3600, 1400, 5600, 1500, 1200, 1900, 300], denp=[.8, .7, .6, .7], tri0=(0, 0, 0, 2600), lods=(3500, 900), teinte=(.16, .055, .035), poil=(.09, .05, .04)),
 'givre': dict(macro=M(1, .8, .45, .34, .58, cau=1), peau='old_caucasian_male', ton=(.80, .92, 1.04), yeux_c='glace', hab=None, chaussures='shoes02', chaus=uni((.22, .27, .32)), coiffe='short01', boss=C.givre, orm=1024, couvert=False, valeurs={'lueur': [.25, .65, 1.], 'lueur_force': 1.8}, nbp=[3600, 1300, 3600, 2600, 700, 1900, 3600, 300], denp=[.6, .7, .6, .6, .28], tri0=(0, 0, 0, 2000), lods=(3500, 900), teinte=(.86, .90, .94), poil=(.70, .76, .80)),
 'aiguilleur': dict(macro=M(1, .66, .62, .48, .60, cau=1), peau='middleage_caucasian_male', yeux_c='gris', hab='male_elegantsuit01', chaussures='shoes04', coiffe='short04', recolore=lambda a: np.where((lum(a) < .45)[..., None], a*np.array([1.25, 1.2, 1.35]), a*np.array([.93, .93, .95])).clip(0, 1).astype(np.float32), boss=C.aiguilleur, orm=1024, valeurs={'lueur': [.30, .80, 1.], 'lueur_force': 3.5}, nbp=[3600, 6600, 700, 6200, 300], denp=[.30], tri0=(0, 0, 0, 2000), lods=(3500, 900), teinte=(.46, .46, .48), poil=(.30, .29, .28)),
 'civil_h_1': dict(macro=M(1, .62, .45, .66, .5, cau=1), peau='middleage_caucasian_male', yeux_c='bleu', hab='male_casualsuit02', chaussures='shoes02', coiffe='short04', recolore=R('male_casualsuit02', (.36, .10, .12), (.20, .23, .30), c_bas=.8), teinte=(.50, .49, .48), poil=(.30, .27, .24)),
 'civil_h_2': dict(macro=M(1, .42, .6, .42, .62, afr=1), peau='young_african_male', yeux_c='noir', hab='male_casualsuit04', chaussures='shoes05', coiffe='afro01', recolore=R('male_casualsuit04', (.80, .56, .16), (.10, .10, .12), c_bas=.7), teinte=(.045, .04, .038), poil=(.04, .035, .03)),
 'civil_h_3': dict(macro=M(1, .92, .35, .4, .28, asi=1), peau='old_asian_male', yeux_c='noir', hab='male_casualsuit03', chaussures='shoes01', chaus=uni((.23, .145, .10)), coiffe='short01', recolore=R('male_casualsuit03', ((.62, .72, .82), (.88, .90, .92)), (.42, .38, .30), c_bas=.6), teinte=(.72, .72, .73), poil=(.6, .6, .6)),
 'civil_h_4': dict(macro=M(1, .5, .75, .52, .55, cau=.7, afr=.3), peau='middleage_caucasian_male', ton=(.80, .72, .64), yeux_c='brun', hab='male_casualsuit05', chaussures='shoes01', chaus=uni((.23, .145, .10)), coiffe='short02', recolore=R('male_casualsuit05', (.34, .20, .11), (.13, .16, .22), (.80, .78, .72), c_bas=.8), teinte=(.075, .062, .055), poil=(.06, .05, .045)),
 'civil_h_5': dict(macro=M(1, .6, .55, .5, .7, afr=1), peau='middleage_african_male', yeux_c='brun', hab='male_elegantsuit01', chaussures='shoes04', coiffe='short01', recolore=lambda a: np.where((lum(a) < .45)[..., None], a*np.array([1.7, 1.9, 2.5]), a).clip(0, 1).astype(np.float32), teinte=(.10, .095, .09), poil=(.05, .045, .04)),
 'civil_h_6': dict(macro=M(1, .45, .5, .82, .42, asi=1), peau='young_asian_male', yeux_c='noir', hab='male_worksuit01', chaussures='shoes02', coiffe='short02', recolore=salopette((.20, .33, .50)), teinte=(.05, .048, .05), poil=(.05, .045, .045)),
 'civil_f_1': dict(macro=M(0, .4, .5, .42, .5, cau=1), ton=(.95, .87, .80), peau='young_caucasian_female', yeux_c='vert', hab='female_casualsuit01', chaussures='shoes05', coiffe='ponytail01', recolore=R('female_casualsuit01', (.86, .83, .78), None, motif=rayures((.13, .18, .33), 30, .4)), teinte=(.36, .21, .11), poil=(.25, .16, .10)),
 'civil_f_2': dict(macro=M(0, .45, .55, .5, .6, afr=1), peau='young_african_female', yeux_c='brun', hab='male_casualsuit03', chaussures='shoes05', coiffe='afro01', recolore=R('male_casualsuit03', ((.78, .36, .12), (.93, .70, .25)), (.12, .13, .17), c_bas=.7), teinte=(.10, .065, .045), poil=(.05, .04, .035)),
 'civil_f_3': dict(plus=collant((.055, .05, .058)), macro=M(0, .9, .35, .52, .22, asi=1), peau='old_asian_female', yeux_c='noir', hab='female_elegantsuit01', chaussures='shoes03', coiffe='short02', recolore=R('female_elegantsuit01', ((.40, .16, .26), (.62, .36, .44)), (.20, .19, .23)), teinte=(.60, .59, .60), poil=(.4, .39, .38)),
 'civil_f_4': dict(macro=M(0, .42, .68, .38, .5, asi=1), ton=(.95, .87, .80), peau='young_asian_female', yeux_c='noir', hab='male_casualsuit01', chaussures='shoes05', coiffe='long01', recolore=R('male_casualsuit01', (.88, .30, .30), (.09, .10, .13)), teinte=(.06, .05, .05), poil=(.08, .065, .06)),
 'civil_f_5': dict(plus=collant((.055, .05, .058)), macro=M(0, .62, .45, .8, .42, afr=1), peau='middleage_african_female', yeux_c='brun', hab='female_elegantsuit01', chaussures='shoes03', coiffe='short04', recolore=R('female_elegantsuit01', ((.10, .40, .42), (.75, .82, .72)), (.10, .11, .16)), teinte=(.085, .06, .05), poil=(.06, .045, .04)),
 'civil_f_6': dict(macro=M(0, .55, .5, .5, .58, cau=.8, asi=.2), peau='middleage_caucasian_female', ton=(.93, .85, .78), yeux_c='noisette', hab='male_casualsuit05', chaussures='shoes01', chaus=uni((.23, .145, .10)), coiffe='short01', recolore=R('male_casualsuit05', (.60, .50, .36), (.17, .21, .30), (.92, .90, .86), c_bas=.8), teinte=(.24, .15, .09), poil=(.17, .11, .07)),
 'voyou_1': dict(macro=M(1, .45, .85, .55, .6, cau=1), peau='young_caucasian_male2', yeux_c='gris', hab='male_casualsuit05', chaussures='shoes02', coiffe='short04', recolore=R('male_casualsuit05', (.075, .075, .085), (.10, .11, .13), (.30, .05, .05), motif=usure(.6)), plus=foulard((.42, .05, .05), (.85, .80, .75)), teinte=(.20, .15, .10), poil=(.17, .12, .09)),
 'voyou_2': dict(macro=M(1, .5, .9, .75, .48, afr=1), peau='middleage_african_male', yeux_c='brun', hab='male_casualsuit04', chaussures='shoes02', coiffe='', recolore=R('male_casualsuit04', (.15, .16, .15), (.22, .21, .17), motif=usure(1.)), plus=bonnet((.12, .13, .12))),
 'voyou_3': dict(macro=M(1, .55, .7, .85, .5, cau=.7, asi=.3), peau='middleage_caucasian_male', ton=(.92, .84, .78), yeux_c='brun', hab='male_worksuit01', chaussures='shoes02', coiffe='short02', recolore=salopette((.33, .27, .19), 1.4), teinte=(.25, .15, .09), poil=(.2, .12, .08)),
 'voyou_4': dict(macro=M(0, .45, .75, .4, .62, cau=.6, asi=.4), peau='young_caucasian_female2', yeux_c='gris', hab='male_casualsuit05', chaussures='shoes02', coiffe='ponytail01', recolore=R('male_casualsuit05', (.30, .09, .07), (.07, .07, .08), (.12, .12, .13), motif=usure(.5)), plus=foulard((.07, .07, .08), (.30, .30, .32)), teinte=(.30, .06, .07), poil=(.10, .06, .05)),
}
if __name__ == '__main__':
    out = sys.argv[1]; os.makedirs(TEX, exist_ok=True)
    for l in sys.argv[2:]:
        if l == 'noctis': noctis(out)
        else: d = dict(details={}, expr={}); d.update(LOOKS[l]); d['macro'] = a_la_taille(d['macro'], TAILLES[l]); humain(out, l, **d)[0].fin(out+'/'+l)
