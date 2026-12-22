"""Simule un gaz chaud en 3D puis cuit une planche d'animation (8x8 images) éclairable.

Usage : python simuler_fumee.py {explosion|fumee|feu|boule} dossier_sortie [taille_grille]
Sorties :
  <nom>_a.png  R lumière venant de droite, G de gauche, B du haut, A opacité (non prémultiplié)
  <nom>_b.png  R émission (racine carrée), G et B vecteurs de mouvement (0,5 = nul, 1 = +ECH_MV image)
Solveur maison : advection MacCormack, tourbillons confinés, pression par transformée en sinus (bords ouverts).
"""
import sys, os, time
import numpy as np
from scipy import fft, ndimage
from numba import njit, prange, set_num_threads
from PIL import Image

set_num_threads(int(os.environ.get("FILS", "2")))
ECH_MV = 0.06   # déplacement maximal codé, en fraction de vignette, entre deux images

@njit(parallel=True, fastmath=True)
def advecter(q, u, v, w, dt, sens):
    X, Y, Z = q.shape
    o = np.empty_like(q)
    for i in prange(X):
        for j in range(Y):
            for k in range(Z):
                x = min(max(i - sens*dt*u[i,j,k], 0.), X-1.001)
                y = min(max(j - sens*dt*v[i,j,k], 0.), Y-1.001)
                z = min(max(k - sens*dt*w[i,j,k], 0.), Z-1.001)
                a = int(x); b = int(y); c = int(z)
                fx = x-a; fy = y-b; fz = z-c
                o[i,j,k] = (((q[a,b,c]*(1-fz)+q[a,b,c+1]*fz)*(1-fy)+(q[a,b+1,c]*(1-fz)+q[a,b+1,c+1]*fz)*fy)*(1-fx)
                    + ((q[a+1,b,c]*(1-fz)+q[a+1,b,c+1]*fz)*(1-fy)+(q[a+1,b+1,c]*(1-fz)+q[a+1,b+1,c+1]*fz)*fy)*fx)
    return o

@njit(parallel=True, fastmath=True)
def corriger(q, a, b, u, v, w, dt):
    """MacCormack borné par les voisins de départ, pour garder les volutes nettes sans oscillation."""
    X, Y, Z = q.shape
    o = np.empty_like(q)
    for i in prange(X):
        for j in range(Y):
            for k in range(Z):
                x = int(min(max(i-dt*u[i,j,k], 0.), X-1.001)); y = int(min(max(j-dt*v[i,j,k], 0.), Y-1.001)); z = int(min(max(k-dt*w[i,j,k], 0.), Z-1.001))
                lo = 1e9; hi = -1e9
                for e in range(2):
                    for f in range(2):
                        for g in range(2):
                            s = q[x+e,y+f,z+g]
                            lo = min(lo, s); hi = max(hi, s)
                o[i,j,k] = min(max(a[i,j,k] + .5*(q[i,j,k]-b[i,j,k]), lo), hi)
    return o

def transporter(q, u, v, w, dt):
    a = advecter(q, u, v, w, dt, 1.)
    return corriger(q, a, advecter(a, u, v, w, dt, -1.), u, v, w, dt)

def D(q, ax): return np.gradient(q, axis=ax).astype(np.float32)

