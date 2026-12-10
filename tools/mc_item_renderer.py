"""Minecraft 1.21.1 software 3D item/block-entity icon rasterizer (32x32 RGBA)."""

from __future__ import annotations

import json
import math
from pathlib import Path
from typing import Dict, List, Optional, Tuple

from PIL import Image

RESCALE_22_5 = 1.0 / math.cos(math.pi / 8.0) - 1.0
RESCALE_45 = 1.0 / math.cos(math.pi / 4.0) - 1.0

# Minecraft Diffuse Colors for DyeColor.java (id / name -> (r, g, b))
DYE_DIFFUSE_RGB: Dict[str, Tuple[int, int, int]] = {
    "white": (0xF9, 0xFF, 0xFE),
    "orange": (0xF9, 0x80, 0x1D),
    "magenta": (0xC7, 0x4E, 0xBD),
    "light_blue": (0x3A, 0xB3, 0xDA),
    "yellow": (0xFE, 0xD8, 0x3D),
    "lime": (0x80, 0xC7, 0x1F),
    "pink": (0xF3, 0x8B, 0xAA),
    "gray": (0x47, 0x4F, 0x52),
    "light_gray": (0x9D, 0x9D, 0x97),
    "cyan": (0x16, 0x9C, 0x9C),
    "purple": (0x89, 0x32, 0xB8),
    "blue": (0x3C, 0x44, 0xAA),
    "brown": (0x83, 0x54, 0x32),
    "green": (0x5E, 0x7C, 0x16),
    "red": (0xB0, 0x2E, 0x26),
    "black": (0x1D, 0x1D, 0x21),
}

# FaceInfo.java vertex corner ordering for box [x0..x1, y0..y1, z0..z1]
# Wait: each tuple lists (ix, iy, iz) where 0=min, 1=max
FACE_CORNERS = {
    "down": ((0, 0, 1), (0, 0, 0), (1, 0, 0), (1, 0, 1)),
    "up": ((0, 1, 0), (0, 1, 1), (1, 1, 1), (1, 1, 0)),
    "north": ((1, 1, 0), (1, 0, 0), (0, 0, 0), (0, 1, 0)),
    "south": ((0, 1, 1), (0, 0, 1), (1, 0, 1), (1, 1, 1)),
    "west": ((0, 1, 0), (0, 0, 0), (0, 0, 1), (0, 1, 1)),
    "east": ((1, 1, 1), (1, 0, 1), (1, 0, 0), (1, 1, 0)),
}

FACE_NORMALS = {
    "down": (0.0, -1.0, 0.0),
    "up": (0.0, 1.0, 0.0),
    "north": (0.0, 0.0, -1.0),
    "south": (0.0, 0.0, 1.0),
    "west": (-1.0, 0.0, 0.0),
    "east": (1.0, 0.0, 0.0),
}

# Vanilla GUI block default transforms (models/block/block.json)
DEFAULT_GUI_BLOCK_TRANSFORM = {
    "rotation": [30.0, 225.0, 0.0],
    "translation": [0.0, 0.0, 0.0],
    "scale": [0.625, 0.625, 0.625],
}

# MC Gui 3D light directions (approximate MC setupGui3DDiffuseLighting contrast)
_L0 = (-0.2, 1.0, 0.7)
_L0_LEN = math.sqrt(sum(c * c for c in _L0))
LIGHT0 = tuple(c / _L0_LEN for c in _L0)


Mat4 = List[List[float]]


def mat_ident() -> Mat4:
    return [
        [1.0, 0.0, 0.0, 0.0],
        [0.0, 1.0, 0.0, 0.0],
        [0.0, 0.0, 1.0, 0.0],
        [0.0, 0.0, 0.0, 1.0],
    ]


def mat_mul(a: Mat4, b: Mat4) -> Mat4:
    out = [[0.0] * 4 for _ in range(4)]
    for i in range(4):
        for j in range(4):
            out[i][j] = a[i][0] * b[0][j] + a[i][1] * b[1][j] + a[i][2] * b[2][j] + a[i][3] * b[3][j]
    return out


def mat_translate(tx: float, ty: float, tz: float) -> Mat4:
    m = mat_ident()
    m[0][3], m[1][3], m[2][3] = tx, ty, tz
    return m


def mat_scale(sx: float, sy: float, sz: float) -> Mat4:
    m = mat_ident()
    m[0][0], m[1][1], m[2][2] = sx, sy, sz
    return m


def mat_rot_x(deg: float) -> Mat4:
    r = math.radians(deg)
    c, s = math.cos(r), math.sin(r)
    return [[1.0, 0.0, 0.0, 0.0], [0.0, c, -s, 0.0], [0.0, s, c, 0.0], [0.0, 0.0, 0.0, 1.0]]


def mat_rot_y(deg: float) -> Mat4:
    r = math.radians(deg)
    c, s = math.cos(r), math.sin(r)
    return [[c, 0.0, s, 0.0], [0.0, 1.0, 0.0, 0.0], [-s, 0.0, c, 0.0], [0.0, 0.0, 0.0, 1.0]]


