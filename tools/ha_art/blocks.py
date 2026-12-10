"""Happy Adventure 64x64 seamless world textures, crack overlays, and sculpted 3D block items."""

from __future__ import annotations

import math
import random
from typing import Dict, List, Sequence, Tuple

import cv2
import numpy as np
from PIL import Image

from .palette import (
    CORAL_WARM,
    CREAM,
    CRIMSON_BERRY,
    DEEPSLATE_MID,
    DIRT_WARM,
    DYE_COLORS,
    GOLD,
    GRASS_BRIGHT,
    GRASS_DEEP,
    LAVA_BRIGHT,
    LAVA_CORE,
    LAVA_CRUST,
    LAVENDER,
    MATERIAL_COLORS,
    MINT,
    OBSIDIAN_MID,
    OUTLINE,
    PEACH,
    PINK,
    RED_SAND_WARM,
    RGB,
    SAND_WARM,
    SKY,
    STONE_LIGHT,
    STONE_MID,
    WATER_DEEP,
    WATER_FOAM,
    WHITE,
    WOOD,
    WOOD_COLORS,
    extract_color_prefix,
    extract_material,
    extract_wood_prefix,
    harmonize_rgb,
    highlight,
    mix,
    shade,
    stable_seed,
)
from .vector import (
    Point,
    TileCanvas,
    VectorCanvas,
    composite_mask,
    composite_rgba,
    fillet_polygon,
    project_rounded_cube,
)


# ---------------------------------------------------------------------------
# Shared pattern primitives (256x256 wrap-around tile -> 64x64)
# ---------------------------------------------------------------------------


def _draw_soft_pebbles(tc: TileCanvas, base: RGB, rng: random.Random, count: int = 12, r_range=(16, 36), outline_op: float = 0.25) -> None:
    """Populate a seamless tile with organic rounded pebbles."""
    hi = highlight(base, 0.28)
    lo = shade(base, 0.22)
    for _ in range(count):
        cx = rng.uniform(0, 256)
        cy = rng.uniform(0, 256)
        rx = rng.uniform(*r_range)
        ry = rx * rng.uniform(0.70, 0.95)
        ang = rng.uniform(-30, 30)
        col = hi if rng.random() > 0.45 else lo
        tc.wrap_ellipse(cx, cy, rx, ry, fill=col, outline=OUTLINE if outline_op > 0 else None, stroke=3, angle=ang, opacity=0.72)


def _draw_planks(tc: TileCanvas, base: RGB, alt: RGB, rng: random.Random, vertical: bool = False) -> None:
    """Render cozy beveled storybook wooden planks with seam grooves and grain curves."""
    s = tc.s
    n_boards = 3
    bw = s / n_boards
    seam_col = shade(alt, 0.48)
    hi = highlight(base, 0.30)
    lo = shade(base, 0.16)
    for b in range(n_boards):
        b0 = b * bw
        b1 = (b + 1) * bw
        board_col = mix(base, alt, 0.18 * (b % 2))
        if vertical:
            tc.rounded_rect(b0 + 3, -8, b1 - 3, s + 8, 12, fill=board_col, outline=None)
            tc.polyline([(b0 + 6, 0), (b0 + 6, s)], color=hi, stroke=4, opacity=0.45)
            tc.polyline([(b1 - 2, 0), (b1 - 2, s)], color=seam_col, stroke=6, opacity=0.85)
            # Grain arc & peg
            gx = b0 + bw * 0.5
            gy = (b * 88 + 40) % s
            tc.wrap_ellipse(gx, gy, 10, 24, fill=lo, outline=None, opacity=0.35)
            tc.wrap_circle(gx - 10, (b * 88 + 20) % s, 5, fill=seam_col, outline=None, opacity=0.65)
        else:
            tc.rounded_rect(-8, b0 + 3, s + 8, b1 - 3, 12, fill=board_col, outline=None)
            tc.polyline([(0, b0 + 6), (s, b0 + 6)], color=hi, stroke=4, opacity=0.45)
            tc.polyline([(0, b1 - 2), (s, b1 - 2)], color=seam_col, stroke=6, opacity=0.85)
            # Staggered vertical plank joint
            jx = (b * 93 + 64) % s
            tc.polyline([(jx, b0 + 2), (jx, b1 - 2)], color=seam_col, stroke=6, opacity=0.85)
            tc.wrap_ellipse((jx + 70) % s, b0 + bw * 0.5, 26, 9, fill=lo, outline=None, opacity=0.32)
            tc.wrap_circle((jx + 16) % s, b0 + 18, 4.5, fill=seam_col, outline=None, opacity=0.6)


def _draw_bricks(tc: TileCanvas, base: RGB, rng: random.Random, rows: int = 4, cols: int = 2, cobblestone: bool = False) -> None:
    """Render cozy rounded cartoon stonework or bricks with creamy mortar."""
    s = tc.s
    mortar = highlight(base, 0.34)
    tc.buf[:, :] = (*mortar, 255)
    rh = s / rows
    cw = s / cols
    hi = highlight(base, 0.28)
    lo = shade(base, 0.22)
    outline_c = shade(base, 0.52)

    for r in range(rows):
        off = (cw * 0.5) if (r % 2 == 1) else 0.0
        for c in range(-1, cols + 1):
            x0 = c * cw + off + 4
            y0 = r * rh + 4
            x1 = x0 + cw - 8
            y1 = y0 + rh - 8
            jitter = rng.uniform(-0.18, 0.20)
            col = mix(base, hi if jitter > 0 else lo, abs(jitter))
            rad = (rh * 0.36) if cobblestone else (rh * 0.22)
            tc.wrap_rounded_rect(x0, y0, x1, y1, rad, fill=col, outline=outline_c, stroke=5, opacity=0.95)
            # Glossy top rim
            if x1 - x0 > 24:
                tc.polyline([(x0 + 10, y0 + 8), (x1 - 12, y0 + 8)], color=hi, stroke=4, opacity=0.55)


