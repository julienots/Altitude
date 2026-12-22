"""Repères canoniques : orientation de repos de SkeletonProfileHumanoid (pose en T), construite depuis les articulations de n'importe quelle source."""
import json, os
import numpy as np
from sources import qmul, qinv, qrot, qnorm, qbetween, q2m, m2q
from humain import CANON, NOMS, IDX, PAR
_p = {b['name']: b for b in json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'profil_humanoide.json')))}
GR = np.zeros((len(NOMS), 4))                      # rotation globale de repos
for n, p in CANON:
    q = np.array(_p[n]['q']); q = q/np.linalg.norm(q); GR[IDX[n]] = q if p is None else qmul(GR[IDX[p]], q)
LR = np.array([GR[i] if PAR[i] < 0 else qmul(qinv(GR[PAR[i]]), GR[i]) for i in range(len(NOMS))])  # rotation locale de repos
FILS = {}
for S in ('Left', 'Right'):
    FILS.update({S+'UpperArm': S+'LowerArm', S+'LowerArm': S+'Hand', S+'UpperLeg': S+'LowerLeg', S+'LowerLeg': S+'Foot',
                 S+'ThumbMetacarpal': S+'ThumbProximal', S+'ThumbProximal': S+'ThumbDistal'})
    for F in ('Index', 'Middle', 'Ring', 'Little'): FILS.update({S+F+'Proximal': S+F+'Intermediate', S+F+'Intermediate': S+F+'Distal'})

def ortho(y, x):
    y = y/np.linalg.norm(y); x = x-y*(x@y); x /= np.linalg.norm(x); return np.stack([x, y, np.cross(x, y)], -1)

def reperes(J):
    """J : positions des articulations au repos (dict nom -> xyz, y en haut, face à +Z) -> rotation globale canonique de chaque os dans cette pose."""
    F = GR.copy(); M = np.zeros((len(NOMS), 4)); M[:, 3] = 1
    for i, (n, p) in enumerate(CANON):
        S = 'Left' if n.startswith('Left') else 'Right'; Y = qrot(GR[i], np.array([0, 1., 0]))
        if n.endswith('Hand'):
            if S+'MiddleProximal' in J:
                y = J[S+'MiddleProximal']-J[n]; x = J[S+'LittleProximal']-J[S+'IndexProximal']
                x = x if S == 'Left' else -x
                M[i] = qmul(m2q(ortho(y, x)[None])[0], qinv(GR[i]))
            else: M[i] = M[PAR[i]]
        elif n in FILS and FILS[n] in J and n in J:
            pre = M[PAR[i]] if ('Thumb' in n or 'Proximal' in n or 'Intermediate' in n) else np.array([0, 0, 0, 1.])
            M[i] = qmul(qbetween(qrot(pre, Y), J[FILS[n]]-J[n]), pre)
        elif n.endswith('Distal') or n.endswith('Toes'): M[i] = M[PAR[i]]
        elif n.endswith('Foot') and S+'Toes' in J:
            d = J[S+'Toes']-J[n]; a = np.arctan2(d[0], d[2]); M[i] = [0, np.sin(a/2), 0, np.cos(a/2)]
        elif any(k in n for k in ('Thumb', 'Index', 'Middle', 'Ring', 'Little')): M[i] = M[PAR[i]]
        F[i] = qmul(M[i], GR[i])
    return F

def decalages(J, F):
    """Translation locale de chaque os (longueurs), constante quelle que soit la pose."""
    T = np.zeros((len(NOMS), 3))
    for i, (n, p) in enumerate(CANON): T[i] = J[n] if p is None else qrot(qinv(F[PAR[i]]), J[n]-J[p])
    return T

def fk(LQ, T, hips=None):
    """LQ (t,n,4) locales ; T décalages ; hips (t,3)."""
    n = len(NOMS); G = np.zeros((len(LQ), n, 4)); P = np.zeros((len(LQ), n, 3))
    for i in range(n):
        p = PAR[i]
        if p < 0: G[:, i] = LQ[:, i]; P[:, i] = T[i] if hips is None else hips
        else: G[:, i] = qmul(G[:, p], LQ[:, i]); P[:, i] = P[:, p]+qrot(G[:, p], np.broadcast_to(T[i], (len(LQ), 3)))
    return G, P

def local(G):
    L = G.copy()
    for i in range(len(NOMS)):
        if PAR[i] >= 0: L[:, i] = qmul(qinv(G[:, PAR[i]]), G[:, i])
    return L

def peau(v, w, Jbind, Fbind, G, P):
    """Peau linéaire : v,w liés à (Jbind,Fbind) -> positions dans la pose globale G,P (une image)."""
    o = np.zeros_like(v)
    for i, n in enumerate(NOMS):
        k = w[:, i] > 0
        if k.any(): o[k] += w[k, i, None]*(qrot(qmul(G[i], qinv(Fbind[i])), v[k]-Jbind[n])+P[i])
    return o
