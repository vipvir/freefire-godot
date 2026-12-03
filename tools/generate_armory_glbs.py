#!/usr/bin/env python3
"""Generate clean PBR 3D GLB weapon models for Keraniganj Free Fire Armory (oriented +X forward)."""
import json, math, os, struct

OUT_DIR = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets/models/guns")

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
    def add_box(self, x0, x1, y0, y1, z0, z1, tilt_z=0.0):
        cx, cy, cz = 0.5*(x0+x1), 0.5*(y0+y1), 0.5*(z0+z1)
        cs, sn = math.cos(tilt_z), math.sin(tilt_z)
        pts = []
        for x in (x0,x1):
            for y in (y0,y1):
                for z in (z0,z1):
                    rx, ry = cx + (x-cx)*cs - (y-cy)*sn, cy + (x-cx)*sn + (y-cy)*cs
                    pts.append(self.add_v((rx, ry, z)))
        for a,b,c,d in [(0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)]:
            fm = tuple((self.pos[a][k]+self.pos[b][k]+self.pos[c][k]+self.pos[d][k])*0.25 for k in range(3))
            out = _vsub(fm, (cx,cy,cz))
            self.add_tri(pts[a], pts[b], pts[c], out)
            self.add_tri(pts[a], pts[c], pts[d], out)
    def add_cyl_x(self, x0, x1, yc, zc, r, segs=10):
        ring0, ring1 = [], []
        for i in range(segs):
            th = (2.0 * math.pi * i) / segs
            y, z = yc + math.cos(th)*r, zc + math.sin(th)*r
            ring0.append(self.add_v((x0, y, z)))
            ring1.append(self.add_v((x1, y, z)))
        c0 = self.add_v((x0, yc, zc))
        c1 = self.add_v((x1, yc, zc))
        cm = (0.5*(x0+x1), yc, zc)
        for i in range(segs):
            ni = (i + 1) % segs
            self.add_tri(c0, ring0[ni], ring0[i], (-1,0,0))
            self.add_tri(c1, ring1[i], ring1[ni], (1,0,0))
            fm = tuple((self.pos[ring0[i]][k]+self.pos[ring1[i]][k]+self.pos[ring1[ni]][k])*0.333 for k in range(3))
            out = _vsub(fm, cm)
            self.add_tri(ring0[i], ring1[i], ring1[ni], out)
            self.add_tri(ring0[i], ring1[ni], ring0[ni], out)
    def normals(self):
        acc = [[0.0,0.0,0.0] for _ in self.pos]
        for t in range(0, len(self.idx), 3):
            i0,i1,i2 = self.idx[t], self.idx[t+1], self.idx[t+2]
            fn = _vcross(_vsub(self.pos[i1],self.pos[i0]), _vsub(self.pos[i2],self.pos[i0]))
            for ii in (i0,i1,i2):
                acc[ii][0]+=fn[0]; acc[ii][1]+=fn[1]; acc[ii][2]+=fn[2]
        return [_vnorm(tuple(a)) for a in acc]

def write_glb(filename, prims, mats):
    bin_buf = bytearray()
    bvs, accs, prims_json = [], [], []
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
    for pr in prims:
        if not pr.pos: continue
        pb, nb, ib = bytearray(), bytearray(), bytearray()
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
        "asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": [0]}],
        "nodes": [{"name": filename.replace(".glb",""), "mesh": 0}],
        "meshes": [{"name": "WeaponMesh", "primitives": prims_json}],
        "materials": mats, "bufferViews": bvs, "accessors": accs,
        "buffers": [{"byteLength": len(bin_buf)}],
    }
    jb = json.dumps(gltf, separators=(",",":")).encode("utf-8")
    while len(jb) % 4 != 0: jb += b" "
    tot = 12 + 8 + len(jb) + 8 + len(bin_buf)
    out = os.path.join(OUT_DIR, filename)
    with open(out, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, tot))
        f.write(struct.pack("<II", len(jb), 0x4E4F534A)); f.write(jb)
        f.write(struct.pack("<II", len(bin_buf), 0x004E4942)); f.write(bin_buf)
    print(f"Wrote {filename} ({tot} B)")

def mat(name, col, met=0.75, rough=0.35, emit=None):
    m = {"name": name, "pbrMetallicRoughness": {"baseColorFactor": [*col, 1.0], "metallicFactor": met, "roughnessFactor": rough}}
    if emit: m["emissiveFactor"] = list(emit)
    return m

