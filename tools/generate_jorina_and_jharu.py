#!/usr/bin/env python3
"""
Generate custom rigged 3D Jorina (Desi Saree Heroine) & Desi Jharu (Broom) .glb models
for FreeFire Godot 4.7 with embedded procedural PNG textures and Mixamo/RPM-compatible bone names.
Pure Python standard library (zero external dependencies).
"""

import json
import math
import os
import struct
import zlib


# ---------------------------------------------------------------------------
# Minimal Pure-Python PNG Encoder (RGBA8)
# ---------------------------------------------------------------------------
def _png_chunk(tag: bytes, data: bytes) -> bytes:
    crc = zlib.crc32(tag + data) & 0xFFFFFFFF
    return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", crc)


def encode_png_rgba(width: int, height: int, pixels: bytearray) -> bytes:
    raw_rows = bytearray()
    stride = width * 4
    for y in range(height):
        raw_rows.append(0)  # filter type 0
        start = y * stride
        raw_rows.extend(pixels[start : start + stride])
    ihdr = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    idat = zlib.compress(bytes(raw_rows), level=6)
    return (
        b"\x89PNG\r\n\x1a\n"
        + _png_chunk(b"IHDR", ihdr)
        + _png_chunk(b"IDAT", idat)
        + _png_chunk(b"IEND", b"")
    )


def _clamp8(v: float) -> int:
    return max(0, min(255, int(round(v))))


def _blend_px(buf: bytearray, w: int, h: int, x: int, y: int, r: int, g: int, b: int, a: float) -> None:
    if x < 0 or x >= w or y < 0 or y >= h or a <= 0.0:
        return
    idx = (y * w + x) * 4
    inv = 1.0 - a
    buf[idx] = _clamp8(buf[idx] * inv + r * a)
    buf[idx + 1] = _clamp8(buf[idx + 1] * inv + g * a)
    buf[idx + 2] = _clamp8(buf[idx + 2] * inv + b * a)
    buf[idx + 3] = 255


# ---------------------------------------------------------------------------
# Procedural Embedded Textures
# ---------------------------------------------------------------------------
def make_face_texture() -> bytes:
    """512x512 stylized Bangladeshi heroine facial UV map (front face centered at u=0.5)."""
    w, h = 512, 512
    # Skin tone warm golden-wheat
    base_r, base_g, base_b = 208, 146, 102
    buf = bytearray(w * h * 4)
    for y in range(h):
        v = y / (h - 1)
        for x in range(w):
            u = x / (w - 1)
            # Subtle vertical warm contour + jawline shadow
            side = abs(u - 0.5) * 2.0
            shade = 1.0 - 0.08 * (side ** 2) - 0.05 * max(0.0, v - 0.65)
            r = base_r * shade
            g = base_g * shade
            b = base_b * shade

            # Rosy blush on cheeks
            for cx in (0.375, 0.625):
                dx = (u - cx) / 0.085
                dy = (v - 0.565) / 0.055
                d2 = dx * dx + dy * dy
                if d2 < 1.0:
                    w_blush = ((1.0 - d2) ** 1.6) * 0.28
                    r = r * (1.0 - w_blush) + 225 * w_blush
                    g = g * (1.0 - w_blush) + 115 * w_blush
                    b = b * (1.0 - w_blush) + 105 * w_blush

            # Subtle nose bridge highlight & tip shadow
            ndx = abs(u - 0.5) / 0.028
            ndy = (v - 0.515) / 0.075
            if ndx < 1.0 and abs(ndy) < 1.0:
                hi = (1.0 - ndx) * (1.0 - abs(ndy)) * 0.14
                r += 24 * hi
                g += 18 * hi
                b += 14 * hi

            idx = (y * w + x) * 4
            buf[idx] = _clamp8(r)
            buf[idx + 1] = _clamp8(g)
            buf[idx + 2] = _clamp8(b)
            buf[idx + 3] = 255

    # Paint expressive eyes, eyebrows, kajal lashes, red bindi, lips
    for y in range(h):
        v = y / (h - 1)
        for x in range(w):
            u = x / (w - 1)

            # Expressive Almond Eyes (left & right around u = 0.415, 0.585, v = 0.445)
            for eye_u, sign in ((0.415, -1.0), (0.585, 1.0)):
                du = (u - eye_u) / 0.050
                # Slight outer upward cat-eye slant (Bangladeshi kajal wing look)
                dv = (v - (0.445 - sign * (u - eye_u) * 0.14)) / 0.028
                eye_r = math.sqrt(du * du + dv * dv)
                if eye_r < 1.15:
                    # Kajal dark eyeliner outline & wing
                    if eye_r >= 0.84 or (dv < -0.35 and eye_r >= 0.72):
                        alpha = max(0.0, min(1.0, (1.15 - eye_r) * 3.5))
                        _blend_px(buf, w, h, x, y, 22, 16, 18, alpha)
                    else:
                        # Sclera off-white
                        _blend_px(buf, w, h, x, y, 246, 242, 238, 1.0)
                        # Dark brown Iris
                        iu = (u - eye_u) / 0.025
                        iv = (v - 0.446) / 0.024
                        ir = math.sqrt(iu * iu + iv * iv)
                        if ir < 1.0:
                            if ir < 0.48:
                                _blend_px(buf, w, h, x, y, 18, 14, 16, 1.0)
                            else:
                                _blend_px(buf, w, h, x, y, 62, 34, 20, 1.0)
                        # Bright eye catchlight highlight
                        hu = (u - (eye_u + 0.008)) / 0.007
                        hv = (v - 0.436) / 0.007
                        if hu * hu + hv * hv < 1.0:
                            _blend_px(buf, w, h, x, y, 255, 255, 255, 0.95)

                # Arched Eyebrow above eye
                bu = (u - eye_u) / 0.060
                if abs(bu) < 1.0:
                    arch_v = 0.388 + 0.014 * (bu * bu) - sign * bu * 0.004
                    bdv = abs(v - arch_v) / (0.0075 * (1.0 - 0.45 * abs(bu)))
                    if bdv < 1.0:
                        _blend_px(buf, w, h, x, y, 24, 18, 20, (1.0 - bdv) * 0.92)

            # Classic Red Bengali Bindi (টিপ) centered between eyebrows
            bx = (u - 0.500) / 0.017
            by = (v - 0.372) / 0.017
            br = math.sqrt(bx * bx + by * by)
            if br < 1.05:
                alpha = max(0.0, min(1.0, (1.05 - br) * 5.0))
                if br < 0.28:
                    _blend_px(buf, w, h, x, y, 245, 205, 72, alpha)  # tiny gold center dot
                else:
                    _blend_px(buf, w, h, x, y, 210, 22, 38, alpha)

            # Graceful Lips (Cupid's bow upper + full lower lip at v ~ 0.642)
            lu = (u - 0.500) / 0.056
            if abs(lu) < 1.0:
                cupid = -0.005 * (1.0 - min(1.0, (abs(lu) * 2.2) ** 2))
                upper_v = 0.630 + 0.008 * (lu * lu) + cupid
                lower_v = 0.654 - 0.012 * (lu * lu)
                top_mid = 0.640 + 0.004 * (lu * lu)
                if upper_v - 0.004 <= v <= lower_v + 0.004:
                    # Smooth edge
                    dist_edge = min(v - (upper_v - 0.004), (lower_v + 0.004) - v, (1.0 - abs(lu)) * 0.03)
                    alpha = max(0.0, min(1.0, dist_edge / 0.005))
                    if abs(v - top_mid) < 0.0025:
                        _blend_px(buf, w, h, x, y, 128, 42, 46, alpha * 0.88)
                    else:
                        _blend_px(buf, w, h, x, y, 188, 66, 72, alpha * 0.90)

    return encode_png_rgba(w, h, buf)