def mat_rot_z(deg: float) -> Mat4:
    r = math.radians(deg)
    c, s = math.cos(r), math.sin(r)
    return [[c, -s, 0.0, 0.0], [s, c, 0.0, 0.0], [0.0, 0.0, 1.0, 0.0], [0.0, 0.0, 0.0, 1.0]]


def mat_det3(m: Mat4) -> float:
    return (
        m[0][0] * (m[1][1] * m[2][2] - m[1][2] * m[2][1])
        - m[0][1] * (m[1][0] * m[2][2] - m[1][2] * m[2][0])
        + m[0][2] * (m[1][0] * m[2][1] - m[1][1] * m[2][0])
    )


def xform_point(m: Mat4, p: Tuple[float, float, float]) -> Tuple[float, float, float]:
    x, y, z = p
    return (
        m[0][0] * x + m[0][1] * y + m[0][2] * z + m[0][3],
        m[1][0] * x + m[1][1] * y + m[1][2] * z + m[1][3],
        m[2][0] * x + m[2][1] * y + m[2][2] * z + m[2][3],
    )


def gui_transform_matrix(disp: dict) -> Mat4:
    """Build ItemTransform.apply GUI matrix around block center (0.5, 0.5, 0.5)."""
    rot = disp.get("rotation", [0.0, 0.0, 0.0])
    trans = disp.get("translation", [0.0, 0.0, 0.0])
    scale = disp.get("scale", [1.0, 1.0, 1.0])
    # JOML Quaternion.rotationXYZ(rx, ry, rz) == Rx(rx) * Ry(ry) * Rz(rz)
    m = mat_translate(trans[0] * 0.0625, trans[1] * 0.0625, trans[2] * 0.0625)
    m = mat_mul(m, mat_rot_x(rot[0]))
    m = mat_mul(m, mat_rot_y(rot[1]))
    m = mat_mul(m, mat_rot_z(rot[2]))
    m = mat_mul(m, mat_scale(scale[0], scale[1], scale[2]))
    m = mat_mul(m, mat_translate(-0.5, -0.5, -0.5))
    return m


def _tex_has_translucent_alpha(im: Image.Image, u0: float, v0: float, u1: float, v1: float) -> bool:
    """Detect intermediate alpha (1..254) inside the face UV box."""
    w, h = im.size
    x0 = max(0, min(w - 1, int(math.floor(min(u0, u1) * w))))
    x1 = max(x0 + 1, min(w, int(math.ceil(max(u0, u1) * w))))
    y0 = max(0, min(h - 1, int(math.floor(min(v0, v1) * h))))
    y1 = max(y0 + 1, min(h, int(math.ceil(max(v0, v1) * h))))
    px = im.load()
    for py in range(y0, y1):
        for px_x in range(x0, x1):
            a = px[px_x, py][3]
            if 0 < a < 255:
                return True
    return False


def _directional_shade(nx: float, ny: float, nz: float, gui_light: str) -> float:
    """Compute crisp Minecraft-like GUI face shade multiplier from camera-space normal."""
    if gui_light == "front":
        return 0.90 + 0.10 * max(0.0, nz)
    if ny > 0.55:
        return 1.00
    if ny < -0.55:
        return 0.62
    # In standard block GUI, right-side face (+X in cam) vs left-side face (-X in cam)
    if nx < -0.2:
        return 0.78
    if nx > 0.2:
        return 0.90
    return 0.85


