"""Lecture de source/noctis_1_14.glb, mise à l'échelle, re-liaison au squelette canonique par transfert de poids depuis le corps humain de Noé."""
import os, numpy as np
from scipy.spatial import cKDTree
from glbio import Glb
import squelette as S
from humain import NOMS, IDX
from maillage import Surf, joint, normales, soude
RAC = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..'))
ECH = .965
J0 = {'Hips': (0, 1.02, 0), 'Spine': (0, 1.11, -.012), 'Chest': (0, 1.19, -.012), 'UpperChest': (0, 1.27, -.02), 'Neck': (0, 1.65, -.005), 'Head': (0, 1.745, .02),
      'LeftShoulder': (.03, 1.585, .02), 'LeftUpperArm': (.225, 1.553, .003), 'LeftLowerArm': (.302, 1.24, -.03), 'LeftHand': (.308, .985, .025),
      'RightShoulder': (-.03, 1.585, .02), 'RightUpperArm': (-.225, 1.553, .014), 'RightLowerArm': (-.307, 1.24, -.012), 'RightHand': (-.313, .985, .063),
      'LeftUpperLeg': (.1, .985, -.002), 'LeftLowerLeg': (.163, .52, -.015), 'LeftFoot': (.222, .085, -.042), 'LeftToes': (.238, .02, .075),
      'RightUpperLeg': (-.1, .985, -.002), 'RightLowerLeg': (-.163, .52, -.015), 'RightFoot': (-.222, .085, -.042), 'RightToes': (-.238, .02, .075)}
CAPE = [f'Cape_{c}{k}' for k in range(7) for c in 'MLR']
def articulations(noe):
    """Articulations de l'armure au repos ; doigts copiés du corps (mains remplacées)."""
    J = {n: np.array(p)*ECH for n, p in J0.items()}
    F = S.reperes({k: v for k, v in J.items()}); Fn = S.reperes(noe.joints)
    for n in NOMS:
        if n in J: continue
        s = 'Left' if n.startswith('Left') else 'Right'; h = s+'Hand'
        J[n] = J[h]+S.qrot(F[IDX[h]], S.qrot(S.qinv(Fn[IDX[h]]), noe.joints[n]-noe.joints[h]))
    return J
GROUPES = {'Visage': ['Head', 'Neck'], 'Heaume': ['Head', 'Neck', 'UpperChest'], 'Combinaison': None, 'Éclipse': ['UpperChest', 'Chest', 'Spine'], 'Jambières': ['Hips', 'Leg', 'Foot', 'Toes'], 'Hanches': ['Hips', 'Spine'], 'Manches': ['UpperArm', 'LowerArm', 'Shoulder', 'Hand']}
def lire():
    g = Glb(os.path.join(RAC, 'source/noctis_1_14.glb')); out = []
    names = [n['name'] for n in g.j['nodes']]
    for m in g.j['meshes']:
        k = m['name'].split('/')[-1].strip()
        for p in m['primitives']:
            a = p['attributes']; v = g.acc(a['POSITION'])*ECH; n = g.acc(a['NORMAL']); t = g.acc(p['indices']).reshape(-1, 3); jt = g.acc(a['JOINTS_0']); w = g.acc(a['WEIGHTS_0']); sk = g.j['skins'][0]['joints']; mat = g.j['materials'][p['material']]
            pm = mat['pbrMetallicRoughness']; out.append(dict(groupe=k, mat=mat['name'], v=v, n=n, t=t, os=[names[sk[i]] if i < len(sk) else '' for i in range(len(sk))], j=jt, w=w, ao=g.acc(a['COLOR_0'])[:, 0], couleur=pm['baseColorFactor'][:3], metal=pm['metallicFactor'], rug=pm['roughnessFactor'], emis=mat.get('emissiveFactor')))
    return out, g
def recentre_cape(v, tout):
    """la cape d'origine est sculptée soufflée d'un côté (-0,35 à +0,88 m) : recentrée par tranches de hauteur, plis conservés"""
    from scipy.ndimage import gaussian_filter1d
    y = np.linspace(tout[:, 1].min(), tout[:, 1].max(), 40); lo, hi = [], []
    for a in y: x = tout[np.abs(tout[:, 1]-a) < .05, 0]; lo.append(x.min()); hi.append(x.max())
    lo, hi = gaussian_filter1d(lo, 1.5), gaussian_filter1d(hi, 1.5); c, d = np.interp(v[:, 1], y, (lo+hi)/2), np.interp(v[:, 1], y, (hi-lo)/2); but = np.interp(v[:, 1], [0, .5, 1., 1.3], [.52, .50, .43, .36]); k = np.clip((1.45-v[:, 1])/.2, 0, 1); k = k*k*(3-2*k)
    r = v.copy(); r[:, 0] = v[:, 0]*(1-k)+(v[:, 0]-c)/d*but*k; return r
def rig_cape(g):
    N = g.j['nodes']; par = {}; 
    for i, n in enumerate(N):
        for c in n.get('children', []): par[c] = i
    pos = {}
    def gp(i): 
        t = np.array(N[i].get('translation', [0, 0, 0]), float); return t+(gp(par[i]) if i in par else 0)
    for i, n in enumerate(N):
        for c, l in (('Mid', 'M'), ('Left', 'L'), ('Right', 'R')):
            if n['name'].startswith(c) and n['name'][-1].isdigit(): pos[f'Cape_{l}{n["name"][-1]}'] = gp(i)*ECH
    for q in pos.values(): q[0] *= np.interp(q[1], [.16, 1.44], [.72, 1.])      # chaînes latérales resserrées avec la toile
    return pos
def poids(v, groupe, corps_v, corps_w, k=12):
    al = GROUPES.get(groupe); ok = np.ones(len(corps_v), bool)
    if al: ix = [i for i, n in enumerate(NOMS) if any(a in n for a in al)]; ok = corps_w[:, ix].sum(1) > .6
    elif groupe == 'Combinaison': ix = [i for i, n in enumerate(NOMS) if any(a in n for a in ('LowerArm', 'Hand', 'LowerLeg'))]; ok = corps_w[:, ix].sum(1) < .05
    cv, cw = corps_v[ok], corps_w[ok]; d, i = cKDTree(cv).query(v, k=k); r = 1/np.maximum(d, .004)**2; r /= r.sum(1, keepdims=True); w = (cw[i]*r[:, :, None]).sum(1)
    if al:
        m = np.zeros(len(NOMS), bool); m[ix] = True; w[:, ~m] = 0
    return w/np.maximum(w.sum(1, keepdims=True), 1e-9)
