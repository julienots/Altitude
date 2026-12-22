"""Fabrique les textures procédurales des effets (aucune source externe) : python textures.py dossier_sortie
traces_a.png  4x2 cases de 512 : R clarté, G rugosité, B masque de chaleur ou de givre, A opacité
traces_n.png  mêmes cases : RG normale, B hauteur (0,5 = surface)
  cases : 0 cratère fissuré, 1 fissures étendues, 2 brûlure, 3 coulée fondue / 4 givre, 5 gomme de pneu, 6 éclat d'impact, 7 verre étoilé
bruit.png     512 répétable : R nuage, G crêtes, B bord de cellules, A grain fin
nanofibres.png 512 répétable : R distance au réseau de fibres, G ordre de pousse, B distance au bord d'hexagone, A numéro d'hexagone
"""
import sys, os
import numpy as np
from scipy import ndimage
from scipy.spatial import cKDTree
from PIL import Image, ImageDraw
sortie = sys.argv[1]; os.makedirs(sortie, exist_ok=True)
N = 512; g = np.random.default_rng(7)
ss = lambda a, b, x: (lambda t: t*t*(3-2*t))(np.clip((x-a)/(b-a), 0, 1))

def bruit(n, f, octaves=5, gain=.5, graine=0):
    """Bruit fractal répétable, moyenne 0, écart-type 1."""
    r = np.random.default_rng(graine); o = np.zeros((n, n)); a = 1.
    for _ in range(octaves):
        q = np.pad(r.standard_normal((f, f)), 3, mode="wrap"); c = 3+np.arange(n)*f/n
        o += a*ndimage.map_coordinates(q, np.meshgrid(c, c, indexing="ij"), order=3); a *= gain; f *= 2
        if f > n//2: break
    return (o-o.mean())/o.std()

y, x = np.mgrid[0:N, 0:N].astype(float); X = (x+.5)/N*2-1; Y = (y+.5)/N*2-1; R = np.hypot(X, Y); T = np.arctan2(Y, X)
def voro(p, wx, wy):
    d, i = cKDTree(p).query(np.stack([wx, wy], -1).reshape(-1, 2), k=2)
    e = (d[:, 1]**2-d[:, 0]**2)/(2*np.linalg.norm(p[i[:, 0]]-p[i[:, 1]], axis=1)+1e-6)   # vraie distance à l'arête
    return e.reshape(N, N), i[:, 0].reshape(N, N)

def normale(h, force):
    gy, gx = np.gradient(h*N/2*force); l = np.sqrt(gx*gx+gy*gy+1)
    return np.stack([.5-.5*gx/l, .5+.5*gy/l], -1)