def _draw_log_rings(tc: TileCanvas, outer: RGB, inner: RGB) -> None:
    """Render organic concentric wood growth rings for log ends."""
    bark = shade(outer, 0.35)
    tc.buf[:, :] = (*bark, 255)
    tc.circle(128, 128, 118, fill=outer, outline=shade(outer, 0.5), stroke=6)
    tc.circle(128, 128, 100, fill=inner, outline=shade(inner, 0.4), stroke=5)
    for rad in (78, 56, 36, 18):
        tc.ellipse(128, 128, rad, rad * 0.94, fill=highlight(inner, 0.14 if rad % 2 == 0 else 0.0), outline=shade(inner, 0.35), stroke=4, angle=15)
    tc.circle(128, 128, 9, fill=shade(inner, 0.4), outline=None)


def _draw_log_bark(tc: TileCanvas, base: RGB, alt: RGB, rng: random.Random, stripped: bool = False) -> None:
    """Render soft vertical bark flutes or silky stripped timber."""
    tc.buf[:, :] = (*base, 255)
    hi = highlight(base, 0.26)
    lo = shade(alt, 0.25)
    if stripped:
        for x in range(16, 256, 36):
            tc.polyline([(x, 0), (x + 6, 85), (x - 4, 175), (x, 256)], color=hi, stroke=8, opacity=0.45)
            tc.polyline([(x + 14, 0), (x + 18, 128), (x + 14, 256)], color=lo, stroke=4, opacity=0.25)
        return
    for i in range(6):
        x = i * 42 + 21
        wob = rng.uniform(-8, 8)
        col = lo if i % 2 == 0 else hi
        tc.polyline([(x, 0), (x + wob, 84), (x - wob, 172), (x, 256)], color=col, stroke=12, opacity=0.55)
        if i % 2 == 0:
            tc.wrap_ellipse(x + 6, (i * 57 + 40) % 256, 9, 26, fill=shade(alt, 0.42), outline=None, opacity=0.6)


def _draw_grass_top(tc: TileCanvas, base: RGB, rng: random.Random) -> None:
    """Render lush cheerful Happy Adventure meadow turf."""
    tc.buf[:, :] = (*base, 255)
    hi = highlight(base, 0.34)
    lo = shade(base, 0.16)
    for _ in range(16):
        tc.wrap_circle(rng.uniform(0, 256), rng.uniform(0, 256), rng.uniform(18, 38), fill=hi if rng.random() > 0.4 else lo, outline=None, opacity=0.35)
    # Little curved tufts & clover accents
    for _ in range(14):
        x = rng.uniform(10, 246)
        y = rng.uniform(10, 246)
        tc.polyline([(x - 6, y), (x - 10, y - 10)], color=hi, stroke=4, opacity=0.7)
        tc.polyline([(x + 2, y), (x + 6, y - 12)], color=hi, stroke=4, opacity=0.7)
    for _ in range(3):
        fx = rng.uniform(20, 236)
        fy = rng.uniform(20, 236)
        tc.wrap_circle(fx, fy, 5, fill=CREAM, outline=None, opacity=0.8)


def _draw_grass_side(tc: TileCanvas, top_col: RGB, soil_col: RGB, rng: random.Random, snowy: bool = False) -> None:
    """Render warm aerated earth below and a playful scalloped overhanging turf apron."""
    tc.buf[:, :] = (*soil_col, 255)
    _draw_soft_pebbles(tc, soil_col, rng, count=10, r_range=(10, 24), outline_op=0.15)
    cover = WHITE if snowy else top_col
    cover_shadow = shade(cover, 0.32)
    # Scalloped bottom contour
    scallop_y = [72, 92, 78, 98, 74, 94, 76, 88, 72]
    pts: List[Point] = [(0, 0), (256, 0), (256, 72)]
    for i in range(len(scallop_y) - 1, -1, -1):
        pts.append((i * 32, scallop_y[i]))
    tc.poly([(p[0], p[1] + 6) for p in pts], fill=cover_shadow, outline=None, opacity=0.65)
    tc.poly(pts, fill=cover, outline=OUTLINE, stroke=5)
    tc.polyline([(16, 18), (240, 18)], color=highlight(cover, 0.35), stroke=6, opacity=0.55)


def _draw_ore_tile(tc: TileCanvas, stone_col: RGB, gem_col: RGB, rng: random.Random, name: str) -> None:
    """Render cozy rounded stone tiles embedded with sparkling cartoon crystals."""
    tc.buf[:, :] = (*stone_col, 255)
    _draw_soft_pebbles(tc, stone_col, rng, count=10, r_range=(18, 42), outline_op=0.18)
    gem = harmonize_rgb(gem_col)
    if "diamond" in name:
        gem = (118, 232, 244)
    elif "emerald" in name:
        gem = (122, 228, 158)
    elif "gold" in name:
        gem = GOLD
    elif "redstone" in name:
        gem = (242, 102, 114)
    elif "lapis" in name:
        gem = (106, 158, 242)
    elif "copper" in name:
        gem = (234, 150, 104)
    elif "coal" in name:
        gem = (88, 84, 92)
    elif "iron" in name:
        gem = (236, 206, 182)
    elif "quartz" in name:
        gem = WHITE
    elif "amethyst" in name:
        gem = LAVENDER

    hi = highlight(gem, 0.55)
    spots = [(68, 66, 24), (186, 84, 28), (118, 168, 26), (206, 198, 22)]
    for sx, sy, sr in spots:
        pts = [
            (sx, sy - sr),
            (sx + sr * 0.85, sy - sr * 0.25),
            (sx + sr * 0.55, sy + sr * 0.85),
            (sx - sr * 0.65, sy + sr * 0.75),
            (sx - sr * 0.9, sy - sr * 0.15),
        ]
        tc.poly(pts, fill=gem, outline=OUTLINE, stroke=6, fillet=0.22)
        tc.circle(sx - sr * 0.22, sy - sr * 0.25, sr * 0.26, fill=hi, outline=None, opacity=0.85)
        tc.sparkle(sx - sr * 0.35, sy - sr * 0.4, sr * 0.38, color=CREAM)


