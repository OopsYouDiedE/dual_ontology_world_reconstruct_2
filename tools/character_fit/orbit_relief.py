"""Symmetric head relief in millimetres, after the frontal lid fit."""
import numpy as np


def ramp(x):
    x = np.clip(x, 0, 1)
    return x*x*(3-2*x)


def offset(points, female):
    x, depth, h = points.T
    radius = np.abs(x)
    delta = np.zeros_like(points)
    # The original iris and lateral canthus are almost coplanar. Wrap
    # the temporal third away from the viewer without opening a seam
    # between skin, lid ribbons and ocular surfaces. Leave the nose fixed.
    orbit = np.exp(-((h-1)/19)**2) * ramp((depth-10)/46)
    inner = 2.9 * ramp((radius-6)/14)
    turn = ramp((radius-25)/24)
    delta[:,1] = orbit * (inner - (17.7 if female else 17.1)*turn)
    # Preserve the lip seam. Lift the undercut more than the chin pad
    # to roll the lowest point forward and shorten the male lower third.
    jaw = ramp((-h-50)/34) * ramp((h+147)/44) * ramp((depth-4)/37)
    lift = (.35 if female else 4.25) + (2.9 if female else 6.1)*ramp((78-depth)/27)
    delta[:,2] = jaw*lift
    delta[:,0] = -x*(.12 if female else .075)*jaw
    return delta


def fit_relief(collection, female):
    import bpy
    parts = {'SOMA-X','Upper eyelid','Lower eyelid','Iris','Limbus','Pupil','Glint','Sclera'}
    for obj in collection.objects:
        if obj.name.split('.')[1] not in parts:
            continue
        mesh = obj.data
        assert not mesh.get('relief_applied')
        assert obj.rotation_euler[:] == (0.,0.,0.)
        scale = np.array(obj.scale) * [1000,-1000,1000]
        origin = [0,-obj.location.y*1000,obj.location.z*1000-(1524 if female else 1625)]
        coords = np.array([v.co[:] for v in mesh.vertices])
        points = coords*scale+origin
        displacement = offset(points,female)
        if obj.name.endswith('.SOMA-X'):
            from contour_tracks import track
            displacement += track(mesh,points+displacement,female)
        a,b,c = np.array([tri.vertices[:] for tri in mesh.loop_triangles]).T

        def normals(p):
            return np.cross(p[b]-p[a],p[c]-p[a])

        n0,n1 = normals(points),normals(points+displacement)
        ok = (n0*n0).sum(axis=1)>1e-12
        ratio = ((n0*n1).sum(axis=1)[ok]/(n0*n0).sum(axis=1)[ok])
        print(obj.name, 'oriented area',round(ratio.min(),3),round(ratio.max(),3))
        assert ratio.min()>0, obj.name
        # The same rest-space displacement preserves the expression deltas.
        for data in [mesh.vertices]+([key.data for key in mesh.shape_keys.key_blocks] if mesh.shape_keys else []):
            buf = np.empty(coords.size,dtype='f')
            data.foreach_get('co',buf)
            data.foreach_set('co',(buf+(displacement/scale).ravel()).astype('f'))
        mesh['relief_applied'] = True
        mesh.update()
    bpy.context.view_layer.update()
