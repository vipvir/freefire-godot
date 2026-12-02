#!/usr/bin/env python3
"""
Generate high-detail realistic stylized 3D Jorina (Bangladeshi Saree Heroine)
and Desi Jharu (Broom) .glb models for FreeFire Godot 4.7 (Vulkan Mobile PBR).
Includes proper sRGB->Linear PBR conversion, embedded Albedo & NormalMap PNGs,
3D sculpted eye sockets/eyeballs/lashes/nose/lips/ears, wavy framing hair,
hug-fit draped saree & pleated pallu, and standard Mixamo/RPM humanoid skinning.
"""

import json
import math
import os
import struct
import zlib


# ---------------------------------------------------------------------------
# Color & Pure-Python PNG Helpers
# ---------------------------------------------------------------------------
def srgb_to_lin(c: float) -> float:
    if c <= 0.04045:
        return c / 12.92
    return ((c + 0.055) / 1.055) ** 2.4


def lin_rgb(r: float, g: float, b: float, a: float = 1.0):
    return [round(srgb_to_lin(r), 4), round(srgb_to_lin(g), 4), round(srgb_to_lin(b), 4), a]


def _clamp8(v: float) -> int:
    return max(0, min(255, int(round(v))))


def _png_chunk(tag: bytes, data: bytes) -> bytes:
    crc = zlib.crc32(tag + data) & 0xFFFFFFFF
    return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", crc)


def encode_png_rgba(width: int, height: int, pixels: bytearray) -> bytes:
    raw_rows = bytearray()
    stride = width * 4
    for y in range(height):
        raw_rows.append(0)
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


def _blend_px(buf: bytearray, w: int, h: int, x: int, y: int, r: int, g: int, b: int, a: float) -> None:
    if x < 0 or x >= w or y < 0 or y >= h or a <= 0.0:
        return
    idx = (y * w + x) * 4
    inv = 1.0 - a
    buf[idx] = _clamp8(buf[idx] * inv + r * a)
    buf[idx + 1] = _clamp8(buf[idx + 1] * inv + g * a)
    buf[idx + 2] = _clamp8(buf[idx + 2] * inv + b * a)
    buf[idx + 3] = 255


def _hash2(x: int, y: int) -> float:
    n = (x * 374761393 + y * 668265263) & 0xFFFFFFFF
    n = (n ^ (n >> 13)) * 1274126177 & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0


def height_to_normal_png(w: int, h: int, heights, strength: float = 2.0) -> bytes:
    buf = bytearray(w * h * 4)
    for y in range(h):
        ym = (y - 1) % h
        yp = (y + 1) % h
        for x in range(w):
            xm = (x - 1) % w
            xp = (x + 1) % w
            dx = (heights[y * w + xp] - heights[y * w + xm]) * strength
            dy = (heights[yp * w + x] - heights[ym * w + x]) * strength
            nx, ny, nz = -dx, -dy, 1.0
            l = math.sqrt(nx * nx + ny * ny + nz * nz)
            nx, ny, nz = nx / l, ny / l, nz / l
            idx = (y * w + x) * 4
            buf[idx] = _clamp8((nx * 0.5 + 0.5) * 255.0)
            buf[idx + 1] = _clamp8((ny * 0.5 + 0.5) * 255.0)
            buf[idx + 2] = _clamp8((nz * 0.5 + 0.5) * 255.0)
            buf[idx + 3] = 255
    return encode_png_rgba(w, h, buf)


# ---------------------------------------------------------------------------
# Realistic Embedded Albedo + Normal Textures
# ---------------------------------------------------------------------------
# Unified warm golden-wheat South Asian skin base (sRGB 196, 134, 92)
SKIN_BASE_SRGB = (196, 134, 92)


def make_face_textures():
    """512x512 natural South Asian face albedo + micro-pore/crease normal map.
    Note: Actual eyeballs & lashes are real 3D geometry inside sculpted sockets!"""
    w, h = 512, 512
    br, bg, bb = SKIN_BASE_SRGB
    buf = bytearray(w * h * 4)
    heights = [0.0] * (w * h)

    for y in range(h):
        v = y / (h - 1)
        for x in range(w):
            u = x / (w - 1)
            grain = (_hash2(x, y) - 0.5) * 0.04
            side = abs(u - 0.5) * 2.0

            # Warm ambient facial shading (forehead warmth, soft under-cheek & jaw shadow)
            temple_shade = 1.0 - 0.12 * (side ** 2.2) - 0.10 * max(0.0, v - 0.72)
            # Soft eye-socket ambient shadow around u = 0.39, 0.61, v = 0.44
            eye_ao = 0.0
            for eu in (0.395, 0.605):
                du = (u - eu) / 0.068
                dv = (v - 0.445) / 0.046
                d2 = du * du + dv * dv
                if d2 < 1.0:
                    eye_ao += (1.0 - d2) * 0.14

            r = br * (temple_shade - eye_ao) + grain * 18
            g = bg * (temple_shade - eye_ao * 1.15) + grain * 14
            b = bb * (temple_shade - eye_ao * 1.2) + grain * 10

            # Soft natural peach-rose cheek blush
            for cx in (0.355, 0.645):
                dx = (u - cx) / 0.095
                dy = (v - 0.565) / 0.060
                d2 = dx * dx + dy * dy
                if d2 < 1.0:
                    wb = ((1.0 - d2) ** 1.8) * 0.24
                    r = r * (1.0 - wb) + 216 * wb
                    g = g * (1.0 - wb) + 106 * wb
                    b = b * (1.0 - wb) + 92 * wb

            # Subtle T-zone nose bridge & forehead glow
            ndx = abs(u - 0.5) / 0.030
            ndy = (v - 0.500) / 0.095
            if ndx < 1.0 and abs(ndy) < 1.0:
                hi = (1.0 - ndx) * (1.0 - abs(ndy)) * 0.10
                r += 22 * hi
                g += 16 * hi
                b += 12 * hi

            idx = (y * w + x) * 4
            buf[idx] = _clamp8(r)
            buf[idx + 1] = _clamp8(g)
            buf[idx + 2] = _clamp8(b)
            buf[idx + 3] = 255
            heights[y * w + x] = grain * 0.35 - eye_ao * 0.6

    # Paint natural feathered eyebrows, kajal lash-line shadow, red bindi & gradient lips
    for y in range(h):
        v = y / (h - 1)
        for x in range(w):
            u = x / (w - 1)
            for eu, sign in ((0.395, -1.0), (0.605, 1.0)):
                # Arched dark eyebrow (natural soft taper)
                bu = (u - eu) / 0.068
                if abs(bu) < 1.0:
                    arch_v = 0.382 + 0.016 * (bu * bu) - sign * bu * 0.005
                    thick = 0.0085 * (1.0 - 0.55 * max(0.0, sign * bu))
                    bdv = abs(v - arch_v) / thick
                    if bdv < 1.0:
                        hair_tex = 0.72 + 0.28 * math.sin((u * 420.0))
                        _blend_px(buf, w, h, x, y, 28, 20, 20, (1.0 - bdv) * 0.85 * hair_tex)
                        heights[y * w + x] += (1.0 - bdv) * 0.12

                # Soft upper-lid crease & kajal smudge shadow framing the 3D socket
                cu = (u - eu) / 0.056
                if abs(cu) < 1.0:
                    crease_v = 0.418 + 0.010 * (cu * cu)
                    cdv = abs(v - crease_v) / 0.005
                    if cdv < 1.0:
                        _blend_px(buf, w, h, x, y, 118, 68, 48, (1.0 - cdv) * 0.45)

            # Classic Velvet Crimson Bengali Bindi (টিপ) centered between eyebrows
            bx = (u - 0.500) / 0.016
            by = (v - 0.368) / 0.016
            brad = math.sqrt(bx * bx + by * by)
            if brad < 1.08:
                alpha = max(0.0, min(1.0, (1.08 - brad) * 4.5))
                if brad < 0.24:
                    _blend_px(buf, w, h, x, y, 240, 198, 72, alpha)
                else:
                    _blend_px(buf, w, h, x, y, 178, 16, 30, alpha)
                heights[y * w + x] += 0.18 * alpha

            # Natural warm terracotta-rose lips with central crease
            lu = (u - 0.500) / 0.060
            if abs(lu) < 1.0:
                cupid = -0.0045 * (1.0 - min(1.0, (abs(lu) * 2.4) ** 2))
                upper_v = 0.625 + 0.009 * (lu * lu) + cupid
                lower_v = 0.654 - 0.013 * (lu * lu)
                mid_v = 0.637 + 0.004 * (lu * lu)
                if upper_v - 0.004 <= v <= lower_v + 0.004:
                    dist_edge = min(v - (upper_v - 0.004), (lower_v + 0.004) - v, (1.0 - abs(lu)) * 0.032)
                    alpha = max(0.0, min(1.0, dist_edge / 0.006))
                    mouth_line = math.exp(-((v - mid_v) / 0.0032) ** 2)
                    lr = int(172 * (1.0 - 0.45 * mouth_line))
                    lg = int(68 * (1.0 - 0.50 * mouth_line))
                    lb = int(66 * (1.0 - 0.50 * mouth_line))
                    _blend_px(buf, w, h, x, y, lr, lg, lb, alpha * 0.92)
                    heights[y * w + x] += (0.22 - 0.45 * mouth_line) * alpha

    return encode_png_rgba(w, h, buf), height_to_normal_png(w, h, heights, strength=2.6)