def rasterize_quads(quads: List[dict], size: int = 64, gui_light: str = "side") -> Image.Image:
    """Rasterize 3D quads (camera-space coords around origin in [-0.5..0.5]) into RGBA."""
    buf_r = [0.0] * (size * size)
    buf_g = [0.0] * (size * size)
    buf_b = [0.0] * (size * size)
    buf_a = [0.0] * (size * size)
    zbuf = [-1e9] * (size * size)

    opaque_quads = [q for q in quads if not q["translucent"]]
    trans_quads = [q for q in quads if q["translucent"]]
    trans_quads.sort(key=lambda q: sum(v[2] for v in q["verts"]) * 0.25)

    def draw_quad(q: dict, is_trans: bool) -> None:
        v0, v1, v2, v3 = q["verts"]
        # Screen coords: X right (-0.5..+0.5 -> 0..size), Y up (+0.5..-0.5 -> 0..size)
        sx0, sy0, sz0 = (v0[0] + 0.5) * size, (0.5 - v0[1]) * size, v0[2]
        sx1, sy1, sz1 = (v1[0] + 0.5) * size, (0.5 - v1[1]) * size, v1[2]
        sx2, sy2, sz2 = (v2[0] + 0.5) * size, (0.5 - v2[1]) * size, v2[2]
        sx3, sy3, sz3 = (v3[0] + 0.5) * size, (0.5 - v3[1]) * size, v3[2]

        # 3D screen-space normal via (v1-v0) x (v2-v0)
        e1x, e1y, e1z = v1[0] - v0[0], v1[1] - v0[1], v1[2] - v0[2]
        e2x, e2y, e2z = v2[0] - v0[0], v2[1] - v0[1], v2[2] - v0[2]
        cnx = e1y * e2z - e1z * e2y
        cny = e1z * e2x - e1x * e2z
        cnz = e1x * e2y - e1y * e2x
        nlen = math.sqrt(cnx * cnx + cny * cny + cnz * cnz)
        if nlen < 1e-8:
            return
        cnx /= nlen
        cny /= nlen
        cnz /= nlen
        if q.get("flip_normal"):
            cnx, cny, cnz = -cnx, -cny, -cnz

        if cnz <= -1e-4:
            if not q.get("double_sided"):
                return
            cnx, cny, cnz = -cnx, -cny, -cnz

        # Parallelogram basis in screen XY: p = p0 + a*(p1-p0) + b*(p3-p0)
        d1x, d1y = sx1 - sx0, sy1 - sy0
        d3x, d3y = sx3 - sx0, sy3 - sy0
        det = d1x * d3y - d1y * d3x
        if abs(det) < 1e-6:
            return
        inv_det = 1.0 / det

        min_px = max(0, int(math.floor(min(sx0, sx1, sx2, sx3))))
        max_px = min(size - 1, int(math.ceil(max(sx0, sx1, sx2, sx3))))
        min_py = max(0, int(math.floor(min(sy0, sy1, sy2, sy3))))
        max_py = min(size - 1, int(math.ceil(max(sy0, sy1, sy2, sy3))))

        im = q["image"]
        iw, ih = im.size
        px_data = im.load()
        uv0, uv1, uv3 = q["uvs"][0], q["uvs"][1], q["uvs"][3]
        du1, dv1 = uv1[0] - uv0[0], uv1[1] - uv0[1]
        du3, dv3 = uv3[0] - uv0[0], uv3[1] - uv0[1]
        dz1, dz3 = sz1 - sz0, sz3 - sz0

        shade = _directional_shade(cnx, cny, cnz, gui_light) if q.get("shade", True) else 1.0
        tr, tg, tb = q.get("tint", (255, 255, 255))
        mr = shade * (tr / 255.0)
        mg = shade * (tg / 255.0)
        mb = shade * (tb / 255.0)

        eps = 1e-3
        for py in range(min_py, max_py + 1):
            ry = (py + 0.5) - sy0
            row_off = py * size
            for px_x in range(min_px, max_px + 1):
                rx = (px_x + 0.5) - sx0
                a = (rx * d3y - ry * d3x) * inv_det
                if a < -eps or a > 1.0 + eps:
                    continue
                b = (d1x * ry - d1y * rx) * inv_det
                if b < -eps or b > 1.0 + eps:
                    continue
                z = sz0 + a * dz1 + b * dz3
                idx = row_off + px_x
                if z < zbuf[idx] - 1e-5:
                    continue
                ac = 0.0 if a < 0.0 else (1.0 if a > 1.0 else a)
                bc = 0.0 if b < 0.0 else (1.0 if b > 1.0 else b)
                u = uv0[0] + ac * du1 + bc * du3
                v = uv0[1] + ac * dv1 + bc * dv3
                tx = int(math.floor(u * iw))
                ty = int(math.floor(v * ih))
                if tx < 0:
                    tx = 0
                elif tx >= iw:
                    tx = iw - 1
                if ty < 0:
                    ty = 0
                elif ty >= ih:
                    ty = ih - 1
                sr, sg, sb, sa = px_data[tx, ty]
                if not is_trans:
                    if sa < 128:
                        continue
                    zbuf[idx] = z
                    buf_r[idx] = sr * mr
                    buf_g[idx] = sg * mg
                    buf_b[idx] = sb * mb
                    buf_a[idx] = 255.0
                else:
                    if sa <= 1:
                        continue
                    alpha = sa / 255.0
                    inv_a = 1.0 - alpha
                    sr_f, sg_f, sb_f = sr * mr, sg * mg, sb * mb
                    if buf_a[idx] <= 0.0:
                        buf_r[idx] = sr_f
                        buf_g[idx] = sg_f
                        buf_b[idx] = sb_f
                        buf_a[idx] = sa
                    else:
                        out_a = alpha + (buf_a[idx] / 255.0) * inv_a
                        if out_a > 1e-5:
                            dst_w = (buf_a[idx] / 255.0) * inv_a
                            buf_r[idx] = (sr_f * alpha + buf_r[idx] * dst_w) / out_a
                            buf_g[idx] = (sg_f * alpha + buf_g[idx] * dst_w) / out_a
                            buf_b[idx] = (sb_f * alpha + buf_b[idx] * dst_w) / out_a
                            buf_a[idx] = out_a * 255.0

    for q in opaque_quads:
        draw_quad(q, False)
    for q in trans_quads:
        draw_quad(q, True)

    out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    opx = out.load()
    for py in range(size):
        row_off = py * size
        for px_x in range(size):
            idx = row_off + px_x
            a = int(round(buf_a[idx]))
            if a > 0:
                r = max(0, min(255, int(round(buf_r[idx]))))
                g = max(0, min(255, int(round(buf_g[idx]))))
                b = max(0, min(255, int(round(buf_b[idx]))))
                opx[px_x, py] = (r, g, b, max(0, min(255, a)))
    return out


# ---------------- JSON Block Model Chain & Quads ----------------

