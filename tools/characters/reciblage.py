"""Reciblage : clip source -> squelette canonique de référence, verrouillage des appuis, extraction de cycles, filtrage."""
import numpy as np
from sources import *
from scipy.ndimage import gaussian_filter1d
import squelette as S
from humain import NOMS, IDX, PAR, CANON
UE = {}
import humain as _H
for k, v in _H.OS.items(): UE[k] = v
CMU = {'Hips': 'Hips', 'LowerBack': 'Spine', 'Spine': 'Chest', 'Spine1': 'UpperChest', 'Neck': 'Neck', 'Head': 'Head'}
for s in ('Left', 'Right'): CMU.update({s+'Shoulder': s+'Shoulder', s+'Arm': s+'UpperArm', s+'ForeArm': s+'LowerArm', s+'Hand': s+'Hand',
    s+'UpLeg': s+'UpperLeg', s+'Leg': s+'LowerLeg', s+'Foot': s+'Foot', s+'ToeBase': s+'Toes'})
UAL = {'DEF-hips': 'Hips', 'DEF-spine.001': 'Spine', 'DEF-spine.002': 'Chest', 'DEF-spine.003': 'UpperChest', 'DEF-neck': 'Neck', 'DEF-head': 'Head'}

class Mouv:
    """Mouvement canonique : lq (t,52,4) rotations locales, hip (t,3) milieu des hanches, fps."""
    def __init__(s, lq, hip, fps, nom=''): s.lq, s.hip, s.fps, s.nom = lq, hip, fps, nom
    @property
    def n(s): return len(s.lq)
    def copie(s): return Mouv(s.lq.copy(), s.hip.copy(), s.fps, s.nom)

class Ref:
    def __init__(s, J):
        s.J = J; s.F = S.reperes(J); s.T = S.decalages(J, s.F)
        s.jambe = np.linalg.norm(s.T[IDX['LeftLowerLeg']])+np.linalg.norm(s.T[IDX['LeftFoot']]); s.cheville = J['LeftFoot'][1]
        s.mh = (s.T[IDX['LeftUpperLeg']]+s.T[IDX['RightUpperLeg']])/2      # milieu des hanches dans le repère du bassin
        sole = {}
        for c in ('Left', 'Right'):
            a = J[c+'Foot']; t = J[c+'Toes']; f = np.array([t[0]-a[0], 0, t[2]-a[2]]); f /= np.linalg.norm(f)
            sole[c] = {'talon': qrot(qinv(s.F[IDX[c+'Foot']]), np.array([a[0], .0, a[2]])-f*.055-a), 'balle': qrot(qinv(s.F[IDX[c+'Foot']]), np.array([t[0], .0, t[2]])-a),
                       'bout': qrot(qinv(s.F[IDX[c+'Toes']]), np.array([t[0], 0., t[2]])+f*.075-t)}
        s.sole = sole
    def fk(s, m):
        bas = m.hip-qrot(m.lq[:, 0], np.broadcast_to(s.mh, (m.n, 3))); return S.fk(m.lq, s.T, bas)
    def bassin(s, m): return m.hip-qrot(m.lq[:, 0], np.broadcast_to(s.mh, (m.n, 3)))
    def semelle(s, G, P, c):
        i = IDX[c+'Foot']; j = IDX[c+'Toes']; e = lambda k, b: P[:, b]+qrot(G[:, b], np.broadcast_to(s.sole[c][k], (len(G), 3)))
        return e('talon', i), e('balle', i), e('bout', j)