def make_eye_texture() -> bytes:
    """256x256 realistic dark espresso-brown iris + sclera ambient shadow for 3D eyeballs."""
    w, h = 256, 256
    buf = bytearray(w * h * 4)
    for y in range(h):
        v = y / (h - 1)
        for x in range(w):
            u = x / (w - 1)
            # Front pupil sits at (0.5, 0.5)
            du = u - 0.5
            dv = v - 0.5
            r = math.sqrt(du * du + dv * dv)
            # Soft sclera gradient (darker at outer edge & top eyelid shadow)
            sclera_shade = 0.94 - 0.18 * min(1.0, r * 1.8) - 0.12 * max(0.0, 0.45 - v)
            cr, cg, cb = 242 * sclera_shade, 236 * sclera_shade, 230 * sclera_shade

            if r < 0.195:
                # Limbal dark ring -> rich dark espresso iris -> deep pupil
                ir = r / 0.195
                if ir > 0.86:
                    cr, cg, cb = 24, 16, 14
                elif ir > 0.44:
                    ang = math.atan2(dv, du)
                    fiber = 0.85 + 0.15 * math.sin(ang * 26.0 + ir * 14.0)
                    cr, cg, cb = 74 * fiber, 42 * fiber, 24 * fiber
                else:
                    cr, cg, cb = 12, 10, 12

            idx = (y * w + x) * 4
            buf[idx] = _clamp8(cr)
            buf[idx + 1] = _clamp8(cg)
            buf[idx + 2] = _clamp8(cb)
            buf[idx + 3] = 255
    return encode_png_rgba(w, h, buf)


def make_skin_normal_texture() -> bytes:
    """256x256 micro skin pore normal map."""
    w, h = 256, 256
    heights = [((_hash2(x, y) - 0.5) * 0.18) for y in range(h) for x in range(w)]
    return height_to_normal_png(w, h, heights, strength=1.4)


def make_saree_textures():
    """512x512 neutral Jamdani woven silk albedo + crisp woven textile/fold normal map.
    Bright cream base multiplies cleanly with Vault colors in PBR!"""
    w, h = 512, 512
    buf = bytearray(w * h * 4)
    heights = [0.0] * (w * h)
    for y in range(h):
        v = y / (h - 1)
        for x in range(w):
            u = x / (w - 1)
            # Fine silk warp/weft thread texture
            warp = math.sin(x * 1.8)
            weft = math.sin(y * 1.8)
            thread_h = 0.08 * warp * weft
            weave = 0.94 + 0.04 * warp + 0.03 * weft

            # Rich soft crease AO gradient along vertical & diagonal drape
            drape_ao = 0.95 + 0.05 * math.sin(u * math.tau * 3.0)
            r = 244 * weave * drape_ao
            g = 238 * weave * drape_ao
            b = 232 * weave * drape_ao
            h_val = thread_h

            # Subtle woven Jamdani kalka diamond motif
            gu = (u * 12.0) % 1.0
            gv = (v * 12.0) % 1.0
            d_dm = abs(gu - 0.5) + abs(gv - 0.5)
            if abs(d_dm - 0.25) < 0.042 or d_dm < 0.068:
                r = r * 0.55 + 255 * 0.45
                g = g * 0.55 + 245 * 0.45
                b = b * 0.55 + 210 * 0.45
                h_val += 0.24

            # Intricate zari border weave near bottom edge (v > 0.84)
            if v > 0.84:
                tu = (u * 28.0) % 1.0
                tv = (v - 0.84) / 0.16
                tri = abs(tu - 0.5) * 1.9
                if tv < 0.15 or tv > 0.88 or (0.20 < tv < 0.78 and tri < (0.82 - tv)):
                    r, g, b = 250, 224, 140
                    h_val += 0.35

            idx = (y * w + x) * 4
            buf[idx] = _clamp8(r)
            buf[idx + 1] = _clamp8(g)
            buf[idx + 2] = _clamp8(b)
            buf[idx + 3] = 255
            heights[y * w + x] = h_val
    return encode_png_rgba(w, h, buf), height_to_normal_png(w, h, heights, strength=2.4)