def load_raw_model_chain(models_root: Path, rel: str):
    """Resolve JSON model parent chain without losing elements/display/uvs."""
    cur = rel.removeprefix("minecraft:")
    seen = set()
    tex: Dict[str, str] = {}
    elements = None
    display: Dict[str, dict] = {}
    gui_light: Optional[str] = None
    parents: List[str] = []

    while cur:
        if "/" not in cur and not (models_root / f"{cur}.json").exists() and (models_root / f"block/{cur}.json").exists():
            cur = f"block/{cur}"
        canon = cur.removeprefix("block/")
        if cur in seen or canon in seen:
            break
        seen.add(cur)
        seen.add(canon)
        p = models_root / f"{cur}.json"
        if not p.exists():
            break
        parents.append(cur)
        m = json.loads(p.read_text(encoding="utf-8"), strict=False)
        for k, v in m.get("textures", {}).items():
            tex.setdefault(k, v)
        if elements is None and "elements" in m:
            elements = m["elements"]
        for k, v in m.get("display", {}).items():
            display.setdefault(k, v)
        if gui_light is None and "gui_light" in m:
            gui_light = m["gui_light"]
        nxt = m.get("parent")
        if not nxt:
            break
        nxt = nxt.removeprefix("minecraft:")
        if nxt in ("builtin/generated", "builtin/entity"):
            parents.append(nxt)
            break
        if "/" not in nxt and not (models_root / f"{nxt}.json").exists() and (models_root / f"block/{nxt}.json").exists():
            nxt = f"block/{nxt}"
        if nxt in seen or nxt.removeprefix("block/") in seen:
            break
        cur = nxt

    # Resolve #var indirections
    for k in list(tex):
        v = tex[k]
        for _ in range(10):
            if isinstance(v, str) and v.startswith("#"):
                v = tex.get(v[1:], v)
            else:
                break
        if isinstance(v, str):
            tex[k] = v.removeprefix("minecraft:")
    return parents, tex, elements, display, gui_light or "side"


def _apply_elem_rotation(p: Tuple[float, float, float], rot_def: Optional[dict]) -> Tuple[float, float, float]:
    if not rot_def:
        return p
    ox, oy, oz = (c / 16.0 for c in rot_def["origin"])
    axis = rot_def["axis"]
    angle = float(rot_def["angle"])
    rescale = bool(rot_def.get("rescale", False))

    dx, dy, dz = p[0] - ox, p[1] - oy, p[2] - oz
    rad = math.radians(angle)
    c, s = math.cos(rad), math.sin(rad)
    if axis == "x":
        ry = dy * c - dz * s
        rz = dy * s + dz * c
        rx = dx
        sx, sy, sz = 0.0, 1.0, 1.0
    elif axis == "y":
        rx = dx * c + dz * s
        rz = -dx * s + dz * c
        ry = dy
        sx, sy, sz = 1.0, 0.0, 1.0
    else:  # z
        rx = dx * c - dy * s
        ry = dx * s + dy * c
        rz = dz
        sx, sy, sz = 1.0, 1.0, 0.0

    if rescale:
        f = RESCALE_22_5 if abs(abs(angle) - 22.5) < 0.01 else RESCALE_45
        rx *= sx * f + 1.0
        ry *= sy * f + 1.0
        rz *= sz * f + 1.0

    return (rx + ox, ry + oy, rz + oz)


def _default_uv_by_face(fr: List[float], to: List[float], face_name: str) -> List[float]:
    fx, fy, fz = fr
    tx, ty, tz = to
    if face_name == "down":
        return [fx, 16.0 - tz, tx, 16.0 - fz]
    if face_name == "up":
        return [fx, fz, tx, tz]
    if face_name == "north":
        return [16.0 - tx, 16.0 - ty, 16.0 - fx, 16.0 - fy]
    if face_name == "south":
        return [fx, 16.0 - ty, tx, 16.0 - fy]
    if face_name == "west":
        return [fz, 16.0 - ty, tz, 16.0 - fy]
    return [16.0 - tz, 16.0 - ty, 16.0 - fz, 16.0 - fy]


