"""Bibliothèque d'animations : chaque entrée = source, découpe, corrections, évènements. Sortie : mouvements.bin/json (lus par construire.gd).
usage : python mouvements.py dossier_sortie [--planche image.png noms…]"""
import json, os, sys
import numpy as np
from reciblage import *
import humain as H, squelette as S
from maillage import Ecrivain
P = os.environ.get('ALT_SOURCES', '/tmp/claude-0/s/270480241889/scratchpad/persos')
M2M = P+'/m2mapp/static/assets/human/animations/'; CMUD = P+'/cmu-mocap/data/'
NOE = ({'gender': 1., 'age': .42, 'muscle': .72, 'weight': .47, 'height': .66, 'caucasian': 1., 'proportions': .9}, {}, {})
ref = Ref(H.Humain(*NOE).joints)
_c = {}
def m2m(n, a=0, b=None, v=1.):
    if n not in _c: _c[n] = recible(load_glb(M2M+n+'.glb', fps=60), ref, UE)
    m = _c[n]; return coupe(m, a, b if b else (m.n-1)/m.fps, 30, v)
def cmu(n, a=0, b=None, v=1., cad=120, s=1.2, fps=30):
    k = (n, s)
    if k not in _c: _c[k] = lisse(recible(load_bvh(f'{CMUD}{int(n.split("_")[0]):03d}/{n}.bvh', fps=120), ref, CMU, .115), s*2)
    m = _c[k].copie(); m.fps = cad; return mains(coupe(m, a, b if b else (m.n-1)/m.fps, fps, v), 'relax')
DOIGTS = [i for i, n in enumerate(NOMS) if any(k in n for k in ('Thumb', 'Index', 'Middle', 'Ring', 'Little'))]
BRAS = {s: [i for i, n in enumerate(NOMS) if n.startswith(s) and any(k in n for k in ('Shoulder', 'Arm', 'Hand', 'Thumb', 'Index', 'Middle', 'Ring', 'Little'))] for s in ('Left', 'Right')}
JAMBES = [i for i, n in enumerate(NOMS) if any(k in n for k in ('Leg', 'Foot', 'Toes'))]
TRONC = [IDX[n] for n in ('Spine', 'Chest', 'UpperChest', 'Neck', 'Head')]
MAINS = {}
def _mains():
    for k, n, t, s in (('relax', 'idle-subtle', .5, None), ('poing', 'fighting-idle', .2, 'Right'), ('ouvert', 'spell-simple-idle', .5, 'Left')):
        m = m2m(n, t, t+.1); q = m.lq[0]
        if s:   # une seule main valable : miroir vers l'autre
            r = inverse(m).lq[0]; o = 'Left' if s == 'Right' else 'Right'; q = q.copy()
            for i in DOIGTS:
                if NOMS[i].startswith(o): q[i] = r[i]
        MAINS[k] = q
def mains(m, g, d=None):
    if not MAINS: _mains()
    d = d or g; m = m.copie()
    for i in DOIGTS: m.lq[:, i] = MAINS[g if NOMS[i].startswith('Left') else d][i]
    return m
def melange(a, b, w):
    w = np.asarray(w, float).reshape(-1, 1, 1); q = np.where((a.lq*b.lq).sum(-1, keepdims=True) < 0, -b.lq, b.lq); return Mouv(qnorm(a.lq*(1-w)+q*w), a.hip*(1-w[:, 0])+b.hip*w[:, 0], a.fps)
def enchaine(a, b, f=.15):
    """a puis b avec recouvrement adouci de f secondes"""
    k = max(2, int(round(f*a.fps))); k = min(k, a.n-1, b.n-1); w = np.linspace(0, 1, k); w = w*w*(3-2*w); x = Mouv(a.lq[-k:], a.hip[-k:], a.fps); y = Mouv(b.lq[:k], b.hip[:k], a.fps); z = melange(x, y, w)
    return Mouv(np.concatenate([a.lq[:-k], z.lq, b.lq[k:]]), np.concatenate([a.hip[:-k], z.hip, b.hip[k:]]), a.fps)
