"""Build complete Minecraft 1.21.1 texture pack modules for Roblox Luau."""
import argparse
import base64
import json
import math
import os
import re
import sys
from PIL import Image, ImageDraw, ImageFont
import zstandard

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import block_shape_builder

REPO = r"C:\Users\sixsy\roblox-minecraft"
ASSETS = os.path.join(REPO, r"minecraft-src-1.21.1\src\assets\minecraft")
TEX_ROOT = os.path.join(ASSETS, "textures")
OUT_DIR = os.path.join(REPO, r"src\shared\data\generated")

ZSTD = zstandard.ZstdCompressor(level=19)


def read_json(rel):
    p = os.path.join(ASSETS, rel)
    if not os.path.exists(p):
        return None
    with open(p, encoding="utf-8", errors="replace") as f:
        return json.loads(f.read(), strict=False)


def strip_ns(s):
    if not s:
        return s
    return s.split(":", 1)[1] if ":" in s else s


_model_cache = {}
_model_stack = set()


def _resolve_model_rel(rel_path):
    rel_path = strip_ns(rel_path)
    if os.path.exists(os.path.join(ASSETS, f"models/{rel_path}.json")):
        return rel_path
    if "/" not in rel_path and os.path.exists(os.path.join(ASSETS, f"models/block/{rel_path}.json")):
        return f"block/{rel_path}"
    return rel_path


def load_model(rel_path):
    rel_path = _resolve_model_rel(rel_path)
    if rel_path in _model_cache:
        return _model_cache[rel_path]
    if rel_path in _model_stack:
        return None
    data = read_json(f"models/{rel_path}.json")
    if not data:
        _model_cache[rel_path] = None
        return None
    _model_stack.add(rel_path)
    try:
        merged = {"textures": {}, "parents": [rel_path], "elements": None}
        parent = data.get("parent")
        if parent:
            parent_rel = _resolve_model_rel(parent)
            if parent_rel != rel_path and parent_rel.removeprefix("block/") != rel_path.removeprefix("block/"):
                pm = load_model(parent_rel)
                if pm:
                    merged["textures"].update(pm["textures"])
                    merged["parents"] = pm["parents"] + [rel_path]
                    if pm.get("elements") is not None:
                        merged["elements"] = pm["elements"]
        merged["textures"].update(data.get("textures", {}))
        if "elements" in data:
            merged["elements"] = data["elements"]
        elems = merged.get("elements")
        if isinstance(elems, list) and elems:
            # Map face textures (#0, #1, etc.) on the primary/full cube element to semantic face keys
            best_el = max(
                elems,
                key=lambda el: (
                    (1 if el.get("from") == [0, 0, 0] and el.get("to") == [16, 16, 16] else 0),
                    abs((el["to"][0] - el["from"][0]) * (el["to"][1] - el["from"][1]) * (el["to"][2] - el["from"][2])),
                ) if isinstance(el, dict) and "from" in el and "to" in el else (-1, -1),
            )
            if isinstance(best_el, dict):
                for fname, fdef in best_el.get("faces", {}).items():
                    if fname not in merged["textures"] and isinstance(fdef, dict) and fdef.get("texture"):
                        merged["textures"][fname] = fdef["texture"]
        _model_cache[rel_path] = merged
        return merged
    finally:
        _model_stack.discard(rel_path)


def resolve_tex_var(tex_map, val, depth=0):
    if not val or depth > 8:
        return None
    val = str(val)
    if val.startswith("#"):
        return resolve_tex_var(tex_map, tex_map.get(val[1:]), depth + 1)
    return strip_ns(val)


def _find_tex_file(rel_tex):
    if not rel_tex:
        return None
    p = rel_tex if os.path.isabs(rel_tex) else os.path.join(TEX_ROOT, rel_tex if rel_tex.endswith(".png") else rel_tex + ".png")
    if os.path.exists(p):
        return p
    parent = os.path.dirname(p)
    target = os.path.basename(p).lower()
    if os.path.isdir(parent):
        for fn in os.listdir(parent):
            if fn.lower() == target:
                return os.path.join(parent, fn)
    return None


def tex_exists(rel_tex):
    return _find_tex_file(rel_tex) is not None


def _composite_emissive(im, em_im):
    if em_im.size != im.size:
        em_im = em_im.resize(im.size, Image.BOX if (em_im.width > im.width or em_im.height > im.height) else Image.NEAREST)
    if em_im.getextrema()[3][0] < 250:
        return Image.alpha_composite(im, em_im)
    out = im.copy()
    opx = out.load()
    epx = em_im.load()
    for y in range(out.height):
        for x in range(out.width):
            r, g, b, a = opx[x, y]
            er, eg, eb, ea = epx[x, y]
            if er or eg or eb:
                opx[x, y] = (max(r, er), max(g, eg), max(b, eb), max(a, ea))
    return out


def open_png_rgba(rel_path, size=None, frame0=True):
    p = _find_tex_file(rel_path)
    if p is None:
        raise FileNotFoundError(f"Texture not found: {rel_path}")
    im = Image.open(p).convert("RGBA")
    if frame0 and im.width == 16 and im.height > 16 and im.height % 16 == 0:
        im = im.crop((0, 0, 16, 16))
    elif frame0 and im.width > 16 and im.height > im.width and (im.height % im.width == 0) and not rel_path.startswith("gui/") and not rel_path.startswith("entity/"):
        im = im.crop((0, 0, im.width, im.width))
    em_path = p[:-4] + "_e.png"
    if os.path.exists(em_path):
        with Image.open(em_path) as em_raw:
            em_im = em_raw.convert("RGBA")
            if frame0 and em_im.height > em_im.width and (em_im.height % em_im.width == 0):
                em_im = em_im.crop((0, 0, em_im.width, em_im.width))
            im = _composite_emissive(im, em_im)
    if size and im.size != size:
        resample = Image.BOX if (im.width > size[0] or im.height > size[1]) else Image.NEAREST
        im = im.resize(size, resample)
    return im