def make_saree_texture() -> bytes:
    """512x512 neutral off-white Jamdani woven diamond texture (tints cleanly with Vault colors!)."""
    w, h = 512, 512
    buf = bytearray(w * h * 4)
    for y in range(h):
        v = y / (h - 1)
        for x in range(w):
            u = x / (w - 1)
            # Subtle silk slub weave
            weave = 0.95 + 0.03 * math.sin(x * 1.4) + 0.02 * math.cos(y * 1.6)
            r = 242 * weave
            g = 236 * weave
            b = 228 * weave

            # Woven Jamdani geometric diamond kalka grid
            gu = (u * 10.0) % 1.0
            gv = (v * 10.0) % 1.0
            d_diamond = abs(gu - 0.5) + abs(gv - 0.5)
            if abs(d_diamond - 0.24) < 0.045 or d_diamond < 0.075:
                # Metallic ivory-gold motif contrast
                r = r * 0.65 + 255 * 0.35
                g = g * 0.65 + 240 * 0.35
                b = b * 0.65 + 195 * 0.35

            # Ornate Temple Border (Paar) band near bottom (v in 0.84..0.97)
            if v > 0.82:
                tu = (u * 24.0) % 1.0
                tv = (v - 0.82) / 0.18
                temple = abs(tu - 0.5) * 1.8
                if tv < 0.14 or tv > 0.88 or (0.20 < tv < 0.78 and temple < (0.82 - tv)):
                    r, g, b = 248, 218, 124

            idx = (y * w + x) * 4
            buf[idx] = _clamp8(r)
            buf[idx + 1] = _clamp8(g)
            buf[idx + 2] = _clamp8(b)
            buf[idx + 3] = 255
    return encode_png_rgba(w, h, buf)


def make_hair_texture() -> bytes:
    """256x256 glossy black hair with subtle strand sheen."""
    w, h = 256, 256
    buf = bytearray(w * h * 4)
    for y in range(h):
        for x in range(w):
            strand = 0.5 + 0.5 * math.sin(x * 0.9 + math.sin(y * 0.06) * 2.5)
            sheen = 12 * strand
            idx = (y * w + x) * 4
            buf[idx] = _clamp8(20 + sheen * 0.9)
            buf[idx + 1] = _clamp8(16 + sheen * 0.8)
            buf[idx + 2] = _clamp8(24 + sheen * 1.1)
            buf[idx + 3] = 255
    return encode_png_rgba(w, h, buf)


def make_straw_texture() -> bytes:
    """256x256 golden phool/shola jharu straw texture."""
    w, h = 256, 256
    buf = bytearray(w * h * 4)
    for y in range(h):
        v = y / (h - 1)
        for x in range(w):
            rib = 0.84 + 0.16 * math.sin(x * 1.35 + v * 2.0)
            fade = 1.0 - 0.18 * v
            idx = (y * w + x) * 4
            buf[idx] = _clamp8(224 * rib * fade)
            buf[idx + 1] = _clamp8(178 * rib * fade)
            buf[idx + 2] = _clamp8(86 * rib * fade)
            buf[idx + 3] = 255
    return encode_png_rgba(w, h, buf)


# ---------------------------------------------------------------------------
# Vector & Mesh Builder Helpers
# ---------------------------------------------------------------------------
def _vsub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def _vcross(a, b):
    return (
        a[1] * b[2] - a[2] * b[1],
        a[2] * b[0] - a[0] * b[2],
        a[0] * b[1] - a[1] * b[0],
    )


def _vdot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def _vnorm(a):
    l = math.sqrt(a[0] * a[0] + a[1] * a[1] + a[2] * a[2])
    if l < 1e-8:
        return (0.0, 1.0, 0.0)
    return (a[0] / l, a[1] / l, a[2] / l)


class PrimitiveData:
    def __init__(self, material_idx: int, skinned: bool = True):
        self.material_idx = material_idx
        self.skinned = skinned
        self.positions = []
        self.uvs = []
        self.joints = []
        self.weights = []
        self.indices = []

    def add_vertex(self, pos, uv=(0.5, 0.5), j=(0, 0, 0, 0), w=(1.0, 0.0, 0.0, 0.0)) -> int:
        idx = len(self.positions)
        self.positions.append(pos)
        self.uvs.append(uv)
        # Normalize weights safely
        sw = w[0] + w[1] + w[2] + w[3]
        if sw < 1e-6:
            w = (1.0, 0.0, 0.0, 0.0)
        else:
            w = (w[0] / sw, w[1] / sw, w[2] / sw, w[3] / sw)
        self.joints.append(j)
        self.weights.append(w)
        return idx

    def add_tri(self, i0: int, i1: int, i2: int, expected_outward=None) -> None:
        p0, p1, p2 = self.positions[i0], self.positions[i1], self.positions[i2]
        n = _vcross(_vsub(p1, p0), _vsub(p2, p0))
        if expected_outward is not None and _vdot(n, expected_outward) < 0.0:
            self.indices.extend((i0, i2, i1))
        else:
            self.indices.extend((i0, i1, i2))

    def compute_smooth_normals(self):
        acc = [[0.0, 0.0, 0.0] for _ in self.positions]
        # Accumulate weighted face normals
        for t in range(0, len(self.indices), 3):
            i0, i1, i2 = self.indices[t], self.indices[t + 1], self.indices[t + 2]
            p0, p1, p2 = self.positions[i0], self.positions[i1], self.positions[i2]
            fn = _vcross(_vsub(p1, p0), _vsub(p2, p0))
            for ii in (i0, i1, i2):
                acc[ii][0] += fn[0]
                acc[ii][1] += fn[1]
                acc[ii][2] += fn[2]
        # Weld normals across duplicate seam positions (UV seam vertices)
        buckets = {}
        for idx, p in enumerate(self.positions):
            key = (round(p[0], 4), round(p[1], 4), round(p[2], 4))
            buckets.setdefault(key, []).append(idx)
        for idxs in buckets.values():
            if len(idxs) > 1:
                sx = sum(acc[i][0] for i in idxs)
                sy = sum(acc[i][1] for i in idxs)
                sz = sum(acc[i][2] for i in idxs)
                for i in idxs:
                    acc[i] = [sx, sy, sz]
        return [_vnorm((n[0], n[1], n[2])) for n in acc]


def add_loft(
    prim: PrimitiveData,
    rings,
    radial_segs: int = 24,
    cap_start: bool = False,
    cap_end: bool = False,
    pleat_fn=None,
):
    """
    Build a smooth tube/loft across rings.
    Each ring dict has: center=(x,y,z), rx, rz (or custom frame ex, ez), v_uv, joint_fn/weights.
    For horizontal torso/limb lofts, ex=(1,0,0), ez=(0,0,1) default; arm lofts pass custom frame!
    """
    ring_verts = []
    for r_i, ring in enumerate(rings):
        cx, cy, cz = ring["c"]
        rx = ring["rx"]
        rz = ring["rz"]
        ex = ring.get("ex", (1.0, 0.0, 0.0))
        ez = ring.get("ez", (0.0, 0.0, 1.0))
        v_uv = ring.get("v", r_i / max(1, len(rings) - 1))
        row = []
        for s in range(radial_segs + 1):
            frac = s / radial_segs
            ang = frac * math.tau
            ca = math.cos(ang)
            sa = math.sin(ang)
            scale_mod = 1.0
            if pleat_fn is not None:
                scale_mod += pleat_fn(ang, r_i, len(rings))
            px = cx + ex[0] * (ca * rx * scale_mod) + ez[0] * (sa * rz * scale_mod)
            py = cy + ex[1] * (ca * rx * scale_mod) + ez[1] * (sa * rz * scale_mod)
            pz = cz + ex[2] * (ca * rx * scale_mod) + ez[2] * (sa * rz * scale_mod)
            j, w = ring["skin"](ang, (px, py, pz)) if "skin" in ring else (ring["j"], ring["w"])
            u_uv = ring.get("u_fn", lambda a, f: f)(ang, frac)
            row.append(prim.add_vertex((px, py, pz), (u_uv, v_uv), j, w))
        ring_verts.append((ring, row))

    for r_i in range(len(ring_verts) - 1):
        r0, row0 = ring_verts[r_i]
        r1, row1 = ring_verts[r_i + 1]
        c_mid = (
            0.5 * (r0["c"][0] + r1["c"][0]),
            0.5 * (r0["c"][1] + r1["c"][1]),
            0.5 * (r0["c"][2] + r1["c"][2]),
        )
        for s in range(radial_segs):
            v00, v01 = row0[s], row0[s + 1]
            v10, v11 = row1[s], row1[s + 1]
            p_mid = (
                0.25 * (prim.positions[v00][0] + prim.positions[v01][0] + prim.positions[v10][0] + prim.positions[v11][0]),
                0.25 * (prim.positions[v00][1] + prim.positions[v01][1] + prim.positions[v10][1] + prim.positions[v11][1]),
                0.25 * (prim.positions[v00][2] + prim.positions[v01][2] + prim.positions[v10][2] + prim.positions[v11][2]),
            )
            out_dir = _vsub(p_mid, c_mid)
            prim.add_tri(v00, v10, v11, out_dir)
            prim.add_tri(v00, v11, v01, out_dir)

    if cap_start:
        r0, row0 = ring_verts[0]
        r1, _ = ring_verts[1]
        out_cap = _vsub(r0["c"], r1["c"])
        j, w = r0["skin"](0.0, r0["c"]) if "skin" in r0 else (r0["j"], r0["w"])
        vc = prim.add_vertex(r0["c"], (0.5, r0.get("v", 0.0)), j, w)
        for s in range(radial_segs):
            prim.add_tri(vc, row0[s + 1], row0[s], out_cap)

    if cap_end:
        rN, rowN = ring_verts[-1]
        rPrev, _ = ring_verts[-2]
        out_cap = _vsub(rN["c"], rPrev["c"])
        j, w = rN["skin"](0.0, rN["c"]) if "skin" in rN else (rN["j"], rN["w"])
        vc = prim.add_vertex(rN["c"], (0.5, rN.get("v", 1.0)), j, w)
        for s in range(radial_segs):
            prim.add_tri(vc, rowN[s], rowN[s + 1], out_cap)