def tenir(m, f, d):
    """maintien vivant de l'image f pendant d secondes"""
    n = int(round(d*m.fps))+1; return Mouv(np.repeat(m.lq[f:f+1] if f >= 0 else m.lq[f:][:1], n, 0), np.repeat(m.hip[f:f+1] if f >= 0 else m.hip[f:][:1], n, 0), m.fps)
def souffle(m, amp=1., per=None):
    """respiration : poitrine, épaules, tête ; périodique sur la durée"""
    m = m.copie(); T = (m.n-1)/m.fps; k = max(1, round(T/(per or 3.6))); ph = np.linspace(0, 2*np.pi*k, m.n); s = np.sin(ph)
    def add(n, ax, a):
        a = np.radians(a)*amp/2; q = np.concatenate([np.outer(np.sin(a), ax), np.cos(a)[:, None]], 1); m.lq[:, IDX[n]] = qmul(m.lq[:, IDX[n]], q)
    add('Chest', [1, 0, 0], -1.3*s); add('UpperChest', [1, 0, 0], -1.1*s); add('Neck', [1, 0, 0], 1.4*np.sin(ph-.4)); add('Head', [0, 1, 0], 1.2*np.sin(ph*1.0+1.)); m.hip[:, 1] += -.003*amp*np.cos(ph-.3)+.0; m.hip[:, 0] += .004*amp*np.sin(ph+.8); return m
def boucle(m, f=.25):
    """raccord : fondu de la fin vers le début puis fermeture exacte"""
    k = max(2, int(f*m.fps)); 
    if m.n > 3*k:
        w = np.linspace(0, 1, k); w = w*w*(3-2*w); a = Mouv(m.lq[-k:], m.hip[-k:], m.fps); b = Mouv(m.lq[:k], m.hip[:k], m.fps); z = melange(a, b, w); return ferme(Mouv(np.concatenate([z.lq[:1]*0+m.lq[k-1:k], m.lq[k:-k], z.lq]), np.concatenate([m.hip[k-1:k], m.hip[k:-k], z.hip]), m.fps))
    return ferme(m)
def greffe(base, src, os):
    n = base.n; s = src if src.n == n else echant(src, np.linspace(0, (src.n-1)/src.fps, n)); m = base.copie(); m.lq[:, os] = s.lq[:, os]; return m
def ajoute(m, n, ax, deg, espace='local'):
    """rotation additionnelle (deg scalaire ou courbe) dans le repère local de l'os, ou global ('monde')"""
    m = m.copie(); a = np.radians(np.broadcast_to(np.asarray(deg, float), (m.n,)))/2; q = np.concatenate([np.outer(np.sin(a), np.array(ax, float)), np.cos(a)[:, None]], 1); i = IDX[n]
    if espace == 'local': m.lq[:, i] = qmul(m.lq[:, i], q)
    else:
        G, _ = ref.fk(m); g = qmul(q, G[:, i]); m.lq[:, i] = g if PAR[i] < 0 else qmul(qinv(G[:, PAR[i]]), g)
    return m
def vers(m, n, d):
    """oriente l'os n vers la direction d du monde"""
    m = m.copie(); G, _ = ref.fk(m); i = IDX[n]; d = np.array(d, float)/np.linalg.norm(d); y = qrot(G[:, i], np.array([0, 1., 0])); g = np.stack([qmul(S.qbetween(y[t], d), G[t, i]) for t in range(m.n)]); m.lq[:, i] = qmul(qinv(G[:, PAR[i]]), g); return m
def amplifie(m, k, base=None):
    """amplifie l'écart à la pose de base (première image)"""
    from scipy.spatial.transform import Rotation as R
    m = m.copie(); b = m.lq[0] if base is None else base
    for i in range(len(NOMS)):
        d = qmul(np.broadcast_to(qinv(b[i]), m.lq[:, i].shape), m.lq[:, i]); m.lq[:, i] = qmul(np.broadcast_to(b[i], d.shape), R.from_rotvec(R.from_quat(d).as_rotvec()*k).as_quat())
    m.hip = m.hip[0]+(m.hip-m.hip[0])*k; return m