class Gaz:
    def __init__(s, n, e=1.):
        s.n = n; s.q = n/160*e     # e : grossissement de la scène dans le cube simulé
        z = lambda: np.zeros((n, n, n), np.float32)
        s.u, s.v, s.w, s.d, s.t, s.c = z(), z(), z(), z(), z(), z()
        k = 2 - 2*np.cos(np.pi*np.arange(1, n+1)/n)
        s.k = (k[:, None, None] + k[None, :, None] + k[None, None, :]).astype(np.float32)
        a = (np.arange(n) + .5)/n*2 - 1
        s.x, s.y, s.z = np.meshgrid(a, a, a, indexing="ij")
        s.x, s.y, s.z = (q.astype(np.float32) for q in (s.x, s.y, s.z))
        b = np.clip((1 - np.maximum(np.maximum(abs(s.x), abs(s.y)), abs(s.z)))/.09, 0, 1)
        s.bord = (b*b*(3-2*b)).astype(np.float32)
        s.x /= e; s.y /= e; s.z /= e
    def pas(s, dt, pousse, tourb, visc=0., div=None, poids=0.):
        u, v, w = s.u, s.v, s.w
        s.u, s.v, s.w = (transporter(q, u, v, w, dt) for q in (u, v, w))
        s.d, s.t, s.c = (transporter(q, u, v, w, dt) for q in (s.d, s.t, s.c))
        s.v += dt*(pousse*s.t - poids*s.d)
        if tourb > 0:
            ox = D(s.w, 1)-D(s.v, 2); oy = D(s.u, 2)-D(s.w, 0); oz = D(s.v, 0)-D(s.u, 1)
            m = np.sqrt(ox*ox+oy*oy+oz*oz)
            nx, ny, nz = D(m, 0), D(m, 1), D(m, 2)
            l = 1/np.sqrt(nx*nx+ny*ny+nz*nz+1e-6)
            nx *= l; ny *= l; nz *= l
            g = tourb*dt
            s.u += g*(ny*oz-nz*oy); s.v += g*(nz*ox-nx*oz); s.w += g*(nx*oy-ny*ox)
        r = D(s.u, 0)+D(s.v, 1)+D(s.w, 2)
        if div is not None:
            r -= div; s.d *= np.exp(-.35*dt*div); s.c *= np.exp(-.2*dt*div)
        p = fft.dstn(r, type=2, workers=2)
        p = fft.idstn(-p/s.k, type=2, workers=2).astype(np.float32)
        s.u -= D(p, 0); s.v -= D(p, 1); s.w -= D(p, 2)
        if visc: s.u *= 1-visc*dt; s.v *= 1-visc*dt; s.w *= 1-visc*dt

def bruit(n, graine, base=4, octaves=4, gain=.55):
    g = np.random.default_rng(graine); o = np.zeros((n, n, n), np.float32); a = 1.; f = base; tot = 0
    for _ in range(octaves):
        q = g.standard_normal((f+3,)*3).astype(np.float32)
        c = np.linspace(1, f+1, n)
        r = ndimage.map_coordinates(q, np.meshgrid(c, c, c, indexing="ij"), order=2, mode="nearest") if f < 40 else ndimage.zoom(q, n/(f+3), order=1)[:n, :n, :n]
        o += a*r; tot += a*a; a *= gain; f *= 2
    return o/np.sqrt(tot)

_agit = []
def agiter(s, masque, force, i):
    """Brasse le gaz avec un bruit fractal décalé à chaque appel : c'est lui qui donne les bourgeons."""
    n = s.n
    if not _agit: _agit.extend(bruit(n, 70+q, 6, 4, .8) for q in range(3))
    d = np.random.default_rng(900+i).integers(0, n, 3)
    for q, c in ((s.u, 0), (s.v, 1), (s.w, 2)): q += masque*force*np.roll(_agit[c], d, (0, 1, 2))

def lumiere(tau): return .52*np.exp(-tau) + .33*np.exp(-.33*tau) + .15*np.exp(-.09*tau)

def image(s, sigma, emis, taille, absorb=1.):
    """Projection orthographique le long de z, six directions ramenées à trois plus opacité, émission et mouvement."""
    h = 2/s.n
    q = np.maximum(s.d, 0)*s.bord*sigma*h
    dr = lumiere(np.cumsum(q[::-1], 0)[::-1] - .5*q); ga = lumiere(np.cumsum(q, 0) - .5*q)
    ha = lumiere(np.cumsum(q[:, ::-1], 1)[:, ::-1] - .5*q)
    devant = np.cumsum(q[:, :, ::-1], 2)[:, :, ::-1]   # la caméra est du côté z+
    tv = np.exp(-(devant - q)); pas = tv*(1-np.exp(-q))
    alpha = pas.sum(2)
    e = emis(s)*s.bord*h
    em = (e*np.exp(-(devant - .5*q)*absorb)).sum(2)
    poids = pas + 1e-3*e*tv; som = poids.sum(2) + 1e-7
    im = [(pas*l).sum(2)/(alpha+1e-5) for l in (dr, ga, ha)]
    mv = [(poids*l).sum(2)/som for l in (s.u, s.v)]
    r = []
    for q in im+[alpha, em]+mv:
        q = np.flipud(q.T)
        r.append(np.asarray(Image.fromarray(q.astype(np.float32)).resize((taille, taille), Image.LANCZOS if taille < s.n else Image.BICUBIC)))
    return r

