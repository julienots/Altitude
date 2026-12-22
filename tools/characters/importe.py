"""Réglages d'import des textures : compression VRAM (ASTC sur Android), mipmaps, normales en deux canaux ; palettes laissées exactes."""
import glob, os, re
T = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..'))+'/characters/textures/'
for f in glob.glob(T+'*.import'):
    s = open(f).read(); n = os.path.basename(f)[:-7]; palette = n.startswith('noctis_'); normale = n.endswith('_n.png')
    r = {'compress/mode': 0 if palette else 2, 'compress/high_quality': 'false', 'compress/normal_map': 1 if normale else 2, 'mipmaps/generate': 'false' if palette else 'true', 'roughness/mode': 1 if normale else 1, 'detect_3d/compress_to': 0}
    o = s
    for k, v in r.items(): s = re.sub(r'(?m)^'+re.escape(k)+'=.*$', f'{k}={v}', s)
    if s != o: open(f, 'w').write(s); print('import', n)
