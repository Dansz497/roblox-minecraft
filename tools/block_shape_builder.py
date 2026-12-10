"""Extracts Minecraft 1.21.1 non-full-cube block geometry, cropped UVs, and entity block shapes."""
import json
import math
import os
import re
from pathlib import Path
from typing import Any, Callable, Dict, List, Optional, Tuple
from PIL import Image

import mc_item_renderer as mir

AXIS_IDX = {"x": 1, "y": 2, "z": 3}
FACE_NAMES = ("up", "down", "north", "south", "west", "east")
FACE_TO_IDX = {"up": 1, "down": 2, "north": 3, "south": 4, "west": 5, "east": 6}
ROT_Y_FACE_CW = {"north": "east", "east": "south", "south": "west", "west": "north", "up": "up", "down": "down"}

DYE_DIFFUSE_RGB: Dict[str, Tuple[int, int, int]] = {
    "white": (249, 255, 254),
    "orange": (249, 128, 29),
    "magenta": (199, 78, 189),
    "light_blue": (58, 179, 218),
    "yellow": (254, 216, 61),
    "lime": (128, 199, 31),
    "pink": (243, 139, 170),
    "gray": (71, 79, 82),
    "light_gray": (157, 157, 151),
    "cyan": (22, 156, 156),
    "purple": (137, 50, 184),
    "blue": (60, 68, 170),
    "brown": (131, 84, 50),
    "green": (94, 124, 22),
    "red": (176, 46, 38),
    "black": (29, 29, 33),
}


def _rot_pt_y_cw(x: float, y: float, z: float, steps: int) -> Tuple[float, float, float]:
    steps %= 4
    px, pz = x - 8.0, z - 8.0
    for _ in range(steps):
        px, pz = -pz, px
    return round(px + 8.0, 4), round(y, 4), round(pz + 8.0, 4)


def _rot_elem_y_cw(el: dict, steps: int) -> dict:
    steps %= 4
    if steps == 0:
        return json.loads(json.dumps(el))
    fr = list(el["from"])
    to = list(el["to"])
    p0 = _rot_pt_y_cw(fr[0], fr[1], fr[2], steps)
    p1 = _rot_pt_y_cw(to[0], to[1], to[2], steps)
    nfr = [min(p0[i], p1[i]) for i in range(3)]
    nto = [max(p0[i], p1[i]) for i in range(3)]

    rot = None
    if el.get("rotation"):
        r = dict(el["rotation"])
        ox, oy, oz = _rot_pt_y_cw(r["origin"][0], r["origin"][1], r["origin"][2], steps)
        ax = r["axis"]
        ang = float(r["angle"])
        for _ in range(steps):
            if ax == "z":
                ax = "x"
                ang = -ang
            elif ax == "x":
                ax = "z"
        rot = {
            "origin": [ox, oy, oz],
            "axis": ax,
            "angle": ang,
            "rescale": bool(r.get("rescale", False)),
        }

    faces = {}
    for fname, fd in el.get("faces", {}).items():
        nf = fname
        for _ in range(steps):
            nf = ROT_Y_FACE_CW[nf]
        nfd = dict(fd)
        frot = int(nfd.get("rotation", 0))
        if fname == "up":
            frot = (frot + 90 * steps) % 360
        elif fname == "down":
            frot = (frot - 90 * steps) % 360
        if frot:
            nfd["rotation"] = frot
        elif "rotation" in nfd:
            del nfd["rotation"]
        faces[nf] = nfd

    out = {"from": nfr, "to": nto, "faces": faces}
    if rot:
        out["rotation"] = rot
    return out


def _rot_pt_x_mc(x: float, y: float, z: float, steps: int) -> Tuple[float, float, float]:
    """Minecraft blockstate x rotation (x=+90 rotates Top +Y -> North -Z or South +Z? Wait: x=90 puts UP at NORTH? Wait let's match CFrame.Angles(-rad(x),0,0)!)."""
    # Using right-hand X-axis rotation by -90 deg (CFrame.Angles(-pi/2,0,0)): y' = z, z' = -y
    steps %= 4
    py, pz = y - 8.0, z - 8.0
    for _ in range(steps):
        py, pz = pz, -py
    return round(x, 4), round(py + 8.0, 4), round(pz + 8.0, 4)


def _rot_elem_x_mc(el: dict, steps: int) -> dict:
    steps %= 4
    if steps == 0:
        return json.loads(json.dumps(el))
    fr = list(el["from"])
    to = list(el["to"])
    p0 = _rot_pt_x_mc(fr[0], fr[1], fr[2], steps)
    p1 = _rot_pt_x_mc(to[0], to[1], to[2], steps)
    nfr = [min(p0[i], p1[i]) for i in range(3)]
    nto = [max(p0[i], p1[i]) for i in range(3)]

    face_map = {"up": "north", "north": "down", "down": "south", "south": "up", "west": "west", "east": "east"}
    rot = None
    if el.get("rotation"):
        r = dict(el["rotation"])
        ox, oy, oz = _rot_pt_x_mc(r["origin"][0], r["origin"][1], r["origin"][2], steps)
        ax = r["axis"]
        ang = float(r["angle"])
        for _ in range(steps):
            if ax == "y":
                ax = "z"
                ang = -ang
            elif ax == "z":
                ax = "y"
        rot = {"origin": [ox, oy, oz], "axis": ax, "angle": ang, "rescale": bool(r.get("rescale", False))}

    faces = {}
    for fname, fd in el.get("faces", {}).items():
        nf = fname
        for _ in range(steps):
            nf = face_map[nf]
        nfd = dict(fd)
        frot = int(nfd.get("rotation", 0))
        if fname == "east":
            frot = (frot + 90 * steps) % 360
        elif fname == "west":
            frot = (frot - 90 * steps) % 360
        elif (fname in ("up", "north") and steps == 1) or (fname in ("down", "south") and steps == 3) or (steps == 2 and fname in ("up", "down", "north", "south")):
            frot = (frot + 180) % 360
        if frot:
            nfd["rotation"] = frot
        elif "rotation" in nfd:
            del nfd["rotation"]
        faces[nf] = nfd

    out = {"from": nfr, "to": nto, "faces": faces}
    if rot:
        out["rotation"] = rot
    return out