def recible(c, ref, carte, jambes_av=0.):
    """jambes_av : biais (rad) des centres de hanche de la source, placés trop en avant ; redresse cuisses et tibias."""
    ix = {carte[n]: k for k, n in enumerate(c.names) if n in carte}; J = {n: c.restp[k] for n, k in ix.items()}
    if jambes_av:
        for cote in ('Left', 'Right'):
            y0 = J[cote+'UpperLeg'][1]
            for n in ('LowerLeg', 'Foot', 'Toes'):
                if cote+n in J: J[cote+n] = J[cote+n]+np.array([0, 0, np.tan(jambes_av)*(y0-J[cote+('Foot' if n == 'Toes' else n)][1])])
    F = S.reperes(J)
    # Colonne, nuque et clavicules : la posture naturelle du corps cible vaut celle de la source (leurs centres n'ont pas le même emplacement anatomique).
    for i, n in enumerate(NOMS):
        if n in ('Spine', 'Chest', 'UpperChest', 'Neck', 'Head') or n.endswith('Shoulder'): F[i] = ref.F[i]
    G = np.zeros((len(c.gq), len(NOMS), 4)); G[..., 3] = 1
    for i, n in enumerate(NOMS):
        if n in ix: k = ix[n]; O = qmul(qinv(c.restq[k]), F[i]); G[:, i] = qmul(c.gq[:, k], np.broadcast_to(O, (len(G), 4)))
        else: G[:, i] = qmul(G[:, PAR[i]], np.broadcast_to(S.LR[i], (len(G), 4)))
    l = np.linalg.norm(J['LeftLowerLeg']-J['LeftUpperLeg'])+np.linalg.norm(J['LeftFoot']-J['LeftLowerLeg']); k = ref.jambe/l
    mh = (c.gp[:, ix['LeftUpperLeg']]+c.gp[:, ix['RightUpperLeg']])/2; an = (J['LeftFoot'][1]+J['RightFoot'][1])/2; hip = mh*k; hip[:, 1] = ref.cheville+(mh[:, 1]-an)*k
    lq = S.local(qnorm(G)); 
    for i in range(len(NOMS)): lq[:, i] = qcont(lq[:, i][:, None])[:, 0]
    return Mouv(lq, hip, c.fps)

def lisse(m, s):
    if s <= 0: return m
    m = m.copie(); m.lq = qnorm(gaussian_filter1d(m.lq, s, axis=0, mode='nearest')); m.hip = gaussian_filter1d(m.hip, s, axis=0, mode='nearest'); return m

def echant(m, t):
    """échantillonne aux temps t (s)"""
    x = np.clip(np.asarray(t)*m.fps, 0, m.n-1); i = np.minimum(x.astype(int), max(m.n-2, 0)); u = x-i; j = np.minimum(i+1, m.n-1)
    q = m.lq[i]*(1-u)[:, None, None]+m.lq[j]*u[:, None, None]; return Mouv(qnorm(q), m.hip[i]*(1-u)[:, None]+m.hip[j]*u[:, None], m.fps, m.nom)
def coupe(m, a, b, fps=30, vit=1.):
    n = int(round((b-a)*fps/vit))+1; r = echant(m, a+np.arange(n)/(n-1)*(b-a)); r.fps = fps; return r

def tourne(m, yaw, centre=None):
    m = m.copie(); q = np.array([0, np.sin(yaw/2), 0, np.cos(yaw/2)]); m.lq[:, 0] = qmul(np.broadcast_to(q, (m.n, 4)), m.lq[:, 0]); c = m.hip[0]*[1, 0, 1] if centre is None else centre; m.hip = c+qrot(np.broadcast_to(q, (m.n, 3+1)), m.hip-c); return m
def cap(m, f=0):
    """lacet du bassin à l'image f (0 = vers +Z)"""
    d = qrot(m.lq[f, 0], np.array([0, 0, 1.])); return np.arctan2(d[0], d[2])

def ferme(m, lineaire=True):
    """Boucle parfaite : l'écart fin/début est réparti sur la durée (la dernière image = la première)."""
    m = m.copie(); n = m.n; u = np.linspace(0, 1, n); w = u if lineaire else .5-.5*np.cos(np.pi*u)
    for i in range(m.lq.shape[1]):
        a, b = m.lq[0, i], m.lq[-1, i]; b = b if a@b > 0 else -b; d = qmul(qinv(b), a); d = d if d[3] > 0 else -d
        ang = 2*np.arctan2(np.linalg.norm(d[:3]), d[3]); ax = d[:3]/max(np.linalg.norm(d[:3]), 1e-9)
        c = np.concatenate([ax[None]*np.sin(ang*w/2)[:, None], np.cos(ang*w/2)[:, None]], 1); m.lq[:, i] = qmul(m.lq[:, i], c)
    m.hip = m.hip+(m.hip[0]-m.hip[-1])[None]*w[:, None]; return m