def explosion(s, t, dt, i):
    n = s.n
    if i == 0:
        b = bruit(n, 3, 3, 5, .62); r = np.sqrt(s.x**2+(s.y+.22)**2+s.z**2)
        m = np.clip((.21 + .062*b - r)/.05, 0, 1)
        s.c[:] = m*(1.+.45*bruit(n, 5, 6, 3)).clip(.1, 2.); s.t[:] = m*2.2
        k = 60.*s.q
        for q, x in ((s.u, s.x), (s.v, s.y+.22), (s.w, s.z)): q[:] = m*x/(r+.03)*k*(1+.6*b)
        # lobes projetés : quelques jets irréguliers, comme une charge réelle
        g = np.random.default_rng(12)
        for _ in range(14):
            a = g.normal(size=3); a[1] = a[1]*.7+.12; a /= np.linalg.norm(a)
            c = a*.17; l = np.exp(-((s.x-c[0])**2+(s.y+.22-c[1])**2+(s.z-c[2])**2)/.0045)
            f = g.uniform(40, 95)*s.q
            s.u += l*a[0]*f; s.v += l*a[1]*f; s.w += l*a[2]*f
            s.c += l*.8; s.t += l*1.4
    brule = np.minimum(s.c, s.c*4.2*dt + .012*dt*(s.t > .4))
    s.c -= brule; s.t += brule*2.6; s.d += brule*4.3
    s.t -= dt*(.38*s.t + .27*np.maximum(s.t, 0)**2.2); 
    # la peau de la boule de feu refroidit avant le cœur : croûte de suie sombre, fissures brûlantes
    s.t -= dt*4.8*np.maximum(s.t - ndimage.gaussian_filter(s.t, n*.022), 0); s.t.clip(0, 4.5, out=s.t)
    s.d *= 1-.10*dt*(1+1.8*max(0, t-1.7))
    if t < 1.3: agiter(s, np.clip(s.d*.8+s.t*.4, 0, 1), 11*s.q*np.exp(-t*2.2), i)
    s.pas(dt, (44*np.exp(-t*.5))*s.q, .5*np.exp(-t*.3), .7, brule/dt*3.4*np.exp(-t*2.5))

def fumee(s, t, dt, i):
    n = s.n
    if i == 0:
        b = bruit(n, 23, 4, 5, .6); r = np.sqrt((s.x)**2+(s.y+.12)**2+s.z**2)
        m = np.clip((.23 + .085*b - r)/.08, 0, 1); s.d[:] = m*(1.+.5*bruit(n, 24, 7, 4)).clip(.12, 2.5)*3.4; s.t[:] = m*.30
        k = 14.*s.q
        for q, x, e in ((s.u, s.x, 31), (s.v, s.y+.12, 32), (s.w, s.z, 33)): q[:] = m*(x/(r+.05)*k + 34*s.q*bruit(n, e, 3, 4, .7))
    s.t *= 1-.8*dt; s.d *= 1-.16*dt*(1+1.6*t)
    if t < 1.2: agiter(s, np.clip(s.d, 0, 1), 5*s.q*np.exp(-t*1.8), i)
    s.pas(dt, 60*s.q, .34*np.exp(-t*.4), .5, 7.5*s.d/(s.d+.35)*np.exp(-t*3.6))

def feu(s, t, dt, i):
    n = s.n
    r = np.sqrt(s.x**2+s.z**2); a = np.arctan2(s.z, s.x)
    m = np.clip((.27 + .055*np.sin(a*3+t*5.1)+.045*np.sin(a*5-t*7.3)+.03*np.sin(a*8+t*11) - r)/.06, 0, 1)*np.exp(-((s.y+.86)/.045)**2)
    s.c += m*dt*15; s.t += m*dt*10
    s.u += dt*m*26*s.q*np.sin(t*9.7+s.z*9); s.w += dt*m*26*s.q*np.cos(t*8.3+s.x*9)
    brule = np.minimum(s.c, s.c*5.*dt)
    s.c -= brule; s.t += brule*3.0; s.d += brule*.62
    s.t -= dt*(.9*s.t + .62*np.maximum(s.t, 0)**2.3); s.t.clip(0, 4.5, out=s.t); s.d *= 1-.9*dt
    s.pas(dt, 62*s.q, .42, 1.1, brule/dt*.05)