def build_katana():
    p_hilt, p_guard, p_blade, p_edge = Prim(0), Prim(1), Prim(2), Prim(3)
    p_hilt.add_box(-0.24, -0.01, -0.016, 0.016, -0.012, 0.012)
    p_guard.add_cyl_x(-0.01, 0.012, 0.0, 0.0, 0.044, 14)
    # Gently curved 8-segment katana blade + sharp edge spine
    segs = 8
    for i in range(segs):
        t0, t1 = i / segs, (i + 1) / segs
        x0, x1 = 0.012 + t0 * 0.72, 0.012 + t1 * 0.72
        y0, y1 = (t0*t0) * 0.065, (t1*t1) * 0.065
        w0 = 0.016 * (1.0 - t0 * 0.35)
        p_blade.add_box(x0, x1, 0.5*(y0+y1)-0.004, 0.5*(y0+y1)+w0, -0.003, 0.003, tilt_z=(t0+t1)*0.09)
        p_edge.add_box(x0, x1, 0.5*(y0+y1)-w0*0.65, 0.5*(y0+y1)-0.002, -0.0018, 0.0018, tilt_z=(t0+t1)*0.09)
    write_glb("katana.glb", [p_hilt, p_guard, p_blade, p_edge], [
        mat("KatanaHiltMat", (0.10, 0.10, 0.14), 0.15, 0.75),
        mat("KatanaGuardMat", (0.88, 0.70, 0.22), 0.90, 0.25),
        mat("KatanaBladeMat", (0.76, 0.80, 0.86), 0.92, 0.18),
        mat("KatanaEdgeMat", (0.20, 0.88, 1.00), 0.85, 0.15, (0.18, 0.78, 1.00)),
    ])

def build_pistols():
    m_pri = mat("GunPrimaryMat", (0.16, 0.18, 0.22), 0.75, 0.32)
    m_acc = mat("GunAccentMat", (0.85, 0.65, 0.20), 0.82, 0.28)
    m_grp = mat("GunGripMat", (0.07, 0.07, 0.09), 0.1, 0.8)

    # USP Tactical (silenced pistol)
    p0, p1, p2 = Prim(0), Prim(1), Prim(2)
    p2.add_box(-0.04, 0.02, -0.10, 0.01, -0.016, 0.016, tilt_z=0.22)
    p0.add_box(-0.04, 0.16, 0.005, 0.055, -0.017, 0.017)
    p1.add_cyl_x(0.16, 0.30, 0.032, 0.0, 0.016, 10)  # suppressor
    write_glb("pistol_usp.glb", [p0, p1, p2], [m_pri, m_acc, m_grp])

    # G18 Auto Pistol (extended stick mag + vented slide)
    p0, p1, p2 = Prim(0), Prim(1), Prim(2)
    p2.add_box(-0.04, 0.02, -0.15, 0.01, -0.015, 0.015, tilt_z=0.20)  # extended mag
    p0.add_box(-0.04, 0.17, 0.005, 0.054, -0.018, 0.018)
    p1.add_box(0.02, 0.15, 0.048, 0.060, -0.012, 0.012)
    write_glb("pistol_g18.glb", [p0, p1, p2], [m_pri, m_acc, m_grp])

    # M500 Scoped Revolver
    p0, p1, p2 = Prim(0), Prim(1), Prim(2)
    p2.add_box(-0.05, 0.0, -0.10, 0.005, -0.015, 0.015, tilt_z=0.35)
    p1.add_cyl_x(0.01, 0.07, 0.028, 0.0, 0.028, 8)  # revolver drum
    p0.add_box(0.07, 0.24, 0.015, 0.050, -0.012, 0.012)
    p1.add_cyl_x(0.02, 0.14, 0.070, 0.0, 0.015, 10)  # 2x scope
    write_glb("pistol_m500.glb", [p0, p1, p2], [m_pri, m_acc, m_grp])

    # M1873 Cowboy Classic
    p0, p1, p2 = Prim(0), Prim(1), Prim(2)
    p2.add_box(-0.06, -0.005, -0.10, 0.01, -0.014, 0.014, tilt_z=0.42)
    p1.add_cyl_x(0.01, 0.065, 0.025, 0.0, 0.025, 8)
    p0.add_cyl_x(0.065, 0.25, 0.032, 0.0, 0.011, 8)
    write_glb("pistol_revolver.glb", [p0, p1, p2], [m_pri, m_acc, m_grp])

    # Mini UZI
    p0, p1, p2 = Prim(0), Prim(1), Prim(2)
    p2.add_box(-0.01, 0.04, -0.16, 0.01, -0.014, 0.014)  # stick mag
    p0.add_box(-0.07, 0.16, 0.01, 0.075, -0.022, 0.022)
    p1.add_cyl_x(0.16, 0.24, 0.042, 0.0, 0.013, 8)
    p1.add_box(-0.14, -0.07, 0.015, 0.06, -0.012, 0.012)  # stock
    write_glb("pistol_uzi.glb", [p0, p1, p2], [m_pri, m_acc, m_grp])