def cratere(graine, coeur, n1, etendue, profondeur):
    """Dalles brisées : cellules serrées au centre, longues fissures rayonnantes, chaque morceau bascule."""
    r = np.random.default_rng(graine); wx = X+.028*bruit(N, 9, 5, .6, graine+1); wy = Y+.028*bruit(N, 9, 5, .6, graine+2)
    rad = coeur*r.uniform(0, 1, n1)**.75*1.9; a = r.uniform(0, 2*np.pi, n1)
    ext = np.stack([r.uniform(-1.2, 1.2, 60), r.uniform(-1.2, 1.2, 60)], -1)
    p = np.concatenate([np.stack([rad*np.cos(a), rad*np.sin(a)], -1), ext]); bord, i = voro(p, wx, wy); q = bruit(N, 5, 4, .5, graine+3)
    largeur = .020*np.clip(1.25-R/etendue, 0, 1)**1.3*(1+.35*bruit(N, 24, 3, .5, graine+4)).clip(.15)
    fiss = 1-ss(largeur*.4, largeur+.004, bord); fiss *= ss(0, .004, largeur)
    # fissures maîtresses
    im = Image.new("L", (N*2, N*2)); d = ImageDraw.Draw(im)
    def branche(px, py, a, l, w, prof):
        while l > 0 and w > .6:
            pas = r.uniform(.02, .06); a += r.normal(0, .30); nx, ny = px+np.cos(a)*pas, py+np.sin(a)*pas
            d.line([(px+1)*N, (py+1)*N, (nx+1)*N, (ny+1)*N], fill=255, width=max(1, int(w))); px, py = nx, ny; l -= pas; w *= .955
            if prof and r.random() < .16: branche(px, py, a+r.choice([-1, 1])*r.uniform(.5, 1.1), l*.55, w*.7, prof-1)
    k = 9
    for j in range(k): branche(coeur*.45*np.cos(j*6.283/k), coeur*.45*np.sin(j*6.283/k), j*6.283/k+r.normal(0, .25), r.uniform(.45, .9)*etendue, r.uniform(5, 9), 2)
    ligne = np.asarray(im.resize((N, N), Image.LANCZOS))/255.; fiss = np.maximum(fiss, ligne.clip(0, 1))
    c = p[i]; rc = np.hypot(c[..., 0], c[..., 1]); proche = 1-ss(coeur*.7, coeur*1.75, rc)
    tilt = r.normal(0, 1, (len(p), 2))[i]; niv = r.uniform(-1, .6, len(p))[i]
    h = -profondeur*(1-ss(0, coeur*1.35, R)) + proche*(.030*niv + .55*((X-c[..., 0])*tilt[..., 0]+(Y-c[..., 1])*tilt[..., 1])*.35) + .022*np.exp(-((R-coeur*1.45)/(coeur*.3))**2)*(1+.6*q)
    h += .0016*bruit(N, 40, 4, .6, graine+5)*(1+3*proche); hf = h-.045*ndimage.gaussian_filter(fiss, .9)
    broye = (1-ss(coeur*.15, coeur*.8, R+.05*q))
    clair = .60+.10*proche*r.normal(0, 1, len(p))[i]+.05*bruit(N, 30, 4, .6, graine+6)*(proche*.7+.3)+.13*broye
    clair *= 1-.93*np.clip(fiss*1.15, 0, 1); clair *= 1-.45*np.clip(ndimage.gaussian_filter(fiss, 5)*1.6, 0, .8)*(proche*.6+.4)
    pous = (1-ss(coeur*.8, etendue*.95, R+.10*q))*.34*(.6+.4*bruit(N, 14, 4, .6, graine+7)).clip(0)
    alpha = np.clip(np.maximum.reduce([fiss*(1-ss(etendue*.8, etendue, R)), proche*(1-ss(coeur*1.2, coeur*1.75, R+.04*q)), pous]), 0, 1)
    chaleur = np.clip(fiss*(1-ss(coeur*.6, coeur*1.6, R)) + .6*broye, 0, 1)
    return np.stack([clair, .82+.1*broye, chaleur, alpha], -1), hf

def brulure():
    q = bruit(N, 5, 6, .62, 31); st = bruit(N, 3, 3, .5, 32); ray = ndimage.map_coordinates(bruit(N, 6, 5, .6, 33), [(T/6.2832*N*1.) % N, (R*70) % N], order=1, mode="wrap")
    d = R*(1+.10*ray)+.055*q; a = (1-ss(.18, .93, d))**1.3*(1+.18*q+.10*st).clip(.4, 1.25)
    clair = .035+.16*ss(.25, .75, d)+.02*bruit(N, 40, 3, .6, 34)+.20*np.exp(-((d-.09)/.09)**2)
    return np.stack([clair, np.full_like(R, .93), (1-ss(.05, .42, d))*np.clip(.5+.6*np.abs(q), 0, 1), a*.95], -1), .0008*bruit(N, 34, 4, .6, 35)

def fondu():
    """Bande horizontale qui se répète en u : sillon vitrifié au bord boursouflé, tracé par un rayon."""
    q = bruit(N, 6, 5, .6, 41); d = np.abs(Y)*(1+.16*bruit(N, 4, 4, .5, 42)*1.)+.045*q
    sillon = 1-ss(.10, .30, d); levre = np.exp(-((d-.33)/.075)**2)
    h = -.05*sillon+.022*levre*(1+.5*q)+.0035*bruit(N, 24, 4, .6, 43)
    a = np.clip(1-ss(.42, .92, d), 0, 1)**.9; clair = .05+.05*levre+.03*sillon*(1+q)
    return np.stack([clair, .88-.62*sillon, np.clip(sillon+.35*levre*(q > .2), 0, 1), a], -1), h