def boule(s, t, dt, i):
    n = s.n
    if i == 0:
        b = bruit(n, 43, 4, 5, .65); r = np.sqrt(s.x**2+(s.y+.05)**2+s.z**2)
        m = np.clip((.16 + .055*b - r)/.05, 0, 1); s.c[:] = m*(1.1+.6*bruit(n, 45, 7, 3)).clip(.1, 2.2); s.t[:] = m*1.8
        k = 75.*s.q
        for q, x, e in ((s.u, s.x, 51), (s.v, s.y+.05, 52), (s.w, s.z, 53)): q[:] = m*(x/(r+.03)*k + 60*s.q*bruit(n, e, 4, 4, .7))
    brule = np.minimum(s.c, s.c*3.0*dt)
    s.c -= brule; s.t += brule*3.4; s.d += brule*.85
    s.t -= dt*(.8*s.t + 1.5*np.maximum(s.t, 0)**2.0); s.t.clip(0, 4.5, out=s.t); s.d *= 1-.9*dt
    if t < .9: agiter(s, np.clip(s.t, 0, 1), 15*s.q*np.exp(-t*1.4), i)
    s.pas(dt, 60*s.q, .46, .6, brule/dt*3.8*np.exp(-t*2.2))

flamme = lambda s: np.maximum(s.t-.25, 0)**2.2
#            fonction  durée  sous-pas sigma émission (facteur) avant  boucle  grossissement
CAS = {"explosion": (explosion, 3.4, 3, 6.4, .75, 0., 0, 1.32), "fumee": (fumee, 3.2, 2, 4.2, 0., .10, 0, 1.35),
       "feu": (feu, 1.6, 3, 5., .75, 1.7, 16, 1.), "boule": (boule, 1.0, 2, 3.6, .55, .02, 0, 1.7)}

def cuire(nom, sortie, n=144):
    f, duree, sous, sigma, ke, avant, boucle, gros = CAS[nom]
    vues = 64 + boucle; dt = duree/64/sous; s = Gaz(n, gros); t = 0.; i = 0; vign = 256; images = []
    t0 = time.time(); em = lambda s: flamme(s)*ke
    # la vitesse est exprimée en cellules par unité de temps
    while t < avant: f(s, t, dt, i); t += dt; i += 1
    for k in range(vues):
        # temps resserré au début : l'explosion naît vite puis s'étire
        for _ in range(sous): f(s, t, dt, i); t += dt; i += 1
        images.append(image(s, sigma, em, vign)); images[-1][5:] = [q*dt*sous/n for q in images[-1][5:]]
        if k % 8 == 0: print(nom, k, round(time.time()-t0), "s alpha", round(float(images[-1][3].max()), 2), "emis", round(float(images[-1][4].max()), 2), "v", round(float(abs(s.v).max()), 1), flush=True)
    if boucle:
        for k in range(boucle):
            c = k/boucle   # fondu : les images 64.. rejoignent les images 0..
            images[k] = [c*a+(1-c)*b for a, b in zip(images[k], images[64+k])]
        images = images[:64]
    A = np.zeros((8*vign, 8*vign, 4)); B = np.zeros((8*vign, 8*vign, 3))
    for k, (dr, ga, ha, al, e, mx, my) in enumerate(images):
        y, x = divmod(k, 8); z = np.s_[y*vign:(y+1)*vign, x*vign:(x+1)*vign]
        # étend les couleurs hors de la silhouette pour éviter les liserés au filtrage
        p = np.clip(al*8, 0, 1); fl = lambda q: np.where(p > .5, q, ndimage.gaussian_filter(q*p, 6)/(ndimage.gaussian_filter(p, 6)+1e-3))
        A[z] = np.stack([fl(dr), fl(ga), fl(ha), al], -1)
        pe = np.clip((al+e*.2)*8, 0, 1); fl2 = lambda q: ndimage.gaussian_filter(q*pe, 3)/(ndimage.gaussian_filter(pe, 3)+2e-2)
        B[z] = np.stack([np.sqrt(np.clip(e, 0, 4)/4), .5+.5*fl2(mx)/ECH_MV, .5-.5*fl2(my)/ECH_MV], -1)
    Image.fromarray((A.clip(0, 1)*255+.5).astype(np.uint8)).save(f"{sortie}/{nom}_a.png", optimize=True)
    Image.fromarray((B.clip(0, 1)*255+.5).astype(np.uint8)).resize((1024, 1024), Image.BOX).save(f"{sortie}/{nom}_b.png", optimize=True)
    print("fini", nom, round(time.time()-t0), "s")

if __name__ == "__main__":
    os.makedirs(sys.argv[2], exist_ok=True)
    cuire(sys.argv[1], sys.argv[2], int(sys.argv[3]) if len(sys.argv) > 3 else 144)