def surplace(m, garde=0.):
    m = m.copie(); d = m.hip-m.hip[0]; m.hip[:, 0] -= d[:, 0]*(1-garde); m.hip[:, 2] -= d[:, 2]*(1-garde); return m
def au_sol(m, appui=True, libre=False):
    """recale la hauteur, verrouille les pieds en appui"""
    ct = appuis(ref, m, vmax=.35, hmax=.09)
    if appui: m = aplat(ref, m, ct, (.2, .8))
    b = sol(ref, m); m = m.copie(); m.hip[:, 1] -= np.percentile(b, 10)
    if appui: m = verrouille(ref, m, appuis(ref, m, vmax=.35, hmax=.05), fondu=.1)
    return m
def droit(m, y0=None):
    """en l'air : garde les hanches à hauteur debout, le déplacement appartient au contrôleur"""
    m = m.copie(); m.hip[:, 1] = np.minimum(m.hip[:, 1], y0 or HAUT); return m
HAUT = float(ref.J['LeftUpperLeg'][1])
def nivelle(m, tang=2.):
    """regard moyen à l'horizontale (tang degrés vers le bas)"""
    G, _ = ref.fk(m); f = qrot(G[:, IDX['Head']], np.broadcast_to([0, 0, 1.], (m.n, 3))); d = tang+np.degrees(np.median(np.arctan2(f[:, 1], np.hypot(f[:, 0], f[:, 2])))); return ajoute(ajoute(m, 'Neck', [1, 0, 0], d*.45), 'Head', [1, 0, 0], d*.55)
def centre(m, f=None):
    """face à +Z et pieds de part et d'autre de l'origine (moyenne du clip, ou image f)"""
    c = np.median([cap(m, i) for i in range(0, m.n, 5)]) if f is None else cap(m, f); m = tourne(m, -c, np.zeros(3)); _, Q = ref.fk(m); q = Q[:, [IDX['LeftFoot'], IDX['RightFoot']]].mean(1); q = q.mean(0) if f is None else q[f]; m.hip = m.hip-q*[1, 0, 1]+[0, 0, .02]; return m
def ecarte_bras(m, d):
    """les marqueurs collés au buste rentrent les coudes : on rend au bras son écart naturel"""
    for c, sg in (('Left', 1), ('Right', -1)): m = ajoute(m, c+'UpperArm', [0, 0, 1], sg*d, 'monde')
    return m
def detendu(m, ecart=.10, ouvre=9., appui=.012, epaules=4.):
    """station debout de passant : pieds sous le bassin, posés à plat et immobiles, jambes presque tendues, épaules relâchées"""
    m = m.copie(); G, P = ref.fk(m); dz = np.clip((P[:, IDX['LeftFoot'], 2]-P[:, IDX['RightFoot'], 2]).mean(), -.07, .07); cx = P[:, [IDX['LeftFoot'], IDX['RightFoot']], 0].mean(); m.hip[:, 0] = (m.hip[:, 0]-m.hip[:, 0].mean())*.6+appui; m.hip[:, 2] -= P[:, [IDX['LeftFoot'], IDX['RightFoot']], 2].mean()
    m.hip[:, 1] = (m.hip[:, 1]-m.hip[:, 1].mean())*.35+m.hip[:, 1].mean(); G, P = ref.fk(m); C = {}; F = {}; r0 = ref.F
    for c, sg in (('Left', 1), ('Right', -1)):
        f = IDX[c+'Foot']; av = ref.J[c+'Toes']-ref.J[c+'Foot']; a0 = np.arctan2(av[0], av[2]); d = (sg*np.radians(ouvre)-a0)/2; F[c] = qmul(np.array([0, np.sin(d), 0, np.cos(d)]), r0[f]); C[c] = np.array([sg*ecart+.004, ref.J[c+'Foot'][1], sg*dz/2-.02])
    # bassin à la hauteur où la jambe la plus sollicitée est tendue à 99,8 %
    lm = ref.jambe*.9982; haut = np.min([C[c][1]+np.sqrt(np.maximum(lm**2-((P[:, IDX[c+'UpperLeg']]-C[c])[:, [0, 2]]**2).sum(1), .01))-P[:, IDX[c+'UpperLeg'], 1] for c in C], 0); m.hip[:, 1] += haut.min(); G, P = ref.fk(m)
    for c in C: f, to = IDX[c+'Foot'], IDX[c+'Toes']; G[:, f] = F[c]; G[:, to] = r0[to] if False else qmul(F[c], qmul(qinv(r0[f]), r0[to])); ik_jambe(G, P, c, np.broadcast_to(C[c], (m.n, 3)).copy(), ref)
    m.lq = S.local(G)
    for c, sg in (('Left', -1), ('Right', 1)): m = ajoute(m, c+'Shoulder', [0, 0, 1], sg*epaules, 'monde')
    return ecarte_bras(m, 8.5)
