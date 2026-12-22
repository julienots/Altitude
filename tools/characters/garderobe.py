"""Recoloration des vêtements CC0 : zones haut/bas, logos et liserés effacés, teintes et motifs."""
import numpy as np
from scipy.ndimage import gaussian_filter as gf, binary_dilation as dil
def lum(a): return a@np.array([.3, .59, .11], np.float32)
def grille(a): h, w = a.shape[:2]; y, x = np.mgrid[0:h, 0:w]; return x/w, y/h
def combler(a, garder, zone, s=9):
    """remplace les pixels non gardés de la zone par la moyenne pondérée de leurs voisins gardés, plus le grain du tissu"""
    w = (garder & zone).astype(np.float32); o = a.copy(); n = 0; d = np.zeros_like(a); p = np.zeros(w.shape, np.float32)
    for k in (s, s*3, s*9): 
        g = gf(w, k); c = np.stack([gf(a[..., i]*w, k) for i in range(3)], -1)/np.maximum(g, 1e-4)[..., None]; m = np.clip(g/.05, 0, 1)*(1-p); d += c*m[..., None]; p += m
    d = d/np.maximum(p, 1e-3)[..., None]; r = np.random.default_rng(3).normal(0, .012, w.shape)[..., None]; f = gf((~garder & zone).astype(np.float32), 1.5)[..., None]*1.3; f = np.clip(f, 0, 1); return o*(1-f)+(d+r)*f
def teint(a, m, c, contraste=1., grain=0.):
    """teinte la zone m en gardant plis et trame"""
    l = lum(a); q = m & (l > .05); k = l/max(np.median(l[q]) if q.any() else 1, .02); k = np.clip(k, .15, 2.4)**contraste; b = np.clip(np.array(c)*k[..., None], 0, 1); return np.where(m[..., None], b, a)
ZONES = {   # bas : fonction(x, y) -> zone du pantalon ; le reste est le haut
    'male_casualsuit02': lambda x, y: (y > .415) & (x < .72), 'male_casualsuit04': lambda x, y: (y > .415), 'male_casualsuit06': lambda x, y: y > .43,
    'female_casualsuit01': lambda x, y: (y > .435) & (x < .76), 'female_casualsuit02': lambda x, y: (y > .40) & (x < .73), 'female_sportsuit01': lambda x, y: (y > .44) & (x < .755),
    'male_casualsuit03': lambda x, y: (y < .6) & (x > .09) & (x < .43) | (y < .6) & (x > .43) & (x < .79), 'male_casualsuit05': lambda x, y: (y > .56) & (x < .565), 'male_casualsuit01': lambda x, y: (x > .36) & (x < .72), 'female_elegantsuit01': lambda x, y: (y < .5) & (x < .77)}
def recolore(nom, haut=None, bas=None, second=None, motif=None, c_bas=1., c_haut=1.):
    """haut/bas/second : couleurs sRGB 0..1. second = chemise rayée sous la veste ou seconde teinte des rayures."""
    def f(a):
        if nom in ('male_casualsuit03', 'male_casualsuit05'):   # hors du patron : couleur du tissu le plus proche, pour qu'aucun bord ne soit noir
            from scipy.ndimage import distance_transform_edt
            from scipy.ndimage import binary_closing, binary_erosion
            m = binary_erosion(binary_closing(np.pad(a.max(2) > .13, 12), iterations=9)[12:-12, 12:-12], iterations=3); i = distance_transform_edt(~m, return_indices=True)[1]; a = np.where(m[..., None], a, a[i[0], i[1]])
        x, y = grille(a); b = ZONES[nom](x, y) if nom in ZONES else np.zeros(x.shape, bool); h = ~b; r, g, bl = a[..., 0], a[..., 1], a[..., 2]
        if nom in ('male_casualsuit02', 'male_casualsuit04', 'female_casualsuit01', 'female_casualsuit02', 'female_sportsuit01'):
            tissu = (bl > r*1.6) & (bl > .3); fond = (abs(r-bl) < .06) & (r > .7) if 'female' in nom else np.zeros_like(b); mauvais = dil(~tissu & ~fond & h, iterations=3); a = combler(a, ~mauvais & tissu, h)
            if haut is not None: a = teint(a, h, haut, c_haut)
        elif nom == 'male_casualsuit06':
            mauvais = dil(((a.max(2)-a.min(2)) > .05) | (lum(a) < .72), iterations=4) & h; a = combler(a, ~mauvais, h)
            if haut is not None: a = teint(a, h, haut, 1.6)
        elif nom in ('male_casualsuit05', 'male_casualsuit03', 'female_elegantsuit01'):
            # classement par voisinage : rayures rouges de la chemise contre bleu du jean ou uni de la jupe
            cs, cb = gf((r > g*1.18).astype(np.float32), 7), gf((bl > r*1.12).astype(np.float32), 7)
            if nom == 'male_casualsuit03': b = (cb > cs) & (cb > 1e-6); h = ~b; ray = h
            elif nom == 'female_elegantsuit01': ray = (cs > .06) | dil(r > g*1.18, iterations=6); b = ~ray; h = ray
            else: ray = (cs > .13) & h; 
            uni = h & ~ray
            if nom == 'male_casualsuit05' and haut is not None: a = teint(a, uni, haut, c_haut)
            s = second if nom == 'male_casualsuit05' else haut
            if s is not None: t = np.clip((lum(a)-.12)/.33, 0, 1)[..., None]; s0, s1 = (s if isinstance(s[0], (tuple, list)) else (s, tuple(np.array(s)*.82))); a = np.where(ray[..., None], np.array(s0)*(1-t)+np.array(s1)*t, a)
        elif haut is not None: a = teint(a, h, haut, c_haut)
        if 'female' in nom and 'elegant' not in nom: fd = (a.min(2) > .70) & b; a = combler(a, ~dil(fd, iterations=3), b)
        if bas is not None: a = teint(a, b, bas, c_bas)
        if motif is not None: a = motif(a, h, x, y)
        return np.clip(a, 0, 1).astype(np.float32)
    return f
def salopette(toile, usee=0.):
    """bleu de travail : liserés blancs du patron effacés, toile reteintée, tee-shirt gardé"""
    def f(a):
        x, y = grille(a); tee = (x > .315) & (x < .69) & (y < .345); blanc = dil(a.min(2) > .62, iterations=3) & ~tee; bleu = (a[..., 2] > a[..., 0]*1.2) & ~blanc; a = np.where(blanc[..., None], combler(a, bleu, np.ones_like(bleu)), a)
        a = teint(a, dil(bleu, iterations=2) & ~tee | blanc, toile, 1.1); a = np.where(tee[..., None], a*.88, a); return (usure(usee)(a, None, x, y) if usee else a).clip(0, 1).astype(np.float32)
    return f
def rayures(c, n=26, l=.5):
    def m(a, h, x, y): k = ((y*n) % 1 < l) & h & (y < .42); g = lum(a)/max(np.median(lum(a)[h]), .02); return np.where(k[..., None], np.clip(np.array(c)*g[..., None], 0, 1), a)
    return m
def usure(q=.5, s=5):
    """saleté et décoloration irrégulières"""
    def m(a, h, x, y): r = np.random.default_rng(s); n = sum(gf(r.normal(size=x.shape), k)*k*w for k, w in ((40, 1), (14, .7), (4, .4))); n = (n-n.mean())/n.std(); return a*(1-.22*q*np.clip(n, -.5, 2)[..., None])
    return m