def build_rifles_and_heavy():
    m_pri = mat("GunPrimaryMat", (0.20, 0.22, 0.26), 0.70, 0.34)
    m_acc = mat("GunAccentMat", (0.86, 0.62, 0.22), 0.80, 0.28)
    m_grp = mat("GunGripMat", (0.07, 0.07, 0.09), 0.10, 0.82)

    # SCAR / M4A1 / XM8 tactical AR
    p0, p1, p2 = Prim(0), Prim(1), Prim(2)
    p2.add_box(-0.24, -0.04, -0.02, 0.055, -0.018, 0.018)  # stock
    p2.add_box(-0.03, 0.01, -0.09, 0.00, -0.014, 0.014, tilt_z=0.22)  # grip
    p1.add_box(0.05, 0.11, -0.12, 0.01, -0.015, 0.015, tilt_z=-0.12)  # mag
    p0.add_box(-0.04, 0.34, 0.0, 0.072, -0.022, 0.022)  # receiver + rail
    p1.add_cyl_x(0.34, 0.48, 0.038, 0.0, 0.012, 8)  # barrel
    p1.add_box(0.02, 0.12, 0.074, 0.115, -0.016, 0.016)  # holo sight
    write_glb("ar_scar.glb", [p0, p1, p2], [m_pri, m_acc, m_grp])

    # Bullpup FAMAS / AN94
    p0, p1, p2 = Prim(0), Prim(1), Prim(2)
    p0.add_box(-0.22, 0.24, -0.01, 0.075, -0.022, 0.022)
    p1.add_box(-0.14, -0.08, -0.12, 0.0, -0.015, 0.015)  # rear bullpup mag
    p2.add_box(0.02, 0.06, -0.09, 0.0, -0.014, 0.014, tilt_z=0.18)
    p1.add_box(-0.04, 0.18, 0.075, 0.115, -0.014, 0.014)  # carry handle
    p1.add_cyl_x(0.24, 0.42, 0.04, 0.0, 0.012, 8)
    write_glb("ar_bullpup.glb", [p0, p1, p2], [m_pri, m_acc, m_grp])

    # SMG MP40 / MP5 / Vector
    p0, p1, p2 = Prim(0), Prim(1), Prim(2)
    p2.add_box(-0.03, 0.01, -0.09, 0.0, -0.014, 0.014, tilt_z=0.22)
    p1.add_box(0.08, 0.12, -0.16, 0.0, -0.014, 0.014)  # vertical stick mag
    p0.add_box(-0.10, 0.24, 0.0, 0.056, -0.019, 0.019)
    p1.add_cyl_x(0.24, 0.36, 0.032, 0.0, 0.011, 8)
    write_glb("smg_mp40.glb", [p0, p1, p2], [m_pri, m_acc, m_grp])

    # SMG P90 / Bizon
    p0, p1, p2 = Prim(0), Prim(1), Prim(2)
    p0.add_box(-0.20, 0.22, -0.03, 0.065, -0.024, 0.024)
    p1.add_box(-0.06, 0.20, 0.066, 0.092, -0.018, 0.018)  # top P90 mag
    p2.add_box(0.01, 0.06, -0.07, 0.0, -0.015, 0.015)
    p1.add_cyl_x(0.22, 0.31, 0.032, 0.0, 0.013, 8)
    write_glb("smg_p90.glb", [p0, p1, p2], [m_pri, m_acc, m_grp])

    # Shotgun SPAS12 / M1014 / MAG7
    p0, p1, p2 = Prim(0), Prim(1), Prim(2)
    p2.add_box(-0.26, -0.04, -0.03, 0.04, -0.018, 0.018, tilt_z=0.06)
    p0.add_box(-0.04, 0.26, 0.0, 0.062, -0.023, 0.023)
    p1.add_cyl_x(0.26, 0.52, 0.044, 0.0, 0.015, 8)  # upper barrel
    p2.add_cyl_x(0.14, 0.44, 0.015, 0.0, 0.016, 8)  # pump grip
    write_glb("shotgun_spas.glb", [p0, p1, p2], [m_pri, m_acc, m_grp])

    # Sniper AWM / M82B / Woodpecker
    p0, p1, p2 = Prim(0), Prim(1), Prim(2)
    p2.add_box(-0.28, -0.05, -0.035, 0.05, -0.020, 0.020)
    p2.add_box(-0.04, 0.0, -0.09, 0.0, -0.014, 0.014, tilt_z=0.2)
    p0.add_box(-0.05, 0.32, -0.01, 0.065, -0.024, 0.024)
    p1.add_cyl_x(0.32, 0.68, 0.04, 0.0, 0.013, 8)  # long sniper barrel
    p1.add_box(0.65, 0.71, 0.022, 0.058, -0.020, 0.020)  # muzzle brake
    p1.add_cyl_x(0.01, 0.26, 0.095, 0.0, 0.022, 12)  # big scope
    write_glb("sniper_awm.glb", [p0, p1, p2], [m_pri, m_acc, m_grp])

    # LMG M249 / M60
    p0, p1, p2 = Prim(0), Prim(1), Prim(2)
    p2.add_box(-0.24, -0.04, -0.025, 0.055, -0.020, 0.020)
    p2.add_box(-0.03, 0.01, -0.09, 0.0, -0.014, 0.014, tilt_z=0.2)
    p1.add_box(0.04, 0.18, -0.11, 0.01, -0.055, 0.055)  # heavy box ammo drum
    p0.add_box(-0.04, 0.38, 0.0, 0.082, -0.028, 0.028)
    p1.add_cyl_x(0.38, 0.56, 0.045, 0.0, 0.016, 10)
    write_glb("lmg_m249.glb", [p0, p1, p2], [m_pri, m_acc, m_grp])

if __name__ == "__main__":
    build_katana()
    build_pistols()
    build_rifles_and_heavy()