def _draw_leaves_tile(tc: TileCanvas, base: RGB, rng: random.Random, cutout: bool) -> None:
    """Render fluffy overlapping botanical leaf clusters."""
    bg = shade(base, 0.25)
    if cutout:
        tc.buf[:, :] = (0, 0, 0, 0)
        # Base foliage cluster keeping light dappled openings
        for _ in range(28):
            cx = rng.uniform(16, 240)
            cy = rng.uniform(16, 240)
            r = rng.uniform(26, 44)
            tc.wrap_circle(cx, cy, r, fill=bg, outline=OUTLINE, stroke=4)
    else:
        tc.buf[:, :] = (*bg, 255)

    hi = highlight(base, 0.36)
    mid = base
    for i in range(24):
        cx = (i * 53 + rng.uniform(-14, 14)) % 256
        cy = (i * 89 + rng.uniform(-14, 14)) % 256
        r = rng.uniform(18, 34)
        col = hi if i % 3 == 0 else mid
        tc.wrap_ellipse(cx, cy, r * 1.15, r * 0.85, fill=col, outline=OUTLINE, stroke=4, angle=rng.uniform(-45, 45))
        tc.wrap_ellipse(cx - r * 0.2, cy - r * 0.2, r * 0.4, r * 0.22, fill=CREAM, outline=None, angle=-25, opacity=0.35)


def _draw_glass_tile(tc: TileCanvas, tint: RGB, opaque: bool = False, stained: bool = False) -> None:
    """Render crystal-clear storybook beveled glass pane with diagonal gloss streaks."""
    a = 235 if opaque else (140 if stained else 84)
    tc.buf[:, :] = (tint[0], tint[1], tint[2], a)
    rim = highlight(tint, 0.55)
    # Rounded border frame
    tc.rounded_rect(6, 6, 250, 250, 22, fill=None, outline=rim, stroke=10, opacity=0.92)
    tc.rounded_rect(3, 3, 253, 253, 24, fill=None, outline=OUTLINE, stroke=4, opacity=0.55)
    # Glossy diagonal sparkles
    tc.polyline([(42, 110), (110, 42)], color=CREAM, stroke=12, opacity=0.82)
    tc.polyline([(56, 152), (152, 56)], color=WHITE, stroke=7, opacity=0.68)
    tc.polyline([(154, 210), (210, 154)], color=CREAM, stroke=9, opacity=0.65)
    tc.sparkle(192, 66, 18, color=WHITE, opacity=0.9)


def _draw_fluid_tile(tc: TileCanvas, is_lava: bool) -> None:
    """Render bright pastel-blue bubbling water (idx 24) or golden-peach magma swirls (idx 54)."""
    if not is_lava:
        tc.buf[:, :] = (*mix(SKY, WATER_DEEP, 0.45), 210)
        for row in range(0, 256, 48):
            pts = [(x, row + math.sin(x / 256.0 * math.pi * 2) * 14) for x in range(-16, 280, 16)]
            tc.polyline(pts, color=WATER_FOAM, stroke=10, opacity=0.55)
            tc.polyline([(p[0], p[1] + 18) for p in pts], color=highlight(SKY, 0.4), stroke=6, opacity=0.45)
        for bx, by, br in [(56, 52, 10), (188, 110, 12), (104, 200, 9), (216, 220, 7)]:
            tc.wrap_circle(bx, by, br, fill=WATER_FOAM, outline=None, opacity=0.65)
    else:
        tc.buf[:, :] = (*LAVA_BRIGHT, 255)
        for row in range(0, 256, 64):
            pts = [(x, row + math.cos(x / 256.0 * math.pi * 2 + row * 0.04) * 18) for x in range(-16, 280, 16)]
            tc.polyline(pts, color=LAVA_CRUST, stroke=22, opacity=0.55)
            tc.polyline(pts, color=LAVA_CORE, stroke=9, opacity=0.85)
        for bx, by, br in [(64, 88, 18), (186, 164, 22), (128, 32, 14)]:
            tc.wrap_circle(bx, by, br, fill=LAVA_CORE, outline=LAVA_CRUST, stroke=5)
            tc.wrap_circle(bx - 4, by - 4, br * 0.4, fill=CREAM, outline=None)


