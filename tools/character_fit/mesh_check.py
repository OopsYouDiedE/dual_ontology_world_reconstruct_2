"""Surface checks on the native Blender mesh, before splitting shading UVs."""
from collections import Counter
from math import degrees
import bmesh
import numpy as np
from mathutils.bvhtree import BVHTree


def inspect(mesh):
    bm=bmesh.new()
    bm.from_mesh(mesh)
    bm.normal_update()
    bm.faces.ensure_lookup_table()
    bm.edges.ensure_lookup_table()
    bm.verts.ensure_lookup_table()
    tree=BVHTree.FromBMesh(bm)
    collisions=set()
    for a,b in tree.overlap(tree):
        if b<=a:
            continue
        if set(bm.faces[a].verts).isdisjoint(bm.faces[b].verts):
            collisions.add((a,b))
    bends=[degrees(e.calc_face_angle()) for e in bm.edges if e.is_manifold]
    report={
        'vertices':len(bm.verts),'edges':len(bm.edges),'faces':len(bm.faces),
        'euler':len(bm.verts)-len(bm.edges)+len(bm.faces),
        'nonManifold':sum(not v.is_manifold for v in bm.verts)+sum(not e.is_manifold for e in bm.edges),
        'badWinding':sum(not e.is_contiguous for e in bm.edges),
        'degenerate':sum(f.calc_area()<1e-12 for f in bm.faces),
        'selfIntersections':len(collisions),
        'nonQuads':sum(len(p.verts)!=4 for p in bm.faces),
        'invertedEdges':sum(b>135 for b in bends),
        'p99Angle':round(float(np.percentile(bends,99)),1),
        'volumeCC':round(bm.calc_volume(signed=True)*1e6,1),
        'valences':dict(Counter(len(v.link_edges) for v in bm.verts))
    }
    if collisions or report['invertedEdges']:
        print('Overlap pairs',sorted(collisions)[:10], 'edges over 135 degrees',
              [tuple(v.index for v in e.verts) for e in bm.edges if e.is_manifold and degrees(e.calc_face_angle())>135][:12])
    bm.free()
    return report


def preview(c):
    objects=[ob for ob in c.parts if ob['panel'] in ('Skull and jaw','Neck','Ear')]
    trees=[]
    for ob in objects:
        mesh=ob.data
        print(c.key,ob['panel'],inspect(mesh))
        tree=BVHTree.FromPolygons([v.co[:] for v in mesh.vertices],[list(p.vertices) for p in mesh.polygons])
        for name,other in trees:
            print('Part intersections',name,ob['panel'],len(other.overlap(tree)))
        trees.append((ob['panel'],tree))
