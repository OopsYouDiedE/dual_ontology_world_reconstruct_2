"""Bind the latest study surfaces to the existing gallery controller."""
import json
import struct
import numpy as np
from game_export import OUT, HEIGHT, skeleton, skinning

DIR = OUT / "models"


def bind(actor, kind):
    raw = (DIR / f"{actor}_{kind}.glb").read_bytes()
    length = struct.unpack_from("<I", raw, 12)[0]
    doc = json.loads(raw[20:20+length])
    buf = bytearray(raw[28+length:])
    nodes, skin, names, binds = skeleton()

    def add(a, typ="VEC4", integer=False):
        a = np.ascontiguousarray(a, dtype="<u2" if integer else "<f4")
        view = dict(buffer=0, byteOffset=len(buf), byteLength=a.nbytes)
        buf.extend(a.tobytes())
        buf.extend(bytes(-len(buf) % 4))
        doc["bufferViews"].append(view)
        item = dict(bufferView=len(doc["bufferViews"])-1, count=len(a),
                    type=typ, componentType=5123 if integer else 5126)
        if typ == "VEC3":
            item.update(min=a.min(0).tolist(), max=a.max(0).tolist())
        doc["accessors"].append(item)
        return len(doc["accessors"])-1

    def vec3(index):
        a = doc["accessors"][index]
        v = doc["bufferViews"][a["bufferView"]]
        return np.ndarray((a["count"],3), "<f4", buffer=buf,
                          offset=v.get("byteOffset",0)+a.get("byteOffset",0),
                          strides=(v.get("byteStride",12),4)).astype(float)

    skin["inverseBindMatrices"] = add(binds,"MAT4")
    children = [skin["joints"][names.index("Hips")]]
    nodes.append(dict(name="GalleryRig",children=children))
    meshes = []
    for node in doc["nodes"]:
        if "mesh" not in node:
            continue
        mesh = doc["meshes"][node["mesh"]]
        body = "SOMA-X" in node["name"]
        if kind == "sculpt" and not body:
            tag = doc["materials"][mesh["primitives"][0]["material"]]["name"]
            if "ocular" not in tag and "line" not in tag:
                continue
        for primitive in mesh["primitives"]:
            attrs = primitive["attributes"]
            p = vec3(attrs["POSITION"])*node.get("scale",1)+node.get("translation",0)
            pos,w = skinning(p*(1760/HEIGHT[actor]), names, "body" if body else "head", actor)
            joints = np.argsort(-w,axis=1)[:,:4]
            weights = np.take_along_axis(w,joints,axis=1)
            attrs["POSITION"] = add(pos,"VEC3")
            attrs["JOINTS_0"] = add(joints,integer=True)
            attrs["WEIGHTS_0"] = add(weights/weights.sum(1,keepdims=True))
            if kind == "sculpt":
                # Preserve the original projection before GPU deformation.
                attrs["TEXCOORD_1"] = add(p[:,:2],"VEC2")
                z = np.clip(p[:,2]+.5,0,1)*255
                attrs["COLOR_0"] = add(np.column_stack((np.floor(z)/255,z%1,
                        .5+.5*vec3(attrs["NORMAL"])[:,2],np.ones(len(p)))))
        children.append(len(nodes))
        nodes.append(dict(name=node["name"],mesh=len(meshes),skin=0))
        meshes.append(mesh)
    doc.update(nodes=nodes,skins=[skin],meshes=meshes,scenes=[dict(nodes=[52])],scene=0)
    doc["buffers"] = [dict(byteLength=len(buf))]
    meta = json.dumps(doc,separators=(",",":")).encode()
    meta += b" "*(-len(meta)%4)
    header = struct.pack("<4sIIII",b"glTF",2,28+len(buf)+len(meta),len(meta),0x4e4f534a)
    (DIR / f"{actor}_gallery_{kind}.glb").write_bytes(header+meta+struct.pack("<II",len(buf),0x004e4942)+buf)


if __name__ == "__main__":
    for role in ("detective","quer"):
        for part in ("sculpt","locks"):
            bind(role,part)