CLIPS = {}
def charnieres(m, coude=-4., genou=-2.):
    """aucun coude ni genou au-delà de la ligne droite"""
    m = m.copie()
    for i, n in enumerate(NOMS):
        g = n.endswith('LowerLeg')
        if not g and not n.endswith('LowerArm'): continue
        L = S.LR[i]; pl = qrot(qinv(S.GR[i]), np.array([0, 0, -1. if g else 1.])); d = qmul(np.broadcast_to(qinv(L), (m.n, 4)), m.lq[:, i]); v = qrot(d, np.broadcast_to([0, 1., 0], (m.n, 3))); s = v@pl; lim = np.sin(np.radians(genou if g else coude)); b = np.where(s < lim)[0]
        for k in b: c = v[k]-pl*s[k]; c = c/max(np.linalg.norm(c), 1e-6)*np.sqrt(1-lim*lim)+pl*lim; m.lq[k, i] = qmul(L, qmul(S.qbetween(v[k], c), d[k]))
    return m
def buste(m):
    """geste du haut du corps : l'inclinaison du bassin de la prise passe dans la colonne, car les jambes et le bassin joués seront ceux du repos ou de la marche"""
    b = CLIPS['repos'][0].lq[:, 0].mean(0); b = b/np.linalg.norm(b); m = m.copie(); i = IDX['Spine']; z = qrot(m.lq[:, 0], np.broadcast_to([0, 0, 1.], (m.n, 3))); a = -.85*np.unwrap(np.arctan2(z[:, 0], z[:, 2]))/2; m.lq[:, 0] = qmul(np.stack([0*a, np.sin(a), 0*a, np.cos(a)], 1), m.lq[:, 0]); m.lq[:, i] = qmul(qmul(np.broadcast_to(qinv(b), (m.n, 4)), m.lq[:, 0]), m.lq[:, i]); m.lq[:, 0] = b; return m
def croises(m):
    """bras croisés sur la poitrine"""
    m = vers(vers(m, 'LeftUpperArm', (.24, -.86, .46)), 'LeftLowerArm', (-.90, .20, .36)); m = vers(vers(m, 'RightUpperArm', (-.24, -.84, .52)), 'RightLowerArm', (.92, .30, .22)); return vers(vers(m, 'LeftHand', (-.85, .30, -.05)), 'RightHand', (.90, .20, -.10))
def geste(m, t, vals, f):
    """passe de m à f(m) selon l'enveloppe (temps, valeurs)"""
    from scipy.interpolate import PchipInterpolator
    w = PchipInterpolator(t, vals)(np.arange(m.n)/m.fps); return melange(m, f(m), w)
def clip(nom, m, boucle=False, **meta): 
    if meta.get('haut') and nom != 'flee' and 'repos' in CLIPS: m = buste(m)
    m = charnieres(m); m = ferme(m) if boucle else m; CLIPS[nom] = (m, boucle, meta)
