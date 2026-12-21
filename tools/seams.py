"""Pack rest coordinates and garment IDs in UV channels once, before import.

With both GLBs generated, run python tools/seams.py from the project root.
The original rig and all positions, indices, materials and weights are preserved.
"""
from pathlib import Path
import json
import struct
import numpy as np


def prepare(path, civil):
    with path.open('rb') as f:
        f.seek(12)
        length, tag = struct.unpack('<I4s', f.read(8))
        doc = json.loads(f.read(length))
        f.read(8)
        blob = bytearray(f.read())
    if doc['asset'].get('extras', {}).get('seams') == 1:
        return

    def read(attr, dtype, width):
        info = doc['accessors'][attr]
        view = doc['bufferViews'][info['bufferView']]
        off = view.get('byteOffset', 0) + info.get('byteOffset', 0)
        return np.frombuffer(blob, dtype, count=info['count']*width, offset=off).reshape(-1, width).copy()

    def store(array):
        view = len(doc['bufferViews'])
        a = array.astype('<f4')
        doc['bufferViews'].append(dict(buffer=0, byteLength=a.nbytes, byteOffset=len(blob)))
        blob.extend(a.tobytes())
        doc['accessors'].append(dict(bufferView=view, count=len(a), componentType=5126, type='VEC2'))
        return len(doc['accessors'])-1

    # 0 torso, 1 arms, 2 legs, 3 head, 4 cloth. The UV coordinates
    # travel with the skin even when the wrist comes very close to the head.
    for index, mesh in enumerate(doc['meshes']):
        for prim in mesh['primitives']:
            attr = prim['attributes']
            assert 'TEXCOORD_0' not in attr and 'TEXCOORD_1' not in attr
            p = read(attr['POSITION'], '<f4', 3)
            x, y, z = p.T
            group = np.full(len(p), [3, 3, 0, 0, 2, 0, 4, 1, 1][index], float)
            if civil:
                bones = read(attr['JOINTS_0'], 'u1', 4)[:, 0]
                group[:] = 0
                group[np.isin(bones, [5, 6, 7, 8, 12, 13, 14, 15])] = 1
                group[y < 1.068] = 2
                group[np.isin(bones, [6, 7, 8, 13, 14, 15])] = 1
                group[y > 1.654] = 3
            if not civil and index == 2:
                group[y > 1.654] = 3
            attr['TEXCOORD_0'] = store(np.column_stack((x, y)))
            attr['TEXCOORD_1'] = store(np.column_stack((z, group)))
    doc['asset'].setdefault('extras', {})['seams'] = 1
    doc['buffers'][0]['byteLength'] = len(blob)
    b = json.dumps(doc).encode()
    b += b' '*(-len(b) % 4)
    path.write_bytes(struct.pack('<4sIII4s', b'glTF', 2, len(blob)+len(b)+28, len(b), b'JSON')+b+struct.pack('<I4s', len(blob), b'BIN\0')+blob)


prepare(Path('hero.glb'), False)
prepare(Path('civilian.glb'), True)