def add_ellipsoid(
    prim: PrimitiveData,
    center,
    radii,
    j,
    w=(1.0, 0.0, 0.0, 0.0),
    segs_u: int = 24,
    segs_v: int = 16,
    uv_rect=(0.0, 0.0, 1.0, 1.0),
):
    cx, cy, cz = center
    rx, ry, rz = radii
    u0, v0, uw, vh = uv_rect
    grid = []
    for iv in range(segs_v + 1):
        phi = (iv / segs_v) * math.pi  # 0 (top +Y) .. pi (bottom -Y)
        sp = math.sin(phi)
        cp = math.cos(phi)
        row = []
        for iu in range(segs_u + 1):
            theta = (iu / segs_u) * math.tau
            x = cx + rx * sp * math.sin(theta)
            y = cy + ry * cp
            z = cz + rz * sp * math.cos(theta)
            uu = u0 + (iu / segs_u) * uw
            vv = v0 + (iv / segs_v) * vh
            row.append(prim.add_vertex((x, y, z), (uu, vv), j, w))
        grid.append(row)

    for iv in range(segs_v):
        for iu in range(segs_u):
            a = grid[iv][iu]
            b = grid[iv + 1][iu]
            c = grid[iv + 1][iu + 1]
            d = grid[iv][iu + 1]
            pa = prim.positions[a]
            out_d = _vsub(pa, center)
            if iv > 0:
                prim.add_tri(a, d, c, out_d)
            if iv < segs_v - 1:
                prim.add_tri(a, c, b, out_d)


def add_torus(prim: PrimitiveData, center, major_r: float, minor_r: float, axis: str, j, w=(1.0, 0.0, 0.0, 0.0), segs_maj=24, segs_min=10):
    """Add crisp ring/bangle/gajra along axis 'x', 'y', or 'z'."""
    cx, cy, cz = center
    grid = []
    for i in range(segs_maj + 1):
        a = (i / segs_maj) * math.tau
        ca, sa = math.cos(a), math.sin(a)
        row = []
        for k in range(segs_min + 1):
            b = (k / segs_min) * math.tau
            cb, sb = math.cos(b), math.sin(b)
            rm = major_r + minor_r * cb
            if axis == "x":
                p = (cx + minor_r * sb, cy + rm * ca, cz + rm * sa)
                rc = (cx, cy + major_r * ca, cz + major_r * sa)
            elif axis == "z":
                p = (cx + rm * ca, cy + rm * sa, cz + minor_r * sb)
                rc = (cx + major_r * ca, cy + major_r * sa, cz)
            else:
                p = (cx + rm * ca, cy + minor_r * sb, cz + rm * sa)
                rc = (cx + major_r * ca, cy, cz + major_r * sa)
            row.append((prim.add_vertex(p, (i / segs_maj, k / segs_min), j, w), rc))
        grid.append(row)

    for i in range(segs_maj):
        for k in range(segs_min):
            v00, rc0 = grid[i][k]
            v10, _ = grid[i + 1][k]
            v11, _ = grid[i + 1][k + 1]
            v01, _ = grid[i][k + 1]
            out_d = _vsub(prim.positions[v00], rc0)
            prim.add_tri(v00, v10, v11, out_d)
            prim.add_tri(v00, v11, v01, out_d)


# ---------------------------------------------------------------------------
# GLB Packager
# ---------------------------------------------------------------------------
def build_glb(nodes, meshes, materials, textures, images, skins=None, root_nodes=None, out_path="out.glb"):
    bin_buf = bytearray()
    buffer_views = []
    accessors = []

    def append_bytes(data: bytes, target=None) -> int:
        while len(bin_buf) % 4 != 0:
            bin_buf.append(0)
        offset = len(bin_buf)
        bin_buf.extend(data)
        bv = {"buffer": 0, "byteOffset": offset, "byteLength": len(data)}
        if target is not None:
            bv["target"] = target
        buffer_views.append(bv)
        return len(buffer_views) - 1

    def add_accessor(bv_idx: int, comp_type: int, count: int, acc_type: str, vmin=None, vmax=None) -> int:
        acc = {
            "bufferView": bv_idx,
            "componentType": comp_type,
            "count": count,
            "type": acc_type,
        }
        if vmin is not None:
            acc["min"] = vmin
        if vmax is not None:
            acc["max"] = vmax
        accessors.append(acc)
        return len(accessors) - 1

    # Embed PNG image buffers first
    gltf_images = []
    for img_bytes in images:
        bv_idx = append_bytes(img_bytes)
        gltf_images.append({"bufferView": bv_idx, "mimeType": "image/png"})

    gltf_meshes = []
    for m in meshes:
        gltf_prims = []
        for prim in m["primitives"]:
            norms = prim.compute_smooth_normals()
            n_v = len(prim.positions)

            pos_bytes = bytearray()
            min_p = [1e9, 1e9, 1e9]
            max_p = [-1e9, -1e9, -1e9]
            for p in prim.positions:
                pos_bytes.extend(struct.pack("<fff", *p))
                for k in range(3):
                    min_p[k] = min(min_p[k], p[k])
                    max_p[k] = max(max_p[k], p[k])
            bv_pos = append_bytes(bytes(pos_bytes), 34962)
            acc_pos = add_accessor(bv_pos, 5126, n_v, "VEC3", min_p, max_p)

            nrm_bytes = bytearray()
            for n in norms:
                nrm_bytes.extend(struct.pack("<fff", *n))
            bv_nrm = append_bytes(bytes(nrm_bytes), 34962)
            acc_nrm = add_accessor(bv_nrm, 5126, n_v, "VEC3")

            uv_bytes = bytearray()
            for uv in prim.uvs:
                uv_bytes.extend(struct.pack("<ff", *uv))
            bv_uv = append_bytes(bytes(uv_bytes), 34962)
            acc_uv = add_accessor(bv_uv, 5126, n_v, "VEC2")

            idx_bytes = bytearray()
            for idx_val in prim.indices:
                idx_bytes.extend(struct.pack("<I", idx_val))
            bv_idx = append_bytes(bytes(idx_bytes), 34963)
            acc_idx = add_accessor(bv_idx, 5125, len(prim.indices), "SCALAR")

            attrs = {
                "POSITION": acc_pos,
                "NORMAL": acc_nrm,
                "TEXCOORD_0": acc_uv,
            }

            if prim.skinned:
                j_bytes = bytearray()
                w_bytes = bytearray()
                for jv, wv in zip(prim.joints, prim.weights):
                    j_bytes.extend(struct.pack("<BBBB", *jv))
                    w_bytes.extend(struct.pack("<ffff", *wv))
                bv_j = append_bytes(bytes(j_bytes), 34962)
                bv_w = append_bytes(bytes(w_bytes), 34962)
                attrs["JOINTS_0"] = add_accessor(bv_j, 5121, n_v, "VEC4")
                attrs["WEIGHTS_0"] = add_accessor(bv_w, 5126, n_v, "VEC4")

            gltf_prims.append(
                {
                    "attributes": attrs,
                    "indices": acc_idx,
                    "material": prim.material_idx,
                }
            )
        gltf_meshes.append({"name": m["name"], "primitives": gltf_prims})

    gltf_skins = []
    if skins:
        for sk in skins:
            ibm_bytes = bytearray()
            for mat in sk["ibm"]:
                ibm_bytes.extend(struct.pack("<16f", *mat))
            bv_ibm = append_bytes(bytes(ibm_bytes))
            acc_ibm = add_accessor(bv_ibm, 5126, len(sk["joints"]), "MAT4")
            gltf_skins.append(
                {
                    "name": sk["name"],
                    "joints": sk["joints"],
                    "inverseBindMatrices": acc_ibm,
                    "skeleton": sk["skeleton"],
                }
            )

    while len(bin_buf) % 4 != 0:
        bin_buf.append(0)

    gltf = {
        "asset": {"version": "2.0", "generator": "FreeFireGodot-DesiBuilder"},
        "scene": 0,
        "scenes": [{"nodes": root_nodes if root_nodes is not None else [0]}],
        "nodes": nodes,
        "meshes": gltf_meshes,
        "materials": materials,
        "textures": textures,
        "samplers": [{"magFilter": 9729, "minFilter": 9987, "wrapS": 10497, "wrapT": 10497}],
        "images": gltf_images,
        "bufferViews": buffer_views,
        "accessors": accessors,
        "buffers": [{"byteLength": len(bin_buf)}],
    }
    if gltf_skins:
        gltf["skins"] = gltf_skins

    json_bytes = json.dumps(gltf, separators=(",", ":")).encode("utf-8")
    while len(json_bytes) % 4 != 0:
        json_bytes += b" "

    total_len = 12 + 8 + len(json_bytes) + 8 + len(bin_buf)
    header = struct.pack("<III", 0x46546C67, 2, total_len)
    c_json = struct.pack("<II", len(json_bytes), 0x4E4F534A) + json_bytes
    c_bin = struct.pack("<II", len(bin_buf), 0x004E4942) + bytes(bin_buf)

    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    with open(out_path, "wb") as f:
        f.write(header)
        f.write(c_json)
        f.write(c_bin)
    print(f"Wrote {out_path} ({total_len} bytes)")