def frappe(m, eff, axe=(0, .15, 1), dans=(.1, .8)):
    G, Q = ref.fk(m); x = (Q[:, IDX[eff]]-m.hip*[1, 0, 1])@np.array(axe); a, b = int(dans[0]*m.n), int(dans[1]*m.n); return float((a+np.argmax(x[a:b]))/m.fps)
def action(nom, m, eff=None, haut=False, **k):
    if eff: k['hit'] = max(0., frappe(m, eff, *k.pop('vise', ()))-.02)
    clip(nom, m, False, haut=haut, **k)

def tout():
    _mains()
    # --- locomotion : vraie capture (CMU), appuis verrouillés, une phase = une foulée
    def loco(nom, m, tmin, tmax, **k):
        e = cherche_cycle(ref, m, tmin, tmax); r, meta = cycle(ref, coupe(m, e[1]/m.fps, e[2]/m.fps, 60), **k); r.fps = 32; r = debout(ref, r, meta['appuis'], 0. if nom == 'marche' else 3.) if 'marche' in nom else r; clip(nom, nivelle(ecarte_bras(r, 7. if 'marche' in nom else 3.), .5), True, loco=True, **meta); print(nom, 'raccord %.4f' % e[0], {a: (round(b, 2) if isinstance(b, float) else b) for a, b in meta.items()})
    loco('marche', cmu('16_15', fps=60), .9, 1.4)
    loco('marche_vive', cmu('16_21', fps=60), .8, 1.2)
    loco('trot', cmu('09_01', fps=60), .55, .9)
    loco('course', mains(cmu('104_48', fps=60), 'poing'), .5, .8)
    def naturelle(m):
        G, Q = ref.fk(m); o = []
        for c in ('Left', 'Right'):
            b = ref.semelle(G, Q, c)[1]; v = np.gradient(b[:, 2])*m.fps; o += list(v[b[:, 1] < b[:, 1].min()+.025])
        return -np.median(o)
    for n in ('sprint', 'walk-female', 'walk-backwards', 'jog', 'run-female', 'walk', 'walk-relaxed'): x = m2m(n); print('vitesse naturelle', n, round(naturelle(x), 2), 'durée', round((x.n-1)/x.fps, 2))
    def redos(m, d):
        """relève le buste de d degrés sans toucher aux jambes"""
        for n, k in (('Spine', .4), ('Chest', .35), ('UpperChest', .25)): m = ajoute(m, n, [1, 0, 0], -d*k)
        return m
    def tapis(nom, m, duree, **k):
        r, meta = cycle(ref, m, tapis=naturelle(m), duree=duree, **k); clip(nom, nivelle(redos(r, 11. if 'sprint' in nom else 0.), .5), True, loco=True, **meta); print(nom, meta)
    tapis('sprint', coupe(m2m('sprint'), 0, .8, 60), .58)
    # allures intermédiaires : sans elles, le mélange de deux foulées très différentes traînerait les pieds
    for nom, a, b, u in (('petit_trot', 'marche_vive', 'trot', .5), ('foulee_1', 'course', 'sprint', .34), ('foulee_2', 'course', 'sprint', .67)):
        x, y = CLIPS[a], CLIPS[b]; r, me = entre(ref, (x[0], x[2]), (y[0], y[2]), u); clip(nom, r, True, loco=True, **me); print(nom, me)
    # marche féminine et recul : dérivés de la marche capturée (les cycles de bibliothèque patinent pendant l'appui)
    c, _, me = CLIPS['marche']; t = np.linspace(0, 2*np.pi, c.n); f = c.copie(); f.hip[:, 0] *= 1.25
    f = garde_pieds(c, ajoute(ajoute(f, 'Hips', [0, 0, 1], 3.2*np.sin(t+.5)), 'Hips', [0, 1, 0], 3.*np.cos(t)), ref)
    for n, k in (('Spine', -.6), ('Chest', -.4)): f = ajoute(ajoute(f, n, [0, 0, 1], 3.2*k*np.sin(t+.5)), n, [0, 1, 0], 3.*k*np.cos(t))
    for q, sg in (('Left', -1), ('Right', 1)): f = ajoute(f, q+'UpperArm', [0, 0, 1], -sg*4., 'monde')
    clip('marche_f', f, True, **me)
    r = Mouv(c.lq[::-1].copy(), c.hip[::-1].copy(), c.fps); ap = {k: [(-me['appuis'][k][1])%1., (-me['appuis'][k][1])%1.+me['appuis'][k][1]-me['appuis'][k][0]] for k in me['appuis']}
    clip('recul', nivelle(r, 0.), True, loco=True, vitesse=-me['vitesse'], duree=me['duree'], foulee=-me['foulee'], appuis=ap)
    # --- fuite : haut du corps de la course, bras affolés, coup d'œil en arrière (calé sur la phase des jambes)
    c, _, me = CLIPS['course']; f = amplifie(c, 1.3, c.lq.mean(0)/np.linalg.norm(c.lq.mean(0), axis=-1, keepdims=True)); f = ajoute(ajoute(f, 'Spine', [1, 0, 0], 7.), 'Neck', [0, 1, 0], 16*np.sin(np.linspace(0, 2*np.pi, c.n))); clip('flee', f, True, loco=True, haut=True)
    # --- repos
    clip('repos', detendu(nivelle(boucle(centre(cmu('82_08', .2, 6.6, s=2.))))), True)
    clip('repos_2', detendu(nivelle(boucle(centre(cmu('18_08', 2.5, 8.5, s=2.)))), .09, 12., .02), True)
    clip('repos_f', detendu(nivelle(inverse(boucle(centre(cmu('18_08', 2.5, 8.5, s=2.))))), .075, 7., -.022), True)
    clip('repos_heros', nivelle(souffle(m2m('idle-a'), 1.4), 1.), True)
    clip('repos_combat', m2m('fighting-idle'), True)
    clip('repos_regarde', detendu(nivelle(boucle(centre(cmu('139_02', .1, 6.4, s=2.))), 8.), .14, 14., 0.), True)
    # --- air et vol
    clip('chute', ferme(droit(m2m('jump-air'))), True)
    clip('chute_libre', ferme(droit(m2m('freefall'))), True)
    clip('vol_repos', ferme(souffle(droit(m2m('levitate-idle')), 1.5, 2.)), True)
    vol()
    actions()
