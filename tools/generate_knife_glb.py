#!/usr/bin/env python3
"""Generate clean PBR Tactical Combat Knife GLB (assets/models/guns/knife.glb) oriented along +X."""
import json, math, os, struct

def _vsub(a, b): return (a[0]-b[0], a[1]-b[1], a[2]-b[2])
def _vcross(a, b): return (a[1]*b[2]-a[2]*b[1], a[2]*b[0]-a[0]*b[2], a[0]*b[1]-a[1]*b[0])
def _vdot(a, b): return a[0]*b[0]+a[1]*b[1]+a[2]*b[2]
def _vnorm(a):
    l = math.sqrt(a[0]*a[0]+a[1]*a[1]+a[2]*a[2])
    return (0,1,0) if l < 1e-8 else (a[0]/l, a[1]/l, a[2]/l)

class Prim:
    def __init__(self, mat):
        self.mat = mat; self.pos = []; self.idx = []
    def add_v(self, p):
        i = len(self.pos); self.pos.append(p); return i
    def add_tri(self, i0, i1, i2, out):
        p0,p1,p2 = self.pos[i0], self.pos[i1], self.pos[i2]
        n = _vcross(_vsub(p1,p0), _vsub(p2,p0))
        self.idx.extend((i0,i2,i1) if _vdot(n, out) < 0 else (i0,i1,i2))
    def add_box(self, x0, x1, y0, y1, z0, z1):
        cx, cy, cz = 0.5*(x0+x1), 0.5*(y0+y1), 0.5*(z0+z1)
        v = [self.add_v((x,y,z)) for x in (x0,x1) for y in (y0,y1) for z in (z0,z1)]
        faces = [(0,1,3,2), (4,6,7,5), (0,4,5,1), (2,3,7,6), (0,2,6,4), (1,5,7,3)]
        for a,b,c,d in faces:
            fm = tuple((self.pos[a][k]+self.pos[b][k]+self.pos[c][k]+self.pos[d][k])*0.25 for k in range(3))
            out = _vsub(fm, (cx,cy,cz))
            self.add_tri(v[a], v[b], v[c], out)
            self.add_tri(v[a], v[c], v[d], out)
    def normals(self):
        acc = [[0.0,0.0,0.0] for _ in self.pos]
        for t in range(0, len(self.idx), 3):
            i0,i1,i2 = self.idx[t], self.idx[t+1], self.idx[t+2]
            fn = _vcross(_vsub(self.pos[i1],self.pos[i0]), _vsub(self.pos[i2],self.pos[i0]))
            for ii in (i0,i1,i2):
                acc[ii][0]+=fn[0]; acc[ii][1]+=fn[1]; acc[ii][2]+=fn[2]
        return [_vnorm(tuple(a)) for a in acc]

def main():
    p_grip = Prim(0)
    p_guard = Prim(1)
    p_blade = Prim(2)

    # Rubber tactical handle along -X (-0.14 .. -0.01)
    p_grip.add_box(-0.14, -0.01, -0.018, 0.018, -0.013, 0.013)
    # Crossguard at x = 0.0
    p_guard.add_box(-0.01, 0.01, -0.036, 0.036, -0.016, 0.016)
    # Tapered steel blade (+0.01 .. +0.24)
    p_blade.add_box(0.01, 0.17, -0.016, 0.020, -0.004, 0.004)
    # Sharp blade tip wedge (0.17 .. 0.25)
    c_mid = (0.20, 0.004, 0.0)
    b0 = p_blade.add_v((0.17, -0.016, -0.004))
    b1 = p_blade.add_v((0.17, -0.016,  0.004))
    b2 = p_blade.add_v((0.17,  0.020,  0.004))
    b3 = p_blade.add_v((0.17,  0.020, -0.004))
    tip = p_blade.add_v((0.255, 0.010, 0.0))
    for i0, i1, i2 in [(b0,b1,tip), (b1,b2,tip), (b2,b3,tip), (b3,b0,tip)]:
        fm = tuple((p_blade.pos[i0][k]+p_blade.pos[i1][k]+p_blade.pos[i2][k])/3.0 for k in range(3))
        p_blade.add_tri(i0, i1, i2, _vsub(fm, c_mid))

    mats = [
        {"name": "KnifeGripMat", "pbrMetallicRoughness": {"baseColorFactor": [0.04, 0.04, 0.05, 1.0], "metallicFactor": 0.1, "roughnessFactor": 0.78}},
        {"name": "KnifeGuardMat", "pbrMetallicRoughness": {"baseColorFactor": [0.12, 0.13, 0.15, 1.0], "metallicFactor": 0.75, "roughnessFactor": 0.35}},
        {"name": "KnifeBladeMat", "pbrMetallicRoughness": {"baseColorFactor": [0.68, 0.72, 0.78, 1.0], "metallicFactor": 0.92, "roughnessFactor": 0.20}},
    ]

    bin_buf = bytearray()
    bvs = []; accs = []; prims_json = []
    def add_bv(data, target=None):
        while len(bin_buf) % 4 != 0: bin_buf.append(0)
        off = len(bin_buf); bin_buf.extend(data)
        bv = {"buffer": 0, "byteOffset": off, "byteLength": len(data)}
        if target: bv["target"] = target
        bvs.append(bv); return len(bvs)-1
    def add_acc(bv, ct, cnt, tp, mn=None, mx=None):
        a = {"bufferView": bv, "componentType": ct, "count": cnt, "type": tp}
        if mn is not None: a["min"] = mn; a["max"] = mx
        accs.append(a); return len(accs)-1

    for pr in (p_grip, p_guard, p_blade):
        pb = bytearray(); nb = bytearray(); ib = bytearray()
        mn=[1e9,1e9,1e9]; mx=[-1e9,-1e9,-1e9]
        for p in pr.pos:
            pb.extend(struct.pack("<fff", *p))
            for k in range(3): mn[k]=min(mn[k],p[k]); mx[k]=max(mx[k],p[k])
        for n in pr.normals(): nb.extend(struct.pack("<fff", *n))
        for iv in pr.idx: ib.extend(struct.pack("<I", iv))
        prims_json.append({
            "attributes": {
                "POSITION": add_acc(add_bv(bytes(pb), 34962), 5126, len(pr.pos), "VEC3", mn, mx),
                "NORMAL": add_acc(add_bv(bytes(nb), 34962), 5126, len(pr.pos), "VEC3"),
            },
            "indices": add_acc(add_bv(bytes(ib), 34963), 5125, len(pr.idx), "SCALAR"),
            "material": pr.mat,
        })

    while len(bin_buf) % 4 != 0: bin_buf.append(0)
    gltf = {
        "asset": {"version": "2.0"},
        "scene": 0,
        "scenes": [{"nodes": [0]}],
        "nodes": [{"name": "TacticalKnife", "mesh": 0}],
        "meshes": [{"name": "KnifeMesh", "primitives": prims_json}],
        "materials": mats,
        "bufferViews": bvs,
        "accessors": accs,
        "buffers": [{"byteLength": len(bin_buf)}],
    }
    jb = json.dumps(gltf, separators=(",",":")).encode("utf-8")
    while len(jb) % 4 != 0: jb += b" "
    tot = 12 + 8 + len(jb) + 8 + len(bin_buf)
    out = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets/models/guns/knife.glb")
    with open(out, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, tot))
        f.write(struct.pack("<II", len(jb), 0x4E4F534A)); f.write(jb)
        f.write(struct.pack("<II", len(bin_buf), 0x004E4942)); f.write(bin_buf)
    print("Wrote", out, tot, "bytes")

if __name__ == "__main__":
    main()