def _draw_utility_face(tc: TileCanvas, name: str, face: int, base: RGB, rng: random.Random) -> bool:
    """Draw bespoke illustrated faces for signature utility blocks (crafting, furnace, tnt, chest, etc.)."""
    if "crafting_table" in name:
        _draw_planks(tc, WOOD, shade(WOOD, 0.25), rng)
        if face == 0:
            tc.rounded_rect(18, 18, 238, 238, 18, fill=highlight(WOOD, 0.28), outline=OUTLINE, stroke=7)
            for gx in (90, 166):
                tc.polyline([(gx, 22), (gx, 234)], color=OUTLINE, stroke=5)
            for gy in (90, 166):
                tc.polyline([(22, gy), (234, gy)], color=OUTLINE, stroke=5)
        else:
            tc.rounded_rect(34, 48, 222, 222, 16, fill=shade(WOOD, 0.16), outline=OUTLINE, stroke=6)
            # Cute hammer & saw silhouettes
            tc.capsule((72, 92), (112, 164), 8, fill=WOOD, outline=OUTLINE, stroke=4)
            tc.rounded_rect(54, 72, 108, 104, 10, fill=STONE_LIGHT, outline=OUTLINE, stroke=5)
            tc.poly([(148, 84), (192, 84), (198, 174), (156, 174)], fill=STONE_LIGHT, outline=OUTLINE, stroke=5, fillet=0.2)
            tc.rounded_rect(144, 68, 200, 96, 12, fill=CRIMSON_BERRY, outline=OUTLINE, stroke=5)
        return True

    if name in ("tnt",) or "tnt" in name:
        if face in (0, 1):
            _draw_planks(tc, CRIMSON_BERRY, shade(CRIMSON_BERRY, 0.25), rng)
            tc.circle(128, 128, 34, fill=CREAM, outline=OUTLINE, stroke=6)
            tc.circle(128, 128, 12, fill=OUTLINE, outline=None)
        else:
            _draw_planks(tc, CRIMSON_BERRY, shade(CRIMSON_BERRY, 0.25), rng, vertical=True)
            tc.rounded_rect(-6, 80, 262, 176, 10, fill=CREAM, outline=OUTLINE, stroke=7)
            # Crisp cartoon "TNT" bar emblem (geometric vector strokes, readable at 64x64)
            # T - N - T
            for tx in (44, 184):
                tc.capsule((tx, 106), (tx + 30, 106), 6, fill=OUTLINE)
                tc.capsule((tx + 15, 106), (tx + 15, 150), 6, fill=OUTLINE)
            tc.capsule((112, 106), (112, 150), 6, fill=OUTLINE)
            tc.capsule((112, 106), (144, 150), 6, fill=OUTLINE)
            tc.capsule((144, 106), (144, 150), 6, fill=OUTLINE)
        return True

    if "furnace" in name or "smoker" in name:
        _draw_bricks(tc, STONE_MID, rng, rows=3, cols=2)
        if face == 2:
            lit = "lit" in name or "blast" in name
            tc.rounded_rect(48, 44, 208, 122, 22, fill=DEEPSLATE_MID, outline=OUTLINE, stroke=7)
            tc.rounded_rect(48, 142, 208, 222, 26, fill=LAVA_CRUST if lit else shade(DEEPSLATE_MID, 0.35), outline=OUTLINE, stroke=7)
            if lit:
                tc.ellipse(128, 192, 52, 24, fill=GOLD, outline=None)
                tc.ellipse(128, 196, 32, 14, fill=CREAM, outline=None)
        return True

    if "bookshelf" in name:
        _draw_planks(tc, WOOD, shade(WOOD, 0.25), rng)
        book_cols = [CRIMSON_BERRY, MINT, SKY, GOLD, LAVENDER, PINK, PEACH]
        for row_y in (20, 142):
            tc.rounded_rect(14, row_y, 242, row_y + 92, 12, fill=shade(WOOD, 0.45), outline=OUTLINE, stroke=6)
            for b in range(6):
                bx = 22 + b * 36
                bh = 74 if b % 2 == 0 else 82
                tc.rounded_rect(bx, row_y + 90 - bh, bx + 30, row_y + 88, 7, fill=book_cols[(b + row_y) % len(book_cols)], outline=OUTLINE, stroke=4)
                tc.polyline([(bx + 6, row_y + 104 - bh), (bx + 24, row_y + 104 - bh)], color=CREAM, stroke=4)
        return True

    if "pumpkin" in name or "melon" in name:
        col = (246, 158, 86) if "pumpkin" in name else GRASS_BRIGHT
        tc.buf[:, :] = (*col, 255)
        hi = highlight(col, 0.25)
        lo = shade(col, 0.25)
        for rx in range(28, 256, 52):
            tc.polyline([(rx, 0), (rx - 8, 128), (rx, 256)], color=lo, stroke=8, opacity=0.45)
            tc.polyline([(rx + 18, 0), (rx + 10, 128), (rx + 18, 256)], color=hi, stroke=6, opacity=0.4)
        if face == 0:
            tc.circle(128, 128, 24, fill=GRASS_DEEP, outline=OUTLINE, stroke=6)
        elif face == 2 and ("carved" in name or "jack" in name):
            glow = GOLD if "jack" in name else OUTLINE
            tc.poly([(58, 102), (96, 86), (102, 120)], fill=glow, outline=OUTLINE, stroke=5, fillet=0.2)
            tc.poly([(198, 102), (160, 86), (154, 120)], fill=glow, outline=OUTLINE, stroke=5, fillet=0.2)
            tc.spline([(60, 168), (94, 196), (128, 186), (162, 196), (196, 168)], closed=False, outline=glow, stroke=16)
        return True

    if "chest" in name or "barrel" in name:
        _draw_planks(tc, WOOD, shade(WOOD, 0.25), rng)
        tc.rounded_rect(12, 12, 244, 244, 20, fill=None, outline=OUTLINE, stroke=8)
        if face >= 2:
            tc.rounded_rect(108, 72, 148, 130, 12, fill=GOLD, outline=OUTLINE, stroke=6)
            tc.circle(128, 98, 8, fill=OUTLINE)
        return True

    if "beehive" in name or "bee_nest" in name:
        tc.buf[:, :] = (*GOLD, 255)
        _draw_planks(tc, GOLD, WOOD, rng)
        if face == 2:
            tc.rounded_rect(64, 148, 192, 196, 20, fill=OUTLINE)
            tc.rounded_rect(54, 62, 146, 94, 16, fill=CREAM, outline=OUTLINE, stroke=5)
        return True

    if "cake" in name:
        if face == 0:
            tc.buf[:, :] = (*WHITE, 255)
            for cx, cy in [(68, 72), (180, 86), (92, 174), (176, 182)]:
                tc.circle(cx, cy, 18, fill=CRIMSON_BERRY, outline=OUTLINE, stroke=5)
                tc.circle(cx - 5, cy - 5, 5, fill=CREAM)
        else:
            tc.buf[:, :] = (*PEACH, 255)
            tc.poly([(0, 0), (256, 0), (256, 118), (210, 146), (166, 112), (122, 148), (74, 112), (32, 144), (0, 118)], fill=WHITE, outline=OUTLINE, stroke=5)
            tc.polyline([(0, 186), (256, 186)], color=CRIMSON_BERRY, stroke=14)
        return True

    return False