def redresse(m):
    """convertit un vol horizontal en repère debout : le pivot d'Avatar rendra l'inclinaison"""
    m = m.copie(); m = ajoute(m, 'Hips', [1, 0, 0], -90, 'monde'); m.hip[:] = [0, HAUT, 0]; return m
def vol():
    s = redresse(m2m('flying-forward-super')); r = inverse(s); deux = greffe(s, r, BRAS['Left']) if frappe(s, 'RightHand', (0, 1, 0)) else s
    # bras tendu = celui de droite dans la source ; version deux poings = miroir sur l'autre bras
    clip('vol_un', ferme(s), True); clip('vol_deux', ferme(deux), True); clip('vol_bas', ferme(redresse(m2m('flying-forward'))), True)
def actions():
    def g(n, *a, **k): return au_sol(m2m(n, *a, **k))
    action('jump_start', droit(m2m('jump-start', .06, .75, 1.15)), haut=False)
    action('land_light', au_sol(m2m('jump-land', .08, 1.15, 1.45)))
    l3 = m2m('land-three-point', .5, 1.45, 1.1); b = sol(ref, l3); i = int(np.argmax(b < .06)); l3 = au_sol(Mouv(l3.lq[max(i-1, 0):], l3.hip[max(i-1, 0):], 30)); k = m2m('kneel', .7, 1.75, 1.35); rel = Mouv(k.lq[::-1].copy(), k.hip[::-1].copy(), 30)
    action('land_heavy', enchaine(surplace(l3), au_sol(rel), .35), hit=.04)
    action('takeoff', enchaine(droit(m2m('jump-start', 0., .22)), droit(m2m('victory', .6, 1.0)), .1), release=.1)
    for c, n in (('l', 'left'), ('r', 'right'), ('b', 'back')): action('dodge_'+c, g('dodge-'+n, .05, .85, 1.45))
    action('punch_1', g('fighting-left-jab', .02, .74, 1.5), 'LeftHand'); action('punch_2', g('fighting-right-jab', .02, .76, 1.45), 'RightHand')
    action('punch_3', au_sol(enchaine(m2m('melee-hook', 0, .44, 1.), m2m('melee-hook-rec', .06, .6, 1.35), .07)), 'RightHand')
    action('punch_4', g('punch-cross', .1, .95, 1.4), 'RightHand')
    action('kick_1', g('kick-front', .12, 1.05, 1.45), 'LeftFoot'); action('kick_2', g('kick-roundhouse', .12, 1.05, 1.35), 'LeftFoot'); action('kick_3', g('kick-spin', .1, 1.35, 1.45), 'LeftFoot')
    up = m2m('power-burst', .35, 1.05, 1.5); action('uppercut', au_sol(enchaine(enchaine(m2m('fighting-idle', 0, .2), up, .12), m2m('fighting-idle', 0, .35), .22)), 'LeftHand', vise=((0, 1, .2),))
    action('ground_slam', g('attack-ground-pound', .1, 1.25, 1.25), hit=.42)
    hc = m2m('hit-chest'); hh = m2m('hit-head')
    action('hit_front', au_sol(amplifie(hc, 2.2))); action('hit_back', au_sol(amplifie(hc, -1.8))); action('hit_l', au_sol(amplifie(hh, 2.6))); action('hit_r', au_sol(amplifie(inverse(hh), 2.6)))
    action('hit_heavy', g('idle-shield-break', .05, 1.0, 1.1))
    kb = m2m('hit-knockback', 0, .5); gi = m2m('laytoidle', .05, .1); action('knockdown', au_sol(enchaine(enchaine(kb, tenir(gi, 0, .3), .18), tenir(gi, 0, .15), .05), False), hit=.3)
    action('getup_back', au_sol(m2m('laytoidle', .05, 1.55, 1.05)))
    action('getup_front', au_sol(centre(cmu('140_01', .6, 5.2, 1.9, s=2.), -1)))
    action('death', au_sol(m2m('death-b', 0, 1.9)), fin='tient')
    # parade : avant-bras croisés devant le visage, buste ramassé, appuis de combat
    b = m2m('fighting-idle')
    for n, d in (('Spine', 9.), ('Chest', 7.), ('Head', 6.)): b = ajoute(b, n, [1, 0, 0], d)
    for c, sg in (('Left', 1), ('Right', -1)): b = vers(vers(b, c+'UpperArm', (sg*.10, -.30, 1.)), c+'LowerArm', (-sg*.42, .95, .10 if sg > 0 else .32))
    clip('block_loop', souffle(mains(b, 'poing'), 1.2, 1.), True)
    leg = m2m('fighting-idle'); se = m2m('spell-simple-idle', 0, 1.65); mir = inverse(se)
    def lance(bg, bd, tr, n=1.65): 
        x = greffe(m2m('fighting-idle', 0, n), bg, BRAS['Left']); x = greffe(x, bd, BRAS['Right']); return au_sol(ferme(greffe(x, tr, TRONC)))
    clip('cast_beam_loop', lance(m2m('fighting-idle'), mir, mir), True)
    tb = m2m('two-hand-blast'); lev = m2m('levitate-entrance', 0, 1.65)
    fi = m2m('fighting-idle', 0, .3); bl = tenir(tb, 3, .2); action('cast_push', au_sol(enchaine(enchaine(fi, bl, .16), m2m('fighting-idle', .3, .7), .25)), hit=.2, release=.2)
    clip('cast_pull_loop', lance(lev, lev, lev), True)
    action('cast_throw', g('throw-ball', .35, 1.45, 1.25), 'RightHand')
    sh = m2m('idle-shield', 0, 1.65); clip('cast_shield_loop', lance(sh, inverse(sh), sh), True)
    action('transform', g('sword-block', 0, 1.2, .72), hit=.5); action('awaken', g('power-burst', .1, 2.3, 1.1), hit=.9)
    clip('talk_1', m2m('idle-talking'), True, haut=True); clip('talk_2', nivelle(au_sol(boucle(centre(cmu('137_23', 31., 38., s=2.)))), 3.), True, haut=True); clip('phone_loop', m2m('idle-talkingphone'), True, haut=True)
    clip('sit_loop', souffle(m2m('sitting-idle')), True)
    r = CLIPS['repos_2'][0]; clip('lean_loop', souffle(croises(ajoute(ajoute(r, 'Spine', [1, 0, 0], -3.), 'Chest', [1, 0, 0], -2.)), .8), True)
    c = tenir(m2m('crouch-idle'), 5, 2.); c = ajoute(c, 'Head', [1, 0, 0], 14.)
    for q, sg in (('Left', 1), ('Right', -1)): c = vers(vers(vers(c, q+'UpperArm', (sg*.42, .10, .90)), q+'LowerArm', (-sg*.42, .62, -.62)), q+'Hand', (-sg*.75, .1, -.65))
    clip('cower_loop', souffle(ferme(mains(c, 'relax')), 1.8, 1.4), True)
    clip('cheer', m2m('cheer-two-arms'), False, haut=True); r = coupe(CLIPS['repos'][0], 0, 1.7)
    def montre(m): m = vers(vers(ajoute(ajoute(m, 'Chest', [0, 1, 0], 9.), 'UpperChest', [0, 1, 0], 7.), 'RightShoulder', (-.92, .0, .38)), 'RightUpperArm', (-.16, .02, 1.)); m = vers(vers(m, 'RightLowerArm', (.02, .06, 1.)), 'RightHand', (.02, .02, 1.)); q = mains(m, 'relax', 'poing'); k = [IDX[n] for n in NOMS if n.startswith('RightIndex')]; q.lq[:, k] = MAINS['ouvert'][k]; return q
    action('point', geste(r, [0, .12, .30, .38, .5, 1.2, 1.45, 1.7], [0, -.06, .96, 1.04, 1., .98, .3, 0], montre), haut=True);  action('taunt', g('insult'), haut=True)
    clip('pistol_aim', m2m('pistol-idle-aim'), True, haut=True); action('pistol_shoot', m2m('pistol-shoot'), haut=True, hit=.06)