# ---------------------------------------------------------------------------
# Build Jorina (Desi Saree Heroine) -> jorina.glb
# ---------------------------------------------------------------------------
def build_jorina(out_path: str) -> None:
    # 1. Define exact rest-pose humanoid skeleton (Mixamo/RPM standard names)
    joint_defs = [
        # (name, parent_name_or_None, world_pos)
        ("Hips", None, (0.0, 0.94, 0.0)),
        ("Spine", "Hips", (0.0, 1.04, 0.0)),
        ("Spine1", "Spine", (0.0, 1.18, 0.0)),
        ("Spine2", "Spine1", (0.0, 1.32, 0.0)),
        ("Neck", "Spine2", (0.0, 1.43, 0.0)),
        ("Head", "Neck", (0.0, 1.50, 0.005)),
        ("HeadTop_End", "Head", (0.0, 1.69, 0.005)),
        ("LeftShoulder", "Spine2", (0.055, 1.375, 0.0)),
        ("LeftArm", "LeftShoulder", (0.155, 1.375, 0.0)),
        ("LeftForeArm", "LeftArm", (0.395, 1.375, 0.0)),
        ("LeftHand", "LeftForeArm", (0.615, 1.375, 0.0)),
        ("LeftHandMiddle3", "LeftHand", (0.725, 1.375, 0.0)),
        ("RightShoulder", "Spine2", (-0.055, 1.375, 0.0)),
        ("RightArm", "RightShoulder", (-0.155, 1.375, 0.0)),
        ("RightForeArm", "RightArm", (-0.395, 1.375, 0.0)),
        ("RightHand", "RightForeArm", (-0.615, 1.375, 0.0)),
        ("RightHandMiddle3", "RightHand", (-0.725, 1.375, 0.0)),
        ("LeftUpLeg", "Hips", (0.088, 0.89, 0.0)),
        ("LeftLeg", "LeftUpLeg", (0.088, 0.48, 0.0)),
        ("LeftFoot", "LeftLeg", (0.088, 0.068, 0.0)),
        ("LeftToeBase", "LeftFoot", (0.088, 0.018, 0.115)),
        ("RightUpLeg", "Hips", (-0.088, 0.89, 0.0)),
        ("RightLeg", "RightUpLeg", (-0.088, 0.48, 0.0)),
        ("RightFoot", "RightLeg", (-0.088, 0.068, 0.0)),
        ("RightToeBase", "RightFoot", (-0.088, 0.018, 0.115)),
    ]

    j_idx = {name: i for i, (name, _, _) in enumerate(joint_defs)}
    world_pos = {name: pos for (name, _, pos) in joint_defs}

    # Nodes 0..N-1 = joints, node N = SkeletonRoot, node N+1 = JorinaMesh
    children_map = {i: [] for i in range(len(joint_defs))}
    for i, (_, parent, _) in enumerate(joint_defs):
        if parent is not None:
            children_map[j_idx[parent]].append(i)

    nodes = []
    ibms = []
    for i, (name, parent, pos) in enumerate(joint_defs):
        p_pos = world_pos[parent] if parent else (0.0, 0.0, 0.0)
        rel = [pos[0] - p_pos[0], pos[1] - p_pos[1], pos[2] - p_pos[2]]
        node = {"name": name, "translation": rel}
        if children_map[i]:
            node["children"] = children_map[i]
        nodes.append(node)
        # Pure translation inverse bind matrix (column-major)
        ibms.append([1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, -pos[0], -pos[1], -pos[2], 1.0])

    # Materials & Embedded PNGs
    # 0: FaceMat (face_tex), 1: SkinMat, 2: SareeBodyMat (saree_tex), 3: GoldTrimMat,
    # 4: BlouseMat (saree_tex), 5: HairMat (hair_tex), 6: BangleMat, 7: GajraWhiteMat, 8: SandalMat
    images = [make_face_texture(), make_saree_texture(), make_hair_texture()]
    textures = [
        {"sampler": 0, "source": 0},  # 0: face
        {"sampler": 0, "source": 1},  # 1: saree
        {"sampler": 0, "source": 2},  # 2: hair
    ]
    materials = [
        {
            "name": "JorinaFaceMat",
            "pbrMetallicRoughness": {
                "baseColorTexture": {"index": 0},
                "baseColorFactor": [1.0, 1.0, 1.0, 1.0],
                "metallicFactor": 0.0,
                "roughnessFactor": 0.62,
            },
        },
        {
            "name": "JorinaSkinMat",
            "pbrMetallicRoughness": {
                "baseColorFactor": [0.816, 0.573, 0.400, 1.0],
                "metallicFactor": 0.0,
                "roughnessFactor": 0.65,
            },
        },
        {
            "name": "SareeBodyMat",
            "doubleSided": True,
            "pbrMetallicRoughness": {
                "baseColorTexture": {"index": 1},
                "baseColorFactor": [0.84, 0.14, 0.28, 1.0],  # Vault Crimson default
                "metallicFactor": 0.05,
                "roughnessFactor": 0.56,
            },
        },
        {
            "name": "SareeGoldTrimMat",
            "doubleSided": True,
            "pbrMetallicRoughness": {
                "baseColorFactor": [0.95, 0.78, 0.22, 1.0],
                "metallicFactor": 0.68,
                "roughnessFactor": 0.26,
            },
        },
        {
            "name": "BlouseMat",
            "pbrMetallicRoughness": {
                "baseColorTexture": {"index": 1},
                "baseColorFactor": [0.76, 0.11, 0.24, 1.0],
                "metallicFactor": 0.05,
                "roughnessFactor": 0.58,
            },
        },
        {
            "name": "HairMat",
            "pbrMetallicRoughness": {
                "baseColorTexture": {"index": 2},
                "baseColorFactor": [1.0, 1.0, 1.0, 1.0],
                "metallicFactor": 0.08,
                "roughnessFactor": 0.42,
            },
        },
        {
            "name": "BangleMat",
            "pbrMetallicRoughness": {
                "baseColorFactor": [0.88, 0.10, 0.22, 1.0],
                "metallicFactor": 0.35,
                "roughnessFactor": 0.22,
            },
        },
        {
            "name": "GajraMat",
            "pbrMetallicRoughness": {
                "baseColorFactor": [0.98, 0.96, 0.90, 1.0],
                "metallicFactor": 0.0,
                "roughnessFactor": 0.55,
            },
        },
        {
            "name": "SandalMat",
            "pbrMetallicRoughness": {
                "baseColorFactor": [0.36, 0.12, 0.10, 1.0],
                "metallicFactor": 0.10,
                "roughnessFactor": 0.48,
            },
        },
    ]

    prims = [PrimitiveData(i, True) for i in range(len(materials))]
    p_face, p_skin, p_saree, p_gold, p_blouse, p_hair, p_bangle, p_gajra, p_sandal = prims

    HIPS, SP, SP1, SP2, NECK, HEAD = (
        j_idx["Hips"],
        j_idx["Spine"],
        j_idx["Spine1"],
        j_idx["Spine2"],
        j_idx["Neck"],
        j_idx["Head"],
    )
    L_SH, L_ARM, L_FORE, L_HAND = j_idx["LeftShoulder"], j_idx["LeftArm"], j_idx["LeftForeArm"], j_idx["LeftHand"]
    R_SH, R_ARM, R_FORE, R_HAND = j_idx["RightShoulder"], j_idx["RightArm"], j_idx["RightForeArm"], j_idx["RightHand"]
    L_TH, L_LG, L_FT = j_idx["LeftUpLeg"], j_idx["LeftLeg"], j_idx["LeftFoot"]
    R_TH, R_LG, R_FT = j_idx["RightUpLeg"], j_idx["RightLeg"], j_idx["RightFoot"]

    # ------------------------------------------------------------------
    # 1. Head (Face UV mapped cleanly onto frontal +Z surface)
    # ------------------------------------------------------------------
    head_u_seg, head_v_seg = 32, 24
    head_grid = []
    hx, hy, hz = 0.0, 1.585, 0.012
    for iv in range(head_v_seg + 1):
        phi = (iv / head_v_seg) * math.pi  # 0 top .. pi chin
        cp, sp = math.cos(phi), math.sin(phi)
        # Taper jawline softly at lower face
        taper = 1.0 if cp >= 0.0 else (1.0 - 0.28 * ((-cp) ** 1.3))
        row = []
        for iu in range(head_u_seg + 1):
            theta = (iu / head_u_seg) * math.tau  # 0 is +X, pi/2 is +Z (face front!)
            ca, sa = math.cos(theta), math.sin(theta)
            rx = 0.084 * taper
            ry = 0.106
            rz = 0.095 * taper
            px = hx + rx * sp * ca
            py = hy + ry * cp
            pz = hz + rz * sp * sa
            # Subtle sculpted nose ridge on front face (+Z)
            if sa > 0.72 and -0.35 < cp < 0.15:
                nose_u = max(0.0, 1.0 - abs(ca) / 0.22)
                nose_v = max(0.0, 1.0 - abs(cp + 0.14) / 0.22)
                pz += 0.016 * nose_u * nose_v
            # Back of head clamp so facial features only appear on front hemisphere
            if sa >= 0.0:
                u_face = 0.5 + 0.42 * (-ca * sp)
            else:
                u_face = 0.08 if ca > 0.0 else 0.92
            v_face = 0.12 + 0.76 * (iv / head_v_seg)
            row.append(p_face.add_vertex((px, py, pz), (u_face, v_face), (HEAD, NECK, 0, 0), (0.96, 0.04, 0, 0)))
        head_grid.append(row)
    for iv in range(head_v_seg):
        for iu in range(head_u_seg):
            a = head_grid[iv][iu]
            b = head_grid[iv + 1][iu]
            c = head_grid[iv + 1][iu + 1]
            d = head_grid[iv][iu + 1]
            out_d = _vsub(p_face.positions[a], (hx, hy, hz))
            if iv > 0:
                p_face.add_tri(a, d, c, out_d)
            if iv < head_v_seg - 1:
                p_face.add_tri(a, c, b, out_d)

    # ------------------------------------------------------------------
    # 2. Hair Cap, Soft Framing Waves, Bengali Khopa Bun & Gajra Flowers
    # ------------------------------------------------------------------
    # Scalp cap + back coverage (open around face front +Z)
    cap_rows = 16
    cap_cols = 28
    cap_grid = []
    for iv in range(cap_rows + 1):
        phi = (iv / cap_rows) * 0.72 * math.pi  # covers down to nape of neck at back
        cp, sp = math.cos(phi), math.sin(phi)
        row = []
        for iu in range(cap_cols + 1):
            theta = (iu / cap_cols) * math.tau
            ca, sa = math.cos(theta), math.sin(theta)
            # Push hairline higher on forehead (+Z) while hugging temples and covering back (-Z)
            hair_offset = 0.008
            if sa > 0.18 and phi > 0.26 * math.pi:
                # Open face window cleanly above bindi & eyebrows
                phi_mod = 0.26 * math.pi - 0.04 * math.sin(abs(ca) * math.pi)
                cp_m, sp_m = math.cos(phi_mod), math.sin(phi_mod)
            else:
                cp_m, sp_m = cp, sp
            # Subtle center-part dip at crown
            part_dip = -0.004 * max(0.0, 1.0 - abs(ca) * 7.0) * max(0.0, 1.0 - phi * 1.4)
            px = hx + (0.092 + hair_offset) * sp_m * ca
            py = hy + (0.114 + hair_offset + part_dip) * cp_m
            pz = hz - 0.005 + (0.102 + hair_offset) * sp_m * sa
            row.append(p_hair.add_vertex((px, py, pz), (iu / cap_cols, iv / cap_rows), (HEAD, 0, 0, 0), (1, 0, 0, 0)))
        cap_grid.append(row)
    for iv in range(cap_rows):
        for iu in range(cap_cols):
            a, b = cap_grid[iv][iu], cap_grid[iv + 1][iu]
            c, d = cap_grid[iv + 1][iu + 1], cap_grid[iv][iu + 1]
            out_d = _vsub(p_hair.positions[a], (hx, hy, hz - 0.01))
            if iv > 0:
                p_hair.add_tri(a, d, c, out_d)
            p_hair.add_tri(a, c, b, out_d)

    # Bengali Khopa (Lush Back Hair Bun) + Gajra Flower Garland + Gold Hair Pin
    bun_c = (0.0, 1.545, -0.108)
    add_ellipsoid(p_hair, bun_c, (0.068, 0.058, 0.058), (HEAD, 0, 0, 0), segs_u=22, segs_v=14)
    # Beaded white jasmine Gajra garland around the Khopa!
    for f_i in range(14):
        ang = (f_i / 14.0) * math.tau
        fx = bun_c[0] + 0.062 * math.cos(ang)
        fy = bun_c[1] + 0.056 * math.sin(ang)
        fz = bun_c[2] + 0.018
        add_ellipsoid(p_gajra, (fx, fy, fz), (0.014, 0.014, 0.013), (HEAD, 0, 0, 0), segs_u=10, segs_v=8)
    # Gold Jhumka Earrings on left & right ears
    for side in (-1.0, 1.0):
        add_torus(p_gold, (side * 0.088, 1.560, 0.004), 0.010, 0.003, "z", (HEAD, 0, 0, 0), segs_maj=14, segs_min=8)
        add_ellipsoid(p_gold, (side * 0.090, 1.538, 0.004), (0.011, 0.014, 0.011), (HEAD, 0, 0, 0), segs_u=12, segs_v=10)

    # ------------------------------------------------------------------
    # 3. Neck, Torso Midriff Skin & Saree Blouse
    # ------------------------------------------------------------------
    neck_rings = [
        {"c": (0.0, 1.495, 0.004), "rx": 0.044, "rz": 0.045, "j": (HEAD, NECK, 0, 0), "w": (0.55, 0.45, 0, 0)},
        {"c": (0.0, 1.445, 0.000), "rx": 0.046, "rz": 0.047, "j": (NECK, SP2, 0, 0), "w": (0.75, 0.25, 0, 0)},
        {"c": (0.0, 1.385, -0.002), "rx": 0.108, "rz": 0.078, "j": (SP2, NECK, 0, 0), "w": (0.85, 0.15, 0, 0)},
        {"c": (0.0, 1.335, 0.000), "rx": 0.132, "rz": 0.088, "j": (SP2, SP1, 0, 0), "w": (0.85, 0.15, 0, 0)},
    ]
    add_loft(p_skin, neck_rings, radial_segs=24)

    # Bare graceful midriff waist (y = 0.985 .. 1.115) connecting blouse hem to saree waist
    midriff_rings = [
        {"c": (0.0, 1.115, 0.002), "rx": 0.114, "rz": 0.084, "j": (SP1, SP, 0, 0), "w": (0.65, 0.35, 0, 0)},
        {"c": (0.0, 1.050, 0.002), "rx": 0.104, "rz": 0.078, "j": (SP, HIPS, 0, 0), "w": (0.75, 0.25, 0, 0)},
        {"c": (0.0, 0.980, 0.002), "rx": 0.114, "rz": 0.086, "j": (HIPS, SP, 0, 0), "w": (0.75, 0.25, 0, 0)},
    ]
    add_loft(p_skin, midriff_rings, radial_segs=24)

    # Fitted Saree Blouse (y = 1.105 .. 1.388) + gold hem trim ring
    blouse_rings = [
        {"c": (0.0, 1.105, 0.003), "rx": 0.118, "rz": 0.089, "v": 0.1, "j": (SP1, SP, 0, 0), "w": (0.70, 0.30, 0, 0)},
        {"c": (0.0, 1.185, 0.008), "rx": 0.132, "rz": 0.098, "v": 0.4, "j": (SP1, SP2, 0, 0), "w": (0.60, 0.40, 0, 0)},
        {"c": (0.0, 1.265, 0.016), "rx": 0.146, "rz": 0.110, "v": 0.7, "j": (SP2, SP1, 0, 0), "w": (0.75, 0.25, 0, 0)},
        {"c": (0.0, 1.355, 0.004), "rx": 0.140, "rz": 0.094, "v": 0.9, "j": (SP2, NECK, 0, 0), "w": (0.90, 0.10, 0, 0)},
        {"c": (0.0, 1.385, 0.000), "rx": 0.084, "rz": 0.068, "v": 1.0, "j": (SP2, NECK, 0, 0), "w": (0.80, 0.20, 0, 0)},
    ]
    add_loft(p_blouse, blouse_rings, radial_segs=28)
    # Blouse bottom golden zari trim band
    add_loft(
        p_gold,
        [
            {"c": (0.0, 1.102, 0.003), "rx": 0.120, "rz": 0.091, "j": (SP1, SP, 0, 0), "w": (0.70, 0.30, 0, 0)},
            {"c": (0.0, 1.118, 0.003), "rx": 0.121, "rz": 0.092, "j": (SP1, SP, 0, 0), "w": (0.70, 0.30, 0, 0)},
        ],
        radial_segs=28,
    )

    # ------------------------------------------------------------------
    # 4. Sculpted Arms, Cap Sleeves, Reshmi Churi Bangles & Hands
    # ------------------------------------------------------------------
    for side in (-1.0, 1.0):
        sh_b = L_SH if side > 0 else R_SH
        arm_b = L_ARM if side > 0 else R_ARM
        fore_b = L_FORE if side > 0 else R_FORE
        hand_b = L_HAND if side > 0 else R_HAND
        # Arm axis frame: arm runs along ex_dir=(side,0,0); cross section in (y, z)!
        ex_a = (0.0, 1.0, 0.0)
        ez_a = (0.0, 0.0, 1.0)

        # Short Saree Blouse Cap Sleeve (|x| = 0.12 .. 0.255)
        sleeve_rings = [
            {"c": (side * 0.120, 1.372, 0.0), "rx": 0.062, "rz": 0.062, "ex": ex_a, "ez": ez_a, "j": (sh_b, SP2, 0, 0), "w": (0.65, 0.35, 0, 0)},
            {"c": (side * 0.185, 1.375, 0.0), "rx": 0.056, "rz": 0.056, "ex": ex_a, "ez": ez_a, "j": (arm_b, sh_b, 0, 0), "w": (0.85, 0.15, 0, 0)},
            {"c": (side * 0.255, 1.375, 0.0), "rx": 0.050, "rz": 0.050, "ex": ex_a, "ez": ez_a, "j": (arm_b, 0, 0, 0), "w": (1, 0, 0, 0)},
        ]
        add_loft(p_blouse, sleeve_rings, radial_segs=20)
        # Gold sleeve cuff trim
        add_torus(p_gold, (side * 0.254, 1.375, 0.0), 0.050, 0.005, "x", (arm_b, 0, 0, 0), segs_maj=20, segs_min=8)

        # Bare Arm -> Elbow -> Wrist -> Hand/Fingers (|x| = 0.23 .. 0.725)
        arm_rings = [
            {"c": (side * 0.230, 1.375, 0.0), "rx": 0.044, "rz": 0.044, "ex": ex_a, "ez": ez_a, "j": (arm_b, 0, 0, 0), "w": (1, 0, 0, 0)},
            {"c": (side * 0.340, 1.375, 0.0), "rx": 0.040, "rz": 0.040, "ex": ex_a, "ez": ez_a, "j": (arm_b, fore_b, 0, 0), "w": (0.85, 0.15, 0, 0)},
            {"c": (side * 0.395, 1.375, 0.0), "rx": 0.036, "rz": 0.036, "ex": ex_a, "ez": ez_a, "j": (arm_b, fore_b, 0, 0), "w": (0.50, 0.50, 0, 0)},
            {"c": (side * 0.480, 1.375, 0.0), "rx": 0.034, "rz": 0.034, "ex": ex_a, "ez": ez_a, "j": (fore_b, 0, 0, 0), "w": (1, 0, 0, 0)},
            {"c": (side * 0.595, 1.375, 0.0), "rx": 0.026, "rz": 0.029, "ex": ex_a, "ez": ez_a, "j": (fore_b, hand_b, 0, 0), "w": (0.65, 0.35, 0, 0)},
            {"c": (side * 0.635, 1.375, 0.002), "rx": 0.021, "rz": 0.034, "ex": ex_a, "ez": ez_a, "j": (hand_b, fore_b, 0, 0), "w": (0.85, 0.15, 0, 0)},
            {"c": (side * 0.680, 1.374, 0.004), "rx": 0.017, "rz": 0.036, "ex": ex_a, "ez": ez_a, "j": (hand_b, 0, 0, 0), "w": (1, 0, 0, 0)},
            {"c": (side * 0.728, 1.372, 0.004), "rx": 0.010, "rz": 0.026, "ex": ex_a, "ez": ez_a, "j": (hand_b, 0, 0, 0), "w": (1, 0, 0, 0)},
        ]
        add_loft(p_skin, arm_rings, radial_segs=18, cap_end=True)
        # Thumb protrusion on +Z palm front
        add_ellipsoid(p_skin, (side * 0.648, 1.384, 0.036), (0.026, 0.011, 0.011), (hand_b, 0, 0, 0), segs_u=10, segs_v=8)

        # Stacks of Red & Gold Reshmi Churi Bangles at wrist!
        for b_i, bx in enumerate((0.556, 0.568, 0.580, 0.592)):
            target_p = p_gold if (b_i % 2 == 0) else p_bangle
            add_torus(target_p, (side * bx, 1.375, 0.0), 0.032, 0.0045, "x", (fore_b, 0, 0, 0), segs_maj=18, segs_min=8)

    # ------------------------------------------------------------------
    # 5. Draped Saree Lower Skirt (with Sculpted Kuchi Pleats & Gold Paar)
    # ------------------------------------------------------------------
    def skirt_skin(ang, pos):
        px, py, _ = pos
        # Blend hips cleanly down into left/right thigh & shin
        # cos(ang) > 0 is +X (Left); cos(ang) < 0 is -X (Right)
        lr = 0.5 + 0.5 * math.cos(ang)  # 1 = left, 0 = right
        lr = max(0.0, min(1.0, (lr - 0.5) * 1.4 + 0.5))
        if py > 0.86:
            t = (py - 0.86) / 0.14
            return (HIPS, L_TH, R_TH, SP), (t, (1.0 - t) * lr, (1.0 - t) * (1.0 - lr), 0.0)
        elif py > 0.48:
            t_knee = (0.86 - py) / 0.38
            return (L_TH, L_LG, R_TH, R_LG), (
                lr * (1.0 - 0.35 * t_knee),
                lr * 0.35 * t_knee,
                (1.0 - lr) * (1.0 - 0.35 * t_knee),
                (1.0 - lr) * 0.35 * t_knee,
            )
        else:
            t_low = (0.48 - py) / 0.40
            return (L_LG, L_TH, R_LG, R_TH), (
                lr * (0.45 + 0.55 * t_low),
                lr * (0.55 - 0.55 * t_low),
                (1.0 - lr) * (0.45 + 0.55 * t_low),
                (1.0 - lr) * (0.55 - 0.55 * t_low),
            )

    def kuchi_pleats(ang, r_i, n_rings):
        # Front pleats centered around +Z (ang = pi/2)
        front_dist = abs(math.atan2(math.sin(ang - math.pi * 0.5), math.cos(ang - math.pi * 0.5)))
        if front_dist < 0.52:
            env = math.cos(front_dist / 0.52 * math.pi * 0.5)
            return 0.085 * env * math.sin((ang - math.pi * 0.5) * 18.0)
        return 0.0

    skirt_profile = [
        (0.995, 0.118, 0.092, 0.02),
        (0.935, 0.145, 0.112, 0.12),
        (0.840, 0.168, 0.128, 0.24),
        (0.700, 0.162, 0.124, 0.40),
        (0.520, 0.152, 0.116, 0.58),
        (0.320, 0.154, 0.120, 0.76),
        (0.150, 0.162, 0.126, 0.90),
        (0.088, 0.168, 0.132, 0.98),
    ]
    skirt_rings = [
        {
            "c": (0.0, y, 0.002),
            "rx": rx,
            "rz": rz,
            "v": v_uv,
            "skin": skirt_skin,
            "u_fn": lambda a, f: f * 2.0,
        }
        for (y, rx, rz, v_uv) in skirt_profile
    ]
    add_loft(p_saree, skirt_rings, radial_segs=38, pleat_fn=kuchi_pleats)

    # Golden Waistband & Bottom Saree Gold Paar (Zari Border)
    add_loft(
        p_gold,
        [
            {"c": (0.0, 0.996, 0.002), "rx": 0.120, "rz": 0.094, "skin": skirt_skin},
            {"c": (0.0, 0.972, 0.002), "rx": 0.128, "rz": 0.100, "skin": skirt_skin},
        ],
        radial_segs=36,
    )
    add_loft(
        p_gold,
        [
            {"c": (0.0, 0.145, 0.002), "rx": 0.165, "rz": 0.128, "skin": skirt_skin},
            {"c": (0.0, 0.084, 0.002), "rx": 0.171, "rz": 0.134, "skin": skirt_skin},
        ],
        radial_segs=38,
        pleat_fn=kuchi_pleats,
    )

    # ------------------------------------------------------------------
    # 6. Draped Saree Aanchal / Pallu Sash (Right Hip -> Chest -> Left Shoulder -> Back)
    # ------------------------------------------------------------------
    # Parametric spine curve for the draped pallu ribbon
    pallu_pts = [
        # (center_pos, width_tangent, thickness_normal, joint_tuple, weight_tuple)
        ((-0.115, 0.985, 0.088), (0.085, -0.055, 0.022), (0.0, 0.0, 0.010), (HIPS, SP, 0, 0), (0.7, 0.3, 0, 0)),
        ((-0.050, 1.075, 0.094), (0.100, -0.065, 0.018), (0.0, 0.0, 0.010), (SP, SP1, 0, 0), (0.7, 0.3, 0, 0)),
        ((0.025, 1.185, 0.104), (0.105, -0.060, 0.000), (0.0, 0.01, 0.012), (SP1, SP2, 0, 0), (0.6, 0.4, 0, 0)),
        ((0.085, 1.295, 0.116), (0.095, -0.045, -0.015), (0.0, 0.02, 0.012), (SP2, L_SH, 0, 0), (0.7, 0.3, 0, 0)),
        ((0.125, 1.385, 0.088), (0.078, -0.015, -0.038), (0.0, 0.022, 0.008), (L_SH, SP2, 0, 0), (0.6, 0.4, 0, 0)),
        ((0.132, 1.442, 0.012), (0.072, 0.000, -0.010), (0.0, 0.018, 0.000), (L_SH, SP2, 0, 0), (0.65, 0.35, 0, 0)),
        ((0.125, 1.385, -0.076), (0.076, 0.010, 0.032), (0.0, 0.012, -0.012), (L_SH, SP2, 0, 0), (0.5, 0.5, 0, 0)),
        ((0.118, 1.235, -0.104), (0.095, 0.008, 0.010), (0.0, 0.0, -0.012), (SP2, SP1, 0, 0), (0.7, 0.3, 0, 0)),
        ((0.110, 1.045, -0.112), (0.115, 0.004, 0.006), (0.0, 0.0, -0.012), (SP1, SP, 0, 0), (0.6, 0.4, 0, 0)),
        ((0.105, 0.850, -0.132), (0.130, 0.000, 0.004), (0.0, 0.0, -0.012), (SP, HIPS, 0, 0), (0.4, 0.6, 0, 0)),
    ]
    pallu_strips = 8
    p_rows = []
    for k, (cp, wt, tn, jv, wv) in enumerate(pallu_pts):
        v_uv = 0.05 + 0.90 * (k / (len(pallu_pts) - 1))
        row = []
        for s in range(pallu_strips + 1):
            frac = (s / pallu_strips) * 2.0 - 1.0  # -1..+1 across sash width
            # Gentle convex curve across cloth width
            bow = (1.0 - frac * frac) * 1.0
            px = cp[0] + wt[0] * frac + tn[0] * bow
            py = cp[1] + wt[1] * frac + tn[1] * bow
            pz = cp[2] + wt[2] * frac + tn[2] * bow
            row.append(p_saree.add_vertex((px, py, pz), (0.5 + 0.45 * frac, v_uv), jv, wv))
        p_rows.append((tn, row))

    for k in range(len(p_rows) - 1):
        tn, r0 = p_rows[k]
        _, r1 = p_rows[k + 1]
        for s in range(pallu_strips):
            p_saree.add_tri(r0[s], r1[s], r1[s + 1], tn)
            p_saree.add_tri(r0[s], r1[s + 1], r0[s + 1], tn)

    # Golden Border trim along BOTH edges & back tip of the Pallu!
    for edge_s in (-1.0, 1.0):
        edge_rows = []
        for cp, wt, tn, jv, wv in pallu_pts:
            f0 = edge_s * 0.86
            f1 = edge_s * 1.02
            p0 = (cp[0] + wt[0] * f0 + tn[0] * 0.4, cp[1] + wt[1] * f0 + tn[1] * 0.4, cp[2] + wt[2] * f0 + tn[2] * 0.4)
            p1 = (cp[0] + wt[0] * f1 + tn[0] * 0.1, cp[1] + wt[1] * f1 + tn[1] * 0.1, cp[2] + wt[2] * f1 + tn[2] * 0.1)
            edge_rows.append((tn, p_gold.add_vertex(p0, (0, 0), jv, wv), p_gold.add_vertex(p1, (1, 0), jv, wv)))
        for k in range(len(edge_rows) - 1):
            tn, a0, a1 = edge_rows[k]
            _, b0, b1 = edge_rows[k + 1]
            p_gold.add_tri(a0, b0, b1, tn)
            p_gold.add_tri(a0, b1, a1, tn)

    # ------------------------------------------------------------------
    # 7. Lower Legs (inside skirt for shadow/grounding), Anklets & Sandals
    # ------------------------------------------------------------------
    for side in (-1.0, 1.0):
        th_b = L_TH if side > 0 else R_TH
        lg_b = L_LG if side > 0 else R_LG
        ft_b = L_FT if side > 0 else R_FT
        lx = side * 0.088
        leg_rings = [
            {"c": (lx, 0.48, 0.0), "rx": 0.044, "rz": 0.044, "j": (lg_b, th_b, 0, 0), "w": (0.7, 0.3, 0, 0)},
            {"c": (lx, 0.20, 0.0), "rx": 0.036, "rz": 0.036, "j": (lg_b, ft_b, 0, 0), "w": (0.85, 0.15, 0, 0)},
            {"c": (lx, 0.072, 0.0), "rx": 0.029, "rz": 0.031, "j": (ft_b, lg_b, 0, 0), "w": (0.8, 0.2, 0, 0)},
        ]
        add_loft(p_skin, leg_rings, radial_segs=16)
        # Golden Nupur (Anklet)
        add_torus(p_gold, (lx, 0.082, 0.0), 0.032, 0.004, "y", (ft_b, 0, 0, 0), segs_maj=16, segs_min=6)
        # Sculpted Foot + Ethnic Sandal Sole flush at y = 0.00
        foot_rings = [
            {"c": (lx, 0.036, -0.020), "rx": 0.032, "rz": 0.028, "j": (ft_b, 0, 0, 0), "w": (1, 0, 0, 0)},
            {"c": (lx, 0.028, 0.045), "rx": 0.036, "rz": 0.022, "j": (ft_b, 0, 0, 0), "w": (1, 0, 0, 0)},
            {"c": (lx, 0.022, 0.118), "rx": 0.033, "rz": 0.016, "j": (ft_b, 0, 0, 0), "w": (1, 0, 0, 0)},
        ]
        # Note: use z as loft axis for foot!
        for fr in foot_rings:
            fr["ex"] = (1.0, 0.0, 0.0)
            fr["ez"] = (0.0, 1.0, 0.0)
        add_loft(p_skin, foot_rings, radial_segs=14, cap_start=True, cap_end=True)

        # Sandal sole & strap
        sole_rings = [
            {"c": (lx, 0.008, -0.030), "rx": 0.036, "rz": 0.008, "ex": (1, 0, 0), "ez": (0, 1, 0), "j": (ft_b, 0, 0, 0), "w": (1, 0, 0, 0)},
            {"c": (lx, 0.008, 0.050), "rx": 0.041, "rz": 0.008, "ex": (1, 0, 0), "ez": (0, 1, 0), "j": (ft_b, 0, 0, 0), "w": (1, 0, 0, 0)},
            {"c": (lx, 0.008, 0.132), "rx": 0.036, "rz": 0.007, "ex": (1, 0, 0), "ez": (0, 1, 0), "j": (ft_b, 0, 0, 0), "w": (1, 0, 0, 0)},
        ]
        add_loft(p_sandal, sole_rings, radial_segs=14, cap_start=True, cap_end=True)
        add_torus(p_gold, (lx, 0.026, 0.068), 0.035, 0.005, "z", (ft_b, 0, 0, 0), segs_maj=14, segs_min=6)

    # Filter non-empty primitives
    active_prims = [pr for pr in prims if len(pr.indices) > 0]
    mesh_node_idx = len(nodes) + 1
    skel_root_idx = len(nodes)
    nodes.append({"name": "SkeletonRoot", "children": [0, mesh_node_idx]})
    nodes.append({"name": "JorinaBody", "mesh": 0, "skin": 0})

    skins = [
        {
            "name": "JorinaSkin",
            "joints": list(range(len(joint_defs))),
            "ibm": ibms,
            "skeleton": 0,
        }
    ]
    meshes = [{"name": "JorinaMesh", "primitives": active_prims}]
    build_glb(nodes, meshes, materials, textures, images, skins=skins, root_nodes=[skel_root_idx], out_path=out_path)