def _face_uv_corners(uvs: List[float], rot_deg: int) -> List[Tuple[float, float]]:
    shift = (rot_deg // 90) % 4
    pts = []
    for i in range(4):
        idx = (i + shift) % 4
        u = uvs[0] if idx in (0, 1) else uvs[2]
        v = uvs[1] if idx in (0, 3) else uvs[3]
        pts.append((u / 16.0, v / 16.0))
    return pts


def resolve_item_tint(item_name: str, tint_index: int, colormaps: dict) -> Tuple[int, int, int]:
    """Match Minecraft 1.21.1 ItemColors.java for block items with tintindex."""
    if tint_index < 0:
        return (255, 255, 255)
    if item_name in ("grass_block", "short_grass", "tall_grass", "fern", "large_fern", "sugar_cane", "pink_petals"):
        return colormaps["grass"]
    if item_name == "spruce_leaves":
        return (0x61, 0x99, 0x61)
    if item_name == "birch_leaves":
        return (0x80, 0xA7, 0x55)
    if item_name == "mangrove_leaves":
        return (0x92, 0xC6, 0x48)
    if item_name in ("oak_leaves", "jungle_leaves", "acacia_leaves", "dark_oak_leaves"):
        return (0x48, 0xB5, 0x18)
    if item_name == "vine":
        return (0x48, 0xB5, 0x18)
    if item_name == "lily_pad":
        return (0x0B, 0x61, 0x38)
    return (255, 255, 255)


def render_json_item_model(
    models_root: Path,
    open_png_rgba,
    tex_exists,
    item_name: str,
    colormaps: dict,
    size: int = 64,
) -> Optional[Image.Image]:
    """Render any JSON elements-based Minecraft item model into a square RGBA icon."""
    _, tex_map, elements, display, gui_light = load_raw_model_chain(models_root, f"item/{item_name}")
    if not elements:
        return None
    disp_gui = display.get("gui", DEFAULT_GUI_BLOCK_TRANSFORM)
    cam_mat = gui_transform_matrix(disp_gui)
    flip_norm = mat_det3(cam_mat) < 0

    quads: List[dict] = []
    tex_cache: Dict[str, Image.Image] = {}

    for el in elements:
        fr = [float(c) for c in el["from"]]
        to = [float(c) for c in el["to"]]
        rot_def = el.get("rotation")
        shade = bool(el.get("shade", True))
        faces = el.get("faces", {})
        for fname, fdef in faces.items():
            if fname not in FACE_CORNERS:
                continue
            tref = fdef.get("texture", "")
            seen_t = set()
            while isinstance(tref, str):
                key = tref[1:] if tref.startswith("#") else tref
                if key in seen_t or (not tref.startswith("#") and key not in tex_map):
                    break
                if key not in tex_map:
                    break
                seen_t.add(key)
                tref = tex_map[key]
            trel = tref.removeprefix("minecraft:")
            if not trel or trel.startswith("#") or not tex_exists(trel):
                continue
            if trel not in tex_cache:
                raw_im = open_png_rgba(trel, frame0=True)
                if raw_im.width > 32 or raw_im.height > 32:
                    raw_im = raw_im.resize((min(32, raw_im.width), min(32, raw_im.height)), Image.BOX)
                tex_cache[trel] = raw_im
            im = tex_cache[trel]

            corners = FACE_CORNERS[fname]
            verts = []
            for ix, iy, iz in corners:
                px = (to[0] if ix else fr[0]) / 16.0
                py = (to[1] if iy else fr[1]) / 16.0
                pz = (to[2] if iz else fr[2]) / 16.0
                pr = _apply_elem_rotation((px, py, pz), rot_def)
                verts.append(xform_point(cam_mat, pr))

            uvs_raw = fdef.get("uv") or _default_uv_by_face(fr, to, fname)
            uvs = _face_uv_corners([float(u) for u in uvs_raw], int(fdef.get("rotation", 0)))
            tint_idx = int(fdef.get("tintindex", -1))
            tint = resolve_item_tint(item_name, tint_idx, colormaps)
            is_trans = _tex_has_translucent_alpha(im, uvs_raw[0] / 16.0, uvs_raw[1] / 16.0, uvs_raw[2] / 16.0, uvs_raw[3] / 16.0)
            quads.append({
                "verts": verts,
                "uvs": uvs,
                "image": im,
                "tint": tint,
                "shade": shade,
                "translucent": is_trans,
                "flip_normal": flip_norm,
                "double_sided": False,
            })

    if not quads:
        return None
    return rasterize_quads(quads, size=size, gui_light=gui_light)


# ---------------- Entity Model Part Box Helper ----------------

def _append_entity_box(
    quads: List[dict],
    pose: Mat4,
    im: Image.Image,
    tex_w: int,
    tex_h: int,
    u: int,
    v: int,
    ox: float,
    oy: float,
    oz: float,
    w: float,
    h: float,
    d: float,
    grow: float = 0.0,
    mirror: bool = False,
    tint: Tuple[int, int, int] = (255, 255, 255),
    shade: bool = True,
    faces_filter: Optional[set] = None,
) -> None:
    """Append ModelPart.Cube polygons identically to net.minecraft.client.model.geom.ModelPart.Cube."""
    x0, y0, z0 = ox - grow, oy - grow, oz - grow
    x1, y1, z1 = ox + w + grow, oy + h + grow, oz + d + grow
    if mirror:
        x0, x1 = x1, x0

    # 8 corners in ModelPart units (divided by 16 at compile)
    c19 = (x0 / 16.0, y0 / 16.0, z0 / 16.0)
    c20 = (x1 / 16.0, y0 / 16.0, z0 / 16.0)
    c21 = (x1 / 16.0, y1 / 16.0, z0 / 16.0)
    c22 = (x0 / 16.0, y1 / 16.0, z0 / 16.0)
    c23 = (x0 / 16.0, y0 / 16.0, z1 / 16.0)
    c24 = (x1 / 16.0, y0 / 16.0, z1 / 16.0)
    c25 = (x1 / 16.0, y1 / 16.0, z1 / 16.0)
    c26 = (x0 / 16.0, y1 / 16.0, z1 / 16.0)

    u0 = float(u)
    u1 = float(u + d)
    u2 = float(u + d + w)
    u3 = float(u + d + w + w)
    u4 = float(u + d + w + d)
    u5 = float(u + d + w + d + w)
    v0 = float(v)
    v1 = float(v + d)
    v2 = float(v + d + h)

    polys = [
        ("down", [c24, c23, c19, c20], u1, v0, u2, v1),
        ("up", [c21, c22, c26, c25], u2, v1, u3, v0),
        ("west", [c19, c23, c26, c22], u0, v1, u1, v2),
        ("north", [c20, c19, c22, c21], u1, v1, u2, v2),
        ("east", [c24, c20, c21, c25], u2, v1, u4, v2),
        ("south", [c23, c24, c25, c26], u4, v1, u5, v2),
    ]
    flip_norm = mat_det3(pose) < 0

    for fname, verts_raw, pu0, pv0, pu1, pv1 in polys:
        if faces_filter and fname not in faces_filter:
            continue
        uvs = [
            (pu1 / tex_w, pv0 / tex_h),
            (pu0 / tex_w, pv0 / tex_h),
            (pu0 / tex_w, pv1 / tex_h),
            (pu1 / tex_w, pv1 / tex_h),
        ]
        verts = list(verts_raw)
        if mirror:
            verts.reverse()
            uvs.reverse()
        xverts = [xform_point(pose, vt) for vt in verts]
        # Safe clamp UV rect check
        cu0, cu1 = max(0.0, min(pu0, pu1) / tex_w), min(1.0, max(pu0, pu1) / tex_w)
        cv0, cv1 = max(0.0, min(pv0, pv1) / tex_h), min(1.0, max(pv0, pv1) / tex_h)
        is_trans = _tex_has_translucent_alpha(im, cu0, cv0, cu1, cv1) if (cu1 > cu0 and cv1 > cv0) else False
        quads.append({
            "verts": xverts,
            "uvs": uvs,
            "image": im,
            "tint": tint,
            "shade": shade,
            "translucent": is_trans,
            "flip_normal": flip_norm,
            "double_sided": (w == 0 or h == 0 or d == 0),
        })


def render_builtin_entity_icon(
    models_root: Path,
    open_png_rgba,
    item_name: str,
    size: int = 64,
) -> Optional[Image.Image]:
    """Render builtin/entity item models faithfully to BlockEntityWithoutLevelRenderer."""
    _, _, _, display, gui_light = load_raw_model_chain(models_root, f"item/{item_name}")
    disp_gui = display.get("gui", DEFAULT_GUI_BLOCK_TRANSFORM)
    cam = gui_transform_matrix(disp_gui)

    # ---- 1. Banners (16 colors) ----
    if item_name.endswith("_banner"):
        col = item_name[: -len("_banner")]
        tint = DYE_DIFFUSE_RGB.get(col, (255, 255, 255))
        base_im = open_png_rgba("entity/banner_base", frame0=False)
        flag_im = open_png_rgba("entity/banner/base", frame0=False)
        # BannerRenderer: translate(0.5,0.5,0.5), scale(2/3,-2/3,-2/3)
        p = mat_mul(cam, mat_translate(0.5, 0.5, 0.5))
        p = mat_mul(p, mat_scale(2.0 / 3.0, -2.0 / 3.0, -2.0 / 3.0))
        quads: List[dict] = []
        _append_entity_box(quads, p, base_im, 64, 64, 44, 0, -1, -30, -1, 2, 42, 2)
        _append_entity_box(quads, p, base_im, 64, 64, 0, 42, -10, -32, -1, 20, 2, 2)
        # Flag has PartPose.offset(0, -32, 0), xRot ~ -0.45 deg
        p_flag = mat_mul(p, mat_translate(0.0, -32.0 / 16.0, 0.0))
        _append_entity_box(quads, p_flag, flag_im, 64, 64, 0, 0, -10, 0, -2, 20, 40, 1, tint=tint)
        return rasterize_quads(quads, size=size, gui_light=gui_light)

    # ---- 2. Skulls & Heads (7 types) ----
    skull_textures = {
        "skeleton_skull": ("entity/skeleton/skeleton", 64, 32),
        "wither_skeleton_skull": ("entity/skeleton/wither_skeleton", 64, 32),
        "zombie_head": ("entity/zombie/zombie", 64, 64),
        "player_head": ("entity/player/wide/steve", 64, 64),
        "creeper_head": ("entity/creeper/creeper", 64, 32),
    }
    if item_name in skull_textures:
        trel, tw, th = skull_textures[item_name]
        im = open_png_rgba(trel, frame0=False)
        # SkullBlockRenderer: translate(0.5,0,0.5), scale(-1,-1,1), yRot=180
        p = mat_mul(cam, mat_translate(0.5, 0.0, 0.5))
        p = mat_mul(p, mat_scale(-1.0, -1.0, 1.0))
        p = mat_mul(p, mat_rot_y(180.0))
        quads = []
        _append_entity_box(quads, p, im, tw, th, 0, 0, -4, -8, -4, 8, 8, 8)
        if item_name == "player_head":
            _append_entity_box(quads, p, im, 64, 64, 32, 0, -4, -8, -4, 8, 8, 8, grow=0.25)
        return rasterize_quads(quads, size=size, gui_light=gui_light)

    if item_name == "dragon_head":
        im = open_png_rgba("entity/enderdragon/dragon", frame0=False)
        p = mat_mul(cam, mat_translate(0.5, 0.0, 0.5))
        p = mat_mul(p, mat_scale(-1.0, -1.0, 1.0))
        p = mat_mul(p, mat_rot_y(180.0))
        # DragonHeadModel: translate(0, -0.374375, 0), scale(0.75, 0.75, 0.75)
        p = mat_mul(p, mat_translate(0.0, -0.374375, 0.0))
        p = mat_mul(p, mat_scale(0.75, 0.75, 0.75))
        quads = []
        _append_entity_box(quads, p, im, 256, 256, 176, 44, -6, -1, -24, 12, 5, 16)
        _append_entity_box(quads, p, im, 256, 256, 112, 30, -8, -8, -10, 16, 16, 16)
        _append_entity_box(quads, p, im, 256, 256, 0, 0, -5, -12, -4, 2, 4, 6, mirror=True)
        _append_entity_box(quads, p, im, 256, 256, 112, 0, -5, -3, -22, 2, 2, 4, mirror=True)
        _append_entity_box(quads, p, im, 256, 256, 0, 0, 3, -12, -4, 2, 4, 6, mirror=False)
        _append_entity_box(quads, p, im, 256, 256, 112, 0, 3, -3, -22, 2, 2, 4, mirror=False)
        p_jaw = mat_mul(p, mat_translate(0.0, 4.0 / 16.0, -8.0 / 16.0))
        p_jaw = mat_mul(p_jaw, mat_rot_x(math.degrees(0.2)))
        _append_entity_box(quads, p_jaw, im, 256, 256, 176, 65, -6, 0, -16, 12, 4, 16)
        return rasterize_quads(quads, size=size, gui_light=gui_light)

    if item_name == "piglin_head":
        im = open_png_rgba("entity/piglin/piglin", frame0=False)
        p = mat_mul(cam, mat_translate(0.5, 0.0, 0.5))
        p = mat_mul(p, mat_scale(-1.0, -1.0, 1.0))
        p = mat_mul(p, mat_rot_y(180.0))
        quads = []
        _append_entity_box(quads, p, im, 64, 64, 0, 0, -5, -8, -4, 10, 8, 8)
        _append_entity_box(quads, p, im, 64, 64, 31, 1, -2, -4, -5, 4, 4, 1)
        _append_entity_box(quads, p, im, 64, 64, 2, 4, 2, -2, -5, 1, 2, 1)
        _append_entity_box(quads, p, im, 64, 64, 2, 0, -3, -2, -5, 1, 2, 1)
        p_le = mat_mul(p, mat_translate(4.5 / 16.0, -6.0 / 16.0, 0.0))
        p_le = mat_mul(p_le, mat_rot_z(-math.degrees(0.7)))
        _append_entity_box(quads, p_le, im, 64, 64, 51, 6, 0, 0, -2, 1, 5, 4)
        p_re = mat_mul(p, mat_translate(-4.5 / 16.0, -6.0 / 16.0, 0.0))
        p_re = mat_mul(p_re, mat_rot_z(math.degrees(0.7)))
        _append_entity_box(quads, p_re, im, 64, 64, 39, 6, -1, 0, -2, 1, 5, 4)
        return rasterize_quads(quads, size=size, gui_light=gui_light)

    # ---- 3. Conduit (6x6x6 shell) ----
    if item_name == "conduit":
        im = open_png_rgba("entity/conduit/base", frame0=False)
        p = mat_mul(cam, mat_translate(0.5, 0.5, 0.5))
        quads = []
        _append_entity_box(quads, p, im, 32, 16, 0, 0, -3, -3, -3, 6, 6, 6)
        return rasterize_quads(quads, size=size, gui_light=gui_light)

    # ---- 4. Decorated Pot ----
    if item_name == "decorated_pot":
        base_im = open_png_rgba("entity/decorated_pot/decorated_pot_base", frame0=False)
        side_im = open_png_rgba("entity/decorated_pot/decorated_pot_side", frame0=False)
        p = cam
        quads = []
        # Four 14x16 pot body faces [1..15, 0..16, 1..15], each sampling UV [1,0,15,16] of 16x16 side_im
        u0s, v0s, u1s, v1s = 1.0 / 16.0, 0.0, 15.0 / 16.0, 1.0
        uv_side = [(u0s, v0s), (u0s, v1s), (u1s, v1s), (u1s, v0s)]
        fx0, fz0, fy0 = 1.0 / 16.0, 1.0 / 16.0, 0.0
        fx1, fz1, fy1 = 15.0 / 16.0, 15.0 / 16.0, 1.0
        side_faces_3d = [
            [(fx1, fy1, fz0), (fx1, fy0, fz0), (fx0, fy0, fz0), (fx0, fy1, fz0)],  # north
            [(fx0, fy1, fz1), (fx0, fy0, fz1), (fx1, fy0, fz1), (fx1, fy1, fz1)],  # south
            [(fx0, fy1, fz0), (fx0, fy0, fz0), (fx0, fy0, fz1), (fx0, fy1, fz1)],  # west
            [(fx1, fy1, fz1), (fx1, fy0, fz1), (fx1, fy0, fz0), (fx1, fy1, fz0)],  # east
        ]
        flip_norm_pot = mat_det3(p) < 0
        for pts in side_faces_3d:
            quads.append({
                "verts": [xform_point(p, pt) for pt in pts],
                "uvs": uv_side,
                "image": side_im,
                "tint": (255, 255, 255),
                "shade": True,
                "translucent": False,
                "flip_normal": flip_norm_pot,
                "double_sided": False,
            })
        # Neck (8x3x8) + Lip (6x1x6) with PartPose.offsetAndRotation(0, 37, 16, PI, 0, 0)
        p_flip = mat_mul(p, mat_translate(0.0, 37.0 / 16.0, 16.0 / 16.0))
        p_flip = mat_mul(p_flip, mat_rot_x(180.0))
        _append_entity_box(quads, p_flip, base_im, 32, 32, 0, 0, 4, 17, 4, 8, 3, 8, grow=-0.1)
        _append_entity_box(quads, p_flip, base_im, 32, 32, 0, 5, 5, 20, 5, 6, 1, 6, grow=0.2)
        # Top cap at Y=16 (14x14 UV [0..14, 13..27] on 32x32 base_im)
        uv_cap = [(0.0, 13.0 / 32.0), (0.0, 27.0 / 32.0), (14.0 / 32.0, 27.0 / 32.0), (14.0 / 32.0, 13.0 / 32.0)]
        top_pts = [(fx0, 1.0, fz0), (fx0, 1.0, fz1), (fx1, 1.0, fz1), (fx1, 1.0, fz0)]
        quads.append({
            "verts": [xform_point(p, pt) for pt in top_pts],
            "uvs": uv_cap,
            "image": base_im,
            "tint": (255, 255, 255),
            "shade": True,
            "translucent": False,
            "flip_normal": flip_norm_pot,
            "double_sided": False,
        })
        return rasterize_quads(quads, size=size, gui_light=gui_light)

    # ---- 5. Shulker Boxes (17 colors) ----
    if item_name == "shulker_box" or item_name.endswith("_shulker_box"):
        col = item_name[: -len("_shulker_box")] if item_name != "shulker_box" else ""
        trel = f"entity/shulker/shulker_{col}" if col else "entity/shulker/shulker"
        im = open_png_rgba(trel, frame0=False)
        p = mat_mul(cam, mat_translate(0.5, 0.5, 0.5))
        p = mat_mul(p, mat_scale(0.9995, 0.9995, 0.9995))
        p = mat_mul(p, mat_scale(1.0, -1.0, -1.0))
        p = mat_mul(p, mat_translate(0.0, -1.0, 0.0))
        p_part = mat_mul(p, mat_translate(0.0, 24.0 / 16.0, 0.0))
        quads = []
        _append_entity_box(quads, p_part, im, 64, 64, 0, 28, -8, -8, -8, 16, 8, 16)
        _append_entity_box(quads, p_part, im, 64, 64, 0, 0, -8, -16, -8, 16, 12, 16)
        return rasterize_quads(quads, size=size, gui_light=gui_light)

    # ---- 6. Chests (3 types) ----
    if item_name in ("chest", "trapped_chest", "ender_chest"):
        trel = {"chest": "entity/chest/normal", "trapped_chest": "entity/chest/trapped", "ender_chest": "entity/chest/ender"}[item_name]
        im = open_png_rgba(trel, frame0=False)
        if im.size != (64, 64):
            im = im.resize((64, 64), Image.BOX)
        p = cam
        quads = []
        # Note entity/chest texture is written right-side-up on Y (BlockEntityRenderer applies +Y up)
        # Lid & lock are at offset (0, 9, 1) with Z facing front in ChestRenderer:
        _append_entity_box(quads, p, im, 64, 64, 0, 19, 1, 0, 1, 14, 10, 14)
        p_lid = mat_mul(p, mat_translate(0.0, 9.0 / 16.0, 1.0 / 16.0))
        _append_entity_box(quads, p_lid, im, 64, 64, 0, 0, 1, 0, 0, 14, 5, 14)
        _append_entity_box(quads, p_lid, im, 64, 64, 0, 0, 7, -2, 14, 2, 4, 1)
        return rasterize_quads(quads, size=size, gui_light=gui_light)

    # ---- 7. Shield ----
    if item_name == "shield":
        im = open_png_rgba("entity/shield_base_nopattern", frame0=False)
        if im.size != (64, 64):
            im = im.resize((64, 64), Image.BOX)
        # BlockEntityWithoutLevelRenderer: ItemRenderer applies translate(-0.5,-0.5,-0.5) in cam,
        # then shieldModel scales (1, -1, -1) around origin.
        p = mat_mul(cam, mat_scale(1.0, -1.0, -1.0))
        quads = []
        # ShieldModel: plate (-6,-11,-2, 12,22,1) at texOffs(0,0); handle (-1,-3,-1, 2,6,6) at texOffs(26,0)
        _append_entity_box(quads, p, im, 64, 64, 0, 0, -6, -11, -2, 12, 22, 1)
        _append_entity_box(quads, p, im, 64, 64, 26, 0, -1, -3, -1, 2, 6, 6)
        return rasterize_quads(quads, size=size, gui_light=gui_light)

    return None