def ik_jambe(G, P, c, cible, ref):
    """Déplace la cheville sur cible (t,3) en gardant le plan du genou et l'orientation du pied. Modifie G (global)."""
    a, b, f, to = (IDX[c+k] for k in ('UpperLeg', 'LowerLeg', 'Foot', 'Toes')); L1 = np.linalg.norm(ref.T[b]); L2 = np.linalg.norm(ref.T[f])
    H, K, A = P[:, a], P[:, b], P[:, f]; d = cible-H; D = np.clip(np.linalg.norm(d, axis=1), .15*(L1+L2), .9985*(L1+L2)); dn = d/np.linalg.norm(d, axis=1)[:, None]
    n = np.cross(K-H, A-K); nl = np.linalg.norm(n, axis=1); lat = qrot(G[:, 0], np.array([1., 0, 0])); lat = np.broadcast_to(lat, n.shape)  # axe charnière
    ref_n = lat; n = np.where((nl > .004)[:, None], n/np.maximum(nl, 1e-9)[:, None], ref_n); n = n-dn*np.sum(n*dn, 1, keepdims=True); n /= np.linalg.norm(n, axis=1)[:, None]
    ca = np.clip((L1*L1+D*D-L2*L2)/(2*L1*D), -1, 1); sa = np.sqrt(1-ca*ca); av = np.cross(dn, n)      # direction du genou (vers l'avant)
    sg = np.sign(np.sum(av*(K-H-dn*np.sum((K-H)*dn, 1, keepdims=True)), 1)); sg[sg == 0] = 1
    K2 = H+dn*(ca*L1)[:, None]+av*(sa*L1*sg)[:, None]; A2 = H+dn*D[:, None]
    def aim(i, o, nw):
        for t in range(len(G)): G[t, i] = qmul(qbetween(o[t], nw[t]), G[t, i])
    aim(a, K-H, K2-H); aim(b, A-K, A2-K2); P[:, b] = K2; P[:, f] = A2; P[:, to] = A2+qrot(G[:, f], np.broadcast_to(ref.T[to], A2.shape)); return np.linalg.norm(A2-cible, axis=1).max()

def garde_pieds(a, b, ref):
    """b avec les pieds (place et orientation) de a : on peut animer le bassin sans décoller les appuis"""
    Ga, Pa = ref.fk(a); b = b.copie(); G, P = ref.fk(b)
    for c in ('Left', 'Right'): f, to = IDX[c+'Foot'], IDX[c+'Toes']; rt = qmul(qinv(Ga[:, f]), Ga[:, to]); G[:, f] = Ga[:, f]; G[:, to] = qmul(G[:, f], rt); ik_jambe(G, P, c, Pa[:, f], ref)
    b.lq = S.local(G); return b
def appuis(ref, m, vmax=.55, hmax=.045, boucle=False, v0=np.zeros(3)):
    """Fenêtres d'appui par pied : balle ou talon bas et lent (vitesse relative au tapis v0)."""
    G, P = ref.fk(m); out = {}
    for c in ('Left', 'Right'):
        ta, ba, bo = ref.semelle(G, P, c); r = np.zeros(m.n, bool)
        for x in (ta, ba):
            v = np.gradient(x, axis=0)*m.fps
            if boucle: v[0] = v[-1] = (x[1]-x[-2])/2*m.fps
            r |= (x[:, 1] < hmax) & (np.linalg.norm((v-v0)[:, [0, 2]], axis=1) < vmax)
        # bouche les trous d'une image et supprime les appuis d'une image
        for k in range(1, m.n-1):
            if r[k-1] and r[k+1]: r[k] = True
        for k in range(1, m.n-1):
            if r[k] and not r[k-1] and not r[k+1]: r[k] = False
        out[c] = r
    return out

def segments(r):
    d = np.diff(np.concatenate([[0], r.astype(int), [0]])); return list(zip(np.where(d == 1)[0], np.where(d == -1)[0]))

def sol(ref, m, tol=.0, sigma=2.5):
    """Empêche les semelles de passer sous le sol (relève les hanches en douceur) et recale la hauteur générale."""
    G, P = ref.fk(m); b = np.min([x[:, 1] for c in ('Left', 'Right') for x in ref.semelle(G, P, c)], 0); return b