def tint_image(im, rgb, alpha_cap=None):
    out = im.copy()
    px = out.load()
    tr, tg, tb = rgb
    for y in range(out.height):
        for x in range(out.width):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            if alpha_cap is not None:
                a = min(a, alpha_cap)
            px[x, y] = (r * tr // 255, g * tg // 255, b * tb // 255, a)
    return out


def composite_images(base, overlay):
    return Image.alpha_composite(base.convert("RGBA"), overlay.convert("RGBA"))


def has_transparency(im):
    ext = im.getextrema()
    return ext[3][0] < 250


def has_cutout_or_semi(im):
    # Return True if any pixel alpha < 250
    return im.getextrema()[3][0] < 250


def load_colormaps():
    g_im = Image.open(os.path.join(TEX_ROOT, "colormap/grass.png")).convert("RGB")
    f_im = Image.open(os.path.join(TEX_ROOT, "colormap/foliage.png")).convert("RGB")
    # Vanilla Plains: temp=0.8, downfall=0.4 -> (51, 173)
    return {
        "grass": g_im.getpixel((51, 173)),
        "foliage": f_im.getpixel((51, 173)),
        "spruce": (97, 153, 97),
        "birch": (128, 167, 85),
        "water": (63, 118, 228),
        "leather": (160, 101, 64),
        "potion": (56, 93, 198),
    }


def parse_spawn_egg_colors():
    path = os.path.join(REPO, r"minecraft-src-1.21.1\src\net\minecraft\world\item\Items.java")
    txt = open(path, encoding="utf-8").read()
    eggs = {}
    for m in re.finditer(r'"([a-z0-9_]+_spawn_egg)"\s*,\s*new\s+SpawnEggItem\([^,]+,\s*(\d+)\s*,\s*(\d+)', txt):
        name = m.group(1)
        c1 = int(m.group(2))
        c2 = int(m.group(3))
        eggs[name] = (
            ((c1 >> 16) & 255, (c1 >> 8) & 255, c1 & 255),
            ((c2 >> 16) & 255, (c2 >> 8) & 255, c2 & 255),
        )
    return eggs


def parse_game_catalogs():
    blocks = {}
    block_flags = {}
    for p in [r"src\shared\data\BlockData.luau", r"src\shared\data\generated\GeneratedBlockCatalog.luau"]:
        txt = open(os.path.join(REPO, p), encoding="utf-8").read()
        for line in txt.splitlines():
            m = re.search(r'id\s*=\s*(\d+),\s*name\s*=\s*"([^"]+)"', line)
            if not m:
                continue
            bid = int(m.group(1))
            bname = m.group(2)
            blocks[bid] = bname
            block_flags[bid] = {
                "solid": "solid = false" not in line,
                "transparent": "transparent = true" in line,
                "fluid": "fluid = true" in line,
            }

    items = {}
    for bid, bname in blocks.items():
        if 0 < bid < 1000 and bname != "water":
            items[bid] = (bname, bid)
    inv_txt = open(os.path.join(REPO, r"src\shared\types\InventoryTypes.luau"), encoding="utf-8").read()
    for block in re.finditer(r'reg\(\{([^}]+)\}\)', inv_txt):
        b = block.group(1)
        im = re.search(r'id\s*=\s*(\d+)', b)
        nm = re.search(r'name\s*=\s*"([^"]+)"', b)
        if im and nm:
            items[int(im.group(1))] = (nm.group(1), None)
    for start, tool in [(101, "sword"), (105, "pickaxe"), (109, "axe"), (113, "shovel")]:
        for i, t in enumerate(["wooden", "stone", "iron", "diamond"]):
            items[start + i] = (f"{t}_{tool}", None)
    for start, mat in [(301, "leather"), (305, "iron"), (309, "diamond")]:
        for i, s in enumerate(["helmet", "chestplate", "leggings", "boots"]):
            items[start + i] = (f"{mat}_{s}", None)

    gen_txt = open(os.path.join(REPO, r"src\shared\data\generated\GeneratedItemCatalog.luau"), encoding="utf-8").read()
    for m in re.finditer(r'id\s*=\s*(\d+),\s*name\s*=\s*"([^"]+)"([^\n]+)', gen_txt):
        bid = re.search(r'blockId\s*=\s*(\d+)', m.group(3))
        items[int(m.group(1))] = (m.group(2), int(bid.group(1)) if bid else None)

    return blocks, block_flags, items


def make_chest_faces(entity_rel):
    im = open_png_rgba(entity_rel, frame0=False)
    if im.size != (64, 64):
        im = im.resize((64, 64), Image.BOX)
    # 64x64 chest sheet (1.15+ layout): (14,0)-(28,14) is inner lid underside; (28,0)-(42,14) is top lid outer wood
    top = im.crop((28, 0, 42, 14)).resize((16, 16), Image.NEAREST)
    bot = im.crop((28, 19, 42, 33)).resize((16, 16), Image.NEAREST)
    front_14 = Image.new("RGBA", (14, 15))
    front_14.paste(im.crop((14, 14, 28, 19)), (0, 0))
    front_14.paste(im.crop((14, 33, 28, 43)), (0, 5))
    latch = im.crop((1, 0, 3, 4))
    front_14.paste(latch, (6, 3), latch)
    front = front_14.resize((16, 16), Image.NEAREST)
    side_14 = Image.new("RGBA", (14, 15))
    side_14.paste(im.crop((0, 14, 14, 19)), (0, 0))
    side_14.paste(im.crop((0, 33, 14, 43)), (0, 5))
    side = side_14.resize((16, 16), Image.NEAREST)
    return top, bot, front, side


def make_torch_crop(tex_rel):
    im = open_png_rgba(tex_rel, size=(16, 16))
    # Crop horizontally centered torch shaft (cols 5..11) for crisp 3D post, and flame top (7..9, 5..7)
    shaft = im.crop((5, 0, 11, 16)).resize((16, 16), Image.NEAREST)
    top_tip = im.crop((7, 6, 9, 8)).resize((16, 16), Image.NEAREST)
    return top_tip, shaft


_END_PORTAL_COLORS = (
    (0.022087, 0.098399, 0.110818),
    (0.011892, 0.095924, 0.089485),
    (0.027636, 0.101689, 0.100326),
    (0.046564, 0.109883, 0.114838),
    (0.064901, 0.117696, 0.097189),
    (0.063761, 0.086895, 0.123646),
    (0.084817, 0.111994, 0.166380),
    (0.097489, 0.154120, 0.091064),
    (0.106152, 0.131144, 0.195191),
    (0.097721, 0.110188, 0.187229),
    (0.133516, 0.138278, 0.148582),
    (0.070006, 0.243332, 0.235792),
    (0.196766, 0.142899, 0.214696),
    (0.047281, 0.315338, 0.321970),
    (0.204675, 0.390010, 0.302066),
    (0.080955, 0.314821, 0.661491),
)
_end_portal_layers_cache = None


def make_end_portal_layers():
    """Pre-bake base void + 2 seamless scrolling cosmic star layers from rendertype_end_portal.fsh."""
    global _end_portal_layers_cache
    if _end_portal_layers_cache is not None:
        return _end_portal_layers_cache

    end_sky = open_png_rgba("environment/end_sky", frame0=False).resize((128, 128), Image.NEAREST)
    end_portal = open_png_rgba("entity/end_portal", frame0=False)
    if end_portal.size != (256, 256):
        end_portal = end_portal.resize((256, 256), Image.BOX)
    ep_px = end_portal.load()
    es_px = end_sky.load()
    sz = 128

    def accum_layers(layer_range, boost):
        acc = [[0.0, 0.0, 0.0] for _ in range(sz * sz)]
        for idx in layer_range:
            layer = float(idx + 1)
            col = _END_PORTAL_COLORS[idx]
            ang = math.radians((layer * layer * 4321.0 + layer * 9.0) * 2.0)
            ca, sa = math.cos(ang), math.sin(ang)
            sc = max(1, int(round((4.5 - layer / 4.0) * 0.5)))
            ox = int(round((17.0 / layer) * 256.0))
            oy = int(round((layer * 37.0) % 256))
            for py in range(sz):
                ny = py / sz
                for px_x in range(sz):
                    nx = px_x / sz
                    rx = (nx * ca - ny * sa) * sc
                    ry = (nx * sa + ny * ca) * sc
                    tx = (int(round(rx * 256.0)) + ox) % 256
                    ty = (int(round(ry * 256.0)) + oy) % 256
                    sr, sg, sb, _ = ep_px[tx, ty]
                    if sr or sg or sb:
                        slot = acc[py * sz + px_x]
                        slot[0] += sr * col[0] * boost
                        slot[1] += sg * col[1] * boost
                        slot[2] += sb * col[2] * boost
        return acc

    base_acc = accum_layers(range(0, 6), 1.45)
    base_im = Image.new("RGBA", (sz, sz), (0, 0, 0, 255))
    bpx = base_im.load()
    c0 = _END_PORTAL_COLORS[0]
    for py in range(sz):
        for px_x in range(sz):
            sr, sg, sb, _ = es_px[px_x, py]
            ar, ag, ab = base_acc[py * sz + px_x]
            r = min(255, int(round(sr * c0[0] * 1.4 + ar)))
            g = min(255, int(round(sg * c0[1] * 1.4 + ag)))
            b = min(255, int(round(sb * c0[2] * 1.4 + ab)))
            bpx[px_x, py] = (r, g, b, 255)

    def to_star_overlay(layer_range, boost):
        acc = accum_layers(layer_range, boost)
        out = Image.new("RGBA", (sz, sz), (0, 0, 0, 0))
        opx = out.load()
        for py in range(sz):
            for px_x in range(sz):
                ar, ag, ab = acc[py * sz + px_x]
                peak = max(ar, ag, ab)
                if peak >= 14.0:
                    a = min(255, int(round(peak * 1.35)))
                    scale = 255.0 / max(peak, 1.0)
                    opx[px_x, py] = (
                        min(255, int(round(ar * scale))),
                        min(255, int(round(ag * scale))),
                        min(255, int(round(ab * scale))),
                        a,
                    )
        return out

    layer1_im = to_star_overlay(range(6, 11), 2.4)
    layer2_im = to_star_overlay(range(11, 16), 2.8)
    _end_portal_layers_cache = (base_im, layer1_im, layer2_im)
    return _end_portal_layers_cache


_BED_FACE_CACHE = {}


def get_bed_faces(col):
    if col in _BED_FACE_CACHE:
        return _BED_FACE_CACHE[col]
    im = open_png_rgba(f"entity/bed/{col}", frame0=False)

    def seam_cap(y_color_row):
        cap = Image.new("RGBA", (16, 6))
        wood = im.crop((6, 0, 22, 2)).transpose(Image.FLIP_TOP_BOTTOM)
        cap.paste(wood, (0, 4))
        band = im.crop((6, y_color_row, 22, y_color_row + 1))
        for ry in range(4):
            cap.paste(band, (0, ry))
        return cap

    faces = {
        "head_top": im.crop((6, 6, 22, 22)),
        "head_bottom": im.crop((28, 6, 44, 22)),
        "head_front": im.crop((6, 0, 22, 6)).transpose(Image.FLIP_TOP_BOTTOM),
        "head_back": seam_cap(21),
        "head_left": im.crop((0, 6, 6, 22)).transpose(Image.ROTATE_90),
        "head_right": im.crop((22, 6, 28, 22)).transpose(Image.ROTATE_270),
        "foot_top": im.crop((6, 28, 22, 44)),
        "foot_bottom": im.crop((28, 28, 44, 44)),
        "foot_front": seam_cap(28),
        "foot_back": im.crop((22, 22, 38, 28)).transpose(Image.FLIP_TOP_BOTTOM),
        "foot_left": im.crop((0, 28, 6, 44)).transpose(Image.ROTATE_90),
        "foot_right": im.crop((22, 28, 28, 44)).transpose(Image.ROTATE_270),
        "leg_top": im.crop((53, 0, 56, 3)),
        "leg_bottom": im.crop((56, 0, 59, 3)),
        "leg_front": im.crop((53, 3, 56, 6)),
        "leg_back": im.crop((59, 3, 62, 6)),
        "leg_left": im.crop((50, 3, 53, 6)),
        "leg_right": im.crop((56, 3, 59, 6)),
    }
    _BED_FACE_CACHE[col] = faces
    return faces


def render_iso_bed_icon(col, size=64):
    """Render an isometric 3D two-block bed icon from authentic BedRenderer geometry."""
    faces = get_bed_faces(col)
    yaw, pitch = math.radians(45), math.radians(30)
    cy, sy = math.cos(yaw), math.sin(yaw)
    cp, sp = math.cos(pitch), math.sin(pitch)
    rx, ry, rz = cy, 0.0, -sy
    fx, fy, fz = -sy * cp, -sp, -cy * cp
    ux, uy, uz = -sy * sp, cp, -cy * sp

    boxes = [
        (-0.5, 0.5, 3 / 16, 9 / 16, -1.0, 0.0, {
            "py": (faces["head_top"], 1.0), "pz": (faces["head_back"], 0.8),
            "nz": (faces["head_front"], 0.8), "px": (faces["head_right"], 0.65), "nx": (faces["head_left"], 0.85),
        }),
        (-0.5, 0.5, 3 / 16, 9 / 16, 0.0, 1.0, {
            "py": (faces["foot_top"], 1.0), "pz": (faces["foot_back"], 0.82),
            "nz": (faces["foot_front"], 0.8), "px": (faces["foot_right"], 0.65), "nx": (faces["foot_left"], 0.85),
        }),
    ]
    for lx0, lx1 in ((-0.5, -0.5 + 3 / 16), (0.5 - 3 / 16, 0.5)):
        for lz0, lz1 in ((-1.0, -1.0 + 3 / 16), (1.0 - 3 / 16, 1.0)):
            boxes.append((lx0, lx1, 0.0, 3 / 16, lz0, lz1, {
                "py": (faces["leg_top"], 0.9), "pz": (faces["leg_back"], 0.8),
                "nz": (faces["leg_front"], 0.8), "px": (faces["leg_right"], 0.65), "nx": (faces["leg_left"], 0.85),
            }))

    out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = out.load()
    scale = 2.15
    half = (size - 1.0) * 0.5
    for py_i in range(size):
        sv = (half - py_i) / (half * scale) * 2.0
        for px_i in range(size):
            su = (px_i - half) / (half * scale) * 2.0
            ox = su * rx + sv * ux - 5.0 * fx
            oy = 4.2 / 16 + su * ry + sv * uy - 5.0 * fy
            oz = su * rz + sv * uz - 5.0 * fz
            best_t = 1e9
            best_rgba = None
            for x0, x1, y0, y1, z0, z1, ftex in boxes:
                tmin, tmax, hit_face = -1e9, 1e9, None
                for (o, d, b0, b1, fn, fp) in ((ox, fx, x0, x1, "nx", "px"), (oy, fy, y0, y1, "ny", "py"), (oz, fz, z0, z1, "nz", "pz")):
                    if abs(d) < 1e-8:
                        if o < b0 or o > b1:
                            tmin = 1e9
                            break
                    else:
                        t1, t2 = (b0 - o) / d, (b1 - o) / d
                        f1, f2 = fn, fp
                        if t1 > t2:
                            t1, t2, f1, f2 = t2, t1, f2, f1
                        if t1 > tmin:
                            tmin, hit_face = t1, f1
                        if t2 < tmax:
                            tmax = t2
                if tmin <= tmax and hit_face in ftex and tmin < best_t:
                    hx, hy, hz = ox + tmin * fx, oy + tmin * fy, oz + tmin * fz
                    if hit_face == "py":
                        u, v = (hx - x0) / (x1 - x0), (hz - z0) / (z1 - z0)
                    elif hit_face in ("px", "nx"):
                        u = (hz - z0) / (z1 - z0)
                        if hit_face == "px":
                            u = 1.0 - u
                        v = 1.0 - (hy - y0) / (y1 - y0)
                    else:
                        u, v = (hx - x0) / (x1 - x0), 1.0 - (hy - y0) / (y1 - y0)
                    tim, shade = ftex[hit_face]
                    tx = max(0, min(tim.width - 1, int(u * tim.width)))
                    ty = max(0, min(tim.height - 1, int(v * tim.height)))
                    r, g, b, a = tim.getpixel((tx, ty))
                    if a > 0:
                        best_t = tmin
                        best_rgba = (int(r * shade), int(g * shade), int(b * shade), a)
            if best_rgba:
                px[px_i, py_i] = best_rgba
    return out


def _get_mir():
    import sys as _sys
    tools_dir = os.path.dirname(os.path.abspath(__file__))
    if tools_dir not in _sys.path:
        _sys.path.insert(0, tools_dir)
    import mc_item_renderer as mir
    return mir


def resolve_block_images(bname, flags, colormaps, tex_registry):
    """Returns (topKey, bottomKey, frontKey, backKey, leftKey, rightKey, mode)
    mode: 0=opaque cube, 1=alpha cube, 2=cross/non-solid, 3=fluid
    """
    if bname in ("air", "void_air", "cave_air"):
        return None

    def bake_orthographic_face(elements, tex_map_arg, face_name):
        """Composite multi-element Blockbench faces orthographically onto a 16x16 canvas sorted by depth."""
        if not elements:
            return None
        face_items = []
        for idx, el in enumerate(elements):
            if not isinstance(el, dict) or "from" not in el or "to" not in el:
                continue
            fdef = el.get("faces", {}).get(face_name)
            if not isinstance(fdef, dict):
                continue
            trel = resolve_tex_var(tex_map_arg, fdef.get("texture"))
            if not tex_exists(trel):
                continue
            fr, to = el["from"], el["to"]
            if face_name == "up":
                depth, x0, y0, x1, y1 = max(fr[1], to[1]), fr[0], fr[2], to[0], to[2]
            elif face_name == "down":
                depth, x0, y0, x1, y1 = 16.0 - min(fr[1], to[1]), fr[0], 16.0 - to[2], to[0], 16.0 - fr[2]
            elif face_name == "north":
                depth, x0, y0, x1, y1 = 16.0 - min(fr[2], to[2]), 16.0 - to[0], 16.0 - to[1], 16.0 - fr[0], 16.0 - fr[1]
            elif face_name == "south":
                depth, x0, y0, x1, y1 = max(fr[2], to[2]), fr[0], 16.0 - to[1], to[0], 16.0 - fr[1]
            elif face_name == "west":
                depth, x0, y0, x1, y1 = 16.0 - min(fr[0], to[0]), fr[2], 16.0 - to[1], to[2], 16.0 - fr[1]
            else:
                depth, x0, y0, x1, y1 = max(fr[0], to[0]), 16.0 - to[2], 16.0 - to[1], 16.0 - fr[2], 16.0 - fr[1]
            if x1 <= x0 or y1 <= y0:
                continue
            uv = fdef.get("uv") or [x0, y0, x1, y1]
            frot = int(fdef.get("rotation", 0))
            face_items.append((depth, idx, trel, uv, frot, x0, y0, x1, y1))
        if not face_items:
            return None
        face_items.sort(key=lambda it: (it[0], it[1]))
        canvas = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
        tex_c = {}
        for _, _, trel, uv, frot, x0, y0, x1, y1 in face_items:
            if trel not in tex_c:
                tex_c[trel] = open_png_rgba(trel, size=(16, 16))
            sim = tex_c[trel]
            ux0, uy0, ux1, uy1 = [max(0, min(16, int(round(c)))) for c in uv]
            flip_h = ux1 < ux0
            flip_v = uy1 < uy0
            cx0, cx1 = sorted((ux0, ux1))
            cy0, cy1 = sorted((uy0, uy1))
            if cx1 <= cx0 or cy1 <= cy0:
                cx0, cy0, cx1, cy1 = 0, 0, 16, 16
            patch = sim.crop((cx0, cy0, cx1, cy1))
            if flip_h:
                patch = patch.transpose(Image.FLIP_LEFT_RIGHT)
            if flip_v:
                patch = patch.transpose(Image.FLIP_TOP_BOTTOM)
            if frot:
                patch = patch.rotate(-frot, expand=True)
            if patch.width <= 0 or patch.height <= 0:
                continue
            dx0 = max(0, min(15, int(round(x0))))
            dy0 = max(0, min(15, int(round(y0))))
            dx1 = min(16, max(dx0 + 1, int(round(x1))))
            dy1 = min(16, max(dy0 + 1, int(round(y1))))
            if dx1 <= dx0 or dy1 <= dy0:
                continue
            patch_rs = patch.resize((dx1 - dx0, dy1 - dy0), Image.BOX if (patch.width > (dx1 - dx0) or patch.height > (dy1 - dy0)) else Image.NEAREST)
            canvas.paste(patch_rs, (dx0, dy0), patch_rs)
        return canvas

    def reg_img(key, im):
        if key not in tex_registry:
            tex_registry[key] = im.resize((16, 16), Image.NEAREST) if im.size != (16, 16) else im
        return key

    # Special blocks first for high authenticity
    if bname == "grass_block":
        gtop = tint_image(open_png_rgba("block/grass_block_top", size=(16, 16)), colormaps["grass"])
        gside_base = open_png_rgba("block/grass_block_side", size=(16, 16))
        gside_ov = tint_image(open_png_rgba("block/grass_block_side_overlay", size=(16, 16)), colormaps["grass"])
        gside = composite_images(gside_base, gside_ov)
        gdirt = open_png_rgba("block/dirt", size=(16, 16))
        tk = reg_img("__grass_top", gtop)
        sk = reg_img("__grass_side", gside)
        dk = reg_img("block/dirt", gdirt)
        return (tk, dk, sk, sk, sk, sk, 0)

    if bname in ("water", "bubble_column"):
        w = tint_image(open_png_rgba("block/water_still", size=(16, 16)), colormaps["water"], alpha_cap=165)
        wk = reg_img("__water_still", w)
        return (wk, wk, wk, wk, wk, wk, 3)

    if bname == "lava":
        lv = open_png_rgba("block/lava_still", size=(16, 16))
        lk = reg_img("block/lava_still", lv)
        return (lk, lk, lk, lk, lk, lk, 3)

    if bname in ("chest", "trapped_chest", "ender_chest"):
        ent = "entity/chest/ender" if bname == "ender_chest" else ("entity/chest/trapped" if bname == "trapped_chest" else "entity/chest/normal")
        t, b, f, s = make_chest_faces(ent)
        tk = reg_img(f"__{bname}_top", t)
        fk = reg_img(f"__{bname}_front", f)
        sk = reg_img(f"__{bname}_side", s)
        return (tk, tk, fk, sk, sk, sk, 0)

    if bname.endswith("_bed"):
        col = bname[:-4]
        bed_rel = f"entity/bed/{col}"
        if tex_exists(bed_rel):
            bfaces = get_bed_faces(col)
            tk = reg_img(f"__{bname}_top", bfaces["foot_top"])
            bk = reg_img(f"__{bname}_bot", bfaces["foot_bottom"])
            sk = reg_img(f"__{bname}_side", bfaces["foot_back"])
            return (tk, bk, sk, sk, sk, sk, 0)

    if bname in ("torch", "wall_torch", "soul_torch", "soul_wall_torch", "redstone_torch", "redstone_wall_torch"):
        base_name = bname.replace("wall_", "")
        tip, shaft = make_torch_crop(f"block/{base_name}")
        tk = reg_img(f"__{base_name}_tip", tip)
        sk = reg_img(f"__{base_name}_shaft", shaft)
        return (tk, sk, sk, sk, sk, sk, 2)

    if bname == "end_portal_frame":
        top_im = open_png_rgba("block/end_portal_frame_top", size=(16, 16))
        bot_im = open_png_rgba("block/end_stone", size=(16, 16))
        side_raw = open_png_rgba("block/end_portal_frame_side", size=(16, 16))
        # end_portal_frame.json maps #side with uv [0, 3, 16, 16] onto a 13px tall frame
        side_im = side_raw.crop((0, 3, 16, 16)).resize((16, 16), Image.NEAREST)
        tk = reg_img("block/end_portal_frame_top", top_im)
        bk = reg_img("block/end_stone", bot_im)
        sk = reg_img("__end_portal_frame_side", side_im)
        return (tk, bk, sk, sk, sk, sk, 0)

    if bname == "end_portal":
        base_im, _, _ = make_end_portal_layers()
        thumb = base_im.crop((0, 0, 64, 64)).resize((16, 16), Image.BILINEAR)
        ek = reg_img("__end_portal_void", thumb)
        return (ek, ek, ek, ek, ek, ek, 0)

    if bname == "nether_portal":
        np_im = open_png_rgba("block/nether_portal", size=(16, 16))
        nk = reg_img("block/nether_portal", np_im)
        return (nk, nk, nk, nk, nk, nk, 1)

    # Generic model resolution
    bs = read_json(f"blockstates/{bname}.json")
    model_name = None
    if bs:
        if "variants" in bs:
            for k in ["", "facing=north", "axis=y", "half=bottom", "type=bottom", "level=0", "age=0", "power=0", "lit=false", "open=false", "snowy=false"]:
                if k in bs["variants"]:
                    v = bs["variants"][k]
                    model_name = v[0]["model"] if isinstance(v, list) else v.get("model")
                    break
            if not model_name and bs["variants"]:
                first_v = next(iter(bs["variants"].values()))
                model_name = first_v[0]["model"] if isinstance(first_v, list) else first_v.get("model")
        elif "multipart" in bs and bs["multipart"]:
            apply = bs["multipart"][0].get("apply")
            if isinstance(apply, list):
                apply = apply[0]
            if isinstance(apply, dict):
                model_name = apply.get("model")
    if not model_name:
        model_name = f"block/{bname}"

    m = load_model(model_name)
    if not m:
        cand = f"block/{bname}"
        if tex_exists(cand):
            im = open_png_rgba(cand, size=(16, 16))
            k = reg_img(cand, im)
            mode = 2 if not flags["solid"] else (1 if has_cutout_or_semi(im) else 0)
            return (k, k, k, k, k, k, mode)
        return None

    tm = dict(m["textures"])
    if "texture" not in tm or str(tm.get("texture", "")).startswith("#"):
        for cand_m in (f"block/{bname}", f"block/{bname}_inventory", f"item/{bname}"):
            cm = load_model(cand_m)
            if cm and cm["textures"].get("texture") and not str(cm["textures"]["texture"]).startswith("#"):
                tm["texture"] = cm["textures"]["texture"]
                break
        else:
            for suffix in ("_fence_gate", "_fence", "_wall", "_slab", "_stairs", "_button", "_pressure_plate"):
                if bname.endswith(suffix):
                    cand_planks = f"block/{bname[:-len(suffix)]}_planks"
                    if tex_exists(cand_planks):
                        tm["texture"] = cand_planks
                        break

    def get_t(*keys):
        for k in keys:
            r = resolve_tex_var(tm, tm.get(k))
            if tex_exists(r):
                return r
        for k, v in tm.items():
            if k == "particle":
                continue
            r = resolve_tex_var(tm, v)
            if tex_exists(r):
                return r
        r = resolve_tex_var(tm, tm.get("particle"))
        return r if tex_exists(r) else None

    # Override textures from models/item/<bname>.json for directional/variant blocks where blockstates omit inventory face (piston platform, chiseled_bookshelf empty, structure_block default, asymmetric tables)
    from pathlib import Path as _Path
    mir = _get_mir()
    _item_parents, _item_tex, _item_els, _, _ = mir.load_raw_model_chain(_Path(ASSETS) / "models", f"item/{bname}")
    _dir_override = {}
    if _item_els and len(_item_els) == 1 and _item_els[0].get("from") == [0, 0, 0] and _item_els[0].get("to") == [16, 16, 16]:
        for _fn, _fdef in _item_els[0].get("faces", {}).items():
            _tref = _fdef.get("texture", "")
            _trel = resolve_tex_var(_item_tex, _tref)
            if tex_exists(_trel):
                _dir_override[_fn] = _trel

    top = _dir_override.get("up") or get_t("top", "up", "platform", "end", "all", "side", "cross", "plant", "texture", "stem", "wool", "bottom")
    bot = _dir_override.get("down") or get_t("bottom", "down", "end", "all", "side", "top", "texture")
    nrth = _dir_override.get("north") or get_t("front", "north", "side", "all", "wall", "cross", "plant", "texture", "pane")
    sth = _dir_override.get("south") or get_t("back", "south", "side", "all", "wall", "front", "north", "cross", "plant", "texture", "pane")
    est = _dir_override.get("east") or get_t("side", "east", "all", "wall", "front", "north", "cross", "plant", "texture", "pane")
    wst = _dir_override.get("west") or get_t("side", "west", "all", "wall", "front", "north", "cross", "plant", "texture", "pane")

    # Apply colormap tints where vanilla applies BlockColors
    grass_tinted = {
        "short_grass", "tall_grass", "fern", "large_fern", "potted_fern",
        "sugar_cane", "vine", "lily_pad", "seagrass", "tall_seagrass",
    }
    foliage_tinted = {
        "oak_leaves", "jungle_leaves", "acacia_leaves", "dark_oak_leaves",
    }

    def load_reg(tex_rel):
        im = open_png_rgba(tex_rel, size=(16, 16))
        if bname in grass_tinted or tex_rel in ("block/vine", "block/lily_pad", "block/sugar_cane", "block/short_grass", "block/fern"):
            im = tint_image(im, colormaps["grass"])
            return reg_img(f"__g_{tex_rel}", im), im
        if bname in foliage_tinted:
            im = tint_image(im, colormaps["foliage"])
            return reg_img(f"__f_{tex_rel}", im), im
        if bname == "mangrove_leaves":
            im = tint_image(im, (0x92, 0xC6, 0x48))
            return reg_img(f"__mg_{tex_rel}", im), im
        if bname == "spruce_leaves":
            im = tint_image(im, colormaps["spruce"])
            return reg_img(f"__sp_{tex_rel}", im), im
        if bname == "birch_leaves":
            im = tint_image(im, colormaps["birch"])
            return reg_img(f"__bi_{tex_rel}", im), im
        return reg_img(tex_rel, im), im

    # Override faces with orthographically baked multi-element geometry for heavy solid blocks (e.g., bookshelf, smoker)
    m_elems = m.get("elements")
    if (
        isinstance(m_elems, list)
        and len(m_elems) > 1
        and flags["solid"]
        and not any(bname.endswith(s) for s in ("_stairs", "_slab", "_fence", "_fence_gate", "_wall", "_door", "_trapdoor", "_button", "_pressure_plate", "_pane"))
    ):
        baked_top = bake_orthographic_face(m_elems, tm, "up")
        baked_bot = bake_orthographic_face(m_elems, tm, "down")
        baked_north = bake_orthographic_face(m_elems, tm, "north")
        baked_south = bake_orthographic_face(m_elems, tm, "south")
        baked_east = bake_orthographic_face(m_elems, tm, "east")
        baked_west = bake_orthographic_face(m_elems, tm, "west")
        if baked_top and baked_north and baked_top.getbbox() and baked_north.getbbox():
            tk = reg_img(f"__ortho_{bname}_top", baked_top)
            bk = reg_img(f"__ortho_{bname}_bot", baked_bot or baked_top)
            fk = reg_img(f"__ortho_{bname}_north", baked_north)
            sk_s = reg_img(f"__ortho_{bname}_south", baked_south or baked_north)
            sk_e = reg_img(f"__ortho_{bname}_east", baked_east or baked_north)
            sk_w = reg_img(f"__ortho_{bname}_west", baked_west or baked_north)
            mode = 1 if (has_cutout_or_semi(baked_top) or has_cutout_or_semi(baked_north) or flags["transparent"]) else 0
            return (tk, bk, fk, sk_s, sk_e, sk_w, mode)

    base_fallback = top or nrth or est or get_t("particle")
    if not base_fallback:
        cand = f"block/{bname}"
        if tex_exists(cand):
            base_fallback = cand
    if not base_fallback:
        return None
    tk, tim = load_reg(base_fallback)
    bk, _ = load_reg(bot or base_fallback)
    fk, fim = load_reg(nrth or base_fallback)
    sk_s, _ = load_reg(sth or nrth or est or base_fallback)
    sk_e, _ = load_reg(est or nrth or base_fallback)
    sk_w, _ = load_reg(wst or est or nrth or base_fallback)

    is_alpha = has_cutout_or_semi(tim) or has_cutout_or_semi(fim) or flags["transparent"]
    if flags["fluid"]:
        mode = 3
    elif not flags["solid"]:
        mode = 2
    elif is_alpha:
        mode = 1
    else:
        mode = 0

    is_cross = any(p in ("block/cross", "block/tinted_cross", "block/cross_emissive") for p in m["parents"])
    if mode == 2 and is_cross:
        return ("", "", fk, fk, fk, fk, mode)
    return (tk, bk, fk, sk_s, sk_e, sk_w, mode)


def render_iso_cube(top_im, front_im, right_im, is_slab=False, size=64):
    """Render crisp isometric Minecraft block icon from 3 16x16 faces."""
    k = size / 32.0
    out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = out.load()
    tp = top_im.load()
    fp = front_im.load()
    rp = right_im.load()

    y_top_center = (15.0 if is_slab else 8.5) * k
    v_height = (7.5 if is_slab else 15.0) * k
    cx_mid = 16.0 * k
    dx_half = 13.0 * k
    dy_half = 6.5 * k
    x_left = 3.0 * k
    x_right = 29.0 * k

    def sample(tex_px, u, v, shade):
        tx = max(0, min(15, int(u * 16)))
        ty = max(0, min(15, int(v * 16)))
        r, g, b, a = tex_px[tx, ty]
        if a < 10:
            return None
        return (int(r * shade), int(g * shade), int(b * shade), a)

    for py in range(size):
        for pxx in range(size):
            cx = pxx + 0.5
            cy = py + 0.5
            # Top face diamond
            dx = (cx - cx_mid) / dx_half
            dy = (cy - y_top_center) / dy_half
            u = (dx + dy + 1.0) * 0.5
            v = (-dx + dy + 1.0) * 0.5
            if 0.0 <= u < 1.0 and 0.0 <= v < 1.0:
                c = sample(tp, u, v, 1.0)
                if c:
                    px[pxx, py] = c
                    continue
            # Left parallelogram
            if x_left <= cx < cx_mid:
                lu = (cx - x_left) / dx_half
                y_edge = y_top_center + lu * dy_half
                lv = (cy - y_edge) / v_height
                if 0.0 <= lv < 1.0:
                    c = sample(fp, lu, lv, 0.80)
                    if c:
                        px[pxx, py] = c
                        continue
            # Right parallelogram
            if cx_mid <= cx < x_right:
                ru = (cx - cx_mid) / dx_half
                y_edge = (y_top_center + dy_half) - ru * dy_half
                rv = (cy - y_edge) / v_height
                if 0.0 <= rv < 1.0:
                    c = sample(rp, ru, rv, 0.62)
                    if c:
                        px[pxx, py] = c
                        continue
    return out


def chunk_b64_luau(data_bytes, chunk_size=7500):
    b64 = base64.b64encode(ZSTD.compress(data_bytes)).decode("ascii")
    lines = []
    for i in range(0, len(b64), chunk_size):
        lines.append(f'\t"{b64[i:i+chunk_size]}",')
    return "{\n" + "\n".join(lines) + "\n}"


def resolve_item_icon(iid, iname, bid, block_faces, tex_registry, colormaps, spawn_eggs):
    """Returns ('2d', im16), ('iso32', im32), or ('iso', topKey, frontKey, rightKey, isSlab)."""
    from pathlib import Path as _Path
    mir = _get_mir()
    mc_models_dir = _Path(ASSETS) / "models"

    if iname in spawn_eggs and tex_exists("item/spawn_egg") and tex_exists("item/spawn_egg_overlay"):
        c_bg, c_spot = spawn_eggs[iname]
        base = tint_image(open_png_rgba("item/spawn_egg", size=(16, 16)), c_bg)
        ov = tint_image(open_png_rgba("item/spawn_egg_overlay", size=(16, 16)), c_spot)
        return ("2d", composite_images(base, ov))

    if iname in ("potion", "splash_potion", "lingering_potion") and tex_exists("item/potion_overlay"):
        base_name = iname if tex_exists(f"item/{iname}") else "potion"
        base = open_png_rgba(f"item/{base_name}", size=(16, 16))
        ov = tint_image(open_png_rgba("item/potion_overlay", size=(16, 16)), colormaps["potion"])
        return ("2d", composite_images(ov, base))

    if iname == "tipped_arrow" and tex_exists("item/tipped_arrow_base") and tex_exists("item/tipped_arrow_head"):
        base = open_png_rgba("item/tipped_arrow_base", size=(16, 16))
        head = tint_image(open_png_rgba("item/tipped_arrow_head", size=(16, 16)), colormaps["potion"])
        return ("2d", composite_images(base, head))

    if iname.startswith("leather_") and tex_exists(f"item/{iname}"):
        base = tint_image(open_png_rgba(f"item/{iname}", size=(16, 16)), colormaps["leather"])
        ov_rel = f"item/{iname}_overlay"
        if tex_exists(ov_rel):
            base = composite_images(base, open_png_rgba(ov_rel, size=(16, 16)))
        return ("2d", base)

    if iname == "filled_map" and tex_exists("item/filled_map") and tex_exists("item/filled_map_markings"):
        base = open_png_rgba("item/filled_map", size=(16, 16))
        marks = tint_image(open_png_rgba("item/filled_map_markings", size=(16, 16)), (0x46, 0x40, 0x2E))
        return ("2d", composite_images(base, marks))

    if iname == "firework_star" and tex_exists("item/firework_star") and tex_exists("item/firework_star_overlay"):
        base = open_png_rgba("item/firework_star", size=(16, 16))
        core = tint_image(open_png_rgba("item/firework_star_overlay", size=(16, 16)), (0x8A, 0x8A, 0x8A))
        return ("2d", composite_images(base, core))

    if iname in ("pumpkin_stem", "melon_stem") and tex_exists(f"block/{iname}"):
        return ("2d", tint_image(open_png_rgba(f"block/{iname}", size=(16, 16)), (130, 200, 58)))

    if iname == "compass" and tex_exists("item/compass_16"):
        return ("2d", open_png_rgba("item/compass_16", size=(16, 16)))
    if iname == "recovery_compass" and tex_exists("item/recovery_compass_16"):
        return ("2d", open_png_rgba("item/recovery_compass_16", size=(16, 16)))
    if iname == "clock" and tex_exists("item/clock_00"):
        return ("2d", open_png_rgba("item/clock_00", size=(16, 16)))

    if iname.endswith("_bed"):
        col = iname[:-4]
        if tex_exists(f"entity/bed/{col}"):
            return ("iso32", render_iso_bed_icon(col, size=64))

    parents, tex_map, elements, _, _ = mir.load_raw_model_chain(mc_models_dir, f"item/{iname}")

    # 1) Remaining builtin/entity models (banners, skulls/heads, decorated_pot, conduit, shulker_box, chests, shield)
    if parents and parents[-1] == "builtin/entity":
        ent_im = mir.render_builtin_entity_icon(mc_models_dir, open_png_rgba, iname, size=64)
        if ent_im is not None:
            return ("iso32", ent_im)

    # 2) Generated 2D items (composited layers + ItemColors tinting; no sugar_cane double-tint)
    if parents and parents[-1] == "builtin/generated":
        layers = sorted([k for k in tex_map if k.startswith("layer") and k[5:].isdigit()], key=lambda k: int(k[5:]))
        out_2d = None
        for lk in layers:
            lidx = int(lk[5:])
            if iname == "wolf_armor" and lidx == 1:
                continue  # Undyed wolf_armor has DyedItemColor default 0 -> overlay skipped
            trel = tex_map[lk]
            if not tex_exists(trel):
                continue
            lim = open_png_rgba(trel, size=(16, 16))
            if lidx == 0:
                if iname in ("short_grass", "tall_grass", "fern", "large_fern"):
                    lim = tint_image(lim, colormaps["grass"])
                elif iname == "vine":
                    lim = tint_image(lim, (0x48, 0xB5, 0x18))
                elif iname == "lily_pad":
                    lim = tint_image(lim, (0x20, 0x80, 0x30))
                elif iname in ("oak_leaves", "jungle_leaves", "acacia_leaves", "dark_oak_leaves"):
                    lim = tint_image(lim, (0x48, 0xB5, 0x18))
                elif iname == "mangrove_leaves":
                    lim = tint_image(lim, (0x92, 0xC6, 0x48))
                elif iname == "spruce_leaves":
                    lim = tint_image(lim, (0x61, 0x99, 0x61))
                elif iname == "birch_leaves":
                    lim = tint_image(lim, (0x80, 0xA7, 0x55))
            out_2d = lim if out_2d is None else composite_images(out_2d, lim)
        if out_2d is not None:
            return ("2d", out_2d)

    # 3) All 3D JSON elements block items (slabs, stairs, fences, walls, buttons, pressure plates, trapdoors, carpets, snow, beacon, anvil, pistons, chiseled_bookshelf, structure_block, etc.)
    if elements is not None:
        iso_im = mir.render_json_item_model(mc_models_dir, open_png_rgba, tex_exists, iname, colormaps, size=64)
        if iso_im is not None:
            return ("iso32", iso_im)

    # 4) Legacy fallback if any
    if tex_exists(f"item/{iname}"):
        return ("2d", open_png_rgba(f"item/{iname}", size=(16, 16)))
    bf = block_faces.get(bid) if bid else None
    if bf:
        tk, bk, fk, back_k, lk, rk, mode = bf
        if mode == 2:
            return ("2d", tex_registry[fk])
        is_slab = iname.endswith("_slab") or iname.endswith("_carpet") or iname == "snow"
        return ("iso", tk, fk, rk, is_slab)
    if tex_exists(f"block/{iname}"):
        return ("2d", open_png_rgba(f"block/{iname}", size=(16, 16)))

    print(f"WARN missing icon for item {iid}:{iname}")
    return ("2d", Image.new("RGBA", (16, 16), (255, 0, 255, 255)))


def extract_mc_box(im, u, v, w, h, d, rotate_x_90=False, mirror=False):
    """Extract all 6 face crops from a Minecraft CubeListBuilder UV box (handles 0-dim planes & negative UVs)."""
    w, h, d = int(round(w)), int(round(h)), int(round(d))
    iw, ih = im.size
    empty = Image.new("RGBA", (1, 1), (0, 0, 0, 0))

    def has_alpha(crop_im):
        return crop_im.getbbox() is not None

    def safe_crop(x0, y0, x1, y1):
        if x1 <= x0 or y1 <= y0 or x1 <= 0 or y1 <= 0 or x0 >= iw or y0 >= ih:
            return empty
        cx0, cy0 = max(0, x0), max(0, y0)
        cx1, cy1 = min(iw, x1), min(ih, y1)
        if cx1 <= cx0 or cy1 <= cy0:
            return empty
        return im.crop((cx0, cy0, cx1, cy1))

    if d == 0:
        front = safe_crop(u, v, u + max(1, w), v + max(1, h))
        back = front.transpose(Image.FLIP_LEFT_RIGHT)
        faces = {"top": empty, "bottom": empty, "front": front, "back": back, "right": empty, "left": empty}
    elif w == 0:
        west = safe_crop(u, v + d, u + d, v + d + max(1, h))
        east = safe_crop(u + d, v + d, u + 2 * d, v + d + max(1, h))
        if has_alpha(east) and not has_alpha(west):
            west = east.transpose(Image.FLIP_LEFT_RIGHT)
        elif has_alpha(west) and not has_alpha(east):
            east = west.transpose(Image.FLIP_LEFT_RIGHT)
        faces = {"top": empty, "bottom": empty, "front": empty, "back": empty, "right": west, "left": east}
    elif h == 0:
        top_uv = safe_crop(u + d, v, u + d + w, v + d)
        bot_uv = safe_crop(u + d + w, v, u + d + 2 * w, v + d)
        if has_alpha(bot_uv) and not has_alpha(top_uv):
            top_uv = bot_uv.transpose(Image.FLIP_TOP_BOTTOM)
        elif has_alpha(top_uv) and not has_alpha(bot_uv):
            bot_uv = top_uv.transpose(Image.FLIP_TOP_BOTTOM)
        faces = {"top": top_uv, "bottom": bot_uv, "front": empty, "back": empty, "right": empty, "left": empty}
    else:
        top_uv = safe_crop(u + d, v, u + d + w, v + d)
        bot_uv = safe_crop(u + d + w, v, u + d + 2 * w, v + d)
        west = safe_crop(u, v + d, u + d, v + d + h)
        north = safe_crop(u + d, v + d, u + d + w, v + d + h)
        east = safe_crop(u + d + w, v + d, u + 2 * d + w, v + d + h)
        south = safe_crop(u + 2 * d + w, v + d, u + 2 * d + 2 * w, v + d + h)
        if not rotate_x_90:
            faces = {"top": top_uv, "bottom": bot_uv, "front": north, "back": south, "right": west, "left": east}
        else:
            faces = {
                "top": south,
                "bottom": north,
                "front": top_uv,
                "back": bot_uv,
                "right": west.transpose(Image.ROTATE_270),
                "left": east.transpose(Image.ROTATE_90),
            }

    if mirror:
        faces = {k: v.transpose(Image.FLIP_LEFT_RIGHT) for k, v in faces.items()}
        faces["left"], faces["right"] = faces["right"], faces["left"]
    return faces


def open_composited_entity(base_rel, *overlay_rels):
    im = open_png_rgba(base_rel, frame0=False)
    for ov_rel in overlay_rels:
        if ov_rel and tex_exists(ov_rel):
            ov = open_png_rgba(ov_rel, frame0=False)
            if ov.size == im.size:
                im = composite_images(im, ov)
    return im


def build_entity_patches():
    """Extract complete 6-face patches for MC vanilla mobs and player skins."""
    patches = {}

    def add_box(prefix, part_name, im, u, v, w, h, d, rotate_x_90=False, mirror=False):
        for face, fim in extract_mc_box(im, u, v, w, h, d, rotate_x_90, mirror).items():
            patches[f"{prefix}_{part_name}_{face}"] = fim

    def add_spec(prefix, im, boxes):
        for part_name, *args in boxes:
            add_box(prefix, part_name, im, *args)

    # Quadrupeds: pig, cow, mooshroom
    pig = open_png_rgba("entity/pig/pig", frame0=False)
    add_box("pig", "head", pig, 0, 0, 8, 8, 8)
    add_box("pig", "snout", pig, 16, 16, 4, 3, 1)
    add_box("pig", "body", pig, 28, 8, 10, 16, 8, rotate_x_90=True)
    add_box("pig", "leg", pig, 0, 16, 4, 6, 4)

    for cow_key, cow_rel in (("cow", "entity/cow/cow"), ("mooshroom", "entity/cow/red_mooshroom")):
        cim = open_png_rgba(cow_rel, frame0=False)
        add_box(cow_key, "head", cim, 0, 0, 8, 8, 6)
        add_box(cow_key, "horn", cim, 22, 0, 1, 3, 1)
        add_box(cow_key, "body", cim, 18, 4, 12, 18, 10, rotate_x_90=True)
        add_box(cow_key, "udder", cim, 52, 0, 4, 6, 1, rotate_x_90=True)
        add_box(cow_key, "leg", cim, 0, 16, 4, 12, 4)

    # Sheep skin + fluffy outer fleece
    sheep = open_png_rgba("entity/sheep/sheep", frame0=False)
    add_box("sheep", "head", sheep, 0, 0, 6, 6, 8)
    add_box("sheep", "body", sheep, 28, 8, 8, 16, 6, rotate_x_90=True)
    add_box("sheep", "leg", sheep, 0, 16, 4, 12, 4)
    fur = open_png_rgba("entity/sheep/sheep_fur", frame0=False)
    add_box("sheep_fur", "head", fur, 0, 0, 6, 6, 6)
    add_box("sheep_fur", "body", fur, 28, 8, 8, 16, 6, rotate_x_90=True)
    add_box("sheep_fur", "leg", fur, 0, 16, 4, 6, 4)

    # Chicken
    chk = open_png_rgba("entity/chicken", frame0=False)
    add_box("chicken", "head", chk, 0, 0, 4, 6, 3)
    add_box("chicken", "beak", chk, 14, 0, 4, 2, 2)
    add_box("chicken", "wattle", chk, 14, 4, 2, 2, 2)
    add_box("chicken", "body", chk, 0, 9, 6, 8, 6, rotate_x_90=True)
    add_box("chicken", "leg", chk, 26, 0, 3, 5, 3)
    add_box("chicken", "wing", chk, 24, 13, 1, 4, 6)

    # Wolf
    wolf = open_png_rgba("entity/wolf/wolf", frame0=False)
    add_box("wolf", "head", wolf, 0, 0, 6, 6, 4)
    add_box("wolf", "ear", wolf, 16, 14, 2, 2, 1)
    add_box("wolf", "snout", wolf, 0, 10, 3, 3, 4)
    add_box("wolf", "body", wolf, 18, 14, 6, 9, 6, rotate_x_90=True)
    add_box("wolf", "chest", wolf, 21, 0, 8, 6, 7, rotate_x_90=True)
    add_box("wolf", "leg", wolf, 0, 18, 2, 8, 2)
    add_box("wolf", "tail", wolf, 9, 18, 2, 8, 2)

    # Creeper
    crp = open_png_rgba("entity/creeper/creeper", frame0=False)
    add_box("creeper", "head", crp, 0, 0, 8, 8, 8)
    add_box("creeper", "body", crp, 16, 16, 8, 12, 4)
    add_box("creeper", "leg", crp, 0, 16, 4, 6, 4)

    # Zombies (64x64)
    for zkey, zrel, zov in (
        ("zombie", "entity/zombie/zombie", None),
        ("husk", "entity/zombie/husk", None),
        ("drowned", "entity/zombie/drowned", "entity/zombie/drowned_outer_layer"),
    ):
        zim = open_composited_entity(zrel, zov)
        add_box(zkey, "head", zim, 0, 0, 8, 8, 8)
        add_box(zkey, "body", zim, 16, 16, 8, 12, 4)
        add_box(zkey, "arm", zim, 40, 16, 4, 12, 4)
        add_box(zkey, "leg", zim, 0, 16, 4, 12, 4)

    # Skeleton variants (64x32)
    for skey, srel, sov in (
        ("skeleton", "entity/skeleton/skeleton", None),
        ("stray", "entity/skeleton/stray", "entity/skeleton/stray_overlay"),
        ("bogged", "entity/skeleton/bogged", "entity/skeleton/bogged_overlay"),
        ("wither_skeleton", "entity/skeleton/wither_skeleton", None),
    ):
        sim = open_composited_entity(srel, sov)
        add_box(skey, "head", sim, 0, 0, 8, 8, 8)
        add_box(skey, "body", sim, 16, 16, 8, 12, 4)
        add_box(skey, "arm", sim, 40, 16, 2, 12, 2)
        add_box(skey, "leg", sim, 0, 16, 2, 12, 2)

    # Spiders (eyes composited)
    for spkey, sprel in (("spider", "entity/spider/spider"), ("cave_spider", "entity/spider/cave_spider")):
        sp = open_composited_entity(sprel, "entity/spider_eyes")
        add_box(spkey, "head", sp, 32, 4, 8, 8, 8)
        add_box(spkey, "body", sp, 0, 0, 6, 6, 6)
        add_box(spkey, "abdomen", sp, 0, 12, 10, 8, 12)
        add_box(spkey, "leg", sp, 18, 0, 16, 2, 2)

    # Enderman
    edm = open_composited_entity("entity/enderman/enderman", "entity/enderman/enderman_eyes")
    add_box("enderman", "head", edm, 0, 0, 8, 8, 8)
    add_box("enderman", "body", edm, 32, 16, 8, 12, 4)
    add_box("enderman", "limb", edm, 56, 0, 2, 30, 2)

    # Villager / Wandering Trader / Witch
    for vkey, vrel, vov in (
        ("villager", "entity/villager/villager", "entity/villager/type/plains"),
        ("wandering_trader", "entity/wandering_trader", None),
        ("witch", "entity/witch", None),
    ):
        vim = open_composited_entity(vrel, vov)
        add_box(vkey, "head", vim, 0, 0, 8, 10, 8)
        add_box(vkey, "nose", vim, 24, 0, 2, 4, 2)
        add_box(vkey, "body", vim, 0, 38, 8, 20, 6)
        add_box(vkey, "arm", vim, 44, 22, 4, 8, 4)
        add_box(vkey, "chestarm", vim, 40, 38, 8, 4, 4)
        add_box(vkey, "leg", vim, 0, 22, 4, 12, 4)

    # Iron Golem (128x128)
    ig = open_png_rgba("entity/iron_golem/iron_golem", frame0=False)
    add_box("iron_golem", "head", ig, 0, 0, 8, 10, 8)
    add_box("iron_golem", "nose", ig, 24, 0, 2, 4, 2)
    add_box("iron_golem", "body", ig, 0, 40, 18, 12, 11)
    add_box("iron_golem", "waist", ig, 0, 70, 9, 5, 6)
    add_box("iron_golem", "arm_r", ig, 60, 21, 4, 30, 6)
    add_box("iron_golem", "arm_l", ig, 60, 58, 4, 30, 6)
    add_box("iron_golem", "leg_r", ig, 37, 0, 6, 16, 5)
    add_box("iron_golem", "leg_l", ig, 60, 0, 6, 16, 5)

    # Slime & Magma Cube
    sl = open_png_rgba("entity/slime/slime", frame0=False)
    add_box("slime", "outer", sl, 0, 0, 8, 8, 8)
    add_box("slime", "core", sl, 0, 16, 6, 6, 6)
    # Composite inner face onto slime core front
    cf = patches["slime_core_front"].copy()
    cf.paste(sl.crop((32, 0, 34, 2)), (1, 1))
    cf.paste(sl.crop((32, 4, 34, 6)), (3, 1))
    cf.paste(sl.crop((32, 8, 33, 9)), (3, 4))
    patches["slime_core_front"] = cf

    mc = open_png_rgba("entity/slime/magmacube", frame0=False)
    add_box("magma_cube", "outer", mc, 0, 0, 8, 8, 8)
    add_box("magma_cube", "core", mc, 0, 16, 6, 6, 6)

    # Allay & Vex (32x32)
    for av_key, av_rel, arm_w in (("allay", "entity/allay/allay", 1), ("vex", "entity/illager/vex", 2)):
        add_spec(av_key, open_png_rgba(av_rel, frame0=False), [
            ("head", 0, 0, 5, 5, 5),
            ("body", 0, 10, 3, 4, 2),
            ("skirt", 0, 16, 3, 5, 2),
            ("arm_r", 23, 0, arm_w, 4, 2),
            ("arm_l", 23, 6, arm_w, 4, 2),
            ("wing_l", 16, 14, 0, 5, 8),
            ("wing_r", 16, 14, 0, 5, 8, False, True),
        ])

    # Illagers (64x64) & Zombie Villager (64x64)
    vill_common = [("head", 0, 0, 8, 10, 8), ("nose", 24, 0, 2, 4, 2), ("body", 16, 20, 8, 12, 6), ("coat", 0, 38, 8, 20, 6), ("leg_r", 0, 22, 4, 12, 4), ("leg_l", 0, 22, 4, 12, 4, False, True)]
    for ikey, irel in (("evoker", "entity/illager/evoker"), ("pillager", "entity/illager/pillager"), ("vindicator", "entity/illager/vindicator")):
        add_spec(ikey, open_png_rgba(irel, frame0=False), vill_common + [("arm_r", 40, 46, 4, 12, 4), ("arm_l", 40, 46, 4, 12, 4, False, True)])
    add_spec("zombie_villager", open_composited_entity("entity/zombie_villager/zombie_villager", "entity/zombie_villager/type/plains"), vill_common + [("arm_r", 44, 22, 4, 12, 4), ("arm_l", 44, 22, 4, 12, 4, False, True)])

    # Piglins (64x64)
    piglin_boxes = [
        ("head", 0, 0, 10, 8, 8), ("snout", 31, 1, 4, 4, 1), ("ear_r", 39, 6, 1, 5, 4), ("ear_l", 51, 6, 1, 5, 4),
        ("body", 16, 16, 8, 12, 4), ("arm_r", 40, 16, 4, 12, 4), ("arm_l", 32, 48, 4, 12, 4), ("leg_r", 0, 16, 4, 12, 4), ("leg_l", 16, 48, 4, 12, 4),
    ]
    for pkey, prel in (("piglin", "entity/piglin/piglin"), ("piglin_brute", "entity/piglin/piglin_brute"), ("zombified_piglin", "entity/piglin/zombified_piglin")):
        add_spec(pkey, open_png_rgba(prel, frame0=False), piglin_boxes)

    # Warden (128x128 composited with bioluminescent spots + heart)
    add_spec("warden", open_composited_entity("entity/warden/warden", "entity/warden/warden_bioluminescent_layer", "entity/warden/warden_heart"), [
        ("body", 0, 0, 18, 21, 11), ("head", 0, 32, 16, 16, 10),
        ("tendril_r", 52, 32, 16, 16, 0), ("tendril_l", 58, 0, 16, 16, 0),
        ("arm_r", 44, 50, 8, 28, 8), ("arm_l", 0, 58, 8, 28, 8),
        ("leg_r", 76, 48, 6, 13, 6), ("leg_l", 76, 76, 6, 13, 6),
        ("rib_r", 90, 11, 9, 21, 0), ("rib_l", 90, 11, 9, 21, 0, False, True),
    ])

    # Snow Golem (64x64 + carved pumpkin block overlay)
    add_spec("snow_golem", open_png_rgba("entity/snow_golem", frame0=False), [
        ("head", 0, 0, 8, 8, 8), ("body", 0, 16, 10, 10, 10), ("lower_body", 0, 36, 12, 12, 12), ("arm", 32, 0, 12, 2, 2),
    ])
    p_front = open_png_rgba("block/carved_pumpkin", size=(16, 16))
    p_side = open_png_rgba("block/pumpkin_side", size=(16, 16))
    p_top = open_png_rgba("block/pumpkin_top", size=(16, 16))
    for pf, fim in (("front", p_front), ("back", p_side), ("left", p_side), ("right", p_side), ("top", p_top), ("bottom", p_top)):
        patches[f"snow_golem_pumpkin_{pf}"] = fim

    # All custom HD entity sheets normalized into ENTITY_PATCHES
    for cname in ("normal", "normal_left", "normal_right", "trapped", "trapped_left", "trapped_right", "ender", "copper", "copper_left", "copper_right", "copper_exposed", "copper_exposed_left", "copper_exposed_right", "copper_weathered", "copper_weathered_left", "copper_weathered_right", "copper_oxidized", "copper_oxidized_left", "copper_oxidized_right"):
        crel = f"entity/chest/{cname}"
        if tex_exists(crel):
            patches[f"chest_sheet_{cname}"] = open_png_rgba(crel, size=(64, 64), frame0=False)
    for ename, trel, esz in (
        ("end_crystal", "entity/end_crystal/end_crystal", (64, 32)),
        ("end_crystal_beam", "entity/end_crystal/end_crystal_beam", (32, 64)),
        ("enchanting_table_book", "entity/enchanting_table_book", (64, 32)),
        ("shield_base_nopattern", "entity/shield_base_nopattern", (64, 64)),
    ):
        if tex_exists(trel):
            patches[ename] = open_png_rgba(trel, size=esz, frame0=False)

    # Horse family (64x64)
    horse_common = [
        ("body", 0, 32, 10, 10, 22), ("neck", 0, 35, 4, 12, 7), ("head", 0, 13, 6, 5, 7),
        ("snout", 0, 25, 4, 5, 5), ("mane", 56, 36, 2, 16, 2), ("tail", 42, 36, 3, 14, 4),
        ("leg_r", 48, 21, 4, 11, 4), ("leg_l", 48, 21, 4, 11, 4, False, True),
    ]
    for hkey, hrel, chested in (
        ("horse", "entity/horse/horse_brown", False),
        ("donkey", "entity/horse/donkey", True),
        ("mule", "entity/horse/mule", True),
        ("skeleton_horse", "entity/horse/horse_skeleton", False),
        ("zombie_horse", "entity/horse/horse_zombie", False),
    ):
        extra = [("ear", 0, 12, 2, 7, 1), ("chest", 26, 21, 8, 8, 3)] if chested else [("ear", 19, 16, 2, 3, 1)]
        add_spec(hkey, open_png_rgba(hrel, frame0=False), horse_common + extra)

    # Llamas (128x64)
    llama_boxes = [
        ("body", 29, 0, 12, 18, 10, True), ("neck", 0, 14, 8, 18, 6), ("snout", 0, 0, 4, 4, 9),
        ("ear", 17, 0, 3, 3, 2), ("leg", 29, 29, 4, 14, 4), ("chest_r", 45, 28, 8, 8, 3), ("chest_l", 45, 41, 8, 8, 3),
    ]
    for lkey, lov in (("llama", None), ("trader_llama", "entity/llama/decor/trader_llama")):
        add_spec(lkey, open_composited_entity("entity/llama/creamy", lov), llama_boxes)

    # Cats / Ocelot (64x32)
    cat_boxes = [
        ("body", 20, 0, 4, 16, 6, True), ("head", 0, 0, 5, 4, 5), ("snout", 0, 24, 3, 2, 2),
        ("ear_r", 0, 10, 1, 1, 2), ("ear_l", 6, 10, 1, 1, 2), ("tail", 0, 15, 1, 8, 1), ("tail2", 4, 15, 1, 8, 1),
        ("leg_back", 8, 13, 2, 6, 2), ("leg_front", 40, 0, 2, 10, 2),
    ]
    for ckey, crel in (("cat", "entity/cat/tabby"), ("ocelot", "entity/cat/ocelot")):
        add_spec(ckey, open_png_rgba(crel, frame0=False), cat_boxes)

    # Hoglin / Zoglin (128x64)
    hog_boxes = [
        ("body", 1, 1, 16, 14, 26), ("mane", 90, 33, 0, 10, 19), ("head", 61, 1, 14, 6, 19),
        ("ear_r", 1, 1, 6, 1, 4), ("ear_l", 1, 6, 6, 1, 4), ("horn_r", 10, 13, 2, 11, 2), ("horn_l", 1, 13, 2, 11, 2),
        ("leg_fr", 66, 42, 6, 14, 6), ("leg_fl", 41, 42, 6, 14, 6), ("leg_br", 21, 45, 5, 11, 5), ("leg_bl", 0, 45, 5, 11, 5),
    ]
    for hkey, hrel in (("hoglin", "entity/hoglin/hoglin"), ("zoglin", "entity/hoglin/zoglin")):
        add_spec(hkey, open_png_rgba(hrel, frame0=False), hog_boxes)

    # Guardians (64x64)
    guard_boxes = [("body", 0, 0, 12, 12, 16), ("eye", 8, 0, 2, 2, 1), ("spike", 0, 0, 2, 9, 2), ("tail", 40, 0, 4, 4, 8), ("tail_fin", 25, 19, 1, 9, 9)]
    for gkey, grel in (("guardian", "entity/guardian"), ("elder_guardian", "entity/guardian_elder")):
        add_spec(gkey, open_png_rgba(grel, frame0=False), guard_boxes)

    # Squids (64x32)
    squid_boxes = [("body", 0, 0, 12, 16, 12), ("tentacle", 48, 0, 2, 18, 2)]
    for sqk, sqr in (("squid", "entity/squid/squid"), ("glow_squid", "entity/squid/glow_squid")):
        add_spec(sqk, open_png_rgba(sqr, frame0=False), squid_boxes)

    # Individual distinct mobs
    single_mobs = [
        ("fox", ("entity/fox/fox",), [
            ("body", 24, 15, 6, 11, 6, True), ("head", 1, 5, 8, 6, 6), ("snout", 6, 18, 4, 2, 3),
            ("ear_r", 8, 1, 2, 2, 1), ("ear_l", 15, 1, 2, 2, 1), ("leg_r", 13, 24, 2, 6, 2), ("leg_l", 4, 24, 2, 6, 2), ("tail", 30, 0, 4, 9, 5, True),
        ]),
        ("goat", ("entity/goat/goat",), [
            ("body", 1, 1, 9, 11, 16), ("head", 34, 46, 5, 7, 10), ("horn", 12, 55, 2, 7, 2),
            ("ear", 2, 61, 3, 2, 1), ("goatee", 23, 52, 0, 7, 5),
            ("leg_fl", 49, 2, 3, 10, 3), ("leg_fr", 35, 2, 3, 10, 3), ("leg_bl", 36, 29, 3, 6, 3), ("leg_br", 49, 29, 3, 6, 3),
        ]),
        ("panda", ("entity/panda/panda",), [
            ("body", 0, 25, 19, 26, 13, True), ("head", 0, 6, 13, 10, 9), ("snout", 45, 16, 7, 5, 2), ("ear", 52, 25, 5, 4, 1), ("leg", 40, 0, 6, 9, 6),
        ]),
        ("polar_bear", ("entity/bear/polarbear",), [
            ("body", 0, 19, 14, 14, 11, True), ("chest", 39, 0, 12, 12, 10, True), ("head", 0, 0, 7, 7, 7),
            ("snout", 0, 44, 5, 3, 3), ("ear", 26, 0, 2, 2, 1), ("leg_back", 50, 22, 4, 10, 8), ("leg_front", 50, 40, 4, 10, 6),
        ]),
        ("camel", ("entity/camel/camel",), [
            ("body", 0, 25, 15, 12, 27), ("hump", 74, 0, 9, 5, 11), ("neck_low", 60, 24, 7, 8, 19),
            ("neck", 21, 0, 7, 14, 7), ("head", 50, 0, 5, 5, 6), ("ear_l", 45, 0, 3, 1, 2), ("ear_r", 67, 0, 3, 1, 2),
            ("tail_flat", 122, 0, 3, 14, 0), ("leg_fl", 0, 0, 5, 21, 5), ("leg_fr", 0, 26, 5, 21, 5), ("leg_bl", 58, 16, 5, 21, 5), ("leg_br", 94, 16, 5, 21, 5),
        ]),
        ("ravager", ("entity/illager/ravager",), [
            ("body", 0, 55, 14, 16, 20, True), ("neck", 68, 73, 10, 10, 18), ("head", 0, 0, 16, 20, 16),
            ("jaw", 0, 36, 16, 3, 16), ("horn_r", 74, 55, 2, 14, 4), ("horn_l", 74, 55, 2, 14, 4, False, True),
            ("leg_front", 64, 0, 8, 37, 8), ("leg_back", 96, 0, 8, 37, 8),
        ]),
        ("sniffer", ("entity/sniffer/sniffer",), [
            ("body", 62, 68, 25, 29, 40), ("head", 8, 15, 13, 18, 11), ("snout", 10, 57, 13, 12, 9),
            ("ear_l", 2, 0, 1, 19, 7), ("ear_r", 48, 0, 1, 19, 7),
            ("leg_fl", 0, 87, 7, 10, 8), ("leg_ml", 0, 105, 7, 10, 8), ("leg_bl", 0, 123, 7, 10, 8),
            ("leg_fr", 32, 87, 7, 10, 8), ("leg_mr", 32, 105, 7, 10, 8), ("leg_br", 32, 123, 7, 10, 8),
        ]),
        ("armadillo", ("entity/armadillo",), [
            ("body", 0, 40, 8, 8, 12), ("shell", 0, 20, 8, 8, 12), ("head", 43, 15, 3, 5, 2),
            ("ear_r", 43, 10, 2, 5, 0), ("ear_l", 47, 10, 2, 5, 0), ("tail", 44, 53, 1, 6, 1),
            ("leg_fl", 42, 43, 2, 3, 2), ("leg_fr", 51, 43, 2, 3, 2), ("leg_bl", 42, 31, 2, 3, 2), ("leg_br", 51, 31, 2, 3, 2),
        ]),
        ("rabbit", ("entity/rabbit/brown",), [
            ("body", 0, 0, 6, 5, 10), ("head", 32, 0, 5, 4, 5), ("nose", 32, 9, 1, 1, 1),
            ("ear_r", 52, 0, 2, 5, 1), ("ear_l", 58, 0, 2, 5, 1), ("tail", 52, 6, 3, 3, 2),
            ("leg_fr", 0, 15, 2, 7, 2), ("leg_fl", 8, 15, 2, 7, 2), ("leg_br", 16, 15, 2, 4, 5), ("leg_bl", 30, 15, 2, 4, 5),
            ("foot_r", 8, 24, 2, 1, 7), ("foot_l", 26, 24, 2, 1, 7),
        ]),
        ("axolotl", ("entity/axolotl/axolotl_lucy",), [
            ("body", 0, 11, 8, 4, 10), ("head", 0, 1, 8, 5, 5),
            ("gill_top", 3, 37, 8, 3, 0), ("gill_r", 0, 40, 3, 7, 0), ("gill_l", 11, 40, 3, 7, 0),
            ("tail_fin", 2, 19, 0, 5, 12), ("leg_flat", 2, 13, 3, 5, 0),
        ]),
        ("frog", ("entity/frog/temperate_frog",), [
            ("body", 3, 1, 7, 3, 9), ("head", 0, 13, 7, 3, 9), ("eye_r", 0, 0, 3, 2, 3), ("eye_l", 0, 5, 3, 2, 3),
            ("arm_l", 0, 32, 2, 3, 3), ("arm_r", 0, 38, 2, 3, 3), ("leg_l", 14, 25, 3, 3, 4), ("leg_r", 0, 25, 3, 3, 4),
            ("foot_l", 2, 32, 8, 0, 8), ("foot_r", 18, 32, 8, 0, 8),
        ]),
        ("turtle", ("entity/turtle/big_sea_turtle",), [
            ("body", 7, 37, 19, 20, 6, True), ("belly", 31, 1, 11, 18, 3, True), ("head", 3, 0, 6, 5, 6),
            ("leg_fr", 27, 30, 13, 1, 5), ("leg_fl", 27, 24, 13, 1, 5), ("leg_br", 1, 23, 4, 1, 10), ("leg_bl", 1, 12, 4, 1, 10),
        ]),
        ("bat", ("entity/bat",), [
            ("body", 0, 0, 3, 5, 2), ("head", 0, 7, 4, 3, 2), ("ear_r", 1, 15, 3, 5, 0), ("ear_l", 8, 15, 3, 5, 0),
            ("wing_r", 12, 0, 2, 7, 0), ("wing_l", 12, 7, 2, 7, 0), ("wing_tip_r", 16, 0, 6, 8, 0), ("wing_tip_l", 16, 8, 6, 8, 0), ("feet", 16, 16, 3, 2, 0),
        ]),
        ("bee", ("entity/bee/bee",), [
            ("body", 0, 0, 7, 7, 10), ("stinger", 26, 7, 0, 1, 2), ("wing_r", 0, 18, 9, 0, 6), ("wing_l", 0, 18, 9, 0, 6, False, True), ("leg_flat", 26, 1, 7, 2, 0),
        ]),
        ("parrot", ("entity/parrot/parrot_red_blue",), [
            ("body", 2, 8, 3, 6, 3), ("head", 2, 2, 2, 3, 2), ("crest", 10, 0, 2, 1, 4), ("beak", 11, 7, 1, 2, 1),
            ("feather", 2, 18, 0, 5, 4), ("wing", 19, 8, 1, 5, 3), ("tail", 22, 1, 3, 4, 1), ("leg", 14, 18, 1, 2, 1),
        ]),
        ("phantom", ("entity/phantom", "entity/phantom_eyes"), [
            ("body", 0, 8, 5, 3, 9), ("head", 0, 0, 7, 3, 5), ("tail", 3, 20, 3, 2, 6), ("tail_tip", 4, 29, 1, 1, 6),
            ("wing_l", 23, 12, 6, 2, 9), ("wing_tip_l", 16, 24, 13, 1, 9), ("wing_r", 23, 12, 6, 2, 9, False, True), ("wing_tip_r", 16, 24, 13, 1, 9, False, True),
        ]),
        ("blaze", ("entity/blaze",), [("head", 0, 0, 8, 8, 8), ("rod", 0, 16, 2, 8, 2)]),
        ("breeze", ("entity/breeze/breeze", "entity/breeze/breeze_eyes"), [("head", 0, 0, 8, 8, 8), ("brows", 4, 24, 10, 3, 4), ("rod", 0, 17, 2, 8, 2)]),
        ("ghast", ("entity/ghast/ghast",), [("body", 0, 0, 16, 16, 16), ("tentacle", 0, 0, 2, 9, 2)]),
        ("wither", ("entity/wither/wither",), [
            ("head", 0, 0, 8, 8, 8), ("head_side", 32, 0, 6, 6, 6), ("shoulders", 0, 16, 20, 3, 3),
            ("body", 0, 22, 3, 10, 3), ("rib", 24, 22, 11, 2, 2), ("tail", 12, 22, 3, 6, 3),
        ]),
        ("ender_dragon", ("entity/enderdragon/dragon", "entity/enderdragon/dragon_eyes"), [
            ("head", 112, 30, 16, 16, 16), ("snout", 176, 44, 12, 5, 16), ("jaw", 176, 65, 12, 4, 16),
            ("horn", 0, 0, 2, 4, 6), ("neck", 192, 104, 10, 10, 10), ("body", 0, 0, 24, 24, 64), ("scale", 220, 53, 2, 6, 12),
            ("wing_bone", 112, 88, 56, 8, 8), ("wing_skin", -56, 88, 56, 0, 56),
            ("wing_tip_bone", 112, 136, 56, 4, 4), ("wing_tip_skin", -56, 144, 56, 0, 56),
            ("leg_front", 112, 104, 8, 24, 8), ("leg_back", 0, 0, 16, 32, 16),
        ]),
        ("shulker", ("entity/shulker/shulker",), [("lid", 0, 0, 16, 12, 16), ("base", 0, 28, 16, 8, 16), ("head", 0, 52, 6, 6, 6)]),
        ("strider", ("entity/strider/strider",), [
            ("body", 0, 0, 16, 14, 16), ("leg_r", 0, 32, 4, 16, 4), ("leg_l", 0, 55, 4, 16, 4),
            ("bristle_l", 16, 33, 12, 0, 16), ("bristle_r", 16, 33, 12, 0, 16, False, True),
        ]),
        ("endermite", ("entity/endermite",), [("seg0", 0, 0, 4, 3, 2), ("seg1", 0, 5, 6, 4, 5), ("seg2", 0, 14, 3, 3, 1), ("seg3", 0, 18, 1, 2, 1)]),
        ("silverfish", ("entity/silverfish",), [
            ("seg0", 0, 0, 3, 2, 2), ("seg1", 0, 4, 4, 3, 2), ("seg2", 0, 9, 6, 4, 3), ("seg3", 0, 16, 3, 3, 3),
            ("seg4", 0, 22, 2, 2, 3), ("seg5", 11, 0, 2, 1, 2), ("seg6", 13, 4, 1, 1, 2), ("frill", 20, 0, 10, 8, 3),
        ]),
        ("cod", ("entity/fish/cod",), [
            ("body", 0, 0, 2, 4, 7), ("head", 11, 0, 2, 4, 3), ("nose", 0, 0, 2, 3, 1),
            ("fin_r", 22, 1, 2, 0, 2), ("fin_l", 22, 4, 2, 0, 2), ("tail_fin", 22, 3, 0, 4, 4), ("top_fin", 20, -6, 0, 1, 6),
        ]),
        ("salmon", ("entity/fish/salmon",), [
            ("body", 0, 0, 3, 5, 8), ("body_back", 0, 13, 3, 5, 8), ("head", 22, 0, 2, 4, 3),
            ("tail_fin", 20, 10, 0, 5, 6), ("top_fin", 0, 2, 0, 2, 4), ("fin_l", 0, 0, 2, 0, 2), ("fin_r", -4, 0, 2, 0, 2),
        ]),
        ("pufferfish", ("entity/fish/pufferfish",), [("body", 0, 0, 8, 8, 8), ("fin_r", 24, 0, 2, 1, 2), ("fin_l", 24, 3, 2, 1, 2), ("spikes", 14, 16, 8, 1, 1)]),
        ("tadpole", ("entity/tadpole/tadpole",), [("body", 0, 0, 3, 2, 3), ("tail_fin", 0, 0, 0, 2, 7)]),
        ("dolphin", ("entity/dolphin",), [
            ("body", 22, 0, 8, 7, 13), ("head", 0, 0, 8, 7, 6), ("nose", 0, 13, 2, 2, 4), ("tail", 0, 19, 4, 5, 11),
            ("tail_fin", 19, 20, 10, 1, 6), ("top_fin", 51, 0, 1, 4, 5), ("fin_r", 48, 20, 1, 4, 7), ("fin_l", 48, 20, 1, 4, 7, False, True),
        ]),
    ]
    for mkey, rels, boxes in single_mobs:
        add_spec(mkey, open_composited_entity(*rels), boxes)

    # Breeze wind swirl layer (128x128 separate texture)
    add_spec("breeze", open_png_rgba("entity/breeze/breeze_wind", frame0=False), [
        ("wind_bottom", 1, 83, 5, 7, 5), ("wind_mid", 74, 28, 12, 6, 12), ("wind_top", 0, 0, 18, 8, 18),
    ])

    # Tropical Fish (tinted clownfish orange + white pattern)
    trop_base = tint_image(open_png_rgba("entity/fish/tropical_a", frame0=False), (249, 128, 29))
    trop_pat = tint_image(open_png_rgba("entity/fish/tropical_a_pattern_1", frame0=False), (249, 255, 254))
    add_spec("tropical_fish", composite_images(trop_base, trop_pat), [
        ("body", 0, 0, 2, 3, 6), ("tail_fin", 22, -6, 0, 3, 6), ("top_fin", 10, -5, 0, 3, 6), ("fin_r", 2, 16, 2, 2, 0), ("fin_l", 2, 12, 2, 2, 0),
    ])

    # All 16 colored beds (64x64 BedRenderer UVs: native 16x16 top/bottom, 16x6 sides/ends, shared 3x3 oak leg)
    bed_colors = (
        "white", "orange", "magenta", "light_blue", "yellow", "lime", "pink", "gray",
        "light_gray", "cyan", "purple", "blue", "brown", "green", "red", "black",
    )
    leg_registered = False
    for col in bed_colors:
        if not tex_exists(f"entity/bed/{col}"):
            continue
        bf = get_bed_faces(col)
        if not leg_registered:
            leg_registered = True
            for fk in ("top", "bottom", "front", "back", "left", "right"):
                patches[f"bed_leg_{fk}"] = bf[f"leg_{fk}"]
        for part_key in ("head", "foot"):
            for fk in ("top", "bottom", "front", "back", "left", "right"):
                patches[f"bed_{col}_{part_key}_{fk}"] = bf[f"{part_key}_{fk}"]

    # Player Steve (wide) & Alex (slim) 64x64
    for pkey, prel, aw in (("steve", "entity/player/wide/steve", 4), ("alex", "entity/player/slim/alex", 3)):
        pim = open_png_rgba(prel, frame0=False)
        add_box(pkey, "head", pim, 0, 0, 8, 8, 8)
        add_box(pkey, "body", pim, 16, 16, 8, 12, 4)
        add_box(pkey, "arm_r", pim, 40, 16, aw, 12, 4)
        add_box(pkey, "arm_l", pim, 32, 48, aw, 12, 4)
        add_box(pkey, "leg_r", pim, 0, 16, 4, 12, 4)
        add_box(pkey, "leg_l", pim, 16, 48, 4, 12, 4)

    # End Portal Frame exact 16x13 side & Ender Eye cap patches
    epf_side = open_png_rgba("block/end_portal_frame_side", size=(16, 16))
    patches["end_portal_frame_side"] = epf_side.crop((0, 3, 16, 16))
    epf_eye = open_png_rgba("block/end_portal_frame_eye", size=(16, 16))
    eye_top = epf_eye.crop((4, 4, 12, 12))
    eye_side = epf_eye.crop((4, 0, 12, 3))
    patches["end_portal_eye_top"] = eye_top
    patches["end_portal_eye_side"] = eye_side

    # Arrow crossed fins & tail fletch (ArrowRenderer.java)
    arrow_im = open_png_rgba("entity/projectiles/arrow", frame0=False)
    arrow_blade = arrow_im.crop((0, 0, 16, 5))
    patches["arrow_blade_right"] = arrow_blade
    patches["arrow_blade_left"] = arrow_blade.transpose(Image.FLIP_LEFT_RIGHT)
    patches["arrow_tail"] = arrow_im.crop((0, 5, 5, 10))

    # Thrown Trident (TridentModel.java, rotated X so prong tips point forward -Z)
    tri = open_png_rgba("entity/trident", frame0=False)
    add_spec("trident", tri, [
        ("pole", 0, 6, 1, 25, 1, True),
        ("base", 4, 0, 3, 2, 1, True),
        ("left_spike", 4, 3, 1, 4, 1, True),
        ("middle_spike", 0, 0, 1, 4, 1, True),
        ("right_spike", 4, 3, 1, 4, 1, True, True),
    ])

    # Wind Charge (WindChargeModel.java)
    wc = open_png_rgba("entity/projectiles/wind_charge", frame0=False)
    add_spec("wind_charge", wc, [
        ("core", 0, 0, 4, 4, 4),
        ("mid", 0, 9, 6, 4, 6),
        ("outer", 15, 20, 8, 2, 8),
    ])

    # Potion liquid overlay + un-tinted bottles for dynamic splash/lingering tints
    patches["potion_overlay"] = open_png_rgba("item/potion_overlay", size=(16, 16))
    patches["splash_potion_bottle"] = open_png_rgba("item/splash_potion", size=(16, 16))
    patches["lingering_potion_bottle"] = open_png_rgba("item/lingering_potion", size=(16, 16))

    return patches


def make_cylor_studio_logo() -> Image.Image:
    """Render crisp white 320x80 CylorStudio boot splash logo (emblem + wordmark)."""
    font_candidates = [
        r"C:\Windows\Fonts\segoeuib.ttf",
        r"C:\Windows\Fonts\arialbd.ttf",
        r"C:\Windows\Fonts\calibrib.ttf",
        r"C:\Windows\Fonts\consolab.ttf",
        r"C:\Windows\Fonts\verdanab.ttf",
    ]
    font_path = next((p for p in font_candidates if os.path.exists(p)), None)
    lw, lh = 160, 40
    canvas = Image.new("RGBA", (lw, lh), (0, 0, 0, 0))
    draw = ImageDraw.Draw(canvas)

    bx, by, bw, bh = 5, 7, 26, 26
    draw.rectangle([bx + 1, by, bx + bw - 2, by + bh - 1], fill=(255, 255, 255, 255))
    draw.rectangle([bx, by + 1, bx + bw - 1, by + bh - 2], fill=(255, 255, 255, 255))
    pad = 3
    draw.rectangle([bx + pad, by + pad, bx + bw - 1 - pad, by + bh - 1 - pad], fill=(0, 0, 0, 0))
    ix, iy, iw, ih = bx + 6, by + 6, bw - 12, bh - 12
    draw.rectangle([ix, iy, ix + iw - 1, iy + 3], fill=(255, 255, 255, 255))
    draw.rectangle([ix, iy, ix + 3, iy + ih - 1], fill=(255, 255, 255, 255))
    draw.rectangle([ix, iy + ih - 4, ix + iw - 1, iy + ih - 1], fill=(255, 255, 255, 255))
    draw.rectangle([ix + iw - 4, iy + 5, ix + iw - 1, iy + ih - 6], fill=(255, 255, 255, 255))

    text = "CylorStudio"
    if font_path:
        size = 24
        font = ImageFont.truetype(font_path, size)
        while size > 10:
            font = ImageFont.truetype(font_path, size)
            bbox = draw.textbbox((0, 0), text, font=font)
            if (bbox[2] - bbox[0]) <= 118:
                break
            size -= 1
    else:
        font = ImageFont.load_default()

    bbox = draw.textbbox((0, 0), text, font=font)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    tx = 37 + max(0, (118 - tw) // 2) - bbox[0]
    ty = (lh - th) // 2 - bbox[1]

    txt_layer = Image.new("RGBA", (lw, lh), (0, 0, 0, 0))
    ImageDraw.Draw(txt_layer).text((tx, ty), text, font=font, fill=(255, 255, 255, 255))

    px_txt = txt_layer.load()
    px_can = canvas.load()
    for y in range(lh):
        for x in range(lw):
            if px_txt[x, y][3] >= 108:
                px_can[x, y] = (255, 255, 255, 255)

    return canvas.resize((320, 80), Image.NEAREST)


def build(dry_run=False, out_dir=OUT_DIR, items_only=False, gui_only=False):
    colormaps = load_colormaps()
    spawn_eggs = parse_spawn_egg_colors()
    blocks, block_flags, items = parse_game_catalogs()

    tex_registry = {}  # key -> 16x16 PIL RGBA
    tex_order = []     # index 1..N -> key
    tex_index = {}     # key -> 1-based index

    def ensure_idx(key):
        if key not in tex_index:
            tex_order.append(key)
            tex_index[key] = len(tex_order)
        return tex_index[key]

    # Resolve all blocks
    block_faces = {}
    for bid, bname in sorted(blocks.items()):
        res = resolve_block_images(bname, block_flags[bid], colormaps, tex_registry)
        if res:
            block_faces[bid] = res
            for k in res[:6]:
                if k:
                    ensure_idx(k)

    # Register breaking destroy_stage_0..9
    crack_indices = []
    for st in range(10):
        ck = f"block/destroy_stage_{st}"
        tex_registry[ck] = open_png_rgba(ck, size=(16, 16))
        crack_indices.append(ensure_idx(ck))

    # Ensure 100% of base block PNGs (excluding _n/_s/_e PBR maps) are registered into TexPackBlocks
    extra_block_textures = {}
    block_tex_dir = os.path.join(TEX_ROOT, "block")
    if os.path.isdir(block_tex_dir):
        for r_dir, _, fs in os.walk(block_tex_dir):
            for fn in sorted(fs):
                if not fn.lower().endswith(".png"):
                    continue
                stem = fn[:-4]
                if stem.endswith(("_n", "_s", "_e")):
                    continue
                full_p = os.path.join(r_dir, fn)
                rel_no_ext = os.path.relpath(full_p, block_tex_dir).replace("\\", "/")[:-4]
                tkey = f"block/{rel_no_ext}"
                if tkey not in tex_registry:
                    tex_registry[tkey] = open_png_rgba(tkey, size=(16, 16))
                extra_block_textures[rel_no_ext] = ensure_idx(tkey)

    # Build item icons (split between 2x padded 2D atlas and 64x64 paginated 3D atlases)
    icons_2d = []  # (iid, im16)
    icons_3d = []  # (iid, im64)
    iso_cache = {}
    for iid, (iname, bid) in sorted(items.items()):
        kind = resolve_item_icon(iid, iname, bid, block_faces, tex_registry, colormaps, spawn_eggs)
        if kind[0] == "2d":
            icons_2d.append((iid, kind[1]))
        elif kind[0] == "iso32":
            icons_3d.append((iid, kind[1]))
        else:
            _, tk, fk, rk, is_slab = kind
            ckey = (tk, fk, rk, is_slab)
            if ckey not in iso_cache:
                iso_cache[ckey] = render_iso_cube(tex_registry[tk], tex_registry[fk], tex_registry[rk], is_slab, size=64)
            icons_3d.append((iid, iso_cache[ckey]))

    # Pack 2x upscaled 2D items (32x32 + 2px padding = 36px stride; 28 cols x 28 rows = 784/page <= 1024x1024)
    pad2d = 2
    sz2d = 32
    stride2d = sz2d + pad2d * 2
    cols2d = 1024 // stride2d
    max_rows_2d = 1024 // stride2d
    per_page_2d = cols2d * max_rows_2d
    extra_item_names = []
    covered_items = {nm for _, (nm, _) in items.items()}
    item_tex_dir = os.path.join(TEX_ROOT, "item")
    if os.path.isdir(item_tex_dir):
        for r_dir, _, fs in os.walk(item_tex_dir):
            for fn in sorted(fs):
                if not fn.lower().endswith(".png"):
                    continue
                stem = fn[:-4]
                if stem.endswith(("_n", "_s", "_e")):
                    continue
                full_p = os.path.join(r_dir, fn)
                rel_no_ext = os.path.relpath(full_p, item_tex_dir).replace("\\", "/")[:-4]
                if rel_no_ext not in covered_items:
                    extra_item_names.append(rel_no_ext)

    item_atlases = []
    item_rects = {}
    extra_item_rects = {}

    def pack_2d_page(entries, start_aid):
        pages_out = []
        rects_out = {}
        num_p = max(1, math.ceil(len(entries) / per_page_2d))
        for pi in range(num_p):
            chunk = entries[pi * per_page_2d : (pi + 1) * per_page_2d]
            aid = start_aid + pi
            rows_p = max(1, math.ceil(len(chunk) / cols2d))
            wp, hp = cols2d * stride2d, rows_p * stride2d
            assert wp <= 1024 and hp <= 1024, f"2D atlas page {aid} exceeds EditableImage limit: {wp}x{hp}"
            aim = Image.new("RGBA", (wp, hp), (0, 0, 0, 0))
            for idx, (ekey, im16) in enumerate(chunk):
                x = (idx % cols2d) * stride2d + pad2d
                y = (idx // cols2d) * stride2d + pad2d
                im32 = im16.resize((sz2d, sz2d), Image.NEAREST)
                aim.paste(im32, (x, y))
                rects_out[ekey] = (aid, x, y, sz2d, sz2d)
            pages_out.append((aid, wp, hp, aim))
        return pages_out, rects_out

    primary_2d_pages, item_rects = pack_2d_page(icons_2d, 1)
    w2d, h2d = primary_2d_pages[0][1], primary_2d_pages[0][2]
    item_atlases.extend(primary_2d_pages)
    next_aid = primary_2d_pages[-1][0] + 1

    # Deduplicate 64x64 3D visuals and paginate into <=1024x1024 atlases (2px padding -> 68px stride, 15x15 = 225/page)
    pad3d = 2
    sz3d = 64
    stride3d = sz3d + pad3d * 2
    cols3d = 1024 // stride3d
    rows_per_page = 1024 // stride3d
    per_page = cols3d * rows_per_page
    unique_3d = []
    iso_idx_by_bytes = {}
    item_3d_uid = []
    for iid, im64 in icons_3d:
        bkey = im64.tobytes()
        uid = iso_idx_by_bytes.get(bkey)
        if uid is None:
            uid = len(unique_3d)
            iso_idx_by_bytes[bkey] = uid
            unique_3d.append(im64)
        item_3d_uid.append((iid, uid))

    slot3d = len(unique_3d)
    uid_rects = []
    num_3d_pages = max(1, math.ceil(slot3d / per_page))
    for page_i in range(num_3d_pages):
        chunk = unique_3d[page_i * per_page : (page_i + 1) * per_page]
        atlas_id = next_aid + page_i
        rows_p = max(1, math.ceil(len(chunk) / cols3d))
        w_p, h_p = cols3d * stride3d, rows_p * stride3d
        assert w_p <= 1024 and h_p <= 1024, f"3D atlas page {atlas_id} exceeds EditableImage limit: {w_p}x{h_p}"
        page_im = Image.new("RGBA", (w_p, h_p), (0, 0, 0, 0))
        for local_i, im64 in enumerate(chunk):
            x = (local_i % cols3d) * stride3d + pad3d
            y = (local_i // cols3d) * stride3d + pad3d
            page_im.paste(im64, (x, y))
            uid_rects.append((atlas_id, x, y, sz3d, sz3d))
        item_atlases.append((atlas_id, w_p, h_p, page_im))
    for iid, uid in item_3d_uid:
        item_rects[iid] = uid_rects[uid]
    next_aid += num_3d_pages

    if extra_item_names:
        extra_entries = [(nm, open_png_rgba(f"item/{nm}", size=(16, 16))) for nm in extra_item_names]
        extra_pages, extra_item_rects = pack_2d_page(extra_entries, next_aid)
        item_atlases.extend(extra_pages)

    # GUI sprites atlas (pack tightly with simple shelf packer into 512xH)
    gui_sprite_paths = {
        "hotbar": "gui/sprites/hud/hotbar",
        "hotbar_selection": "gui/sprites/hud/hotbar_selection",
        "hotbar_offhand_left": "gui/sprites/hud/hotbar_offhand_left",
        "hotbar_offhand_right": "gui/sprites/hud/hotbar_offhand_right",
        "crosshair": "gui/sprites/hud/crosshair",
        "xp_bg": "gui/sprites/hud/experience_bar_background",
        "xp_fill": "gui/sprites/hud/experience_bar_progress",
        "heart_container": "gui/sprites/hud/heart/container",
        "heart_container_blink": "gui/sprites/hud/heart/container_blinking",
        "heart_full": "gui/sprites/hud/heart/full",
        "heart_full_blink": "gui/sprites/hud/heart/full_blinking",
        "heart_half": "gui/sprites/hud/heart/half",
        "heart_abs_full": "gui/sprites/hud/heart/absorbing_full",
        "heart_abs_half": "gui/sprites/hud/heart/absorbing_half",
        "food_empty": "gui/sprites/hud/food_empty",
        "food_full": "gui/sprites/hud/food_full",
        "food_half": "gui/sprites/hud/food_half",
        "food_empty_hunger": "gui/sprites/hud/food_empty_hunger",
        "food_full_hunger": "gui/sprites/hud/food_full_hunger",
        "food_half_hunger": "gui/sprites/hud/food_half_hunger",
        "armor_empty": "gui/sprites/hud/armor_empty",
        "armor_full": "gui/sprites/hud/armor_full",
        "armor_half": "gui/sprites/hud/armor_half",
        "air": "gui/sprites/hud/air",
        "air_bursting": "gui/sprites/hud/air_bursting",
        "slot": "gui/sprites/container/slot",
        "furnace_lit": "gui/sprites/container/furnace/lit_progress",
        "furnace_burn": "gui/sprites/container/furnace/burn_progress",
        "toast_advancement": "gui/sprites/toast/advancement",
        "task_obtained": "gui/sprites/advancements/task_frame_obtained",
        "task_unobtained": "gui/sprites/advancements/task_frame_unobtained",
        "checkmark": "gui/sprites/icon/checkmark",
        "cross_btn": "gui/sprites/widget/cross_button",
        "cross_btn_hl": "gui/sprites/widget/cross_button_highlighted",
        "icon_language": "gui/sprites/icon/language",
        "icon_accessibility": "gui/sprites/icon/accessibility",
        "icon_search": "gui/sprites/icon/search",
        "icon_invite": "gui/sprites/icon/invite",
        "role_operator": "gui/sprites/player_list/remove_operator",
        "role_make_op": "gui/sprites/player_list/make_operator",
        "role_member": "item/nether_star",
        "role_visitor": "gui/sprites/spectator/teleport_to_player",
        "icon_locked": "gui/sprites/container/cartography_table/locked",
        "beacon_btn": "gui/sprites/container/beacon/button",
        "beacon_btn_dis": "gui/sprites/container/beacon/button_disabled",
        "beacon_btn_hl": "gui/sprites/container/beacon/button_highlighted",
        "beacon_btn_sel": "gui/sprites/container/beacon/button_selected",
        "beacon_confirm": "gui/sprites/container/beacon/confirm",
        "beacon_cancel": "gui/sprites/container/beacon/cancel",
    }
    gui_imgs = {name: open_png_rgba(rel, frame0=False) for name, rel in gui_sprite_paths.items()}
    for slot_icon in (
        "empty_armor_slot_helmet",
        "empty_armor_slot_chestplate",
        "empty_armor_slot_leggings",
        "empty_armor_slot_boots",
        "empty_armor_slot_shield",
    ):
        sim = open_png_rgba(f"item/{slot_icon}", frame0=False).copy()
        spx = sim.load()
        for yy in range(sim.height):
            for xx in range(sim.width):
                if spx[xx, yy][3] == 0:
                    spx[xx, yy] = (0, 0, 0, 0)
        gui_imgs[slot_icon] = sim.resize((32, 32), Image.NEAREST)

    def extract_player_face(skin_rel: str) -> Image.Image:
        """Composite 8x8 face + hat following Minecraft PlayerFaceRenderer.java UVs."""
        skin = open_png_rgba(skin_rel, frame0=False)
        return Image.alpha_composite(skin.crop((8, 8, 16, 16)), skin.crop((40, 8, 48, 16)))

    def make_bordered_tile(inner: Image.Image, border_rgba=(24, 24, 24, 255)) -> Image.Image:
        out = Image.new("RGBA", (inner.width + 2, inner.height + 2), border_rgba)
        out.paste(inner, (1, 1), inner)
        return out

    # Worlds tab icon: RealmsMainScreen icon/new_realm center Earth globe (16x16) with 1px dark rim -> 18x18
    new_realm_raw = open_png_rgba("gui/sprites/icon/new_realm", frame0=False)
    globe_core = new_realm_raw.crop((12, 2, 28, 18)).copy()
    for cx, cy in ((0, 0), (1, 1), (15, 0), (14, 1), (0, 15), (1, 14), (15, 15), (14, 14)):
        globe_core.putpixel((cx, cy), (0, 0, 0, 0))
    tab_worlds = Image.new("RGBA", (18, 18), (0, 0, 0, 0))
    for gy in range(16):
        for gx in range(16):
            if globe_core.getpixel((gx, gy))[3] > 0:
                for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    tab_worlds.putpixel((gx + 1 + dx, gy + 1 + dy), (22, 24, 28, 255))
    tab_worlds.paste(globe_core, (1, 1), globe_core)

    # Friends tab icon: overlapping Steve + Alex heads (PlayerFaceRenderer.java) -> 18x18
    steve_box = make_bordered_tile(extract_player_face("entity/player/wide/steve"))
    alex_box = make_bordered_tile(extract_player_face("entity/player/slim/alex"))
    tab_friends = Image.new("RGBA", (18, 18), (0, 0, 0, 0))
    tab_friends.paste(steve_box, (1, 2), steve_box)
    tab_friends.paste(alex_box, (7, 6), alex_box)

    # Multiplayers tab icon: server tower + LAN bus + 2 world screens (button/ping_5/realms palettes) -> 18x18
    btn_ref = open_png_rgba("gui/sprites/widget/button", frame0=False)
    ping_ref = open_png_rgba("gui/sprites/server_list/ping_5", frame0=False)
    tower_light = btn_ref.getpixel((100, 8))
    tower_dark = btn_ref.getpixel((100, 15))
    led_green = ping_ref.getpixel((8, 4))
    outline_dark = (24, 24, 24, 255)
    led_white = (242, 242, 242, 255)

    def crop_world_thumb(rel_path: str, size: tuple[int, int]) -> Image.Image:
        src = open_png_rgba(rel_path, frame0=False)
        band = src.crop((0, 56, 256, 200))
        return band.resize(size, Image.BILINEAR)

    tab_multi = Image.new("RGBA", (18, 18), (0, 0, 0, 0))
    mpx = tab_multi.load()
    for yy in range(2, 16):
        for xx in range(1, 7):
            mpx[xx, yy] = outline_dark if (xx in (1, 6) or yy in (2, 15)) else (tower_light if xx <= 4 else tower_dark)
    for lx in (3, 4):
        mpx[lx, 4] = led_white
        mpx[lx, 6] = led_white
    mpx[3, 12] = led_green
    mpx[7, 9] = outline_dark
    mpx[8, 9] = outline_dark
    for yy in range(5, 14):
        mpx[8, yy] = outline_dark
    mpx[9, 5] = outline_dark
    mpx[9, 13] = outline_dark
    for sy_base, thumb_rel in ((2, "gui/realms/new_world"), (10, "gui/presets/isles")):
        for yy in range(sy_base, sy_base + 6):
            for xx in range(10, 18):
                if xx in (10, 17) or yy in (sy_base, sy_base + 5):
                    mpx[xx, yy] = outline_dark
        tab_multi.paste(crop_world_thumb(thumb_rel, (6, 4)), (11, sy_base + 1))

    def make_chamfer_panel(size: int, chamfer: int, fill, bevel_tl, bevel_br, border):
        im = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        px = im.load()
        for yy in range(size):
            for xx in range(size):
                cx = min(xx, size - 1 - xx)
                cy = min(yy, size - 1 - yy)
                if cx + cy < chamfer:
                    continue
                is_edge = (xx == 0 or yy == 0 or xx == size - 1 or yy == size - 1)
                is_diag = (cx + cy == chamfer) or (cx + cy == chamfer + 1 and cx <= chamfer and cy <= chamfer)
                if is_edge or is_diag:
                    px[xx, yy] = border
                elif yy == 1 or xx == 1:
                    px[xx, yy] = bevel_tl
                elif yy == size - 2 or xx == size - 2:
                    px[xx, yy] = bevel_br
                else:
                    px[xx, yy] = fill
        return im

    def build_touch_control_sprites() -> dict[str, Image.Image]:
        out: dict[str, Image.Image] = {}
        black = (0, 0, 0, 255)
        # Left Joystick pad (58x58 translucent light-gray frosted ring) & knob (26x26 beveled gray)
        joy_bg = make_chamfer_panel(
            58,
            2,
            (208, 210, 212, 124),
            (236, 238, 240, 146),
            (168, 170, 174, 142),
            (18, 18, 18, 224),
        )
        jpx = joy_bg.load()
        for yy in range(4, 54):
            for xx in range(4, 54):
                cx = min(xx - 4, 53 - xx)
                cy = min(yy - 4, 53 - yy)
                if cx + cy < 2:
                    continue
                if 13 <= xx <= 44 and 13 <= yy <= 44:
                    icx = min(xx - 13, 44 - xx)
                    icy = min(yy - 13, 44 - yy)
                    if icx + icy >= 1:
                        jpx[xx, yy] = (232, 234, 236, 114)
        out["touch_joy_bg"] = joy_bg

        out["touch_joy_knob"] = make_chamfer_panel(
            26,
            1,
            (122, 122, 122, 248),
            (156, 156, 156, 252),
            (78, 78, 78, 252),
            black,
        )

        def new_btn() -> Image.Image:
            return make_chamfer_panel(
                20,
                1,
                (116, 116, 116, 224),
                (148, 148, 148, 236),
                (76, 76, 76, 236),
                black,
            )

        # Sprint ">>" (double right chevron, 20x20)
        b_sprint = new_btn()
        spx = b_sprint.load()
        for yy in range(6, 14):
            d = min(abs(yy - 9), abs(yy - 10))
            for ox in (9, 14):
                spx[ox - d, yy] = black
                spx[ox - d - 1, yy] = black
        out["touch_sprint"] = b_sprint

        # Sword hit icon (diagonal blade top-right, pommel bottom-left, 20x20)
        b_sword = new_btn()
        wpx = b_sword.load()
        sword_pts = [
            (14, 4), (15, 4), (15, 5),
            (13, 5), (14, 5), (14, 6),
            (12, 6), (13, 6), (13, 7),
            (11, 7), (12, 7), (12, 8),
            (10, 8), (11, 8), (11, 9),
            (9, 9), (10, 9), (10, 10),
            (8, 10), (9, 10), (9, 11),
            (8, 11),
            (5, 10), (6, 10), (5, 11), (6, 11), (7, 11), (7, 12),
            (8, 12), (8, 13), (9, 13), (9, 14),
            (6, 13), (5, 14), (4, 14), (4, 15), (5, 15),
        ]
        for xx, yy in sword_pts:
            wpx[xx, yy] = black
        out["touch_sword"] = b_sword

        # Jump "^" arrow above floor bar (20x20)
        b_jump = new_btn()
        upx = b_jump.load()
        for row_idx, half_w in enumerate((1, 2, 3, 4, 5)):
            yy = 4 + row_idx
            for xx in range(10 - half_w, 10 + half_w):
                upx[xx, yy] = black
        for yy in range(9, 12):
            for xx in range(8, 12):
                upx[xx, yy] = black
        for xx in range(6, 14):
            upx[xx, 14] = black
        out["touch_jump"] = b_jump

        # Sneak "v" arrow above floor bar (20x20)
        b_sneak = new_btn()
        dpx = b_sneak.load()
        for yy in range(4, 7):
            for xx in range(8, 12):
                dpx[xx, yy] = black
        for row_idx, half_w in enumerate((5, 4, 3, 2, 1)):
            yy = 7 + row_idx
            for xx in range(10 - half_w, 10 + half_w):
                dpx[xx, yy] = black
        for xx in range(6, 14):
            dpx[xx, 14] = black
        out["touch_sneak"] = b_sneak

        # Crosshair "+" 4-dash reticle (20x20)
        b_cross = new_btn()
        cpx = b_cross.load()
        for yy in range(4, 8):
            cpx[9, yy] = black
            cpx[10, yy] = black
        for yy in range(12, 16):
            cpx[9, yy] = black
            cpx[10, yy] = black
        for xx in range(4, 8):
            cpx[xx, 9] = black
            cpx[xx, 10] = black
        for xx in range(12, 16):
            cpx[xx, 9] = black
            cpx[xx, 10] = black
        out["touch_crosshair"] = b_cross

        return out

    gui_imgs["tab_worlds"] = tab_worlds
    gui_imgs["tab_friends"] = tab_friends
    def build_font_sprites() -> tuple[dict[str, Image.Image], dict[str, tuple[str, int, int, int]]]:
        """Extract crisp 4x bitmap digits & symbols from Minecraft ascii.png (supports 128x128 & 256x256+ HD)."""
        ascii_im = open_png_rgba("font/ascii", frame0=False)
        cw, ch = ascii_im.width // 16, ascii_im.height // 16
        f_mult = max(1, cw // 8)
        chars = [
            ("0", "font_0"), ("1", "font_1"), ("2", "font_2"), ("3", "font_3"), ("4", "font_4"),
            ("5", "font_5"), ("6", "font_6"), ("7", "font_7"), ("8", "font_8"), ("9", "font_9"),
            ("+", "font_plus"), ("-", "font_minus"), ("/", "font_slash"), ("%", "font_pct"),
            ("x", "font_x"), (".", "font_dot"), (":", "font_colon"),
        ]
        sprites: dict[str, Image.Image] = {}
        glyphs: dict[str, tuple[str, int, int, int]] = {}
        scale_f = 4
        glyph_h = 7
        for c, key in chars:
            code = ord(c)
            gx0, gy0 = (code % 16) * cw, (code // 16) * ch
            cell = ascii_im.crop((gx0, gy0, gx0 + cw, gy0 + ch))
            bb = cell.getbbox()
            if bb is None:
                continue
            w_log = max(1, round((bb[2] - bb[0]) / f_mult))
            crop_g = cell.crop((bb[0], 0, bb[2], min(ch, glyph_h * f_mult)))
            dst_sz = (w_log * scale_f, glyph_h * scale_f)
            resamp = Image.BOX if (crop_g.width > dst_sz[0] or crop_g.height > dst_sz[1]) else Image.NEAREST
            sprites[key] = crop_g.resize(dst_sz, resamp)
            glyphs[c] = (key, w_log, glyph_h, w_log + 1)
        return sprites, glyphs

    gui_imgs["tab_multiplayers"] = tab_multi
    gui_imgs["world_thumb_0"] = crop_world_thumb("gui/presets/isles", (64, 36))
    gui_imgs["world_thumb_1"] = crop_world_thumb("gui/realms/new_world", (64, 36))
    gui_imgs["world_thumb_2"] = crop_world_thumb("gui/realms/survival_spawn", (64, 36))
    gui_imgs.update(build_touch_control_sprites())
    font_sprites, font_glyphs = build_font_sprites()
    gui_imgs.update(font_sprites)

    gui_w = 512
    gui_pad = 2
    gx, gy, row_h = gui_pad, gui_pad, 0
    gui_rects = {}
    for name, gim in sorted(gui_imgs.items(), key=lambda kv: (-kv[1].height, kv[0])):
        w, h = gim.size
        if gx + w + gui_pad > gui_w:
            gx = gui_pad
            gy += row_h + gui_pad
            row_h = 0
        gui_rects[name] = (gx, gy, w, h)
        gx += w + gui_pad
        row_h = max(row_h, h)
    gui_h = gy + row_h + gui_pad
    gui_atlas = Image.new("RGBA", (gui_w, gui_h), (0, 0, 0, 0))
    for name, (x, y, w, h) in gui_rects.items():
        gui_atlas.paste(gui_imgs[name], (x, y))

    # Separate 9-slice widget button PNGs + sun/moon + entity patches
    widgets = {
        "button": open_png_rgba("gui/sprites/widget/button", frame0=False),
        "button_hl": open_png_rgba("gui/sprites/widget/button_highlighted", frame0=False),
        "button_dis": open_png_rgba("gui/sprites/widget/button_disabled", frame0=False),
    }
    env_sun = open_png_rgba("environment/sun", size=(128, 128), frame0=False)
    _moon_raw = open_png_rgba("environment/moon_phases", frame0=False)
    env_moon = _moon_raw.crop((0, 0, _moon_raw.width // 4, _moon_raw.height // 2)).resize((128, 128), Image.BOX)
    _np_raw = open_png_rgba("block/nether_portal", frame0=False)
    if _np_raw.width > 64:
        _np_frames = min(16, max(1, _np_raw.height // _np_raw.width))
        env_nether_portal = _np_raw.crop((0, 0, _np_raw.width, _np_raw.width * _np_frames)).resize((64, 64 * _np_frames), Image.BOX)
    else:
        env_nether_portal = _np_raw
    env_rain = open_png_rgba("environment/rain", size=(128, 512), frame0=False)
    env_snow = open_png_rgba("environment/snow", size=(128, 512), frame0=False)
    env_end_base, env_end_l1, env_end_l2 = make_end_portal_layers()
    env_cylor_studio = make_cylor_studio_logo()
    env_beacon_beam = open_png_rgba("entity/beacon_beam", size=(32, 32), frame0=False) if open_png_rgba("entity/beacon_beam", frame0=False).width > 64 else open_png_rgba("entity/beacon_beam", frame0=False)
    entity_patches = build_entity_patches()
    shape_templates, shapes_by_bid = block_shape_builder.build_block_shapes(
        ASSETS, blocks, block_flags, colormaps, tex_registry, ensure_idx, open_png_rgba, tint_image, extract_mc_box, entity_patches
    )

    # Build raw block bytes
    raw_block_bytes = bytearray()
    block_avg_rgb = {}
    for key in tex_order:
        im = tex_registry[key]
        raw_block_bytes.extend(im.tobytes())
        # Compute opaque average RGB for break particles
        px = im.load()
        sr, sg, sb, n = 0, 0, 0, 0
        for yy in range(16):
            for xx in range(16):
                r, g, b, a = px[xx, yy]
                if a >= 32:
                    sr += r; sg += g; sb += b; n += 1
        block_avg_rgb[key] = (sr // n, sg // n, sb // n) if n else (160, 160, 160)

    print(f"Unique block+crack 16x16 tex: {len(tex_order)} ({len(raw_block_bytes)/1024:.1f} KB raw)")
    print(f"Resolved blocks: {len(block_faces)} / {len(blocks)}")
    print(f"2D item icons: {len(icons_2d)} -> atlas1 {w2d}x{h2d}")
    page_summary = ", ".join(f"atlas{aid}:{aw}x{ah}" for (aid, aw, ah, _) in item_atlases[1:])
    print(f"3D cube item icons: {len(icons_3d)} (unique {slot3d}) -> {page_summary}")
    print(f"GUI atlas: {gui_w}x{gui_h} ({len(gui_rects)} sprites, {len(font_glyphs)} font glyphs), Widgets: {len(widgets)}, Entity patches: {len(entity_patches)}")
    print(f"Non-full block shapes: {len(shapes_by_bid)} blocks across {len(shape_templates)} templates")

    if dry_run:
        return

    os.makedirs(out_dir, exist_ok=True)

    # 1) Emit TexPackBlocks.luau
    face_lines = []
    for bid in sorted(block_faces.keys()):
        tk, bk, fk, back_k, lk, rk, mode = block_faces[bid]
        avg_key = tk if tk else fk
        ar, ag, ab = block_avg_rgb[avg_key]
        i0 = tex_index[tk] if tk else 0
        i1 = tex_index[bk] if bk else 0
        i2 = tex_index[fk] if fk else 0
        i3 = tex_index[back_k] if back_k else 0
        i4 = tex_index[lk] if lk else 0
        i5 = tex_index[rk] if rk else 0
        face_lines.append(
            f"\t[{bid}] = {{ {i0}, {i1}, {i2}, {i3}, {i4}, {i5}, {mode}, {ar}, {ag}, {ab} }},"
        )
    crack_str = ", ".join(str(i) for i in crack_indices)
    extra_tex_lines = [f'\t["{k}"] = {v},' for k, v in sorted(extra_block_textures.items())]
    blocks_src = f"""--!strict
-- Auto-generated from Minecraft 1.21.1 blockstates, models, and textures.
-- Each entry: {{ topIdx, bottomIdx, frontIdx, backIdx, leftIdx, rightIdx, mode (0=opaque,1=alpha,2=cross,3=fluid), r, g, b }}
local TexPackBlocks = {{}}

TexPackBlocks.TEX_COUNT = {len(tex_order)}
TexPackBlocks.CRACK_INDICES = {{ {crack_str} }}
TexPackBlocks.DATA_CHUNKS = {chunk_b64_luau(bytes(raw_block_bytes))}

TexPackBlocks.FACES = {{
{chr(10).join(face_lines)}
}} :: {{ [number]: {{ number }} }}

TexPackBlocks.EXTRA_TEXTURES = {{
{chr(10).join(extra_tex_lines)}
}} :: {{ [string]: number }}

return TexPackBlocks
"""
    if not items_only and not gui_only:
        with open(os.path.join(out_dir, "TexPackBlocks.luau"), "w", encoding="utf-8") as f:
            f.write(blocks_src)

    # 2) Emit TexPackItems.luau
    atlas_entries = []
    for aid, aw, ah, aim in item_atlases:
        atlas_entries.append(f"\t[{aid}] = {{\n\t\tw = {aw},\n\t\th = {ah},\n\t\tchunks = {chunk_b64_luau(aim.tobytes())},\n\t}},")
    rect_lines = []
    for iid in sorted(item_rects.keys()):
        atlas_id, x, y, w, h = item_rects[iid]
        rect_lines.append(f"\t[{iid}] = {{ {atlas_id}, {x}, {y}, {w}, {h} }},")
    extra_item_lines = []
    for inm in sorted(extra_item_rects.keys()):
        atlas_id, x, y, w, h = extra_item_rects[inm]
        extra_item_lines.append(f'\t["{inm}"] = {{ {atlas_id}, {x}, {y}, {w}, {h} }},')
    items_src = f"""--!strict
-- Auto-generated from Minecraft 1.21.1 item & block models ({len(item_rects)} items + {len(extra_item_rects)} extra sprites across {len(item_atlases)} padded atlases).
-- ATLAS[1] = 32x32 2D sprites ({w2d}x{h2d}); ATLAS[2..{len(item_atlases)}] = 64x64 3D item renders & extra 2D sprites.
local TexPackItems = {{}}

TexPackItems.ATLASES = {{
{chr(10).join(atlas_entries)}
}} :: {{ [number]: {{ w: number, h: number, chunks: {{ string }} }} }}

TexPackItems.ATLAS1_W = TexPackItems.ATLASES[1].w
TexPackItems.ATLAS1_H = TexPackItems.ATLASES[1].h
TexPackItems.ATLAS1_CHUNKS = TexPackItems.ATLASES[1].chunks

TexPackItems.RECTS = {{
{chr(10).join(rect_lines)}
}} :: {{ [number]: {{ number }} }}

TexPackItems.EXTRA_ITEMS = {{
{chr(10).join(extra_item_lines)}
}} :: {{ [string]: {{ number }} }}

return TexPackItems
"""
    if not gui_only:
        with open(os.path.join(out_dir, "TexPackItems.luau"), "w", encoding="utf-8") as f:
            f.write(items_src)

    # 3) Emit TexPackGuiAndMobs.luau
    gui_lines = []
    for name in sorted(gui_rects.keys()):
        x, y, w, h = gui_rects[name]
        gui_lines.append(f'\t["{name}"] = {{ {x}, {y}, {w}, {h} }},')

    font_lines = []
    for ch_char, (fkey, gw, gh, gadv) in font_glyphs.items():
        esc_ch = ch_char.replace('"', '\\"')
        font_lines.append(f'\t["{esc_ch}"] = {{ key = "{fkey}", w = {gw}, h = {gh}, adv = {gadv} }},')

    widget_lines = []
    for name, wim in widgets.items():
        b64 = base64.b64encode(ZSTD.compress(wim.tobytes())).decode("ascii")
        widget_lines.append(f'\t["{name}"] = {{ w = {wim.width}, h = {wim.height}, b64 = "{b64}" }},')

    ent_lines = []
    for name, eim in sorted(entity_patches.items()):
        b64 = base64.b64encode(ZSTD.compress(eim.tobytes())).decode("ascii")
        ent_lines.append(f'\t["{name}"] = {{ w = {eim.width}, h = {eim.height}, b64 = "{b64}" }},')

    sun_b64 = base64.b64encode(ZSTD.compress(env_sun.tobytes())).decode("ascii")
    moon_b64 = base64.b64encode(ZSTD.compress(env_moon.tobytes())).decode("ascii")
    np_b64 = base64.b64encode(ZSTD.compress(env_nether_portal.tobytes())).decode("ascii")
    rain_b64 = base64.b64encode(ZSTD.compress(env_rain.tobytes())).decode("ascii")
    snow_b64 = base64.b64encode(ZSTD.compress(env_snow.tobytes())).decode("ascii")
    ep_base_b64 = base64.b64encode(ZSTD.compress(env_end_base.tobytes())).decode("ascii")
    ep_l1_b64 = base64.b64encode(ZSTD.compress(env_end_l1.tobytes())).decode("ascii")
    ep_l2_b64 = base64.b64encode(ZSTD.compress(env_end_l2.tobytes())).decode("ascii")
    cs_b64 = base64.b64encode(ZSTD.compress(env_cylor_studio.tobytes())).decode("ascii")
    bb_b64 = base64.b64encode(ZSTD.compress(env_beacon_beam.tobytes())).decode("ascii")

    gui_src = f"""--!strict
-- Auto-generated from Minecraft 1.21.1 GUI, Widgets, Environment, and Entity PNGs.
local TexPackGuiAndMobs = {{}}

TexPackGuiAndMobs.GUI_W = {gui_w}
TexPackGuiAndMobs.GUI_H = {gui_h}
TexPackGuiAndMobs.GUI_CHUNKS = {chunk_b64_luau(gui_atlas.tobytes())}

TexPackGuiAndMobs.GUI_RECTS = {{
{chr(10).join(gui_lines)}
}} :: {{ [string]: {{ number }} }}

TexPackGuiAndMobs.FONT_GLYPHS = {{
{chr(10).join(font_lines)}
}} :: {{ [string]: {{ key: string, w: number, h: number, adv: number }} }}

TexPackGuiAndMobs.WIDGETS = {{
{chr(10).join(widget_lines)}
}}

TexPackGuiAndMobs.ENV = {{
\tsun = {{ w = {env_sun.width}, h = {env_sun.height}, b64 = "{sun_b64}" }},
\tmoon = {{ w = {env_moon.width}, h = {env_moon.height}, b64 = "{moon_b64}" }},
\tnether_portal = {{ w = {env_nether_portal.width}, h = {env_nether_portal.height}, b64 = "{np_b64}" }},
\train = {{ w = {env_rain.width}, h = {env_rain.height}, b64 = "{rain_b64}" }},
\tsnow = {{ w = {env_snow.width}, h = {env_snow.height}, b64 = "{snow_b64}" }},
\tend_portal_base = {{ w = {env_end_base.width}, h = {env_end_base.height}, b64 = "{ep_base_b64}" }},
\tend_portal_layer1 = {{ w = {env_end_l1.width}, h = {env_end_l1.height}, b64 = "{ep_l1_b64}" }},
\tend_portal_layer2 = {{ w = {env_end_l2.width}, h = {env_end_l2.height}, b64 = "{ep_l2_b64}" }},
\tcylor_studio = {{ w = {env_cylor_studio.width}, h = {env_cylor_studio.height}, b64 = "{cs_b64}" }},
\tbeacon_beam = {{ w = {env_beacon_beam.width}, h = {env_beacon_beam.height}, b64 = "{bb_b64}" }},
}}

TexPackGuiAndMobs.ENTITY_PATCHES = {{
{chr(10).join(ent_lines)}
}}

return TexPackGuiAndMobs
"""
    if not items_only:
        with open(os.path.join(out_dir, "TexPackGuiAndMobs.luau"), "w", encoding="utf-8") as f:
            f.write(gui_src)

    if not items_only and not gui_only:
        # 4) Emit TexPackBlockShapes.luau
        shapes_src = block_shape_builder.emit_luau(shape_templates, shapes_by_bid)
        with open(os.path.join(out_dir, "TexPackBlockShapes.luau"), "w", encoding="utf-8") as f:
            f.write(shapes_src)

    if items_only:
        out_files = ("TexPackItems.luau",)
    elif gui_only:
        out_files = ("TexPackGuiAndMobs.luau",)
    else:
        out_files = ("TexPackBlocks.luau", "TexPackItems.luau", "TexPackGuiAndMobs.luau", "TexPackBlockShapes.luau")
    for fn in out_files:
        sz = os.path.getsize(os.path.join(out_dir, fn))
        print(f"Wrote {fn}: {sz/1024:.1f} KB")


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--check", action="store_true")
    ap.add_argument("--out", default=OUT_DIR)
    ap.add_argument("--items-only", action="store_true")
    ap.add_argument("--gui-only", action="store_true")
    ap.add_argument("--extra-only", action="store_true")
    args = ap.parse_args()
    if args.extra_only:
        from build_extra_meta import build_extra_meta
        build_extra_meta(out_dir=args.out, dry_run=args.check)
    if not args.extra_only or args.items_only or args.gui_only:
        build(dry_run=args.check, out_dir=args.out, items_only=args.items_only, gui_only=args.gui_only)
    if not args.extra_only and not args.items_only and not args.gui_only:
        from build_extra_meta import build_extra_meta
        build_extra_meta(out_dir=args.out, dry_run=args.check)