def givre():
    r = np.random.default_rng(51); S = 2; im = Image.new("L", (N*S, N*S)); d = ImageDraw.Draw(im); im2 = Image.new("L", (N*S, N*S)); d2 = ImageDraw.Draw(im2)
    def plume(px, py, a, l, w, prof):
        n = max(3, int(l/.012)); s = r.choice([-1, 1])
        for j in range(n):
            a += r.normal(0, .035)+.006*s; nx, ny = px+np.cos(a)*l/n, py+np.sin(a)*l/n; u = 1-j/n
            c = int(255*np.clip(.45+.55*u, 0, 1)); q = [(px+1)*N*S/2, (py+1)*N*S/2, (nx+1)*N*S/2, (ny+1)*N*S/2]
            d.line(q, fill=c, width=max(1, int(w*u*S+.5))); px, py = nx, ny
            if prof and j > 1 and j % 2 == 0:
                for c2 in (-1, 1): plume(px, py, a+c2*(1.0+r.normal(0, .06)), l*.42*u*r.uniform(.5, 1.1), w*.55, prof-1)
    for j in range(120):
        t = r.uniform(0, 6.283); ra = .74*r.uniform(0, 1)**.55; plume(ra*np.cos(t), ra*np.sin(t), t+r.normal(0, .7), r.uniform(.12, .36), 2.2, 2)
    f = np.asarray(im.resize((N, N), Image.LANCZOS))/255.; q = bruit(N, 7, 5, .6, 52)
    voile = (1-ss(.35, .95, R+.09*q))*(.34+.12*q).clip(0, .6); a = np.clip(voile+f*(1-ss(.8, 1., R)), 0, 1)
    ordre = np.clip(R+.06*q-.05*f, 0, 1)
    return np.stack([.74+.26*f, .42-.22*f, ordre, a], -1), .02*ndimage.gaussian_filter(f, 1.)+.002*bruit(N, 50, 3, .6, 53)

def pneu():
    q = bruit(N, 12, 5, .6, 61); st = bruit(N, 60, 2, .5, 62).mean(1, keepdims=True)*2.4; d = np.abs(Y)
    a = (1-ss(.45, .75, d+.05*q))*(.50+.17*np.repeat(st, N, 1)+.17*q).clip(.03, .85); a *= .6+.4*ss(.05, .16, np.abs(((Y*4.5) % 1)-.5)+.03*q)
    return np.stack([.045+0*R, .80+0*R, 0*R, a], -1), 0*R

def eclat():
    q = bruit(N, 5, 5, .6, 71); fa = np.abs(np.sin(T*2.5+q*.8)); r0 = .23+.10*fa+.05*q; tr = 1-ss(r0*.5, r0, R); bord = np.exp(-((R-r0*1.15)/.06)**2)
    fi = np.zeros((N, N)); _, h2 = cratere(75, .15, 40, .62, .02)
    f2, _ = cratere(75, .15, 40, .62, .02)
    clair = .52+.18*bord-.42*(1-ss(0, r0*.7, R)); a = np.maximum(tr, f2[..., 3]*.9); c = np.where(tr > .3, clair, f2[..., 0])
    return np.stack([c+.05*bruit(N, 30, 4, .6, 72), .85+0*R, tr, np.clip(a, 0, 1)], -1), h2-.09*tr*(1+.35*q)+.012*bord

def verre():
    r = np.random.default_rng(81); im = Image.new("L", (N*2, N*2)); d = ImageDraw.Draw(im); k = 22; an = np.sort(r.uniform(0, 6.283, k)); ray = []
    for a in an:
        p = [(0., 0.)]; l = r.uniform(.6, 1.); n = 14
        for j in range(n): a += r.normal(0, .035); p.append((p[-1][0]+np.cos(a)*l/n, p[-1][1]+np.sin(a)*l/n))
        ray.append(p); d.line([((u+1)*N, (v+1)*N) for u, v in p], fill=230, width=2)
    for j in (1, 2, 3, 5, 7, 10):
        for i in range(k):
            if r.random() < .82: a, b = ray[i][j], ray[(i+1) % k][min(13, j+int(r.integers(0, 2)))]; d.line([(a[0]+1)*N, (a[1]+1)*N, (b[0]+1)*N, (b[1]+1)*N], fill=200, width=2)
    f = np.asarray(im.resize((N, N), Image.LANCZOS))/255.; blanc = np.exp(-(R/.10)**2)*(.7+.3*bruit(N, 40, 3, .6, 82)); a = np.clip(f*(1-ss(.55, 1, R))+blanc, 0, 1)
    return np.stack([.86+0*R, .25+0*R, 0*R, a], -1), .02*f