def make_hair_textures():
    """256x256 deep espresso-black hair strand albedo + crisp combed hair normal map."""
    w, h = 256, 256
    buf = bytearray(w * h * 4)
    heights = [0.0] * (w * h)
    for y in range(h):
        v = y / (h - 1)
        for x in range(w):
            strand = 0.5 + 0.5 * math.sin(x * 1.35 + math.sin(v * 8.0) * 1.8)
            micro = _hash2(x, y // 4) * 0.3
            sheen = 18 * strand + 8 * micro
            idx = (y * w + x) * 4
            buf[idx] = _clamp8(18 + sheen * 0.9)
            buf[idx + 1] = _clamp8(14 + sheen * 0.78)
            buf[idx + 2] = _clamp8(16 + sheen * 0.85)
            buf[idx + 3] = 255
            heights[y * w + x] = strand * 0.45 + micro * 0.25
    return encode_png_rgba(w, h, buf), height_to_normal_png(w, h, heights, strength=3.0)


def make_straw_textures():
    """256x256 golden phool/shola jharu straw albedo + ribbed normal map."""
    w, h = 256, 256
    buf = bytearray(w * h * 4)
    heights = [0.0] * (w * h)
    for y in range(h):
        v = y / (h - 1)
        for x in range(w):
            rib = 0.82 + 0.18 * math.sin(x * 1.45 + v * 2.5)
            fade = 1.0 - 0.16 * v
            idx = (y * w + x) * 4
            buf[idx] = _clamp8(226 * rib * fade)
            buf[idx + 1] = _clamp8(182 * rib * fade)
            buf[idx + 2] = _clamp8(90 * rib * fade)
            buf[idx + 3] = 255
            heights[y * w + x] = rib * 0.5
    return encode_png_rgba(w, h, buf), height_to_normal_png(w, h, heights, strength=2.6)


# ---------------------------------------------------------------------------
# Vector & Mesh Helpers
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

    def compute_smooth_normals_and_tangents(self):
        acc = [[0.0, 0.0, 0.0] for _ in self.positions]
        t_acc = [[0.0, 0.0, 0.0] for _ in self.positions]
        for t in range(0, len(self.indices), 3):
            i0, i1, i2 = self.indices[t], self.indices[t + 1], self.indices[t + 2]
            p0, p1, p2 = self.positions[i0], self.positions[i1], self.positions[i2]
            uv0, uv1, uv2 = self.uvs[i0], self.uvs[i1], self.uvs[i2]
            e1 = _vsub(p1, p0)
            e2 = _vsub(p2, p0)
            fn = _vcross(e1, e2)
            du1, dv1 = uv1[0] - uv0[0], uv1[1] - uv0[1]
            du2, dv2 = uv2[0] - uv0[0], uv2[1] - uv0[1]
            det = du1 * dv2 - du2 * dv1
            if abs(det) > 1e-8:
                inv_d = 1.0 / det
                tx = (e1[0] * dv2 - e2[0] * dv1) * inv_d
                ty = (e1[1] * dv2 - e2[1] * dv1) * inv_d
                tz = (e1[2] * dv2 - e2[2] * dv1) * inv_d
            else:
                tx, ty, tz = (1.0, 0.0, 0.0)
            for ii in (i0, i1, i2):
                acc[ii][0] += fn[0]
                acc[ii][1] += fn[1]
                acc[ii][2] += fn[2]
                t_acc[ii][0] += tx
                t_acc[ii][1] += ty
                t_acc[ii][2] += tz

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

        norms = []
        tangs = []
        for n_raw, t_raw in zip(acc, t_acc):
            n = _vnorm((n_raw[0], n_raw[1], n_raw[2]))
            # Gram-Schmidt orthogonalize tangent for glTF normal maps
            d = _vdot(n, t_raw)
            to = (t_raw[0] - n[0] * d, t_raw[1] - n[1] * d, t_raw[2] - n[2] * d)
            if to[0] * to[0] + to[1] * to[1] + to[2] * to[2] < 1e-8:
                ref = (0.0, 0.0, 1.0) if abs(n[0]) > 0.8 else (1.0, 0.0, 0.0)
                to = _vcross(ref, n)
            t = _vnorm(to)
            norms.append(n)
            tangs.append((t[0], t[1], t[2], 1.0))
        return norms, tangs


def add_loft(
    prim: PrimitiveData,
    rings,
    radial_segs: int = 24,
    cap_start: bool = False,
    cap_end: bool = False,
    pleat_fn=None,
):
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
    uv_fn=None,
):
    cx, cy, cz = center
    rx, ry, rz = radii
    grid = []
    for iv in range(segs_v + 1):
        phi = (iv / segs_v) * math.pi
        sp = math.sin(phi)
        cp = math.cos(phi)
        row = []
        for iu in range(segs_u + 1):
            theta = (iu / segs_u) * math.tau
            x = cx + rx * sp * math.sin(theta)
            y = cy + ry * cp
            z = cz + rz * sp * math.cos(theta)
            if uv_fn is not None:
                uu, vv = uv_fn(sp * math.sin(theta), cp, sp * math.cos(theta), iu / segs_u, iv / segs_v)
            else:
                uu, vv = iu / segs_u, iv / segs_v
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
# GLB Packager (with TANGENT + normalTexture support)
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

    gltf_images = []
    for img_bytes in images:
        bv_idx = append_bytes(img_bytes)
        gltf_images.append({"bufferView": bv_idx, "mimeType": "image/png"})

    gltf_meshes = []
    for m in meshes:
        gltf_prims = []
        for prim in m["primitives"]:
            norms, tangs = prim.compute_smooth_normals_and_tangents()
            n_v = len(prim.positions)

            pos_bytes = bytearray()
            min_p = [1e9, 1e9, 1e9]
            max_p = [-1e9, -1e9, -1e9]
            for p in prim.positions:
                pos_bytes.extend(struct.pack("<fff", *p))
                for k in range(3):
                    min_p[k] = min(min_p[k], p[k])
                    max_p[k] = max(max_p[k], p[k])
            acc_pos = add_accessor(append_bytes(bytes(pos_bytes), 34962), 5126, n_v, "VEC3", min_p, max_p)

            nrm_bytes = bytearray()
            for n in norms:
                nrm_bytes.extend(struct.pack("<fff", *n))
            acc_nrm = add_accessor(append_bytes(bytes(nrm_bytes), 34962), 5126, n_v, "VEC3")

            tan_bytes = bytearray()
            for tg in tangs:
                tan_bytes.extend(struct.pack("<ffff", *tg))
            acc_tan = add_accessor(append_bytes(bytes(tan_bytes), 34962), 5126, n_v, "VEC4")

            uv_bytes = bytearray()
            for uv in prim.uvs:
                uv_bytes.extend(struct.pack("<ff", *uv))
            acc_uv = add_accessor(append_bytes(bytes(uv_bytes), 34962), 5126, n_v, "VEC2")

            idx_bytes = bytearray()
            for idx_val in prim.indices:
                idx_bytes.extend(struct.pack("<I", idx_val))
            acc_idx = add_accessor(append_bytes(bytes(idx_bytes), 34963), 5125, len(prim.indices), "SCALAR")

            attrs = {
                "POSITION": acc_pos,
                "NORMAL": acc_nrm,
                "TANGENT": acc_tan,
                "TEXCOORD_0": acc_uv,
            }

            if prim.skinned:
                j_bytes = bytearray()
                w_bytes = bytearray()
                for jv, wv in zip(prim.joints, prim.weights):
                    j_bytes.extend(struct.pack("<BBBB", *jv))
                    w_bytes.extend(struct.pack("<ffff", *wv))
                attrs["JOINTS_0"] = add_accessor(append_bytes(bytes(j_bytes), 34962), 5121, n_v, "VEC4")
                attrs["WEIGHTS_0"] = add_accessor(append_bytes(bytes(w_bytes), 34962), 5126, n_v, "VEC4")

            gltf_prims.append({"attributes": attrs, "indices": acc_idx, "material": prim.material_idx})
        gltf_meshes.append({"name": m["name"], "primitives": gltf_prims})

    gltf_skins = []
    if skins:
        for sk in skins:
            ibm_bytes = bytearray()
            for mat in sk["ibm"]:
                ibm_bytes.extend(struct.pack("<16f", *mat))
            acc_ibm = add_accessor(append_bytes(bytes(ibm_bytes)), 5126, len(sk["joints"]), "MAT4")
            gltf_skins.append({"name": sk["name"], "joints": sk["joints"], "inverseBindMatrices": acc_ibm, "skeleton": sk["skeleton"]})

    while len(bin_buf) % 4 != 0:
        bin_buf.append(0)

    gltf = {
        "asset": {"version": "2.0", "generator": "FreeFireGodot-RealisticDesi"},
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
# Build Realistic Sculpted Jorina (jorina.glb)
# ---------------------------------------------------------------------------
def build_jorina(out_path: str) -> None:
    joint_defs = [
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
        ibms.append([1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, -pos[0], -pos[1], -pos[2], 1.0])

    face_alb, face_nrm = make_face_textures()
    skin_nrm = make_skin_normal_texture()
    saree_alb, saree_nrm = make_saree_textures()
    hair_alb, hair_nrm = make_hair_textures()
    eye_alb = make_eye_texture()

    images = [face_alb, face_nrm, skin_nrm, saree_alb, saree_nrm, hair_alb, hair_nrm, eye_alb]
    textures = [{"sampler": 0, "source": i} for i in range(len(images))]

    skin_col = lin_rgb(SKIN_BASE_SRGB[0] / 255.0, SKIN_BASE_SRGB[1] / 255.0, SKIN_BASE_SRGB[2] / 255.0)

    # Materials with proper sRGB->Linear conversion & Normal Maps!
    materials = [
        {
            "name": "JorinaFaceMat",
            "pbrMetallicRoughness": {"baseColorTexture": {"index": 0}, "baseColorFactor": [1, 1, 1, 1], "metallicFactor": 0.0, "roughnessFactor": 0.68},
            "normalTexture": {"index": 1, "scale": 0.75},
        },
        {
            "name": "JorinaSkinMat",
            "pbrMetallicRoughness": {"baseColorFactor": skin_col, "metallicFactor": 0.0, "roughnessFactor": 0.70},
            "normalTexture": {"index": 2, "scale": 0.45},
        },
        {
            "name": "EyeBallMat",
            "pbrMetallicRoughness": {"baseColorTexture": {"index": 7}, "baseColorFactor": [1, 1, 1, 1], "metallicFactor": 0.0, "roughnessFactor": 0.08},
        },
        {
            "name": "SareeBodyMat",
            "doubleSided": True,
            "pbrMetallicRoughness": {"baseColorTexture": {"index": 3}, "baseColorFactor": lin_rgb(0.84, 0.14, 0.28), "metallicFactor": 0.04, "roughnessFactor": 0.72},
            "normalTexture": {"index": 4, "scale": 0.85},
        },
        {
            "name": "SareeGoldTrimMat",
            "doubleSided": True,
            "pbrMetallicRoughness": {"baseColorFactor": lin_rgb(0.95, 0.78, 0.22), "metallicFactor": 0.78, "roughnessFactor": 0.26},
        },
        {
            "name": "BlouseMat",
            "pbrMetallicRoughness": {"baseColorTexture": {"index": 3}, "baseColorFactor": lin_rgb(0.72, 0.10, 0.22), "metallicFactor": 0.04, "roughnessFactor": 0.74},
            "normalTexture": {"index": 4, "scale": 0.75},
        },
        {
            "name": "HairMat",
            "pbrMetallicRoughness": {"baseColorTexture": {"index": 5}, "baseColorFactor": [1, 1, 1, 1], "metallicFactor": 0.08, "roughnessFactor": 0.46},
            "normalTexture": {"index": 6, "scale": 0.90},
        },
        {
            "name": "BangleMat",
            "pbrMetallicRoughness": {"baseColorFactor": lin_rgb(0.88, 0.10, 0.22), "metallicFactor": 0.45, "roughnessFactor": 0.20},
        },
        {
            "name": "GajraMat",
            "pbrMetallicRoughness": {"baseColorFactor": lin_rgb(0.96, 0.94, 0.86), "metallicFactor": 0.0, "roughnessFactor": 0.65},
        },
        {
            "name": "SandalMat",
            "pbrMetallicRoughness": {"baseColorFactor": lin_rgb(0.32, 0.11, 0.09), "metallicFactor": 0.10, "roughnessFactor": 0.50},
        },
    ]

    prims = [PrimitiveData(i, True) for i in range(len(materials))]
    p_face, p_skin, p_eye, p_saree, p_gold, p_blouse, p_hair, p_bangle, p_gajra, p_sandal = prims

    HIPS, SP, SP1, SP2, NECK, HEAD = j_idx["Hips"], j_idx["Spine"], j_idx["Spine1"], j_idx["Spine2"], j_idx["Neck"], j_idx["Head"]
    L_SH, L_ARM, L_FORE, L_HAND = j_idx["LeftShoulder"], j_idx["LeftArm"], j_idx["LeftForeArm"], j_idx["LeftHand"]
    R_SH, R_ARM, R_FORE, R_HAND = j_idx["RightShoulder"], j_idx["RightArm"], j_idx["RightForeArm"], j_idx["RightHand"]
    L_TH, L_LG, L_FT = j_idx["LeftUpLeg"], j_idx["LeftLeg"], j_idx["LeftFoot"]
    R_TH, R_LG, R_FT = j_idx["RightUpLeg"], j_idx["RightLeg"], j_idx["RightFoot"]

    # ------------------------------------------------------------------
    # 1. Sculpted Realistic Head (56 x 40) + Recessed Sockets, Nose & Lips
    # ------------------------------------------------------------------
    head_u_seg, head_v_seg = 56, 40
    head_grid = []
    hx, hy, hz = 0.0, 1.590, 0.012
    for iv in range(head_v_seg + 1):
        phi = (iv / head_v_seg) * math.pi  # 0 top .. pi chin
        cp, sp = math.cos(phi), math.sin(phi)
        v_face = 0.12 + 0.76 * (iv / head_v_seg)
        # Feminine jaw taper below cheekbones
        taper = 1.0 if cp >= -0.05 else max(0.58, 1.0 - 0.36 * ((-cp - 0.05) ** 1.15))
        # Subtle fuller cheekbones around cp ~ -0.10
        cheek_w = 1.0 + 0.06 * math.exp(-((cp + 0.08) / 0.22) ** 2)
        row = []
        for iu in range(head_u_seg + 1):
            theta = (iu / head_u_seg) * math.tau
            ca, sa = math.cos(theta), math.sin(theta)
            if sa >= 0.0:
                u_face = 0.5 + 0.42 * (-ca * sp)
            else:
                u_face = 0.08 if ca > 0.0 else 0.92

            rx = 0.079 * taper * cheek_w
            ry = 0.097
            rz = 0.089 * (1.0 if cp > -0.2 else max(0.76, taper + 0.12))

            px = hx + rx * sp * ca
            py = hy + ry * cp
            pz = hz + rz * sp * sa

            if sa > 0.35:
                # 1) Recessed eye sockets around u_face = 0.395, 0.605, v_face = 0.445
                for eu in (0.395, 0.605):
                    deu = (u_face - eu) / 0.060
                    dev = (v_face - 0.445) / 0.042
                    d2 = deu * deu + dev * dev
                    if d2 < 1.2:
                        pz -= 0.010 * math.exp(-d2 * 2.2)
                    # Subtle brow ridge protrusion above socket
                    b_dev = (v_face - 0.382) / 0.025
                    if abs(deu) < 1.1 and abs(b_dev) < 1.2:
                        pz += 0.0035 * math.exp(-(deu * deu * 0.9 + b_dev * b_dev * 1.8))

                # 2) Sculpted 3D Nose Bridge + Rounded Tip + Subtle Nostrils
                nu = (u_face - 0.500) / 0.032
                if abs(nu) < 1.8:
                    # Nasal bridge (v = 0.42 .. 0.56)
                    if 0.40 <= v_face <= 0.57:
                        tv = (v_face - 0.40) / 0.17
                        ridge = math.sin(tv * math.pi * 0.85)
                        pz += 0.015 * ridge * math.exp(-(nu * nu) * 1.4)
                    # Nasal tip bulb
                    nt_v = (v_face - 0.548) / 0.026
                    pz += 0.006 * math.exp(-(nu * nu * 1.5 + nt_v * nt_v * 1.8))
                    # Nostril wings (alae)
                    for n_side in (-0.028, 0.028):
                        au = (u_face - (0.500 + n_side)) / 0.018
                        av = (v_face - 0.560) / 0.018
                        pz += 0.005 * math.exp(-(au * au + av * av) * 2.2)

                # 3) Sculpted 3D Lips & Chin Definition
                lu = (u_face - 0.500) / 0.065
                if abs(lu) < 1.4:
                    lv_up = (v_face - 0.628) / 0.013
                    lv_lo = (v_face - 0.648) / 0.014
                    pz += 0.0055 * math.exp(-(lu * lu * 1.1 + lv_up * lv_up * 2.0))
                    pz += 0.0065 * math.exp(-(lu * lu * 1.2 + lv_lo * lv_lo * 2.0))
                    # Chin forward point
                    ch_v = (v_face - 0.745) / 0.042
                    pz += 0.004 * math.exp(-(lu * lu * 0.9 + ch_v * ch_v * 1.6))

            row.append(p_face.add_vertex((px, py, pz), (u_face, v_face), (HEAD, NECK, 0, 0), (0.96, 0.04, 0, 0)))
        head_grid.append(row)

    for iv in range(head_v_seg):
        for iu in range(head_u_seg):
            a, b = head_grid[iv][iu], head_grid[iv + 1][iu]
            c, d = head_grid[iv + 1][iu + 1], head_grid[iv][iu + 1]
            out_d = _vsub(p_face.positions[a], (hx, hy, hz))
            if iv > 0:
                p_face.add_tri(a, d, c, out_d)
            if iv < head_v_seg - 1:
                p_face.add_tri(a, c, b, out_d)

    # Real 3D Eyeballs + Curved Black Eyelashes aligned accurately to sculpted sockets!
    for side in (-1.0, 1.0):
        ex = side * 0.0205
        ey = hy + 0.0218
        ez = hz + 0.0715
        add_ellipsoid(
            p_eye,
            (ex, ey, ez),
            (0.0110, 0.0095, 0.0105),
            (HEAD, 0, 0, 0),
            segs_u=18,
            segs_v=14,
            uv_fn=lambda sx, cy_n, cz_n, u, v: (0.5 + sx * 0.45, 0.5 - cy_n * 0.45) if cz_n >= 0 else (0.08, 0.08),
        )
        # Sculpted dark upper eyelash arch right above each eyeball!
        lash_pts = []
        for k in range(7):
            t = (k / 6.0) * 2.0 - 1.0
            lx = ex + t * 0.0130
            ly = ey + 0.0075 - 0.0042 * (t * t)
            lz = ez + 0.0098 - 0.0028 * (t * t)
            lash_pts.append({"c": (lx, ly, lz), "rx": 0.0018, "rz": 0.0022, "ex": (0, 1, 0), "ez": (0, 0, 1), "j": (HEAD, 0, 0, 0), "w": (1, 0, 0, 0)})
        add_loft(p_hair, lash_pts, radial_segs=8, cap_start=True, cap_end=True)

        # Real 3D Sculpted Ears + Gold Jhumka Earrings
        add_ellipsoid(p_skin, (side * 0.078, hy - 0.002, hz - 0.006), (0.010, 0.021, 0.014), (HEAD, 0, 0, 0), segs_u=12, segs_v=10)
        add_torus(p_gold, (side * 0.082, hy - 0.025, hz - 0.004), 0.007, 0.0022, "z", (HEAD, 0, 0, 0), segs_maj=14, segs_min=6)
        add_ellipsoid(p_gold, (side * 0.083, hy - 0.041, hz - 0.004), (0.009, 0.012, 0.009), (HEAD, 0, 0, 0), segs_u=12, segs_v=10)

    # ------------------------------------------------------------------
    # 2. Lush Layered Hair, Side Framing Waves, Bengali Khopa & Gajra
    # ------------------------------------------------------------------
    cap_rows, cap_cols = 20, 36
    cap_grid = []
    for iv in range(cap_rows + 1):
        phi = (iv / cap_rows) * 0.74 * math.pi
        cp, sp = math.cos(phi), math.sin(phi)
        row = []
        for iu in range(cap_cols + 1):
            theta = (iu / cap_cols) * math.tau
            ca, sa = math.cos(theta), math.sin(theta)
            if sa > 0.15 and phi > 0.26 * math.pi:
                # Natural curved center-parted hairline framing temples smoothly
                temple_sweep = 0.09 * (abs(ca) ** 1.4)
                phi_m = 0.25 * math.pi + temple_sweep
                cp_m, sp_m = math.cos(phi_m), math.sin(phi_m)
            else:
                cp_m, sp_m = cp, sp
            part = -0.005 * max(0.0, 1.0 - abs(ca) * 6.5) * max(0.0, 1.0 - phi * 1.5)
            vol = 0.012 + 0.004 * math.sin(iu * 0.9)  # lush wavy hair volume
            px = hx + (0.084 + vol) * sp_m * ca
            py = hy + (0.100 + vol + part) * cp_m
            pz = hz - 0.006 + (0.094 + vol) * sp_m * sa
            row.append(p_hair.add_vertex((px, py, pz), (iu / cap_cols * 2.0, iv / cap_rows), (HEAD, 0, 0, 0), (1, 0, 0, 0)))
        cap_grid.append(row)
    for iv in range(cap_rows):
        for iu in range(cap_cols):
            a, b = cap_grid[iv][iu], cap_grid[iv + 1][iu]
            c, d = cap_grid[iv + 1][iu + 1], cap_grid[iv][iu + 1]
            out_d = _vsub(p_hair.positions[a], (hx, hy, hz - 0.01))
            if iv > 0:
                p_hair.add_tri(a, d, c, out_d)
            p_hair.add_tri(a, c, b, out_d)

    # Side-swept wavy framing locks curling cleanly around temples behind her ears
    for side in (-1.0, 1.0):
        lock_rings = [
            {"c": (side * 0.018, hy + 0.086, hz + 0.068), "rx": 0.016, "rz": 0.012, "j": (HEAD, 0, 0, 0), "w": (1, 0, 0, 0)},
            {"c": (side * 0.056, hy + 0.064, hz + 0.060), "rx": 0.019, "rz": 0.016, "j": (HEAD, 0, 0, 0), "w": (1, 0, 0, 0)},
            {"c": (side * 0.078, hy + 0.022, hz + 0.036), "rx": 0.018, "rz": 0.018, "j": (HEAD, 0, 0, 0), "w": (1, 0, 0, 0)},
            {"c": (side * 0.080, hy - 0.024, hz - 0.016), "rx": 0.016, "rz": 0.018, "j": (HEAD, 0, 0, 0), "w": (1, 0, 0, 0)},
            {"c": (side * 0.052, hy - 0.044, hz - 0.082), "rx": 0.014, "rz": 0.014, "j": (HEAD, 0, 0, 0), "w": (1, 0, 0, 0)},
        ]
        add_loft(p_hair, lock_rings, radial_segs=10, cap_start=True, cap_end=True)

    # Low-mid Lush Khopa Hair Bun + Jasmine Gajra + Gold Hair Pin
    bun_c = (0.0, hy - 0.040, hz - 0.106)
    add_ellipsoid(p_hair, bun_c, (0.066, 0.056, 0.056), (HEAD, 0, 0, 0), segs_u=22, segs_v=14)
    for f_i in range(16):
        ang = (f_i / 16.0) * math.tau
        add_ellipsoid(
            p_gajra,
            (bun_c[0] + 0.060 * math.cos(ang), bun_c[1] + 0.054 * math.sin(ang), bun_c[2] + 0.016),
            (0.013, 0.013, 0.012),
            (HEAD, 0, 0, 0),
            segs_u=10,
            segs_v=8,
        )

    # ------------------------------------------------------------------
    # 3. Neck, Bare Midriff Waist & Fitted Saree Blouse
    # ------------------------------------------------------------------
    neck_rings = [
        {"c": (0.0, 1.500, 0.005), "rx": 0.042, "rz": 0.043, "j": (HEAD, NECK, 0, 0), "w": (0.55, 0.45, 0, 0)},
        {"c": (0.0, 1.445, 0.000), "rx": 0.044, "rz": 0.045, "j": (NECK, SP2, 0, 0), "w": (0.75, 0.25, 0, 0)},
        {"c": (0.0, 1.385, -0.002), "rx": 0.105, "rz": 0.075, "j": (SP2, NECK, 0, 0), "w": (0.85, 0.15, 0, 0)},
        {"c": (0.0, 1.335, 0.000), "rx": 0.130, "rz": 0.085, "j": (SP2, SP1, 0, 0), "w": (0.85, 0.15, 0, 0)},
    ]
    add_loft(p_skin, neck_rings, radial_segs=26)

    midriff_rings = [
        {"c": (0.0, 1.118, 0.002), "rx": 0.112, "rz": 0.082, "j": (SP1, SP, 0, 0), "w": (0.65, 0.35, 0, 0)},
        {"c": (0.0, 1.050, 0.002), "rx": 0.102, "rz": 0.076, "j": (SP, HIPS, 0, 0), "w": (0.75, 0.25, 0, 0)},
        {"c": (0.0, 0.980, 0.002), "rx": 0.112, "rz": 0.084, "j": (HIPS, SP, 0, 0), "w": (0.75, 0.25, 0, 0)},
    ]
    add_loft(p_skin, midriff_rings, radial_segs=26)

    blouse_rings = [
        {"c": (0.0, 1.106, 0.003), "rx": 0.116, "rz": 0.086, "v": 0.1, "j": (SP1, SP, 0, 0), "w": (0.70, 0.30, 0, 0)},
        {"c": (0.0, 1.185, 0.008), "rx": 0.130, "rz": 0.096, "v": 0.4, "j": (SP1, SP2, 0, 0), "w": (0.60, 0.40, 0, 0)},
        {"c": (0.0, 1.265, 0.018), "rx": 0.144, "rz": 0.108, "v": 0.7, "j": (SP2, SP1, 0, 0), "w": (0.75, 0.25, 0, 0)},
        {"c": (0.0, 1.355, 0.004), "rx": 0.138, "rz": 0.092, "v": 0.9, "j": (SP2, NECK, 0, 0), "w": (0.90, 0.10, 0, 0)},
        {"c": (0.0, 1.384, 0.000), "rx": 0.082, "rz": 0.066, "v": 1.0, "j": (SP2, NECK, 0, 0), "w": (0.80, 0.20, 0, 0)},
    ]
    add_loft(p_blouse, blouse_rings, radial_segs=30)
    add_loft(
        p_gold,
        [
            {"c": (0.0, 1.103, 0.003), "rx": 0.118, "rz": 0.088, "j": (SP1, SP, 0, 0), "w": (0.70, 0.30, 0, 0)},
            {"c": (0.0, 1.117, 0.003), "rx": 0.119, "rz": 0.089, "j": (SP1, SP, 0, 0), "w": (0.70, 0.30, 0, 0)},
        ],
        radial_segs=30,
    )

    # ------------------------------------------------------------------
    # 4. Arms, Cap Sleeves, Reshmi Churi & Sculpted Hands
    # ------------------------------------------------------------------
    for side in (-1.0, 1.0):
        sh_b = L_SH if side > 0 else R_SH
        arm_b = L_ARM if side > 0 else R_ARM
        fore_b = L_FORE if side > 0 else R_FORE
        hand_b = L_HAND if side > 0 else R_HAND
        ex_a, ez_a = (0.0, 1.0, 0.0), (0.0, 0.0, 1.0)

        sleeve_rings = [
            {"c": (side * 0.120, 1.372, 0.0), "rx": 0.060, "rz": 0.060, "ex": ex_a, "ez": ez_a, "j": (sh_b, SP2, 0, 0), "w": (0.65, 0.35, 0, 0)},
            {"c": (side * 0.185, 1.375, 0.0), "rx": 0.054, "rz": 0.054, "ex": ex_a, "ez": ez_a, "j": (arm_b, sh_b, 0, 0), "w": (0.85, 0.15, 0, 0)},
            {"c": (side * 0.255, 1.375, 0.0), "rx": 0.048, "rz": 0.048, "ex": ex_a, "ez": ez_a, "j": (arm_b, 0, 0, 0), "w": (1, 0, 0, 0)},
        ]
        add_loft(p_blouse, sleeve_rings, radial_segs=20)
        add_torus(p_gold, (side * 0.254, 1.375, 0.0), 0.048, 0.0045, "x", (arm_b, 0, 0, 0), segs_maj=20, segs_min=8)

        arm_rings = [
            {"c": (side * 0.230, 1.375, 0.0), "rx": 0.042, "rz": 0.042, "ex": ex_a, "ez": ez_a, "j": (arm_b, 0, 0, 0), "w": (1, 0, 0, 0)},
            {"c": (side * 0.340, 1.375, 0.0), "rx": 0.038, "rz": 0.038, "ex": ex_a, "ez": ez_a, "j": (arm_b, fore_b, 0, 0), "w": (0.85, 0.15, 0, 0)},
            {"c": (side * 0.395, 1.375, 0.0), "rx": 0.035, "rz": 0.035, "ex": ex_a, "ez": ez_a, "j": (arm_b, fore_b, 0, 0), "w": (0.50, 0.50, 0, 0)},
            {"c": (side * 0.480, 1.375, 0.0), "rx": 0.033, "rz": 0.033, "ex": ex_a, "ez": ez_a, "j": (fore_b, 0, 0, 0), "w": (1, 0, 0, 0)},
            {"c": (side * 0.595, 1.375, 0.0), "rx": 0.025, "rz": 0.028, "ex": ex_a, "ez": ez_a, "j": (fore_b, hand_b, 0, 0), "w": (0.65, 0.35, 0, 0)},
            {"c": (side * 0.635, 1.375, 0.002), "rx": 0.020, "rz": 0.033, "ex": ex_a, "ez": ez_a, "j": (hand_b, fore_b, 0, 0), "w": (0.85, 0.15, 0, 0)},
            {"c": (side * 0.680, 1.374, 0.004), "rx": 0.016, "rz": 0.034, "ex": ex_a, "ez": ez_a, "j": (hand_b, 0, 0, 0), "w": (1, 0, 0, 0)},
            {"c": (side * 0.725, 1.372, 0.004), "rx": 0.009, "rz": 0.024, "ex": ex_a, "ez": ez_a, "j": (hand_b, 0, 0, 0), "w": (1, 0, 0, 0)},
        ]
        add_loft(p_skin, arm_rings, radial_segs=18, cap_end=True)
        add_ellipsoid(p_skin, (side * 0.648, 1.384, 0.034), (0.025, 0.010, 0.010), (hand_b, 0, 0, 0), segs_u=10, segs_v=8)

        for b_i, bx in enumerate((0.556, 0.568, 0.580, 0.592)):
            target_p = p_gold if (b_i % 2 == 0) else p_bangle
            add_torus(target_p, (side * bx, 1.375, 0.0), 0.031, 0.0042, "x", (fore_b, 0, 0, 0), segs_maj=18, segs_min=8)

    # ------------------------------------------------------------------
    # 5. Draped Saree Skirt with Deep Front Kuchi Pleats & Soft Cloth Waves
    # ------------------------------------------------------------------
    def skirt_skin(ang, pos):
        px, py, _ = pos
        lr = max(0.0, min(1.0, (0.5 + 0.5 * math.cos(ang) - 0.5) * 1.4 + 0.5))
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
        front_dist = abs(math.atan2(math.sin(ang - math.pi * 0.5), math.cos(ang - math.pi * 0.5)))
        if front_dist < 0.55:
            env = math.cos(front_dist / 0.55 * math.pi * 0.5)
            return 0.095 * env * math.sin((ang - math.pi * 0.5) * 20.0)
        # Subtle side hip/drape folds
        return 0.018 * math.sin(ang * 7.0 + r_i * 0.45)

    skirt_profile = [
        (0.996, 0.116, 0.090, 0.02),
        (0.950, 0.140, 0.108, 0.09),
        (0.860, 0.165, 0.125, 0.22),
        (0.750, 0.163, 0.123, 0.36),
        (0.620, 0.156, 0.118, 0.50),
        (0.490, 0.148, 0.112, 0.64),
        (0.350, 0.151, 0.115, 0.78),
        (0.210, 0.158, 0.122, 0.90),
        (0.088, 0.168, 0.130, 0.98),
    ]
    skirt_rings = [
        {"c": (0.0, y, 0.002), "rx": rx, "rz": rz, "v": v_uv, "skin": skirt_skin, "u_fn": lambda a, f: f * 2.0}
        for (y, rx, rz, v_uv) in skirt_profile
    ]
    add_loft(p_saree, skirt_rings, radial_segs=48, pleat_fn=kuchi_pleats)

    # Gold Waist Trim & Lower Zari Paar
    add_loft(
        p_gold,
        [
            {"c": (0.0, 0.998, 0.002), "rx": 0.118, "rz": 0.092, "skin": skirt_skin},
            {"c": (0.0, 0.974, 0.002), "rx": 0.126, "rz": 0.098, "skin": skirt_skin},
        ],
        radial_segs=42,
    )
    add_loft(
        p_gold,
        [
            {"c": (0.0, 0.142, 0.002), "rx": 0.164, "rz": 0.126, "skin": skirt_skin},
            {"c": (0.0, 0.085, 0.002), "rx": 0.171, "rz": 0.132, "skin": skirt_skin},
        ],
        radial_segs=48,
        pleat_fn=kuchi_pleats,
    )

    # ------------------------------------------------------------------
    # 6. Body-Hugging Pleated Aanchal / Pallu (Tucked flush at right waist!)
    # ------------------------------------------------------------------
    pallu_pts = [
        # Starts snugly tucked at waist seam (no floating corner!) -> wraps diagonally across bust -> over left shoulder -> back pleats
        ((-0.072, 0.986, 0.082), (0.048, -0.025, 0.036), (0.0, 0.0, 0.010), (HIPS, SP, 0, 0), (0.75, 0.25, 0, 0)),
        ((-0.032, 1.065, 0.092), (0.068, -0.038, 0.026), (0.0, 0.0, 0.010), (SP, SP1, 0, 0), (0.7, 0.3, 0, 0)),
        ((0.020, 1.175, 0.104), (0.082, -0.046, 0.008), (0.0, 0.008, 0.010), (SP1, SP2, 0, 0), (0.6, 0.4, 0, 0)),
        ((0.078, 1.285, 0.114), (0.076, -0.038, -0.012), (0.0, 0.016, 0.010), (SP2, L_SH, 0, 0), (0.7, 0.3, 0, 0)),
        ((0.122, 1.380, 0.084), (0.065, -0.014, -0.032), (0.0, 0.018, 0.008), (L_SH, SP2, 0, 0), (0.65, 0.35, 0, 0)),
        ((0.128, 1.438, 0.010), (0.060, 0.000, -0.008), (0.0, 0.016, 0.000), (L_SH, SP2, 0, 0), (0.65, 0.35, 0, 0)),
        ((0.122, 1.380, -0.074), (0.066, 0.008, 0.028), (0.0, 0.010, -0.010), (L_SH, SP2, 0, 0), (0.5, 0.5, 0, 0)),
        ((0.115, 1.230, -0.102), (0.088, 0.006, 0.012), (0.0, 0.0, -0.010), (SP2, SP1, 0, 0), (0.7, 0.3, 0, 0)),
        ((0.108, 1.030, -0.112), (0.108, 0.002, 0.008), (0.0, 0.0, -0.010), (SP1, SP, 0, 0), (0.6, 0.4, 0, 0)),
        ((0.102, 0.820, -0.130), (0.124, 0.000, 0.005), (0.0, 0.0, -0.010), (SP, HIPS, 0, 0), (0.4, 0.6, 0, 0)),
    ]
    pallu_strips = 14
    p_rows = []
    for k, (cp, wt, tn, jv, wv) in enumerate(pallu_pts):
        v_uv = 0.05 + 0.90 * (k / (len(pallu_pts) - 1))
        row = []
        for s in range(pallu_strips + 1):
            frac = (s / pallu_strips) * 2.0 - 1.0
            # Soft longitudinal cloth pleats across the draped pallu
            fold = 0.45 * math.cos(frac * math.pi * 4.0) + (1.0 - frac * frac) * 0.85
            px = cp[0] + wt[0] * frac + tn[0] * fold
            py = cp[1] + wt[1] * frac + tn[1] * fold
            pz = cp[2] + wt[2] * frac + tn[2] * fold
            row.append(p_saree.add_vertex((px, py, pz), (0.5 + 0.45 * frac, v_uv), jv, wv))
        p_rows.append((tn, row))

    for k in range(len(p_rows) - 1):
        tn, r0 = p_rows[k]
        _, r1 = p_rows[k + 1]
        for s in range(pallu_strips):
            p_saree.add_tri(r0[s], r1[s], r1[s + 1], tn)
            p_saree.add_tri(r0[s], r1[s + 1], r0[s + 1], tn)

    for edge_s in (-1.0, 1.0):
        edge_rows = []
        for cp, wt, tn, jv, wv in pallu_pts:
            f0, f1 = edge_s * 0.86, edge_s * 1.02
            p0 = (cp[0] + wt[0] * f0 + tn[0] * 0.35, cp[1] + wt[1] * f0 + tn[1] * 0.35, cp[2] + wt[2] * f0 + tn[2] * 0.35)
            p1 = (cp[0] + wt[0] * f1 + tn[0] * 0.10, cp[1] + wt[1] * f1 + tn[1] * 0.10, cp[2] + wt[2] * f1 + tn[2] * 0.10)
            edge_rows.append((tn, p_gold.add_vertex(p0, (0, 0), jv, wv), p_gold.add_vertex(p1, (1, 0), jv, wv)))
        for k in range(len(edge_rows) - 1):
            tn, a0, a1 = edge_rows[k]
            _, b0, b1 = edge_rows[k + 1]
            p_gold.add_tri(a0, b0, b1, tn)
            p_gold.add_tri(a0, b1, a1, tn)

    # ------------------------------------------------------------------
    # 7. Lower Ankles, Golden Nupur & Sandals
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
        add_torus(p_gold, (lx, 0.082, 0.0), 0.032, 0.004, "y", (ft_b, 0, 0, 0), segs_maj=16, segs_min=6)

        foot_rings = [
            {"c": (lx, 0.036, -0.020), "rx": 0.032, "rz": 0.028, "ex": (1, 0, 0), "ez": (0, 1, 0), "j": (ft_b, 0, 0, 0), "w": (1, 0, 0, 0)},
            {"c": (lx, 0.028, 0.045), "rx": 0.036, "rz": 0.022, "ex": (1, 0, 0), "ez": (0, 1, 0), "j": (ft_b, 0, 0, 0), "w": (1, 0, 0, 0)},
            {"c": (lx, 0.022, 0.118), "rx": 0.033, "rz": 0.016, "ex": (1, 0, 0), "ez": (0, 1, 0), "j": (ft_b, 0, 0, 0), "w": (1, 0, 0, 0)},
        ]
        add_loft(p_skin, foot_rings, radial_segs=14, cap_start=True, cap_end=True)

        sole_rings = [
            {"c": (lx, 0.008, -0.030), "rx": 0.036, "rz": 0.008, "ex": (1, 0, 0), "ez": (0, 1, 0), "j": (ft_b, 0, 0, 0), "w": (1, 0, 0, 0)},
            {"c": (lx, 0.008, 0.050), "rx": 0.041, "rz": 0.008, "ex": (1, 0, 0), "ez": (0, 1, 0), "j": (ft_b, 0, 0, 0), "w": (1, 0, 0, 0)},
            {"c": (lx, 0.008, 0.132), "rx": 0.036, "rz": 0.007, "ex": (1, 0, 0), "ez": (0, 1, 0), "j": (ft_b, 0, 0, 0), "w": (1, 0, 0, 0)},
        ]
        add_loft(p_sandal, sole_rings, radial_segs=14, cap_start=True, cap_end=True)
        add_torus(p_gold, (lx, 0.026, 0.068), 0.035, 0.005, "z", (ft_b, 0, 0, 0), segs_maj=14, segs_min=6)

    active_prims = [pr for pr in prims if len(pr.indices) > 0]
    mesh_node_idx = len(nodes) + 1
    skel_root_idx = len(nodes)
    nodes.append({"name": "SkeletonRoot", "children": [0, mesh_node_idx]})
    nodes.append({"name": "JorinaBody", "mesh": 0, "skin": 0})
    skins = [{"name": "JorinaSkin", "joints": list(range(len(joint_defs))), "ibm": ibms, "skeleton": 0}]
    meshes = [{"name": "JorinaMesh", "primitives": active_prims}]
    build_glb(nodes, meshes, materials, textures, images, skins=skins, root_nodes=[skel_root_idx], out_path=out_path)


# ---------------------------------------------------------------------------
# Build Detailed Desi Jharu (jharu.glb) with Straw Normal Map
# ---------------------------------------------------------------------------
def build_jharu(out_path: str) -> None:
    straw_alb, straw_nrm = make_straw_textures()
    images = [straw_alb, straw_nrm]
    textures = [{"sampler": 0, "source": 0}, {"sampler": 0, "source": 1}]
    materials = [
        {"name": "BambooHandleMat", "pbrMetallicRoughness": {"baseColorFactor": lin_rgb(0.46, 0.28, 0.14), "metallicFactor": 0.05, "roughnessFactor": 0.64}},
        {"name": "JharuBindingMat", "pbrMetallicRoughness": {"baseColorFactor": lin_rgb(0.78, 0.12, 0.20), "metallicFactor": 0.08, "roughnessFactor": 0.56}},
        {"name": "JharuGoldRingMat", "pbrMetallicRoughness": {"baseColorFactor": lin_rgb(0.92, 0.74, 0.22), "metallicFactor": 0.65, "roughnessFactor": 0.28}},
        {
            "name": "JharuStrawMat",
            "pbrMetallicRoughness": {"baseColorTexture": {"index": 0}, "baseColorFactor": [1, 1, 1, 1], "metallicFactor": 0.0, "roughnessFactor": 0.78},
            "normalTexture": {"index": 1, "scale": 1.1},
        },
    ]

    prims = [PrimitiveData(i, skinned=False) for i in range(4)]
    p_bamboo, p_bind, p_ring, p_straw = prims
    ex_b, ez_b = (0.0, 1.0, 0.0), (0.0, 0.0, 1.0)

    handle_rings = [
        {"c": (-0.24, 0.0, 0.0), "rx": 0.020, "rz": 0.020, "ex": ex_b, "ez": ez_b, "j": (0, 0, 0, 0), "w": (1, 0, 0, 0)},
        {"c": (-0.10, 0.0, 0.0), "rx": 0.017, "rz": 0.017, "ex": ex_b, "ez": ez_b, "j": (0, 0, 0, 0), "w": (1, 0, 0, 0)},
        {"c": (0.00, 0.0, 0.0), "rx": 0.018, "rz": 0.018, "ex": ex_b, "ez": ez_b, "j": (0, 0, 0, 0), "w": (1, 0, 0, 0)},
        {"c": (0.14, 0.0, 0.0), "rx": 0.021, "rz": 0.021, "ex": ex_b, "ez": ez_b, "j": (0, 0, 0, 0), "w": (1, 0, 0, 0)},
    ]
    add_loft(p_bamboo, handle_rings, radial_segs=16, cap_start=True, cap_end=True)

    collar_rings = [
        {"c": (0.10, 0.0, 0.0), "rx": 0.023, "rz": 0.022, "ex": ex_b, "ez": ez_b, "j": (0, 0, 0, 0), "w": (1, 0, 0, 0)},
        {"c": (0.18, 0.0, 0.0), "rx": 0.036, "rz": 0.032, "ex": ex_b, "ez": ez_b, "j": (0, 0, 0, 0), "w": (1, 0, 0, 0)},
        {"c": (0.28, 0.0, 0.0), "rx": 0.048, "rz": 0.038, "ex": ex_b, "ez": ez_b, "j": (0, 0, 0, 0), "w": (1, 0, 0, 0)},
    ]
    add_loft(p_bind, collar_rings, radial_segs=20, cap_start=True)
    add_torus(p_ring, (-0.235, 0.0, 0.0), 0.021, 0.005, "x", (0, 0, 0, 0), segs_maj=16, segs_min=8)
    add_torus(p_ring, (0.13, 0.0, 0.0), 0.026, 0.005, "x", (0, 0, 0, 0), segs_maj=16, segs_min=8)
    add_torus(p_ring, (0.21, 0.0, 0.0), 0.040, 0.005, "x", (0, 0, 0, 0), segs_maj=18, segs_min=8)
    add_torus(p_ring, (0.275, 0.0, 0.0), 0.048, 0.0055, "x", (0, 0, 0, 0), segs_maj=20, segs_min=8)

    fan_rings = [
        {"c": (0.26, 0.0, 0.0), "rx": 0.044, "rz": 0.034, "ex": ex_b, "ez": ez_b, "v": 0.0, "j": (0, 0, 0, 0), "w": (1, 0, 0, 0)},
        {"c": (0.42, 0.0, 0.0), "rx": 0.072, "rz": 0.048, "ex": ex_b, "ez": ez_b, "v": 0.35, "j": (0, 0, 0, 0), "w": (1, 0, 0, 0)},
        {"c": (0.60, 0.0, 0.0), "rx": 0.112, "rz": 0.058, "ex": ex_b, "ez": ez_b, "v": 0.72, "j": (0, 0, 0, 0), "w": (1, 0, 0, 0)},
        {"c": (0.74, 0.0, 0.0), "rx": 0.140, "rz": 0.062, "ex": ex_b, "ez": ez_b, "v": 1.0, "j": (0, 0, 0, 0), "w": (1, 0, 0, 0)},
    ]
    add_loft(p_straw, fan_rings, radial_segs=28, cap_end=True, pleat_fn=lambda ang, ri, nr: 0.12 * (ri / max(1, nr - 1)) * math.sin(ang * 14.0))

    for i in range(42):
        ang = (i / 42.0) * math.tau
        ca, sa = math.cos(ang), math.sin(ang)
        len_var = 0.72 + 0.06 * math.sin(i * 2.7)
        splay_y, splay_z = 0.145 * ca, 0.064 * sa
        tuft_rings = [
            {"c": (0.26, 0.035 * ca, 0.025 * sa), "rx": 0.007, "rz": 0.007, "ex": ex_b, "ez": ez_b, "v": 0.0, "j": (0, 0, 0, 0), "w": (1, 0, 0, 0)},
            {"c": (0.50, splay_y * 0.65, splay_z * 0.65), "rx": 0.0055, "rz": 0.0055, "ex": ex_b, "ez": ez_b, "v": 0.5, "j": (0, 0, 0, 0), "w": (1, 0, 0, 0)},
            {"c": (len_var, splay_y, splay_z), "rx": 0.0028, "rz": 0.0028, "ex": ex_b, "ez": ez_b, "v": 1.0, "j": (0, 0, 0, 0), "w": (1, 0, 0, 0)},
        ]
        add_loft(p_straw, tuft_rings, radial_segs=6, cap_end=True)

    nodes = [{"name": "JharuRoot", "mesh": 0}]
    meshes = [{"name": "JharuMesh", "primitives": prims}]
    build_glb(nodes, meshes, materials, textures, images, skins=None, root_nodes=[0], out_path=out_path)


if __name__ == "__main__":
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    build_jorina(os.path.join(root, "assets/models/characters/jorina.glb"))
    build_jharu(os.path.join(root, "assets/models/guns/jharu.glb"))