# ---------------------------------------------------------------------------
# Build Desi Jharu (Bangladeshi Shola / Phool Jharu) -> jharu.glb
# Oriented along +X: handle grip centered near (0,0,0), flared straw along +X!
# ---------------------------------------------------------------------------
def build_jharu(out_path: str) -> None:
    images = [make_straw_texture()]
    textures = [{"sampler": 0, "source": 0}]
    materials = [
        {
            "name": "BambooHandleMat",
            "pbrMetallicRoughness": {"baseColorFactor": [0.56, 0.36, 0.18, 1.0], "metallicFactor": 0.05, "roughnessFactor": 0.58},
        },
        {
            "name": "JharuBindingMat",
            "pbrMetallicRoughness": {"baseColorFactor": [0.85, 0.14, 0.22, 1.0], "metallicFactor": 0.10, "roughnessFactor": 0.45},
        },
        {
            "name": "JharuGoldRingMat",
            "pbrMetallicRoughness": {"baseColorFactor": [0.95, 0.78, 0.24, 1.0], "metallicFactor": 0.50, "roughnessFactor": 0.30},
        },
        {
            "name": "JharuStrawMat",
            "pbrMetallicRoughness": {
                "baseColorTexture": {"index": 0},
                "baseColorFactor": [1.0, 1.0, 1.0, 1.0],
                "metallicFactor": 0.0,
                "roughnessFactor": 0.72,
            },
        },
    ]

    prims = [PrimitiveData(i, skinned=False) for i in range(4)]
    p_bamboo, p_bind, p_ring, p_straw = prims

    ex_b = (0.0, 1.0, 0.0)
    ez_b = (0.0, 0.0, 1.0)

    # 1. Bamboo / Rattan Handle extending x = -0.24 .. +0.16 (grip at x = 0.0)
    handle_rings = [
        {"c": (-0.24, 0.0, 0.0), "rx": 0.020, "rz": 0.020, "ex": ex_b, "ez": ez_b, "j": (0, 0, 0, 0), "w": (1, 0, 0, 0)},
        {"c": (-0.10, 0.0, 0.0), "rx": 0.017, "rz": 0.017, "ex": ex_b, "ez": ez_b, "j": (0, 0, 0, 0), "w": (1, 0, 0, 0)},
        {"c": (0.00, 0.0, 0.0), "rx": 0.018, "rz": 0.018, "ex": ex_b, "ez": ez_b, "j": (0, 0, 0, 0), "w": (1, 0, 0, 0)},
        {"c": (0.14, 0.0, 0.0), "rx": 0.021, "rz": 0.021, "ex": ex_b, "ez": ez_b, "j": (0, 0, 0, 0), "w": (1, 0, 0, 0)},
    ]
    add_loft(p_bamboo, handle_rings, radial_segs=16, cap_start=True, cap_end=True)

    # 2. Braided Red & Gold Cane Binding Collar (x = +0.11 .. +0.28)
    collar_rings = [
        {"c": (0.10, 0.0, 0.0), "rx": 0.023, "rz": 0.022, "ex": ex_b, "ez": ez_b, "j": (0, 0, 0, 0), "w": (1, 0, 0, 0)},
        {"c": (0.18, 0.0, 0.0), "rx": 0.036, "rz": 0.032, "ex": ex_b, "ez": ez_b, "j": (0, 0, 0, 0), "w": (1, 0, 0, 0)},
        {"c": (0.28, 0.0, 0.0), "rx": 0.048, "rz": 0.038, "ex": ex_b, "ez": ez_b, "j": (0, 0, 0, 0), "w": (1, 0, 0, 0)},
    ]
    add_loft(p_bind, collar_rings, radial_segs=20, cap_start=True)
    # Decorative Tight Binding Rings & Handle End Cap
    add_torus(p_ring, (-0.235, 0.0, 0.0), 0.021, 0.005, "x", (0, 0, 0, 0), segs_maj=16, segs_min=8)
    add_torus(p_ring, (0.13, 0.0, 0.0), 0.026, 0.005, "x", (0, 0, 0, 0), segs_maj=16, segs_min=8)
    add_torus(p_ring, (0.21, 0.0, 0.0), 0.040, 0.005, "x", (0, 0, 0, 0), segs_maj=18, segs_min=8)
    add_torus(p_ring, (0.275, 0.0, 0.0), 0.048, 0.0055, "x", (0, 0, 0, 0), segs_maj=20, segs_min=8)

    # 3. Dense Flared Straw Inner Fan Core (flat-oval traditional broom silhouette!)
    fan_rings = [
        {"c": (0.26, 0.0, 0.0), "rx": 0.044, "rz": 0.034, "ex": ex_b, "ez": ez_b, "v": 0.0, "j": (0, 0, 0, 0), "w": (1, 0, 0, 0)},
        {"c": (0.42, 0.0, 0.0), "rx": 0.072, "rz": 0.048, "ex": ex_b, "ez": ez_b, "v": 0.35, "j": (0, 0, 0, 0), "w": (1, 0, 0, 0)},
        {"c": (0.60, 0.0, 0.0), "rx": 0.112, "rz": 0.058, "ex": ex_b, "ez": ez_b, "v": 0.72, "j": (0, 0, 0, 0), "w": (1, 0, 0, 0)},
        {"c": (0.74, 0.0, 0.0), "rx": 0.140, "rz": 0.062, "ex": ex_b, "ez": ez_b, "v": 1.0, "j": (0, 0, 0, 0), "w": (1, 0, 0, 0)},
    ]
    add_loft(
        p_straw,
        fan_rings,
        radial_segs=28,
        cap_end=True,
        pleat_fn=lambda ang, ri, nr: 0.12 * (ri / max(1, nr - 1)) * math.sin(ang * 14.0),
    )

    # 4. Individual Outer Splayed Straw Tufts (36 distinct stalks for crisp silhouette!)
    for i in range(36):
        ang = (i / 36.0) * math.tau
        ca, sa = math.cos(ang), math.sin(ang)
        len_var = 0.73 + 0.05 * math.sin(i * 2.7)
        splay_y = 0.145 * ca
        splay_z = 0.065 * sa
        tuft_rings = [
            {"c": (0.26, 0.035 * ca, 0.025 * sa), "rx": 0.008, "rz": 0.008, "ex": ex_b, "ez": ez_b, "v": 0.0, "j": (0, 0, 0, 0), "w": (1, 0, 0, 0)},
            {"c": (0.50, splay_y * 0.65, splay_z * 0.65), "rx": 0.006, "rz": 0.006, "ex": ex_b, "ez": ez_b, "v": 0.5, "j": (0, 0, 0, 0), "w": (1, 0, 0, 0)},
            {"c": (len_var, splay_y, splay_z), "rx": 0.003, "rz": 0.003, "ex": ex_b, "ez": ez_b, "v": 1.0, "j": (0, 0, 0, 0), "w": (1, 0, 0, 0)},
        ]
        add_loft(p_straw, tuft_rings, radial_segs=6, cap_end=True)

    nodes = [{"name": "JharuRoot", "mesh": 0}]
    meshes = [{"name": "JharuMesh", "primitives": prims}]
    build_glb(nodes, meshes, materials, textures, images, skins=None, root_nodes=[0], out_path=out_path)


if __name__ == "__main__":
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    build_jorina(os.path.join(root, "assets/models/characters/jorina.glb"))
    build_jharu(os.path.join(root, "assets/models/guns/jharu.glb"))
