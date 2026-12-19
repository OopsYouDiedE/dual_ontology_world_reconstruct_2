"""Bake W22 crowns into the consolidated street GLB. Requires NumPy."""
import json
import struct
import sys
from random import Random

import numpy as np

sys.dont_write_bytecode = True
from build import ROOT, PALETTE, Work, types
from w22_mesh import Mesh

KIT = ROOT / 'assets/architecture/prologue/UrbanBotanicalPropsKit.glb'


def envelopes(points, indices):
    # Blender splits vertices at UV seams. Weld by position to recover each pad.
    groups = []
    for triangle in points[indices.reshape(-1, 3)]:
        group = set(map(tuple, triangle))
        for old in groups.copy():
            if group & old:
                groups.remove(old)
                group.update(old)
        groups.append(group)
    result = []
    for group in groups:
        vertices = np.array(sorted(group), dtype=float)
        result.append([vertices.mean(0).tolist(), float(np.ptp(vertices, axis=0).max())])
    return sorted(result)


def grow(pads, bark, library):
    rng = Random(190012)
    mesh = Mesh()
    for center, diameter in pads:
        base = np.array(center) - [0, diameter * .22, 0]
        anchor = bark[np.linalg.norm(bark - base, axis=1).argmin()]
        if np.linalg.norm(anchor - base) > .001:
            mesh.rod('twig', anchor, base, diameter * .024, 6, diameter * .012)
        # Two tilted sprays share a fork, with shaded leaves below the sunlit tips.
        for layer in range(2):
            crown = library['crown' + str(rng.choice((0, 3) if not layer else (1, 2, 4)))]
            angle = rng.uniform(0, 2*np.pi)
            c, s = np.cos(angle), np.sin(angle)
            tilt = .32 if layer else -.28
            t, u = np.cos(tilt), np.sin(tilt)
            xyz = np.array(crown.v) @ [[1, 0, 0], [0, u, -t], [0, t, u]]
            xyz = xyz @ [[c, 0, s], [0, 1, 0], [-s, 0, c]]
            offset = mesh.verts(base + xyz * diameter * (.76 if layer else .68))
            for face, color in zip(crown.f, crown.m):
                mesh.face([offset+i for i in face], color)
    points = np.array(mesh.v, dtype='<f4')
    colors = np.zeros_like(points)
    triangles = []
    palette = {k: (np.array(list(bytes.fromhex(v)))/255)**2.2 for k, v in PALETTE.items()}
    for face, key in zip(mesh.f, mesh.m):
        colors[list(face)] = palette[key]
        triangles.extend((face[0], face[i-1], face[i]) for i in range(2, len(face)))
    indices = np.array(triangles, dtype='<u4')
    a, b, c = points[indices].transpose(1, 0, 2)
    normals = np.zeros_like(points)
    for column in indices.T:
        np.add.at(normals, column, np.cross(b-a, c-a))
    lengths = np.linalg.norm(normals, axis=1, keepdims=True)
    assert lengths.min() > 0
    return points, normals/lengths, colors, indices.ravel()


def bake():
    raw = KIT.read_bytes()
    size, tag = struct.unpack_from('<I4s', raw, 12)
    assert tag == b'JSON'
    doc = json.loads(raw[20:20+size])
    data = raw[28+size:]
    views = doc['bufferViews']
    chunks = [data[v['byteOffset']:v['byteOffset']+v['byteLength']] for v in views]
    accessors = doc['accessors']

    def read(index):
        a = accessors[index]
        assert not a.get('byteOffset') and 'byteStride' not in views[a['bufferView']]
        return np.frombuffer(chunks[a['bufferView']], {5123:'<u2', 5125:'<u4', 5126:'<f4'}[a['componentType']])

    library = Work()
    types(library, 190012)
    for mesh in doc['meshes']:
        if not mesh['name'].startswith('HuanggeTree_'):
            continue
        trunk, leaves = mesh['primitives']
        attrs = leaves['attributes']
        mat = doc['materials'][leaves['material']]
        assert mat['name'] == 'Mat_FoliageSunlit' and mat['doubleSided']
        mat['pbrMetallicRoughness']['baseColorFactor'] = [1, 1, 1, 1]
        # Keep the growth points for deterministic rebakes after replacing the pads.
        extras = mesh.setdefault('extras', {})
        if 'growthPoints' not in extras:
            extras['growthPoints'] = envelopes(read(attrs['POSITION']).reshape(-1, 3), read(leaves['indices']))
            attrs['COLOR_0'] = attrs.pop('TEXCOORD_0')
        pads = extras['growthPoints']
        bark = read(trunk['attributes']['POSITION']).reshape(-1, 3)
        arrays = grow(pads, bark, library.prototypes)
        for index, array in zip([attrs['POSITION'], attrs['NORMAL'], attrs['COLOR_0'], leaves['indices']], arrays):
            a = accessors[index]
            a.update(count=len(array), componentType=5125 if array.ndim == 1 else 5126,
                     type='SCALAR' if array.ndim == 1 else 'VEC3')
            if index == attrs['POSITION']:
                a.update(min=array.min(0).tolist(), max=array.max(0).tolist())
            chunks[a['bufferView']] = array.tobytes()
        print(mesh['name'], len(pads), 'forks', len(arrays[-1])//3, 'triangles')

    binary = bytearray()
    for view, chunk in zip(views, chunks):
        view.update(byteOffset=len(binary), byteLength=len(chunk))
        binary.extend(chunk)
        binary.extend(bytes(-len(binary) % 4))
    doc['buffers'][0]['byteLength'] = len(binary)
    header = json.dumps(doc, separators=(',', ':')).encode()
    header += b' ' * (-len(header) % 4)
    KIT.write_bytes(struct.pack('<4sIII4s', b'glTF', 2, 28+len(header)+len(binary), len(header), b'JSON')
                    + header + struct.pack('<I4s', len(binary), b'BIN\0') + binary)


if __name__ == '__main__':
    bake()