def _apply_variant_x_y(elements: List[dict], x_deg: int, y_deg: int) -> List[dict]:
    sx = (x_deg // 90) % 4
    sy = (y_deg // 90) % 4
    out = []
    for el in elements:
        e2 = _rot_elem_x_mc(el, sx)
        e3 = _rot_elem_y_cw(e2, sy)
        out.append(e3)
    return out


def _pick_canonical_variant(bs_data: dict, bname: str) -> Tuple[str, int, int, str]:
    """Return (model_rel, x_rot, y_rot, rot_kind) for default placement centered/north/bottom/floor."""
    if "variants" in bs_data:
        variants = bs_data["variants"]
        # Determine rotation kind from variant keys
        keys = list(variants.keys())
        has_facing = any("facing=" in k for k in keys)
        has_facing_up = any("facing=up" in k for k in keys)
        has_face = any("face=" in k or "attachment=" in k for k in keys)
        has_half = any("half=bottom" in k or "type=bottom" in k for k in keys)
        has_axis = any("axis=" in k for k in keys)
        has_rot = any("rotation=" in k for k in keys)

        def score(k: str) -> int:
            s = 0
            if k == "":
                return 1000
            parts = k.split(",")
            for p in parts:
                if has_facing_up and p == "facing=up":
                    s += 30
                elif p in (
                    "facing=north", "half=bottom", "half=lower", "type=bottom", "shape=straight",
                    "face=floor", "attachment=floor", "lit=true", "open=false", "powered=false",
                    "waterlogged=false", "hanging=false", "candles=1", "layers=1", "age=0",
                    "stage=0", "bites=0", "bite=0", "level=1", "axis=y", "rotation=0",
                    "hinge=left", "in_wall=false", "eye=false", "eggs=1", "pickles=1",
                    "charges=0", "dusted=0", "honey_level=0", "occupied=false",
                    "extended=false", "triggered=false", "conditional=false", "drag=false",
                    "has_record=false", "has_book=false", "mode=compare", "shape=north_south",
                    "thickness=base", "vertical_direction=up", "tilt=none", "sculk_sensor_phase=inactive",
                    "shrieking=false", "can_summon=false", "flower_amount=1", "part=foot",
                ):
                    s += 20
                elif p.startswith("facing="):
                    s -= 5
            return s

        best_k = max(keys, key=score)
        v = variants[best_k]
        if isinstance(v, list):
            v = v[0]
        if has_face and has_facing:
            rk = "face"
        elif has_half and has_facing:
            rk = "half_horiz"
        elif has_facing_up and has_facing:
            rk = "6dir"
        elif has_facing:
            rk = "horiz"
        elif has_half:
            rk = "half"
        elif has_axis:
            rk = "axis"
        elif has_rot:
            rk = "horiz"
        else:
            rk = "none"
        return v["model"].removeprefix("minecraft:"), int(v.get("x", 0)), int(v.get("y", 0)), rk

    if "multipart" in bs_data:
        out_parts = bs_data["multipart"]
        # Pick primary non-conditional or up=true post/base part
        for p in out_parts:
            w = p.get("when")
            if w is None or (isinstance(w, dict) and w == {"up": "true"}):
                app = p["apply"]
                if isinstance(app, list):
                    app = app[0]
                return app["model"].removeprefix("minecraft:"), int(app.get("x", 0)), int(app.get("y", 0)), "none"
        app = out_parts[0]["apply"]
        if isinstance(app, list):
            app = app[0]
        return app["model"].removeprefix("minecraft:"), int(app.get("x", 0)), int(app.get("y", 0)), "none"

    return "", 0, 0, "none"


_GRASS_TINT_BLOCKS = {
    "grass_block", "short_grass", "grass", "tall_grass", "fern", "large_fern",
    "potted_fern", "sugar_cane", "seagrass", "tall_seagrass", "pink_petals",
}
_WATER_TINT_BLOCKS = {"water", "flowing_water", "bubble_column", "water_cauldron"}
_FOLIAGE_STEM_BLOCKS = {"lily_pad", "attached_melon_stem", "attached_pumpkin_stem", "melon_stem", "pumpkin_stem", "vine"}


def _cap_boxes_by_volume(boxes: List[dict], max_boxes: int = 24) -> Tuple[List[dict], set]:
    if len(boxes) <= max_boxes:
        used = {fspec[0] for b in boxes for fspec in b["faces"].values()}
        return boxes, used
    ranked = sorted(
        enumerate(boxes),
        key=lambda iv: abs((iv[1]["t"][0] - iv[1]["f"][0]) * (iv[1]["t"][1] - iv[1]["f"][1]) * (iv[1]["t"][2] - iv[1]["f"][2])),
        reverse=True,
    )[:max_boxes]
    kept = [boxes[idx] for idx, _ in sorted(ranked, key=lambda iv: iv[0])]
    used = {fspec[0] for b in kept for fspec in b["faces"].values()}
    return kept, used


def _resolve_tinted_tex_key(
    assets_dir: str,
    tex_rel: str,
    tint_index: Optional[int],
    bname: str,
    colormaps: dict,
    tex_registry: Dict[str, Image.Image],
    open_png_rgba: Callable,
    tint_image: Callable,
    ensure_idx: Callable,
) -> int:
    tex_rel = tex_rel.removeprefix("minecraft:")
    tex_path = os.path.join(assets_dir, "textures", tex_rel + ".png")
    if not os.path.exists(tex_path):
        p = Path(tex_path)
        if p.parent.exists():
            lower_name = p.name.lower()
            match = next((c for c in p.parent.iterdir() if c.name.lower() == lower_name), None)
            if match is None:
                return 0
            tex_rel = os.path.relpath(str(match), os.path.join(assets_dir, "textures")).replace("\\", "/")[:-4]
        else:
            return 0
    if tint_index is not None:
        if bname in _WATER_TINT_BLOCKS:
            tkey = f"__w_{tex_rel}"
            if tkey not in tex_registry:
                tex_registry[tkey] = tint_image(open_png_rgba(tex_rel, size=(16, 16)), (63, 118, 228))
            return ensure_idx(tkey)
        if bname == "redstone_wire":
            tkey = f"__r_{tex_rel}"
            if tkey not in tex_registry:
                tex_registry[tkey] = tint_image(open_png_rgba(tex_rel, size=(16, 16)), (220, 30, 10))
            return ensure_idx(tkey)
        if bname.endswith("_leaves") or bname in _FOLIAGE_STEM_BLOCKS:
            rgb = colormaps.get("birch" if "birch" in bname else ("spruce" if "spruce" in bname else "foliage"), (72, 181, 24))
            tkey = f"__f_{bname}_{tex_rel}"
            if tkey not in tex_registry:
                tex_registry[tkey] = tint_image(open_png_rgba(tex_rel, size=(16, 16)), rgb)
            return ensure_idx(tkey)
        if bname in _GRASS_TINT_BLOCKS:
            rgb = colormaps.get("grass", (121, 192, 90))
            tkey = f"__g_{tex_rel}"
            if tkey not in tex_registry:
                tex_registry[tkey] = tint_image(open_png_rgba(tex_rel, size=(16, 16)), rgb)
            return ensure_idx(tkey)

    if tex_rel not in tex_registry:
        tex_registry[tex_rel] = open_png_rgba(tex_rel, size=(16, 16))
    return ensure_idx(tex_rel)


def _extract_entity_box_patches(
    patches: Dict[str, Image.Image],
    prefix: str,
    im: Image.Image,
    u: int,
    v: int,
    w: int,
    h: int,
    d: int,
    extract_mc_box: Callable,
    flip_y: bool = False,
) -> Dict[int, str]:
    """Extract 6 face patch keys matching FACE_TO_IDX (1=up,2=down,3=north,4=south,5=west,6=east)."""
    raw = extract_mc_box(im, u, v, w, h, d, rotate_x_90=False, mirror=False)
    # extract_mc_box returns: top, bottom, front (north), back (south), right (west), left (east)
    mapping = {
        1: ("top", raw["top"]),
        2: ("bottom", raw["bottom"]),
        3: ("north", raw["front"]),
        4: ("south", raw["back"]),
        5: ("west", raw["right"]),
        6: ("east", raw["left"]),
    }
    out = {}
    for fidx, (sfx, fim) in mapping.items():
        if fim.getbbox() is None and fim.size == (1, 1):
            continue
        if flip_y:
            fim = fim.transpose(Image.FLIP_TOP_BOTTOM)
        pkey = f"{prefix}_{sfx}"
        patches[pkey] = fim
        out[fidx] = pkey
    return out


def _box_entry(fr: List[float], to: List[float], faces: Dict[int, Tuple[int, List[float], int]], rot: Optional[dict] = None) -> dict:
    out: Dict[str, Any] = {
        "f": [round(float(x), 3) for x in fr],
        "t": [round(float(x), 3) for x in to],
        "faces": faces,
    }
    if rot:
        out["r"] = [
            AXIS_IDX[rot["axis"]],
            round(float(rot["angle"]), 3),
            round(float(rot["origin"][0]), 3),
            round(float(rot["origin"][1]), 3),
            round(float(rot["origin"][2]), 3),
            bool(rot.get("rescale", False)),
        ]
    return out


def _build_builtin_entity_shape(
    bname: str,
    patches: Dict[str, Image.Image],
    open_png_rgba: Callable,
    tint_image: Callable,
    extract_mc_box: Callable,
) -> Optional[Tuple[str, List[dict], List[Any]]]:
    """Build exact 3D box shape & entity patches for builtin/entity blocks (except beds & portals)."""
    # 1) Chests (chest, trapped_chest, ender_chest)
    if bname in ("chest", "trapped_chest", "ender_chest"):
        trel = {"chest": "entity/chest/normal", "trapped_chest": "entity/chest/trapped", "ender_chest": "entity/chest/ender"}[bname]
        im = open_png_rgba(trel, frame0=False)
        if im.size != (64, 64):
            im = im.resize((64, 64), Image.BOX)
        # Note entity/chest/*.png has top UV swapped horizontally or bottom upside down in Bedrock vs Java; flip_y fixes upright lock
        slots: List[Any] = []
        boxes = []
        for tag, (bx0, by0, bz0, bx1, by1, bz1), (u, v, w, h, d), fy in [
            ("base", (1, 0, 1, 15, 10, 15), (0, 19, 14, 10, 14), False),
            ("lid", (1, 10, 1, 15, 14, 15), (0, 0, 14, 5, 14), False),
            ("latch", (7, 7, 0, 9, 11, 1), (0, 0, 2, 4, 1), False),
        ]:
            fmap = _extract_entity_box_patches(patches, f"blk_{bname}_{tag}", im, u, v, w, h, d, extract_mc_box, flip_y=fy)
            if tag == "lid" and 1 in fmap:
                patches[fmap[1]] = im.crop((28, 0, 42, 14))
            if fmap:
                faces = {}
                for fi, pkey in fmap.items():
                    slots.append(pkey)
                    faces[fi] = (len(slots), [0, 0, 16, 16], 0)
                boxes.append(_box_entry([bx0, by0, bz0], [bx1, by1, bz1], faces))
        return "horiz", boxes, slots

    # 2) Shulker boxes (17 colors)
    if bname == "shulker_box" or bname.endswith("_shulker_box"):
        col = bname[: -len("_shulker_box")] if bname != "shulker_box" else ""
        trel = f"entity/shulker/shulker_{col}" if col else "entity/shulker/shulker"
        im = open_png_rgba(trel, frame0=False)
        slots = []
        boxes = []
        for tag, (bx0, by0, bz0, bx1, by1, bz1), (u, v, w, h, d) in [
            ("base", (0, 0, 0, 16, 8, 16), (0, 28, 16, 8, 16)),
            ("lid", (0, 8, 0, 16, 16, 16), (0, 0, 16, 12, 16)),
        ]:
            fmap = _extract_entity_box_patches(patches, f"blk_{bname}_{tag}", im, u, v, w, h, d, extract_mc_box, flip_y=False)
            faces = {}
            for fi, pkey in fmap.items():
                slots.append(pkey)
                faces[fi] = (len(slots), [0, 0, 16, 16], 0)
            boxes.append(_box_entry([bx0, by0, bz0], [bx1, by1, bz1], faces))
        return "horiz", boxes, slots

    # 3) Skulls / Heads
    skull_map = {
        "skeleton_skull": "entity/skeleton/skeleton",
        "wither_skeleton_skull": "entity/skeleton/wither_skeleton",
        "zombie_head": "entity/zombie/zombie",
        "player_head": "entity/player/wide/steve",
        "creeper_head": "entity/creeper/creeper",
        "piglin_head": "entity/piglin/piglin",
        "dragon_head": "entity/enderdragon/dragon",
    }
    base_skull = bname.replace("_wall_skull", "_skull").replace("_wall_head", "_head")
    if base_skull in skull_map:
        is_wall = "_wall_" in bname
        trel = skull_map[base_skull]
        im = open_png_rgba(trel, frame0=False)
        if base_skull == "dragon_head":
            u, v, w, h, d = 112, 30, 16, 16, 16
        else:
            u, v, w, h, d = 0, 0, 8, 8, 8
        fmap = _extract_entity_box_patches(patches, f"blk_{base_skull}", im, u, v, w, h, d, extract_mc_box, flip_y=False)
        slots = []
        faces = {}
        for fi, pkey in fmap.items():
            slots.append(pkey)
            faces[fi] = (len(slots), [0, 0, 16, 16], 0)
        fr = [4, 4, 8] if is_wall else [4, 0, 4]
        to = [12, 12, 16] if is_wall else [12, 8, 12]
        return "horiz", [_box_entry(fr, to, faces)], slots

    # 4) Banners & Wall Banners
    if bname.endswith("_wall_banner") or bname.endswith("_banner"):
        is_wall = bname.endswith("_wall_banner")
        col = bname[: -len("_wall_banner")] if is_wall else bname[: -len("_banner")]
        tint = DYE_DIFFUSE_RGB.get(col, (255, 255, 255))
        base_im = open_png_rgba("entity/banner_base", frame0=False)
        flag_im = tint_image(open_png_rgba("entity/banner/base", frame0=False), tint)
        slots = []
        boxes = []
        parts_spec = []
        if not is_wall:
            parts_spec.append(("post", base_im, (44, 0, 2, 42, 2), (7, 0, 7, 9, 14, 9)))
            parts_spec.append(("bar", base_im, (0, 42, 20, 2, 2), (1, 14, 7, 15, 16, 9)))
            parts_spec.append(("flag", flag_im, (0, 0, 20, 40, 1), (2, 1, 6, 14, 14, 7)))
        else:
            parts_spec.append(("bar", base_im, (0, 42, 20, 2, 2), (1, 13, 14, 15, 15, 16)))
            parts_spec.append(("flag", flag_im, (0, 0, 20, 40, 1), (2, 0, 13, 14, 13, 14)))
        for tag, sim, (u, v, w, h, d), (bx0, by0, bz0, bx1, by1, bz1) in parts_spec:
            pkey_prefix = f"blk_banner_{col}_{tag}" if tag == "flag" else f"blk_banner_wood_{tag}"
            fmap = _extract_entity_box_patches(patches, pkey_prefix, sim, u, v, w, h, d, extract_mc_box, flip_y=False)
            faces = {}
            for fi, pkey in fmap.items():
                slots.append(pkey)
                faces[fi] = (len(slots), [0, 0, 16, 16], 0)
            boxes.append(_box_entry([bx0, by0, bz0], [bx1, by1, bz1], faces))
        return "horiz", boxes, slots

    # 5) Signs, Wall Signs, Hanging Signs
    if bname.endswith("_hanging_sign"):
        is_wall = bname.endswith("_wall_hanging_sign")
        wood = bname[: -len("_wall_hanging_sign")] if is_wall else bname[: -len("_hanging_sign")]
        trel = f"entity/signs/hanging/{wood}"
        im = open_png_rgba(trel, frame0=False)
        if im.size != (64, 32):
            im = im.resize((64, 32), Image.BOX)
        slots = []
        boxes = []
        specs = [("board", im, (0, 12, 14, 10, 2), (1, 0, 7, 15, 10, 9))]
        if is_wall:
            specs.append(("plank", im, (0, 0, 16, 2, 4), (0, 14, 6, 16, 16, 10)))
        specs.append(("chainL", im, (0, 6, 3, 6, 0), (2, 10, 8, 5, 16, 8)))
        specs.append(("chainR", im, (0, 6, 3, 6, 0), (11, 10, 8, 14, 16, 8)))
        for tag, sim, (u, v, w, h, d), (bx0, by0, bz0, bx1, by1, bz1) in specs:
            if d == 0:
                p = sim.crop((u, v, min(sim.width, u + w), min(sim.height, v + h)))
                pkey = f"blk_hsign_{wood}_{tag}"
                patches[pkey] = p
                slots.append(pkey)
                faces = {3: (len(slots), [0, 0, 16, 16], 0), 4: (len(slots), [0, 0, 16, 16], 0)}
            else:
                fmap = _extract_entity_box_patches(patches, f"blk_hsign_{wood}_{tag}", sim, u, v, w, h, d, extract_mc_box, flip_y=False)
                faces = {}
                for fi, pkey in fmap.items():
                    slots.append(pkey)
                    faces[fi] = (len(slots), [0, 0, 16, 16], 0)
            boxes.append(_box_entry([bx0, by0, bz0], [bx1, by1, bz1], faces))
        return "horiz", boxes, slots

    if bname.endswith("_sign"):
        is_wall = bname.endswith("_wall_sign")
        wood = bname[: -len("_wall_sign")] if is_wall else bname[: -len("_sign")]
        im = open_png_rgba(f"entity/signs/{wood}", frame0=False)
        if im.size != (64, 32):
            im = im.resize((64, 32), Image.BOX)
        slots = []
        boxes = []
        specs = []
        if is_wall:
            specs.append(("board", im, (0, 0, 16, 8, 2), (0, 4, 14, 16, 12, 16)))
        else:
            specs.append(("post", im, (0, 14, 2, 8, 2), (7, 0, 7, 9, 8, 9)))
            specs.append(("board", im, (0, 0, 16, 8, 2), (0, 8, 7, 16, 16, 9)))
        for tag, sim, (u, v, w, h, d), (bx0, by0, bz0, bx1, by1, bz1) in specs:
            fmap = _extract_entity_box_patches(patches, f"blk_sign_{wood}_{tag}", sim, u, v, w, h, d, extract_mc_box, flip_y=False)
            faces = {}
            for fi, pkey in fmap.items():
                slots.append(pkey)
                faces[fi] = (len(slots), [0, 0, 16, 16], 0)
            boxes.append(_box_entry([bx0, by0, bz0], [bx1, by1, bz1], faces))
        return "horiz", boxes, slots

    # 6) Decorated pot
    if bname == "decorated_pot":
        base_im = open_png_rgba("entity/decorated_pot/decorated_pot_base", frame0=False)
        side_im = open_png_rgba("entity/decorated_pot/decorated_pot_side", frame0=False)
        patches["blk_pot_side"] = side_im.crop((1, 0, 15, 16))
        patches["blk_pot_cap"] = base_im.crop((0, 13, 14, 27))
        fmap_neck = _extract_entity_box_patches(patches, "blk_pot_neck", base_im, 0, 0, 8, 3, 8, extract_mc_box, flip_y=False)
        fmap_lip = _extract_entity_box_patches(patches, "blk_pot_lip", base_im, 0, 5, 6, 1, 6, extract_mc_box, flip_y=False)
        slots = ["blk_pot_side", "blk_pot_cap"]
        body_faces = {1: (2, [0, 0, 16, 16], 0), 2: (2, [0, 0, 16, 16], 0), 3: (1, [0, 0, 16, 16], 0), 4: (1, [0, 0, 16, 16], 0), 5: (1, [0, 0, 16, 16], 0), 6: (1, [0, 0, 16, 16], 0)}
        neck_faces = {}
        for fi, pkey in fmap_neck.items():
            slots.append(pkey)
            neck_faces[fi] = (len(slots), [0, 0, 16, 16], 0)
        lip_faces = {}
        for fi, pkey in fmap_lip.items():
            slots.append(pkey)
            lip_faces[fi] = (len(slots), [0, 0, 16, 16], 0)
        return "horiz", [
            _box_entry([1, 0, 1], [15, 13, 15], body_faces),
            _box_entry([4, 13, 4], [12, 14.5, 12], neck_faces),
            _box_entry([3, 14.5, 3], [13, 16, 13], lip_faces),
        ], slots

    # 7) Conduit
    if bname == "conduit":
        base_im = open_png_rgba("entity/conduit/base", frame0=False)
        eye_im = open_png_rgba("entity/conduit/open_eye", frame0=False)
        fmap_cage = _extract_entity_box_patches(patches, "blk_conduit_cage", base_im, 0, 0, 6, 6, 6, extract_mc_box, flip_y=False)
        patches["blk_conduit_eye"] = eye_im.crop((0, 0, 8, 8))
        slots = []
        cage_faces = {}
        for fi, pkey in fmap_cage.items():
            slots.append(pkey)
            cage_faces[fi] = (len(slots), [0, 0, 16, 16], 0)
        slots.append("blk_conduit_eye")
        eye_slot = len(slots)
        eye_faces = {fi: (eye_slot, [0, 0, 16, 16], 0) for fi in range(1, 7)}
        return "none", [
            _box_entry([5, 5, 5], [11, 11, 11], cage_faces),
            _box_entry([6.5, 6.5, 6.5], [9.5, 9.5, 9.5], eye_faces),
        ], slots

    return None


def _is_full_cube_elements(elements: List[dict]) -> bool:
    if not elements:
        return False
    # Check if outer union covers 0..16^3 without cutouts (e.g. grass_block overlay, leaves, glass, spawner, glazed_terracotta)
    for el in elements:
        if el.get("from") == [0, 0, 0] and el.get("to") == [16, 16, 16] and not el.get("rotation"):
            continue
        return False
    # Wait: if single full-cube (including overlay blocks already composited), return True; exception: beacon has inner core!
    return True


def _infer_missing_texture_var(models_dir: Path, assets_dir: str, bname: str, tex_map: Dict[str, str]) -> None:
    if "texture" in tex_map and not str(tex_map["texture"]).startswith("#"):
        return
    for cand_model in (f"block/{bname}", f"block/{bname}_inventory", f"item/{bname}"):
        p = models_dir / f"{cand_model}.json"
        if p.exists():
            try:
                m = json.loads(p.read_text(encoding="utf-8"), strict=False)
                t = m.get("textures", {}).get("texture")
                if isinstance(t, str) and not t.startswith("#"):
                    tex_map["texture"] = t.removeprefix("minecraft:")
                    return
            except Exception:
                pass
    for suffix in ("_fence_gate", "_fence", "_wall", "_slab", "_stairs", "_button", "_pressure_plate"):
        if bname.endswith(suffix):
            wood = bname[: -len(suffix)]
            cand_tex = f"block/{wood}_planks"
            if os.path.exists(os.path.join(assets_dir, "textures", cand_tex + ".png")):
                tex_map["texture"] = cand_tex
                return


def _extract_model_boxes_clean(
    assets_dir: str,
    models_dir: Path,
    model_rel: str,
    x_deg: int,
    y_deg: int,
    bname: str,
    colormaps: dict,
    tex_registry: Dict[str, Image.Image],
    open_png_rgba: Callable,
    tint_image: Callable,
    ensure_idx: Callable,
) -> Optional[Tuple[List[dict], List[Any]]]:
    """Fill missing default UVs BEFORE applying blockstate x/y transform so UVs stay crisp and exact."""
    if not model_rel:
        return None
    parents, tex_map, elements, _, _ = mir.load_raw_model_chain(models_dir, model_rel)
    if not elements:
        return None
    _infer_missing_texture_var(models_dir, assets_dir, bname, tex_map)
    # Bake default UVs before rotating boxes
    prepped = []
    for el in elements:
        e2 = json.loads(json.dumps(el))
        fr, to = e2["from"], e2["to"]
        for fname, fd in e2.get("faces", {}).items():
            if "uv" not in fd:
                fd["uv"] = mir._default_uv_by_face(fr, to, fname)
        prepped.append(e2)

    trans_elems = _apply_variant_x_y(prepped, x_deg, y_deg)
    slots: List[Any] = []
    slot_lookup: Dict[int, int] = {}

    def get_slot(tex_idx: int) -> int:
        if tex_idx not in slot_lookup:
            slots.append(tex_idx)
            slot_lookup[tex_idx] = len(slots)
        return slot_lookup[tex_idx]

    boxes = []
    for el in trans_elems:
        raw_faces = el.get("faces", {})
        faces: Dict[int, Tuple[int, List[float], int]] = {}
        for fname, fd in raw_faces.items():
            fidx = FACE_TO_IDX.get(fname)
            if not fidx:
                continue
            resolved = fd.get("texture", "")
            for _ in range(4):
                if isinstance(resolved, str) and resolved.startswith("#"):
                    resolved = tex_map.get(resolved[1:], "")
                elif isinstance(resolved, str) and "/" not in resolved and resolved in tex_map:
                    resolved = tex_map[resolved]
                else:
                    break
            if not resolved or str(resolved).startswith("#"):
                continue
            tex_idx = _resolve_tinted_tex_key(
                assets_dir, resolved, fd.get("tintindex"), bname, colormaps, tex_registry, open_png_rgba, tint_image, ensure_idx
            )
            if tex_idx <= 0:
                continue
            uv = [round(float(u), 3) for u in fd["uv"]]
            frot = int(fd.get("rotation", 0))
            faces[fidx] = (get_slot(tex_idx), uv, frot)
        if faces:
            boxes.append(_box_entry(el["from"], el["to"], faces, el.get("rotation")))
    if not boxes:
        return None
    if len(boxes) > 24:
        boxes, used = _cap_boxes_by_volume(boxes, 24)
        new_slots: List[Any] = []
        remap: Dict[int, int] = {}
        for old_i in sorted(used):
            new_slots.append(slots[old_i - 1])
            remap[old_i] = len(new_slots)
        for b in boxes:
            b["faces"] = {fi: (remap[si], uv, fr) for fi, (si, uv, fr) in b["faces"].items()}
        slots = new_slots
    return boxes, slots


def build_block_shapes(
    assets_dir: str,
    blocks: Dict[int, str],
    block_flags: Dict[int, dict],
    colormaps: dict,
    tex_registry: Dict[str, Image.Image],
    ensure_idx: Callable[[str], int],
    open_png_rgba: Callable,
    tint_image: Callable,
    extract_mc_box: Callable,
    entity_patches: Dict[str, Image.Image],
) -> Tuple[List[dict], Dict[int, dict]]:
    """Build deduplicated non-full-cube template table & per-block shape mappings."""
    bs_dir = Path(assets_dir) / "blockstates"
    models_dir = Path(assets_dir) / "models"

    templates: List[dict] = []
    tmpl_key_to_id: Dict[str, int] = {}

    def intern_template(kind: str, boxes: List[dict]) -> int:
        key = json.dumps({"k": kind, "b": boxes}, sort_keys=True)
        tid = tmpl_key_to_id.get(key)
        if tid is None:
            templates.append({"kind": kind, "boxes": boxes})
            tid = len(templates)
            tmpl_key_to_id[key] = tid
        return tid

    # Reserve Template 1 = canonical cross plant
    intern_template("cross", [])

    # Blocks to keep on existing dedicated renderers / air / fluid
    SKIP_SPECIAL = {
        "air", "cave_air", "void_air", "water", "lava", "bubble_column",
        "barrier", "light", "structure_void", "moving_piston",
        "nether_portal", "end_portal", "end_gateway", "end_portal_frame",
        "fire", "soul_fire",
    }

    shapes_by_bid: Dict[int, dict] = {}
    connect_kinds = ("_fence", "_wall", "_pane", "iron_bars")

    for bid in sorted(blocks):
        bname = blocks[bid]
        if bname in SKIP_SPECIAL or bname.endswith("_bed"):
            continue

        # Builtin/entity blocks (chests, shulkers, skulls, banners, signs, pot, conduit)
        ent = _build_builtin_entity_shape(bname, entity_patches, open_png_rgba, tint_image, extract_mc_box)
        if ent is not None:
            rk, boxes, slots = ent
            tid = intern_template("boxes", boxes)
            shapes_by_bid[bid] = {"t": tid, "k": rk, "tex": slots}
            continue

        bs_path = bs_dir / f"{bname}.json"
        if not bs_path.exists():
            continue
        bs = json.loads(bs_path.read_text(encoding="utf-8"), strict=False)
        mrel, rx, ry, rk = _pick_canonical_variant(bs, bname)
        if not mrel:
            continue
        parents, tex_map, elements, _, _ = mir.load_raw_model_chain(models_dir, mrel)

        # Cross plants (65+ flowers/saplings/grasses/sprouts/cobweb/sugar_cane/roots)
        if any(p in ("block/cross", "block/tinted_cross", "block/cross_emissive") for p in parents):
            # Resolve main cross texture (tinted if needed)
            tref = tex_map.get("cross", tex_map.get("plant", tex_map.get("all", "")))
            for _ in range(4):
                if isinstance(tref, str) and tref.startswith("#"):
                    tref = tex_map.get(tref[1:], "")
                else:
                    break
            tinted = 0 if (elements and any("tintindex" in fd for el in elements for fd in el.get("faces", {}).values())) else None
            tidx = _resolve_tinted_tex_key(
                assets_dir, tref, tinted, bname, colormaps, tex_registry, open_png_rgba, tint_image, ensure_idx
            ) if (tref and not str(tref).startswith("#")) else 0
            if tidx > 0:
                shapes_by_bid[bid] = {"t": 1, "k": "none", "tex": [tidx]}
            continue

        if not elements:
            continue

        # Keep true single/overlay full 16^3 cubes and heavy solid cubes with a full-cube core
        bflags = block_flags.get(bid, {})
        has_full_core = any(
            el.get("from") == [0, 0, 0] and el.get("to") == [16, 16, 16] and not el.get("rotation")
            for el in elements
        )
        if (_is_full_cube_elements(elements) or (bflags.get("solid", False) and not bflags.get("transparent", False) and len(elements) > 16 and has_full_core)) and "multipart" not in bs:
            continue

        res = _extract_model_boxes_clean(
            assets_dir, models_dir, mrel, rx, ry, bname, colormaps, tex_registry, open_png_rgba, tint_image, ensure_idx
        )
        if not res:
            continue
        boxes, slots = res
        tid = intern_template("boxes", boxes)
        entry: Dict[str, Any] = {"t": tid, "k": rk, "tex": slots}

        def intern_variant(sub_res: Optional[Tuple[List[dict], List[Any]]]) -> Optional[int]:
            if not sub_res:
                return None
            vboxes, vslots = sub_res
            smap = {}
            for old_i, val in enumerate(vslots, 1):
                if val not in slots:
                    slots.append(val)
                smap[old_i] = slots.index(val) + 1
            for vb in vboxes:
                vb["faces"] = {fi: (smap[si], uv, fr) for fi, (si, uv, fr) in vb["faces"].items()}
            return intern_template("boxes", vboxes)

        # Top variant for slabs, trapdoors, and stairs (`tt`)
        if "variants" in bs:
            variants = bs["variants"]
            top_k = next((k for k in variants if "type=top" in k or ("half=top" in k and "facing=north" in k and "shape=straight" in k) or ("half=top" in k and "facing=north" in k and "open=false" in k)), None)
            if not top_k and ("slab" in bname or "trapdoor" in bname or "stair" in bname):
                top_k = next((k for k in variants if "half=top" in k or "type=top" in k), None)
            if top_k:
                tv = variants[top_k][0] if isinstance(variants[top_k], list) else variants[top_k]
                tt_id = intern_variant(_extract_model_boxes_clean(
                    assets_dir, models_dir, tv["model"].removeprefix("minecraft:"),
                    int(tv.get("x", 0)), int(tv.get("y", 0)),
                    bname, colormaps, tex_registry, open_png_rgba, tint_image, ensure_idx,
                ))
                if tt_id:
                    entry["tt"] = tt_id

            # Hanging ceiling variant for lantern / soul_lantern
            if bname in ("lantern", "soul_lantern") and "hanging=true" in variants:
                hv = variants["hanging=true"][0] if isinstance(variants["hanging=true"], list) else variants["hanging=true"]
                tt_id = intern_variant(_extract_model_boxes_clean(
                    assets_dir, models_dir, hv["model"].removeprefix("minecraft:"), 0, 0,
                    bname, colormaps, tex_registry, open_png_rgba, tint_image, ensure_idx,
                ))
                if tt_id:
                    entry["tt"] = tt_id
                    entry["k"] = "half"

            # Unlit variant for campfire / soul_campfire / candle
            unlit_k = next((k for k in variants if "lit=false" in k and ("facing=north" in k or "candles=1" in k or k == "lit=false")), None)
            if unlit_k and (bname in ("campfire", "soul_campfire") or bname.endswith("candle")):
                uvv = variants[unlit_k][0] if isinstance(variants[unlit_k], list) else variants[unlit_k]
                ul_id = intern_variant(_extract_model_boxes_clean(
                    assets_dir, models_dir, uvv["model"].removeprefix("minecraft:"),
                    int(uvv.get("x", 0)), int(uvv.get("y", 0)),
                    bname, colormaps, tex_registry, open_png_rgba, tint_image, ensure_idx,
                ))
                if ul_id:
                    entry["ul"] = ul_id

        # Torch -> wall_torch template (`wt`)
        if bname in ("torch", "soul_torch", "redstone_torch"):
            wt_name = {"torch": "wall_torch", "soul_torch": "soul_wall_torch", "redstone_torch": "redstone_wall_torch"}[bname]
            wt_bs_path = bs_dir / f"{wt_name}.json"
            if wt_bs_path.exists():
                wt_bs = json.loads(wt_bs_path.read_text(encoding="utf-8"), strict=False)
                wk = next((k for k in wt_bs["variants"] if "facing=north" in k and ("lit=true" in k or "," not in k)), None)
                if wk:
                    wv = wt_bs["variants"][wk][0] if isinstance(wt_bs["variants"][wk], list) else wt_bs["variants"][wk]
                    wt_id = intern_variant(_extract_model_boxes_clean(
                        assets_dir, models_dir, wv["model"].removeprefix("minecraft:"),
                        int(wv.get("x", 0)), int(wv.get("y", 0)),
                        wt_name, colormaps, tex_registry, open_png_rgba, tint_image, ensure_idx,
                    ))
                    if wt_id:
                        entry["wt"] = wt_id
                        entry["k"] = "face"

        # Connectable side-arm template (`side`) for fences, walls, glass panes, iron bars
        if "multipart" in bs and (any(bname.endswith(s) for s in connect_kinds) or bname == "iron_bars"):
            side_part = next(
                (p for p in bs["multipart"] if isinstance(p.get("when"), dict) and p["when"].get("north") in (True, "true", "low")),
                None,
            )
            if side_part:
                app = side_part["apply"][0] if isinstance(side_part["apply"], list) else side_part["apply"]
                side_id = intern_variant(_extract_model_boxes_clean(
                    assets_dir, models_dir, app["model"].removeprefix("minecraft:"),
                    int(app.get("x", 0)), int(app.get("y", 0)),
                    bname, colormaps, tex_registry, open_png_rgba, tint_image, ensure_idx,
                ))
                if side_id:
                    entry["side"] = side_id

        shapes_by_bid[bid] = entry

    return templates, shapes_by_bid


def _rotate_corner(x: float, y: float, z: float, r: List[Any]) -> Tuple[float, float, float]:
    ax, ang_deg, ox, oy, oz, rescale = r
    px, py, pz = x - ox, y - oy, z - oz
    rad = math.radians(ang_deg)
    c, s = math.cos(rad), math.sin(rad)
    sc = (1.0 / max(0.25, abs(c))) if rescale else 1.0
    if ax == 1:
        py *= sc; pz *= sc
        ny = py * c - pz * s
        nz = py * s + pz * c
        return px + ox, ny + oy, nz + oz
    if ax == 2:
        px *= sc; pz *= sc
        nx = px * c + pz * s
        nz = -px * s + pz * c
        return nx + ox, py + oy, nz + oz
    px *= sc; py *= sc
    nx = px * c - py * s
    ny = px * s + py * c
    return nx + ox, ny + oy, pz + oz


def _compute_template_bounds(tmpl: dict) -> List[float]:
    if tmpl["kind"] == "cross" or not tmpl["boxes"]:
        return [2.0, 0.0, 2.0, 14.0, 14.0, 14.0]
    boxes = tmpl["boxes"]
    # Exclude pure 2-face flame/chain-loop cross planes when solid geometry also exists
    solid_boxes = [
        b for b in boxes
        if not (
            len(b["faces"]) <= 2
            and any(abs(b["t"][i] - b["f"][i]) <= 2.1 for i in (0, 2))
            and any(abs(b["t"][i] - b["f"][i]) >= 14.0 for i in (0, 2))
        )
    ] or boxes
    xs, ys, zs = [], [], []
    for b in solid_boxes:
        f, t = b["f"], b["t"]
        r = b.get("r")
        for x in (f[0], t[0]):
            for y in (f[1], t[1]):
                for z in (f[2], t[2]):
                    if r:
                        rx, ry, rz = _rotate_corner(x, y, z, r)
                    else:
                        rx, ry, rz = x, y, z
                    xs.append(rx); ys.append(ry); zs.append(rz)
    # Round & clamp slightly if flame/wall_torch pivot poked slightly outside [0, 16]
    return [
        round(max(0.0, min(xs)), 3),
        round(max(0.0, min(ys)), 3),
        round(max(0.0, min(zs)), 3),
        round(min(16.0, max(xs)), 3),
        round(min(16.0, max(ys)), 3),
        round(min(16.0, max(zs)), 3),
    ]


def _extract_multipart_connectable_sections(mc_src: Path, root_dir: Path) -> str:
    """Emit CONNECTABLE_GROUPS and MULTIPART_STATES tables matching MC 1.21.1."""
    if not mc_src.exists():
        return ""
    blks: Dict[str, int] = {}
    for rel in ("src/shared/data/BlockData.luau", "src/shared/data/generated/GeneratedBlockCatalog.luau"):
        p = root_dir / rel
        if p.exists():
            src = p.read_text(encoding="utf-8")
            for m in re.finditer(r"\[(\d+)\]\s*=\s*\{\s*id\s*=\s*\d+,\s*name\s*=\s*\"([^\"]+)\"", src):
                blks[m.group(2)] = int(m.group(1))
    if not blks:
        return ""

    tag_dir = mc_src / "data" / "minecraft" / "tags" / "block"
    bs_dir = mc_src / "assets" / "minecraft" / "blockstates"

    def read_tag(rel: str) -> set:
        tp = tag_dir / rel
        if not tp.exists():
            return set()
        out = set()
        for v in json.loads(tp.read_text(encoding="utf-8"), strict=False).get("values", []):
            if isinstance(v, str):
                if v.startswith("#minecraft:"):
                    out |= read_tag(v.split(":", 1)[1] + ".json")
                elif v.startswith("minecraft:"):
                    out.add(v.split(":", 1)[1])
        return out

    wooden_fences = read_tag("wooden_fences.json")
    all_fences = read_tag("fences.json") | wooden_fences
    all_walls = read_tag("walls.json")

    cg_lines, mp_lines = [], []
    for bid, bname in sorted((v, k) for k, v in blks.items()):
        if bname in all_fences:
            cg_lines.append(f'\t[{bid}] = {{ group = "fence", name = "{bname}", wooden = {"true" if bname in wooden_fences else "false"} }},')
        elif bname in all_walls:
            cg_lines.append(f'\t[{bid}] = {{ group = "wall", name = "{bname}" }},')
        elif bname == "iron_bars" or bname == "glass_pane" or bname.endswith("_glass_pane"):
            cg_lines.append(f'\t[{bid}] = {{ group = "pane", name = "{bname}" }},')

        bsp = bs_dir / f"{bname}.json"
        if not bsp.exists():
            continue
        bs = json.loads(bsp.read_text(encoding="utf-8"), strict=False)
        if "multipart" not in bs:
            continue
        mp = bs["multipart"]
        props = set()
        for part in mp:
            wh = part.get("when")
            if isinstance(wh, dict):
                for k, v in wh.items():
                    if k in ("OR", "AND"):
                        for sub in v:
                            if isinstance(sub, dict):
                                props.update(sub.keys())
                    else:
                        props.add(k)
        if bname in all_fences:
            kind = "fence"
        elif bname in all_walls:
            kind = "wall"
        elif bname == "iron_bars" or bname == "glass_pane" or bname.endswith("_glass_pane"):
            kind = "pane"
        elif bname in ("fire", "soul_fire"):
            kind = "fire"
        elif bname == "vine":
            kind = "vine"
        elif bname in ("glow_lichen", "sculk_vein"):
            kind = "multiface"
        elif bname in ("brown_mushroom_block", "red_mushroom_block", "mushroom_stem"):
            kind = "mushroom_block"
        elif bname == "chiseled_bookshelf":
            kind = "bookshelf_slots"
        elif bname == "redstone_wire":
            kind = "redstone_wire"
        elif bname == "chorus_plant":
            kind = "chorus_plant"
        elif bname == "brewing_stand":
            kind = "brewing_stand"
        elif bname == "bamboo":
            kind = "bamboo"
        elif bname == "composter":
            kind = "composter"
        elif bname == "pink_petals":
            kind = "flowerbed"
        else:
            kind = "multipart"
        p_str = "{ " + ", ".join(f'"{p}"' for p in sorted(props)) + " }"
        mp_lines.append(f'\t[{bid}] = {{ name = "{bname}", kind = "{kind}", partCount = {len(mp)}, properties = {p_str} }},')

    return (
        "\n-- Connectable groups and multipart blockstate metadata mapped from MC 1.21.1\n"
        "export type ConnectableGroupDef = {\n"
        '\tgroup: "fence" | "wall" | "pane",\n'
        "\tname: string,\n"
        "\twooden: boolean?,\n"
        "}\n\n"
        "export type MultipartShapeMeta = {\n"
        "\tname: string,\n"
        "\tkind: string,\n"
        "\tpartCount: number,\n"
        "\tproperties: { string },\n"
        "}\n\n"
        "TexPackBlockShapes.CONNECTABLE_GROUPS = {\n"
        + "\n".join(cg_lines)
        + "\n} :: { [number]: ConnectableGroupDef }\n\n"
        "TexPackBlockShapes.MULTIPART_STATES = {\n"
        + "\n".join(mp_lines)
        + "\n} :: { [number]: MultipartShapeMeta }\n"
    )


def emit_luau(templates: List[dict], shapes_by_bid: Dict[int, dict]) -> str:
    """Serialize deduplicated shape templates and per-block shape mappings as --!strict Luau."""
    tmpl_lines = []
    for tid, tmpl in enumerate(templates, 1):
        bounds = _compute_template_bounds(tmpl)
        b_str = "{ " + ", ".join(str(x) for x in bounds) + " }"
        box_strs = []
        for b in tmpl["boxes"]:
            f_str = "{ " + ", ".join(str(x) for x in b["f"]) + " }"
            t_str = "{ " + ", ".join(str(x) for x in b["t"]) + " }"
            face_items = []
            for fi in sorted(b["faces"]):
                sidx, uv, rot = b["faces"][fi]
                face_items.append(
                    f"[{fi}] = {{ {sidx}, {uv[0]}, {uv[1]}, {uv[2]}, {uv[3]}, {rot} }}"
                )
            faces_str = "{ " + ", ".join(face_items) + " }"
            if "r" in b:
                ax, ang, ox, oy, oz, resc = b["r"]
                r_str = f", r = {{ {ax}, {ang}, {ox}, {oy}, {oz}, {1 if resc else 0} }}"
            else:
                r_str = ""
            box_strs.append(f"{{ f = {f_str}, t = {t_str}{r_str}, faces = {faces_str} }}")
        boxes_luau = "{ " + ", ".join(box_strs) + " }"
        tmpl_lines.append(f'\t[{tid}] = {{ k = "{tmpl["kind"]}", b = {b_str}, boxes = {boxes_luau} }},')

    shape_lines = []
    for bid in sorted(shapes_by_bid):
        sh = shapes_by_bid[bid]
        tex_parts = []
        for v in sh["tex"]:
            if isinstance(v, str):
                tex_parts.append(f'"{v}"')
            else:
                tex_parts.append(str(v))
        extras = []
        for ek in ("tt", "ul", "wt", "side"):
            if ek in sh:
                extras.append(f"{ek} = {sh[ek]}")
        ext_str = (", " + ", ".join(extras)) if extras else ""
        shape_lines.append(
            f'\t[{bid}] = {{ t = {sh["t"]}, k = "{sh["k"]}", tex = {{ {", ".join(tex_parts)} }}{ext_str} }},'
        )

    return f"""--!strict
-- Auto-generated from Minecraft 1.21.1 blockstates, models, and entity models ({len(templates)} templates, {len(shapes_by_bid)} blocks).
-- Units inside TEMPLATES are MC 0..16 voxels relative to canonical orientation (facing="north", half="bottom", face="floor", lit=true).
-- face key: 1=up(+Y), 2=down(-Y), 3=north(-Z), 4=south(+Z), 5=west(-X), 6=east(+X).
-- face value: {{ texSlotIdx, u0, v0, u1, v1, rotDeg }}.
local TexPackBlockShapes = {{}}

export type ShapeTemplate = {{
\tk: string,
\tb: {{ number }},
\tboxes: {{ {{ f: {{ number }}, t: {{ number }}, r: {{ number }}?, faces: {{ [number]: {{ number }} }} }} }},
}}

export type BlockShapeDef = {{
\tt: number,
\tk: string,
\ttex: {{ any }},
\ttt: number?,
\tul: number?,
\twt: number?,
\tside: number?,
}}

TexPackBlockShapes.TEMPLATES = {{
{chr(10).join(tmpl_lines)}
}} :: {{ [number]: ShapeTemplate }}

TexPackBlockShapes.SHAPES = {{
{chr(10).join(shape_lines)}
}} :: {{ [number]: BlockShapeDef }}
{_extract_multipart_connectable_sections(Path(__file__).resolve().parent.parent / "minecraft-src-1.21.1" / "src", Path(__file__).resolve().parent.parent)}
return TexPackBlockShapes
"""