def generate_block_tile(tex_idx: int, usages: List[dict], tile_size: int = 64) -> Image.Image:
    """Generate an original 64x64 seamless Happy Adventure texture for one block atlas index."""
    if tex_idx == 24:
        tc = TileCanvas(256)
        _draw_fluid_tile(tc, is_lava=False)
        return tc.to_tile(tile_size, force_opaque=False)
    if tex_idx == 54:
        tc = TileCanvas(256)
        _draw_fluid_tile(tc, is_lava=True)
        return tc.to_tile(tile_size, force_opaque=True)

    primary = usages[0] if usages else {"name": f"block_{tex_idx}", "face": 0, "mode": 0, "rgb": [180, 180, 180]}
    name = primary["name"]
    face = int(primary["face"])
    mode = int(primary["mode"])
    base = harmonize_rgb(primary["rgb"])
    rng = random.Random(stable_seed(f"blk_{tex_idx}_{name}_{face}"))
    tc = TileCanvas(256, base, alpha=255)

    dye = extract_color_prefix(name)
    wood = extract_wood_prefix(name)

    if mode == 2:
        # Translucent glass, ice, slime, honey, tinted pane
        col = DYE_COLORS.get(dye or "", SKY if name in ("glass", "ice", "packed_ice") else base)
        _draw_glass_tile(tc, col, opaque=False, stained=(dye is not None))
        return tc.to_tile(tile_size, force_opaque=False)

    if _draw_utility_face(tc, name, face, base, rng):
        return tc.to_tile(tile_size, force_opaque=(mode == 0))

    if "grass_block" in name or name in ("short_grass", "tall_grass", "fern", "large_fern"):
        if face == 0 or name != "grass_block":
            _draw_grass_top(tc, GRASS_BRIGHT, rng)
        elif face == 1:
            _draw_soft_pebbles(tc, DIRT_WARM, rng, count=14)
        else:
            _draw_grass_side(tc, GRASS_BRIGHT, DIRT_WARM, rng, snowy=False)
    elif name in ("mycelium", "podzol"):
        top_c = LAVENDER if name == "mycelium" else shade(WOOD, 0.2)
        if face == 0:
            _draw_grass_top(tc, top_c, rng)
        elif face == 1:
            _draw_soft_pebbles(tc, DIRT_WARM, rng, count=14)
        else:
            _draw_grass_side(tc, top_c, DIRT_WARM, rng)
    elif "_ore" in name or "raw_" in name or name in ("amethyst_block", "budding_amethyst"):
        stone_c = DEEPSLATE_MID if "deepslate" in name else (LAVA_CRUST if "nether" in name else STONE_MID)
        _draw_ore_tile(tc, stone_c, base, rng, name)
    elif "leaves" in name:
        col = PINK if "cherry" in name else (highlight(MINT, 0.15) if "birch" in name else GRASS_BRIGHT)
        _draw_leaves_tile(tc, col, rng, cutout=(mode == 1))
        return tc.to_tile(tile_size, force_opaque=(mode == 0))
    elif "_log" in name or "_wood" in name or "_stem" in name or "_hyphae" in name or "bamboo_block" in name:
        wcol, walt = WOOD_COLORS.get(wood or "oak", (WOOD, shade(WOOD, 0.28)))
        if face in (0, 1):
            _draw_log_rings(tc, wcol, highlight(wcol, 0.25))
        else:
            _draw_log_bark(tc, wcol, walt, rng, stripped=("stripped" in name or "bamboo" in name))
    elif "planks" in name or "bamboo_mosaic" in name:
        wcol, walt = WOOD_COLORS.get(wood or "oak", (WOOD, shade(WOOD, 0.25)))
        _draw_planks(tc, wcol, walt, rng)
    elif "wool" in name or "carpet" in name:
        col = DYE_COLORS.get(dye or "", base)
        tc.buf[:, :] = (*col, 255)
        hi = highlight(col, 0.28)
        lo = shade(col, 0.16)
        for y in range(16, 256, 36):
            for x in range(16, 256, 36):
                tc.wrap_ellipse(x + (8 if (y // 36) % 2 else 0), y, 16, 10, fill=hi if (x + y) % 2 == 0 else lo, outline=None, angle=25, opacity=0.45)
    elif "glazed_terracotta" in name:
        col = DYE_COLORS.get(dye or "", base)
        tc.buf[:, :] = (*col, 255)
        acc = highlight(col, 0.45)
        acc2 = mix(col, CREAM if dye not in ("white", "yellow") else SKY, 0.45)
        tc.circle(128, 128, 96, fill=acc, outline=OUTLINE, stroke=5)
        tc.star(128, 128, 72, 34, points=6, fill=acc2, outline=OUTLINE, stroke=4)
        tc.circle(128, 128, 22, fill=GOLD, outline=OUTLINE, stroke=4)
    elif "glass" in name:
        col = DYE_COLORS.get(dye or "", SKY)
        _draw_glass_tile(tc, col, opaque=True)
    elif "brick" in name or "cobblestone" in name or "tiles" in name or "blackstone" in name:
        _draw_bricks(tc, base, rng, rows=4 if "brick" in name else 3, cols=2, cobblestone=("cobble" in name))
    elif any(k in name for k in ("sand", "dirt", "gravel", "mud", "clay", "snow", "powder")):
        s_col = RED_SAND_WARM if "red_sand" in name else (SAND_WARM if "sand" in name else base)
        tc.buf[:, :] = (*s_col, 255)
        _draw_soft_pebbles(tc, s_col, rng, count=14, r_range=(10, 26), outline_op=0.14 if "gravel" in name else 0.0)
    elif "rail" in name:
        tc.buf[:, :] = (0, 0, 0, 0)
        for ry in range(16, 256, 64):
            tc.rounded_rect(36, ry, 220, ry + 26, 8, fill=WOOD, outline=OUTLINE, stroke=5)
        rail_c = GOLD if "powered" in name else STONE_LIGHT
        tc.rounded_rect(64, -8, 86, 264, 6, fill=rail_c, outline=OUTLINE, stroke=5)
        tc.rounded_rect(170, -8, 192, 264, 6, fill=rail_c, outline=OUTLINE, stroke=5)
        if "detector" in name or "activator" in name:
            tc.rounded_rect(96, 96, 160, 160, 10, fill=CRIMSON_BERRY, outline=OUTLINE, stroke=5)
        return tc.to_tile(tile_size, force_opaque=False)
    elif mode == 1:
        # Cutout botanical / fixture fallback on block faces
        tc.buf[:, :] = (0, 0, 0, 0)
        c = VectorCanvas(256, 256)
        _draw_cutout_world_plant_or_fixture(c, name, base, rng)
        return c.finish(tile_size, outline_thickness=8)
    else:
        # Smooth polished stone, terracotta, copper, coral, obsidian, prismarine, etc.
        tc.buf[:, :] = (*base, 255)
        _draw_soft_pebbles(tc, base, rng, count=9, r_range=(18, 44), outline_op=0.0)
        if any(k in name for k in ("polished", "smooth", "cut_", "copper", "concrete", "terracotta", "obsidian")):
            tc.rounded_rect(10, 10, 246, 246, 20, fill=None, outline=highlight(base, 0.30), stroke=8, opacity=0.65)
            tc.rounded_rect(4, 4, 252, 252, 22, fill=None, outline=shade(base, 0.35), stroke=4, opacity=0.45)

    return tc.to_tile(tile_size, force_opaque=(mode == 0))


def _draw_cutout_world_plant_or_fixture(c: VectorCanvas, name: str, base: RGB, rng: random.Random) -> None:
    """Draw a smooth botanical flower, sapling, mushroom, door, or vine for cutout world faces."""
    if "door" in name:
        w = extract_wood_prefix(name)
        col = WOOD_COLORS.get(w or "oak", (base, shade(base, 0.25)))[0]
        c.rounded_rect(54, 18, 202, 244, 22, fill=col, outline=OUTLINE, stroke=7)
        c.rounded_rect(76, 40, 180, 114, 16, fill=SKY, outline=OUTLINE, stroke=6)
        c.rounded_rect(76, 134, 180, 220, 14, fill=shade(col, 0.22), outline=OUTLINE, stroke=5)
        c.circle(176, 130, 10, fill=GOLD, outline=OUTLINE, stroke=4)
        return
    if "torch" in name:
        col = SKY if "soul" in name else (CRIMSON_BERRY if "redstone" in name else GOLD)
        c.capsule((128, 102), (128, 232), 16, fill=WOOD, outline=OUTLINE, stroke=6)
        c.spline([(128, 36), (156, 78), (144, 108), (112, 108), (100, 78)], closed=True, fill=col, outline=OUTLINE, stroke=5)
        c.circle(128, 86, 14, fill=CREAM)
        return
    # Botanical stem + petals/cap
    stem = GRASS_DEEP
    c.spline([(128, 238), (122, 178), (132, 118)], closed=False, outline=stem, stroke=14)
    c.ellipse(100, 188, 22, 10, fill=GRASS_BRIGHT, outline=OUTLINE, stroke=4, angle=-25)
    c.ellipse(156, 164, 22, 10, fill=GRASS_BRIGHT, outline=OUTLINE, stroke=4, angle=25)
    if "mushroom" in name or "fungus" in name:
        cap = CRIMSON_BERRY if "red" in name or "crimson" in name else (SKY if "warped" in name else PEACH)
        c.spline([(64, 128), (82, 66), (174, 66), (192, 128)], closed=True, fill=cap, outline=OUTLINE, stroke=6)
        for sx, sy in [(100, 96), (132, 82), (158, 104)]:
            c.circle(sx, sy, 9, fill=CREAM)
    else:
        petal_c = PINK if base == (180, 180, 180) else base
        for i in range(5):
            ang = math.radians(i * 72 - 90)
            px = 128 + math.cos(ang) * 34
            py = 96 + math.sin(ang) * 34
            c.circle(px, py, 24, fill=petal_c, outline=OUTLINE, stroke=5)
        c.circle(128, 96, 20, fill=GOLD, outline=OUTLINE, stroke=5)


def generate_crack_tile(stage: int, tile_size: int = 64) -> Image.Image:
    """Generate progressive storybook crack stage overlays (1..10)."""
    c = VectorCanvas(256, 256)
    branches = 3 + stage
    rng = random.Random(900 + stage)
    stroke_w = 5 + stage // 2
    for b in range(branches):
        ang = (2.0 * math.pi * b) / branches + rng.uniform(-0.25, 0.25)
        reach = 22.0 + stage * 11.0
        pts: List[Point] = [(128.0, 128.0)]
        steps = 2 + stage // 3
        for s in range(1, steps + 1):
            r = reach * (s / steps)
            da = rng.uniform(-0.35, 0.35)
            pts.append((128.0 + math.cos(ang + da) * r, 128.0 + math.sin(ang + da) * r))
        c.polyline(pts, color=CREAM, stroke=stroke_w + 3, opacity=0.35)
        c.polyline(pts, color=OUTLINE, stroke=stroke_w, opacity=0.92)
    return Image.fromarray(c.buf, mode="RGBA").resize((tile_size, tile_size), Image.Resampling.LANCZOS)


# ---------------------------------------------------------------------------
# Non-blocky sculpted 3D block item icons (692 items -> 64x64)
# ---------------------------------------------------------------------------


def _crop_part(im: Image.Image, box: Tuple[int, int, int, int]) -> Image.Image:
    """Crop a fractional region of a 256x256 tile and resize to 256x256."""
    w, h = im.size
    return im.crop((int(box[0] * w), int(box[1] * h), int(box[2] * w), int(box[3] * h))).resize((256, 256), Image.Resampling.BILINEAR)


def _tinted_tile(tile_im: Image.Image, face_rgb: Sequence[int] | None, mode: int, name: str) -> Image.Image:
    """Harmonize tile with block tint when grayscale foliage/water tint applies."""
    im = tile_im.resize((256, 256), Image.Resampling.BILINEAR).convert("RGBA")
    if face_rgb and ("leaves" in name or "grass" in name or "vine" in name):
        # Soft blend with harmonized Happy Adventure tint
        tint = harmonize_rgb(face_rgb)
        arr = np.array(im, dtype=np.float32)
        for ch, cv in enumerate(tint):
            arr[:, :, ch] = np.clip(arr[:, :, ch] * 0.72 + float(cv) * 0.28, 0, 255)
        im = Image.fromarray(arr.astype(np.uint8), mode="RGBA")
    return im


def render_3d_block_item(
    name: str,
    faces_entry: dict,
    tile_hi_cache: Dict[int, Image.Image],
    target_size: int = 64,
) -> Image.Image:
    """Render a sculpted non-blocky 3D Happy Adventure item icon for a 3D block."""
    # Indices: i0=top, i1=bot, i2=front, i3=back, i4=left, i5=right
    i0, i2, i4 = faces_entry["i"][0], faces_entry["i"][2], faces_entry["i"][4]
    rgb = faces_entry["rgb"]
    mode = faces_entry["mode"]

    t_top = _tinted_tile(tile_hi_cache.get(i0, Image.new("RGBA", (256, 256), (*CREAM, 255))), rgb, mode, name)
    t_left = _tinted_tile(tile_hi_cache.get(i4, t_top), rgb, mode, name)
    t_right = _tinted_tile(tile_hi_cache.get(i2, t_top), rgb, mode, name)

    c = VectorCanvas(256, 256)
    base_col = harmonize_rgb(rgb)

    # 1. Quilted plush 3D Bed
    if "_bed" in name:
        dye = extract_color_prefix(name) or "red"
        blanket = DYE_COLORS.get(dye, CRIMSON_BERRY)
        frame = WOOD
        # Slanted cozy 3D bed silhouette
        c.poly([(30, 152), (146, 212), (232, 162), (232, 182), (146, 232), (30, 172)], fill=shade(frame, 0.25), outline=OUTLINE, stroke=6, fillet=0.2)
        # Mattress + quilt
        c.poly([(34, 126), (122, 76), (226, 132), (144, 182)], fill=blanket, outline=OUTLINE, stroke=6, fillet=0.2)
        c.poly([(34, 126), (144, 182), (144, 206), (34, 150)], fill=shade(blanket, 0.2), outline=OUTLINE, stroke=5, fillet=0.18)
        c.poly([(144, 182), (226, 132), (226, 156), (144, 206)], fill=shade(blanket, 0.32), outline=OUTLINE, stroke=5, fillet=0.18)
        # Puffy Cream Pillow!
        c.poly([(44, 124), (118, 82), (160, 106), (86, 148)], fill=CREAM, outline=OUTLINE, stroke=6, fillet=0.35)
        c.polyline([(116, 130), (186, 92)], color=highlight(blanket, 0.45), stroke=8)
        return c.finish(target_size, outline_thickness=8)

    # 2. Puffy cloud foliage cluster for Leaves (non-blocky!)
    if "leaves" in name or name in ("azalea", "flowering_azalea"):
        col = PINK if "cherry" in name else (highlight(MINT, 0.12) if "birch" in name else GRASS_BRIGHT)
        lo = shade(col, 0.28)
        hi = highlight(col, 0.35)
        for cx, cy, r, fill in [
            (92, 154, 52, lo),
            (168, 150, 50, lo),
            (128, 170, 54, col),
            (84, 114, 52, col),
            (170, 112, 50, col),
            (128, 86, 56, hi),
        ]:
            c.circle(cx, cy, r, fill=fill, outline=OUTLINE, stroke=5)
        c.circle(110, 68, 22, fill=CREAM, opacity=0.45, outline=None)
        if "flowering" in name or "cherry" in name:
            for fx, fy in [(94, 106), (154, 128), (132, 78)]:
                c.circle(fx, fy, 11, fill=PINK if "cherry" not in name else WHITE, outline=OUTLINE, stroke=3)
                c.circle(fx, fy, 4, fill=GOLD)
        return c.finish(target_size, outline_thickness=8)

    # 3. Rounded cylindrical Log / Wood / Bamboo Block
    if ("_log" in name or "_wood" in name or "bamboo_block" in name or "_stem" in name) and not ("slab" in name or "stairs" in name):
        wood = extract_wood_prefix(name) or "oak"
        wcol, walt = WOOD_COLORS.get(wood, (WOOD, shade(WOOD, 0.25)))
        c.poly([(58, 92), (58, 186), (128, 228), (198, 186), (198, 92)], fill=wcol, outline=OUTLINE, stroke=6, fillet=0.22)
        c.poly([(128, 118), (198, 92), (198, 186), (128, 228)], fill=shade(wcol, 0.24), outline=None)
        c.ellipse(128, 88, 70, 38, fill=highlight(wcol, 0.35), outline=OUTLINE, stroke=6)
        c.ellipse(128, 88, 48, 25, fill=highlight(wcol, 0.2), outline=shade(walt, 0.35), stroke=4)
        c.ellipse(128, 88, 22, 11, fill=None, outline=shade(walt, 0.35), stroke=4)
        for bx in (86, 158):
            c.polyline([(bx, 134), (bx + 4, 186)], color=shade(walt, 0.4), stroke=6, opacity=0.55)
        return c.finish(target_size, outline_thickness=8)

    # 4. Sculpted gem boulder for Ores & Crystal blocks
    if "_ore" in name or "raw_" in name:
        stone = DEEPSLATE_MID if "deepslate" in name else (LAVA_CRUST if "nether" in name else STONE_MID)
        gem = base_col
        c.poly([(52, 140), (76, 72), (146, 52), (206, 98), (212, 178), (138, 218), (62, 194)], fill=stone, outline=OUTLINE, stroke=6, fillet=0.32)
        for gx, gy, gr in [(112, 92, 24), (168, 138, 26), (92, 166, 22)]:
            c.star(gx, gy, gr, gr * 0.68, points=5, fill=gem, outline=OUTLINE, stroke=5, rot_deg=-15)
            c.circle(gx - 6, gy - 6, gr * 0.25, fill=CREAM, opacity=0.85)
        return c.finish(target_size, outline_thickness=8)

    # 5. Half-Height Slab cushion
    if name.endswith("_slab"):
        canv = project_rounded_cube(t_top, t_left, t_right, size=256, scale=0.92, y_top=0.38, y_bot=0.90, roundness=0.18)
        return canv.finish(target_size, outline_thickness=8, shade_volume=False)

    # 6. Carpet / Pressure plate thin pillowy mat
    if name.endswith("_carpet") or "pressure_plate" in name:
        canv = project_rounded_cube(t_top, t_left, t_right, size=256, scale=0.94, y_top=0.60, y_bot=0.88, roundness=0.22)
        return canv.finish(target_size, outline_thickness=8, shade_volume=False)

    # 7. Trapdoor flat beveled hatch
    if "trapdoor" in name:
        canv = project_rounded_cube(t_top, t_left, t_right, size=256, scale=0.92, y_top=0.52, y_bot=0.86, roundness=0.20)
        canv.circle(164, 152, 12, fill=GOLD, outline=OUTLINE, stroke=4)
        return canv.finish(target_size, outline_thickness=8, shade_volume=False)

    # 8. Dual-step curved Stairs
    if name.endswith("_stairs"):
        # Bottom full base + upper step back cube
        c_bot = project_rounded_cube(t_top, t_left, t_right, size=256, scale=0.90, y_top=0.40, y_bot=0.92, roundness=0.15)
        c_top = project_rounded_cube(t_top, t_left, t_right, size=256, scale=0.56, y_top=0.06, y_bot=0.52, roundness=0.16)
        composite_rgba(c_bot.buf, np.roll(c_top.buf, (-26, 26), axis=(0, 1)))
        return c_bot.finish(target_size, outline_thickness=8, shade_volume=False)

    # 9. Twin rounded Fence / Fence Gate / Wall
    if name.endswith("_fence") or "fence_gate" in name or name.endswith("_wall"):
        wcol = base_col
        lo = shade(wcol, 0.25)
        if name.endswith("_wall"):
            c.rounded_rect(42, 92, 214, 210, 20, fill=wcol, outline=OUTLINE, stroke=6)
            c.rounded_rect(64, 58, 120, 126, 16, fill=highlight(wcol, 0.15), outline=OUTLINE, stroke=6)
            c.rounded_rect(136, 66, 196, 126, 16, fill=highlight(wcol, 0.08), outline=OUTLINE, stroke=6)
        else:
            c.rounded_rect(44, 108, 212, 134, 12, fill=lo, outline=OUTLINE, stroke=5)
            c.rounded_rect(44, 158, 212, 184, 12, fill=lo, outline=OUTLINE, stroke=5)
            for px in (66, 162):
                c.rounded_rect(px, 54, px + 34, 214, 16, fill=wcol, outline=OUTLINE, stroke=6)
                c.ellipse(px + 17, 60, 15, 7, fill=highlight(wcol, 0.35), outline=OUTLINE, stroke=4)
        return c.finish(target_size, outline_thickness=8)

    # 10. Cute dome Button
    if name.endswith("_button"):
        canv = project_rounded_cube(t_top, t_left, t_right, size=256, scale=0.55, y_top=0.45, y_bot=0.80, roundness=0.30)
        return canv.finish(target_size, outline_thickness=8, shade_volume=False)

    # 11. Belly Chest / Shulker dome / Anvil / Enchanting table / Beacon / End Rod
    if "chest" in name:
        canv = project_rounded_cube(t_top, t_left, t_right, size=256, scale=0.84, y_top=0.14, y_bot=0.92, roundness=0.22)
        canv.rounded_rect(148, 128, 174, 166, 8, fill=GOLD, outline=OUTLINE, stroke=5)
        return canv.finish(target_size, outline_thickness=8, shade_volume=False)

    if "anvil" in name:
        c.rounded_rect(54, 178, 202, 216, 16, fill=DEEPSLATE_MID, outline=OUTLINE, stroke=6)
        c.rounded_rect(94, 126, 162, 188, 12, fill=shade(DEEPSLATE_MID, 0.2), outline=OUTLINE, stroke=6)
        c.poly([(36, 74), (218, 74), (206, 134), (62, 134)], fill=STONE_LIGHT, outline=OUTLINE, stroke=6, fillet=0.24)
        return c.finish(target_size, outline_thickness=8)

    # Default: Cushioned, pill-beveled rounded 3D block ("gak cuman kotak kotak semua")
    canv = project_rounded_cube(t_top, t_left, t_right, size=256, scale=0.88, y_top=0.08, y_bot=0.94, roundness=0.18)
    return canv.finish(target_size, outline_thickness=8, shade_volume=False)