A = np.zeros((2*N, 4*N, 4)); B = np.zeros((2*N, 4*N, 3)); B[...] = .5
for k, (c, h) in enumerate([cratere(11, .27, 95, .95, .085), cratere(23, .13, 46, .98, .03), brulure(), fondu(), givre(), pneu(), eclat(), verre()]):
    s = np.s_[k//4*N:(k//4+1)*N, k%4*N:(k%4+1)*N]; bande = k in (3, 5)
    m = 1-ss(.93, .985, np.abs(Y) if bande else np.maximum(np.abs(X), np.abs(Y))); c = c.copy(); c[..., 3] *= m
    A[s] = c; B[s] = np.concatenate([normale(h, 1.), np.clip(.5+h*4, 0, 1)[..., None]], -1)
im8 = lambda a: Image.fromarray((np.clip(a, 0, 1)*255+.5).astype(np.uint8))
im8(A).save(sortie+"/traces_a.png", optimize=True); im8(B).save(sortie+"/traces_n.png", optimize=True)

# bruit répétable
def cellules(n, nb, graine, reg=0.):
    r = np.random.default_rng(graine); p = r.uniform(0, 1, (nb, 2)); q = (p[None]+np.array([[i, j] for i in (-1, 0, 1) for j in (-1, 0, 1)])[:, None]).reshape(-1, 2)
    w = np.stack([(x+.5)/N+.012*bruit(N, 6, 4, .55, graine+1), (y+.5)/N+.012*bruit(N, 6, 4, .55, graine+2)], -1).reshape(-1, 2)
    d, i = cKDTree(q).query(w, k=3); e = np.minimum(*[(d[:, k]**2-d[:, 0]**2)/(2*np.linalg.norm(q[i[:, 0]]-q[i[:, k]], axis=1)+1e-6) for k in (1, 2)])
    return e.reshape(N, N)
nu = .5+.17*bruit(N, 4, 6, .55, 91); cr = 1-np.abs(bruit(N, 5, 6, .55, 92))*.62; ce = np.clip(cellules(N, 60, 93)*16, 0, 1); gr = .5+.2*bruit(N, 64, 3, .8, 94)
im8(np.stack([nu, cr, ce, gr], -1)).save(sortie+"/bruit.png")

# réseau de nanofibres : deux échelles de cellules déformées, vues comme des vaisseaux
c1 = cellules(N, 42, 101); c2 = cellules(N, 230, 105); l1 = np.clip(c1*22, 0, 1); l2 = np.clip(c2*46, 0, 1)
fib = np.minimum(l1, .22+.78*l2); ordre = np.clip(.5+.2*bruit(N, 9, 4, .6, 109), 0, 1)
nx, ny = 12, 14; u = (x+.5)/N*nx; v = (y+.5)/N*ny*np.sqrt(3)/2*(2/np.sqrt(3))   # 12 x 14 hexagones répétables
best = np.full((N, N), 9e9); sec = best.copy(); idh = np.zeros((N, N)); ids = np.random.default_rng(3).uniform(0, 1, (ny, nx))
for j in range(-1, ny+1):
    for i in range(-1, nx+1):
        cx = i+.5*(j % 2)+.25; cy = j+.5; dx = u-cx; dy = (v-cy)*.866
        d = np.maximum(np.abs(dx), np.abs(dx)*.5+np.abs(dy)*.866); m = d < best
        sec = np.where(m, best, np.minimum(sec, d)); idh = np.where(m, ids[j % ny, i % nx], idh); best = np.where(m, d, best)
im8(np.stack([fib, ordre, np.clip((.5-best)*2, 0, 1), idh], -1)).save(sortie+"/nanofibres.png")
print("textures écrites")