def verrouille(ref, m, contact, fondu=.10, v0=np.zeros(3), poser=True):
    """Fige la balle du pied pendant chaque appui (talon compris grâce à la rotation du pied conservée), pose la semelle à y=0, fondu à l'entrée et à la sortie."""
    m = m.copie(); G, P = ref.fk(m); n = m.n; t = np.arange(n)/m.fps; k = max(1, int(round(fondu*m.fps))); cibles = {}
    for c in ('Left', 'Right'):
        f = IDX[c+'Foot']; ta, ba, bo = ref.semelle(G, P, c); cible = P[:, f].copy(); corr = np.zeros((n, 3)); poids = np.zeros(n)
        for a, b in segments(contact[c]):
            if b-a < 2: continue
            plat = np.arange(a, b); rel = ba[plat]-np.outer(t[plat], v0)
            # le point porteur est le plus bas : talon à l'attaque, balle ensuite ; les verrous se suivent sans saut
            talon = ta[plat, 1] < ba[plat, 1]-.012; bal = np.argmax(~talon) if (~talon).any() else len(plat); D = np.zeros((len(plat), 3)); ref_ = ba if bal < len(plat)*.6 else ta
            pt = np.where(np.arange(len(plat))[:, None] < bal, ta[plat], ba[plat]); lb = np.median((ba[plat]-np.outer(t[plat], v0))[bal:min(bal+max(3, len(plat)//2), len(plat))], 0) if bal < len(plat) else None
            if lb is not None:
                D[bal:] = lb-(ba[plat]-np.outer(t[plat], v0))[bal:]
                if bal > 0: lt = (ta[plat[bal]]+D[bal]-t[plat[bal]]*v0); D[:bal] = lt-(ta[plat]-np.outer(t[plat], v0))[:bal]
            else: D = np.median(ta[plat]-np.outer(t[plat], v0), 0)-(ta[plat]-np.outer(t[plat], v0))
            for i in range(a-k, b+k):
                if i < 0 or i >= n: continue
                w = 1. if a <= i < b else (1-(a-i)/(k+1) if i < a else 1-(i-b+1)/(k+1)); w = w*w*(3-2*w); e = D[min(max(i, a), b-1)-a]
                ii = min(max(i, a), b-1); y = min(ta[ii, 1], ba[ii, 1]) if poser else 0.
                d = np.array([e[0], -y, e[2]])
                # avant l'aplat, c'est le talon qui porte
                if w > poids[i]: poids[i] = w; corr[i] = d*w
        # jamais sous le sol en dehors des appuis
        if poser:
            y = np.minimum(np.minimum(ta[:, 1], ba[:, 1]), bo[:, 1])+corr[:, 1]; corr[:, 1] += np.maximum(-y, 0)
        cible += corr; cibles[c] = cible
    # bassin : descend juste assez pour que les jambes porteuses atteignent leur appui
    lmax = ref.jambe*.992; bs = np.zeros(n)
    for c in ('Left', 'Right'):
        h = P[:, IDX[c+'UpperLeg']]; d = cibles[c]-h; plan = np.hypot(d[:, 0], d[:, 2]); need = -d[:, 1]-np.sqrt(np.maximum(lmax**2-plan**2, .01)); q = np.zeros(n, bool)
        for a, b in segments(contact[c]): q[max(a-1, 0):b+1] = True
        bs = np.maximum(bs, np.where(q, np.maximum(need, 0), 0))
    if bs.max() > .001:
        from scipy.ndimage import maximum_filter1d
        l = max(3, int(m.fps*.05)); bs = np.minimum(gaussian_filter1d(maximum_filter1d(bs, 2*l+1), l*.8), .12); m.hip[:, 1] -= bs; P[:, :, 1] -= bs[:, None]
    for c in ('Left', 'Right'): ik_jambe(G, P, c, cibles[c], ref)
    m.lq = S.local(G); return m

def inverse(m):
    """Symétrie gauche/droite."""
    m = m.copie(); G = np.zeros_like(m.lq); L = m.lq; o = L.copy()
    for i, n in enumerate(NOMS):
        k = n.replace('Left', '#').replace('Right', 'Left').replace('#', 'Right'); j = IDX[k]; q = L[:, j].copy(); o[:, i] = q
    # réflexion x : dans les repères canoniques (symétriques), quaternion global (x,-y,-z,w)
    g = np.zeros_like(L)
    for i in range(len(NOMS)): g[:, i] = L[:, i] if PAR[i] < 0 else qmul(g[:, PAR[i]], L[:, i])
    r = np.zeros_like(g)
    for i, n in enumerate(NOMS):
        j = IDX[n.replace('Left', '#').replace('Right', 'Left').replace('#', 'Right')]; M = qmul(g[:, j], np.broadcast_to(qinv(S.GR[j]), g[:, j].shape)); M = M*np.array([1, -1, -1, 1]); r[:, i] = qmul(M, np.broadcast_to(S.GR[i], M.shape))
    m.lq = S.local(qnorm(r)); m.hip = m.hip*[-1, 1, 1]; return m

# ---------------------------------------------------------------- cycles de locomotion
def oriente(m):
    """Le déplacement moyen devient +Z."""
    d = m.hip[-1]-m.hip[0]; r = tourne(m, -np.arctan2(d[0], d[2])); r.hip = r.hip-r.hip[0]*[1, 0, 1]; return r
def frappes(ref, m, c, haut=.06, frac=.45):
    """Instants d'attaque du pied c (le pied passe sous un seuil de hauteur et de vitesse)."""
    G, P = ref.fk(m); ta, ba, bo = ref.semelle(G, P, c); v = np.linalg.norm(np.gradient(gaussian_filter1d(m.hip, 5, axis=0), axis=0)[:, [0, 2]], axis=1)*m.fps
    r = np.zeros(m.n, bool)
    for x in (ta, ba):
        s = np.linalg.norm((np.gradient(x, axis=0)*m.fps)[:, [0, 2]], axis=1); r |= (x[:, 1] < x[:, 1].min()+haut) & (s < np.maximum(frac*v, .35))
    return [(a, b) for a, b in segments(r) if (b-a) > .03*m.fps], r
def cherche_cycle(ref, m, tmin, tmax, bord=.05):
    """Meilleur couple (début, durée) dont les poses et vitesses coïncident."""
    L = np.concatenate([m.lq[:, i] for i in range(len(NOMS)) if not any(k in NOMS[i] for k in ('Thumb', 'Index', 'Middle', 'Ring', 'Little'))], 1); y = m.hip[:, 1:2]*6; X = np.concatenate([L, y, np.gradient(L, axis=0)*m.fps*.05], 1); best = None
    for a in range(int(bord*m.fps), m.n-int(tmin*m.fps)-int(bord*m.fps)):
        for b in range(a+int(tmin*m.fps), min(a+int(tmax*m.fps), m.n-int(bord*m.fps))):
            e = np.abs(X[a]-X[b]).mean()
            if best is None or e < best[0]: best = (e, a, b)
    return best
def debout(ref, r, fen, plus=0., avance=.065):
    """marche debout : la jambe porteuse se tend comme chez un marcheur réel (contact 6°, amorti 16°, milieu 7°), le bassin passe par-dessus.
    Les captures ajoutent une flexion constante due aux marqueurs ; pieds et appuis ne bougent pas. plus : flexion ajoutée (degrés)."""
    n = r.n-1; ph = np.arange(n)/n; b = r.copie(); b.hip[:, 2] += avance; b = garde_pieds(r, b, ref)      # bassin entre les deux appuis, pas en retrait
    for _ in range(3):
        G, P = ref.fk(b); lim = np.full(n, 9.)
        for c in ('Left', 'Right'):
            h, k, f = (P[:n, IDX[c+x]] for x in ('UpperLeg', 'LowerLeg', 'Foot')); a, z = np.linalg.norm(k-h, axis=1).mean(), np.linalg.norm(f-k, axis=1).mean()
            s = np.mod(ph-fen[c][0], 1.)/(fen[c][1]-fen[c][0]); fl = np.radians(np.interp(s, [0, .2, .5, .72, .86], [6, 16, 7, 7, 22])+plus); d = np.sqrt(a*a+z*z+2*a*z*np.cos(fl)); pl = np.linalg.norm((f-h)[:, [0, 2]], axis=1)
            lim = np.where(s <= .86, np.minimum(lim, f[:, 1]+np.sqrt(np.maximum(d*d-pl*pl, .01))-h[:, 1]), lim)
        ok = lim < 5; lim = np.interp(np.arange(n), np.where(ok)[0], lim[ok], period=n); e = gaussian_filter1d(lim, n*.045, mode='wrap'); e = np.minimum(e, lim+.004); e = gaussian_filter1d(e, n*.02, mode='wrap')
        x = b.copie(); x.hip[:, 1] += np.concatenate([e, e[:1]]); b = garde_pieds(r, x, ref)
    b.hip[:, 2] -= b.hip[:, 2].mean(); return b
def portes(ref, m, c, haut=.035):
    """appuis d'un cycle sur tapis : semelle au ras de son point le plus bas"""
    G, P = ref.fk(m); L = ref.semelle(G, P, c); b = np.min([x[:, 1] for x in L], 0); v = abs(m.hip[-1, 2]-m.hip[0, 2])/((m.n-1)/m.fps); r = np.zeros(m.n, bool)
    for x in L[:2]: r |= (x[:, 1] < b.min()+(.03 if v > 4 else .045)) & (np.abs(np.gradient(gaussian_filter1d(x[:, 2], 1.))*m.fps) < max(.55*v, .6))
    for a, z in segments(~r):
        if a > 0 and z < len(r) and z-a <= max(2, m.fps*.06): r[a:z] = True
    for a, z in segments(r):
        if z-a <= 2: r[a:z] = False
    return r
def aplat(ref, m, ct, frac=(.35, .55)):
    """pieds à plat au milieu de l'appui : retire l'inclinaison constante héritée des marqueurs de la source"""
    m = m.copie(); G, P = ref.fk(m)
    for c in ('Left', 'Right'):
        ta, ba, bo = ref.semelle(G, P, c); L = np.linalg.norm(ba-ta, axis=1).mean(); sg = [(a, b) for a, b in segments(ct[c]) if b-a >= 3]
        if not sg: continue
        ii = np.concatenate([np.arange(int(a+(b-a)*frac[0]), max(int(a+(b-a)*frac[1]), int(a+(b-a)*frac[0])+1)) for a, b in sg]); an = np.arcsin(np.clip(np.median(ba[ii, 1]-ta[ii, 1])/L, -.7, .7)); f = IDX[c+'Foot']
        # rotation autour de l'axe transversal du pied, exprimée dans son repère
        x = qrot(qinv(ref.F[f]), np.array([1., 0, 0])); q = np.concatenate([x*np.sin(an/2), [np.cos(an/2)]]); m.lq[:, f] = qmul(m.lq[:, f], np.broadcast_to(q, (m.n, 4)))
    return m
def cale(ref, r, v, T, fen, nb):
    """verrouille les appuis d'un cycle déjà calé en phase"""
    r = r.copie(); r.fps = nb/T; k3 = 3; w = Mouv(np.concatenate([r.lq[:-1]]*k3+[r.lq[-1:]]), np.concatenate([r.hip[:-1]]*k3+[r.hip[-1:]]), r.fps); w.hip = w.hip+np.outer(np.arange(w.n)/w.fps, [0, 0, v]); K = {}
    for i in range(w.lq.shape[1]): w.lq[:, i] = qcont(w.lq[:, i][:, None])[:, 0]
    for c in fen:
        k = np.zeros(w.n, bool)
        for j in range(-1, 4): k[max(0, int(round((fen[c][0]+j)*nb))):max(0, int(round((fen[c][1]+j)*nb))+1)] = True
        K[c] = k
    w = verrouille(ref, w, K, fondu=min(.09, T*.12)); r = Mouv(w.lq[nb:2*nb+1], w.hip[nb:2*nb+1]-np.outer(np.arange(nb, 2*nb+1)/r.fps, [0, 0, v]), nb); r.hip[:, 2] -= r.hip[:, 2].mean(); return ferme(r)
def entre(ref, a, b, u):
    """allure intermédiaire : mélange de deux cycles (Mouv, méta) puis appuis reverrouillés à la foulée moyenne"""
    (A, ma), (B, mb) = a, b; q = B.lq*np.where((A.lq*B.lq).sum(-1, keepdims=True) < 0, -1, 1); r = Mouv(qnorm(A.lq*(1-u)+q*u), A.hip*(1-u)+B.hip*u, A.fps); l = lambda x, y: x*(1-u)+y*u
    f, T = l(ma['foulee'], mb['foulee']), l(ma['duree'], mb['duree']); fen = {c: [l(x, y) for x, y in zip(ma['appuis'][c], mb['appuis'][c])] for c in ma['appuis']}
    return cale(ref, r, f/T, T, fen, A.n-1), dict(vitesse=f/T, duree=T, foulee=f, appuis=fen)
def cycle(ref, m, vitesse=None, tapis=None, nb=32, allonge=1., duree=None):
    """m : exactement une foulée complète (première et dernière image équivalentes), dans le monde ou sur tapis.
    Renvoie un Mouv sur place de nb+1 images couvrant 1 phase, frappe gauche à 0 et droite à 0,5, et ses métadonnées."""
    T = (m.n-1)/m.fps
    if tapis is None: m = oriente(m); v = np.linalg.norm((m.hip[-1]-m.hip[0])[[0, 2]])/T; m.hip = m.hip-np.outer(np.arange(m.n)/m.fps, [0, 0, v])
    else: v = tapis
    m = ferme(m); m.hip[:, 0] -= m.hip[:, 0].mean(); m.hip[:, 2] -= m.hip[:, 2].mean()
    if duree: m.fps = m.fps*T/duree; v = v*T/duree; T = duree
    def tuile(m, k=3):
        r = Mouv(np.concatenate([m.lq[:-1]]*k+[m.lq[-1:]]), np.concatenate([m.hip[:-1]]*k+[m.hip[-1:]]), m.fps); t = np.arange(r.n)/r.fps; r.hip = r.hip+np.outer(t, [0, 0, v])
        for i in range(r.lq.shape[1]): r.lq[:, i] = qcont(r.lq[:, i][:, None])[:, 0]
        return r
    def pose(w): G, P = ref.fk(w); w.hip[:, 1] -= min(x[:, 1].min() for c in ('Left', 'Right') for x in ref.semelle(G, P, c)); return w
    N = m.n-1; w = pose(tuile(m)); ct = {c: (portes(ref, w, c) if tapis is not None else frappes(ref, w, c)[1]) for c in ('Left', 'Right')}; m = m if tapis is not None else aplat(ref, m, {c: ct[c][:m.n] if any(b-a >= 3 for a, b in segments(ct[c][:m.n])) else ct[c][N:N+m.n] for c in ct}); w = pose(tuile(m)); ct = {c: (portes(ref, w, c) if tapis is not None else frappes(ref, w, c)[1]) for c in ('Left', 'Right')}
    a0 = [a for a, b in segments(ct['Left']) if a >= N*.5][0]; b0 = [a for a, b in segments(ct['Right']) if a > a0][0]; t0, tr = a0/w.fps, (b0-a0)/w.fps
    # recale en phase (frappe droite à 0,5), puis verrouille dans le temps uniforme du jeu : la vitesse d'appui reste exactement celle de la foulée
    ph = np.linspace(0, 1, nb+1); ts = np.interp(ph, [0, .5, 1], [0, tr, T]); r = echant(w, t0+ts); r.hip = r.hip-np.outer(ts, [0, 0, v]); r.hip[:, 2] -= r.hip[:, 2].mean(); r = ferme(r); fen = {}
    for c in ct: sg = [(a, b) for a, b in segments(ct[c]) if a >= (a0 if c == 'Left' else b0)][0]; fen[c] = [float(np.interp((sg[0]-a0)/w.fps, [0, tr, T], [0, .5, 1])), float(np.interp(((sg[1]-1-a0)/w.fps), [0, tr, T, T+tr], [0, .5, 1, 1.5]))]
    r = cale(ref, r, v, T, fen, nb)
    return ferme(r), dict(vitesse=float(v), duree=float(T), foulee=float(v*T), appuis=fen)