if __name__ == '__main__':
    out = sys.argv[1]; tout()
    if '--planche' in sys.argv:
        i = sys.argv.index('--planche'); sys.path.insert(0, P+'/work'); import stick
        class C: pass
        L = []
        for n in (sys.argv[i+2:] or CLIPS):
            m, b, meta = CLIPS[n]; G, Q = ref.fk(m); c = C(); c.gp, c.par, c.names, c.n, c.fps = Q, PAR, NOMS, m.n, m.fps; L.append((n+(' *' if b else ''), c))
        stick.sheet(L, sys.argv[i+1], k=14, h=100, w=84)
    e = Ecrivain(); e.d = {'os': NOMS, 'clips': []}
    for n, (m, b, meta) in CLIPS.items():
        bas = ref.bassin(m); lq = m.lq.copy()
        for i in range(lq.shape[1]): lq[:, i] = qcont(lq[:, i][:, None])[:, 0]
        e.d['clips'].append({'nom': n, 'n': m.n, 'duree': 1. if meta.get('loco') else (m.n-1)/m.fps, 'boucle': b, 'q': e.pose(lq, np.float32), 'h': e.pose(bas, np.float32), 'meta': meta})
    os.makedirs(out, exist_ok=True); open(out+'/mouvements.bin', 'wb').write(e.b); json.dump(e.d, open(out+'/mouvements.json', 'w')); print(len(CLIPS), 'clips', len(e.b)//1000, 'ko')
