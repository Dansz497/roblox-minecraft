"""Happy Adventure vector generator for GUI, Recipe Book, Widgets, ENV, and Entity/Mob skins."""

from __future__ import annotations

import math
import os
import random
from typing import Dict, List, Tuple

import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFont

from .palette import (
    CORAL_WARM,
    CREAM,
    CRIMSON_BERRY,
    DYE_COLORS,
    GOLD,
    GRASS_BRIGHT,
    GRASS_DEEP,
    LAVA_BRIGHT,
    LAVENDER,
    MINT,
    MOB_THEMES,
    OUTLINE,
    PEACH,
    PINK,
    RGB,
    SKY,
    STONE_LIGHT,
    STONE_MID,
    WATER_DEEP,
    WHITE,
    WOOD,
    extract_color_prefix,
    highlight,
    mix,
    shade,
    stable_seed,
)
from .vector import Point, VectorCanvas


def _make_sprite(w: int, h: int, draw_fn, ss: int = 4) -> Image.Image:
    """Draw on an `ss`x supersampled VectorCanvas and LANCZOS-downsample to (w, h)."""
    c = VectorCanvas(w * ss, h * ss)
    draw_fn(c, w * ss, h * ss)
    return Image.fromarray(c.buf, mode="RGBA").resize((w, h), Image.Resampling.LANCZOS)


# ---------------------------------------------------------------------------
# GUI Atlas (4x scaled sprites packed <= 1024x1024)
# ---------------------------------------------------------------------------


def _draw_heart(c: VectorCanvas, w: int, h: int, fill: RGB | None, half: bool = False, blink: bool = False) -> None:
    s = min(w, h)
    # Soft plum-cocoa outer rim
    rim = CREAM if blink else OUTLINE
    pts_outer = [
        (0.50 * w, 0.28 * h),
        (0.68 * w, 0.14 * h),
        (0.88 * w, 0.24 * h),
        (0.88 * w, 0.50 * h),
        (0.50 * w, 0.88 * h),
        (0.12 * w, 0.50 * h),
        (0.12 * w, 0.24 * h),
        (0.32 * w, 0.14 * h),
    ]
    c.poly(pts_outer, fill=(96, 86, 94) if fill is None else fill, outline=rim, stroke=max(6, s // 14), fillet=0.28)
    if fill is not None and half:
        # Cover right half cleanly with empty container shade inside border
        pts_r = [
            (0.50 * w, 0.30 * h),
            (0.66 * w, 0.18 * h),
            (0.82 * w, 0.28 * h),
            (0.82 * w, 0.48 * h),
            (0.50 * w, 0.80 * h),
        ]
        c.poly(pts_r, fill=(96, 86, 94), outline=None, fillet=0.2)
    if fill is not None:
        c.circle(0.32 * w, 0.32 * h, s * 0.09, fill=CREAM, opacity=0.82, outline=None)


def _draw_food_icon(c: VectorCanvas, w: int, h: int, state: str, hunger: bool = False) -> None:
    s = min(w, h)
    bg_bone = CREAM if state != "empty" else (112, 102, 100)
    c.capsule((0.24 * w, 0.76 * h), (0.58 * w, 0.44 * h), s * 0.10, fill=bg_bone, outline=OUTLINE, stroke=max(5, s // 16))
    c.circle(0.22 * w, 0.72 * h, s * 0.10, fill=bg_bone, outline=OUTLINE, stroke=max(4, s // 18))
    c.circle(0.30 * w, 0.80 * h, s * 0.10, fill=bg_bone, outline=OUTLINE, stroke=max(4, s // 18))
    meat_col = (96, 86, 88) if state == "empty" else (GRASS_BRIGHT if hunger else mix(WOOD, PEACH, 0.4))
    c.ellipse(0.64 * w, 0.36 * h, s * 0.24, s * 0.20, fill=meat_col, outline=OUTLINE, stroke=max(5, s // 15), angle=-35)
    if state == "half":
        c.ellipse(0.72 * w, 0.32 * h, s * 0.14, s * 0.14, fill=(96, 86, 88), outline=None)
    elif state == "full":
        c.circle(0.56 * w, 0.28 * h, s * 0.06, fill=CREAM, opacity=0.8)


def _draw_armor_icon(c: VectorCanvas, w: int, h: int, state: str) -> None:
    s = min(w, h)
    fill = (108, 104, 114) if state == "empty" else mix(SKY, CREAM, 0.2)
    pts = [(0.16 * w, 0.20 * h), (0.50 * w, 0.12 * h), (0.84 * w, 0.20 * h), (0.80 * w, 0.58 * h), (0.50 * w, 0.88 * h), (0.20 * w, 0.58 * h)]
    c.poly(pts, fill=fill, outline=OUTLINE, stroke=max(5, s // 15), fillet=0.22)
    if state == "half":
        c.poly([(0.50 * w, 0.18 * h), (0.78 * w, 0.24 * h), (0.74 * w, 0.54 * h), (0.50 * w, 0.80 * h)], fill=(108, 104, 114), outline=None)
    if state != "empty":
        c.polyline([(0.30 * w, 0.30 * h), (0.48 * w, 0.22 * h)], color=CREAM, stroke=max(4, s // 18))


def _render_gui_sprite(key: str, w: int, h: int) -> Image.Image:
    """Render one Happy Adventure GUI sprite at exact pixel size (w, h)."""
    if key == "heart_container":
        return _make_sprite(w, h, lambda c, W, H: _draw_heart(c, W, H, None))
    if key == "heart_container_blink":
        return _make_sprite(w, h, lambda c, W, H: _draw_heart(c, W, H, None, blink=True))
    if key == "heart_full":
        return _make_sprite(w, h, lambda c, W, H: _draw_heart(c, W, H, CRIMSON_BERRY))
    if key == "heart_full_blink":
        return _make_sprite(w, h, lambda c, W, H: _draw_heart(c, W, H, PINK, blink=True))
    if key == "heart_half":
        return _make_sprite(w, h, lambda c, W, H: _draw_heart(c, W, H, CRIMSON_BERRY, half=True))
    if key == "heart_abs_full":
        return _make_sprite(w, h, lambda c, W, H: _draw_heart(c, W, H, GOLD))
    if key == "heart_abs_half":
        return _make_sprite(w, h, lambda c, W, H: _draw_heart(c, W, H, GOLD, half=True))

    if key.startswith("food_"):
        st = "empty" if "empty" in key else ("half" if "half" in key else "full")
        return _make_sprite(w, h, lambda c, W, H: _draw_food_icon(c, W, H, st, hunger=("hunger" in key)))

    if key.startswith("armor_"):
        st = "empty" if "empty" in key else ("half" if "half" in key else "full")
        return _make_sprite(w, h, lambda c, W, H: _draw_armor_icon(c, W, H, st))

    if key in ("air", "air_bursting"):
        def _bubble(c: VectorCanvas, W: int, H: int):
            c.circle(W * 0.5, H * 0.5, min(W, H) * 0.38, fill=SKY, outline=OUTLINE, stroke=max(5, min(W, H) // 15), opacity=0.75 if key == "air" else 0.4)
            c.circle(W * 0.38, H * 0.36, min(W, H) * 0.12, fill=WHITE, opacity=0.88)
        return _make_sprite(w, h, _bubble)

    if key == "hotbar":
        def _hotbar(c: VectorCanvas, W: int, H: int):
            c.rounded_rect(6, 6, W - 6, H - 6, H * 0.28, fill=CREAM, outline=OUTLINE, stroke=12)
            c.rounded_rect(18, 18, W - 18, H - 18, H * 0.22, fill=highlight(PEACH, 0.35), outline=WOOD, stroke=6)
            step = (W - 32) / 9.0
            for i in range(9):
                x0 = 16 + i * step + 8
                x1 = 16 + (i + 1) * step - 8
                c.rounded_rect(x0, 24, x1, H - 24, H * 0.16, fill=mix(CREAM, PEACH, 0.22), outline=shade(PEACH, 0.28), stroke=4)
        return _make_sprite(w, h, _hotbar, ss=2)

    if key == "hotbar_selection":
        def _sel(c: VectorCanvas, W: int, H: int):
            c.rounded_rect(12, 12, W - 12, H - 12, min(W, H) * 0.24, fill=None, outline=GOLD, stroke=26)
            c.rounded_rect(8, 8, W - 8, H - 8, min(W, H) * 0.26, fill=None, outline=OUTLINE, stroke=8)
            c.rounded_rect(22, 22, W - 22, H - 22, min(W, H) * 0.18, fill=None, outline=CREAM, stroke=6, opacity=0.85)
        return _make_sprite(w, h, _sel, ss=3)

    if key == "slot":
        def _slot(c: VectorCanvas, W: int, H: int):
            c.rounded_rect(10, 10, W - 10, H - 10, min(W, H) * 0.20, fill=CREAM, outline=OUTLINE, stroke=10)
            c.rounded_rect(22, 22, W - 22, H - 22, min(W, H) * 0.16, fill=mix(CREAM, PEACH, 0.28), outline=shade(PEACH, 0.2), stroke=5)
        return _make_sprite(w, h, _slot, ss=3)

    if key in ("xp_bg", "xp_fill"):
        def _xp(c: VectorCanvas, W: int, H: int):
            col = (84, 76, 86) if key == "xp_bg" else mix(MINT, GRASS_BRIGHT, 0.5)
            c.rounded_rect(4, 4, W - 4, H - 4, H * 0.42, fill=col, outline=OUTLINE, stroke=6)
            if key == "xp_fill":
                c.rounded_rect(10, 8, W - 10, H * 0.44, H * 0.22, fill=CREAM, outline=None, opacity=0.55)
        return _make_sprite(w, h, _xp, ss=2)

    if key == "toast_advancement":
        def _toast(c: VectorCanvas, W: int, H: int):
            c.rounded_rect(10, 10, W - 10, H - 10, H * 0.28, fill=CREAM, outline=OUTLINE, stroke=12)
            c.rounded_rect(24, 24, W - 24, H - 24, H * 0.20, fill=highlight(PEACH, 0.4), outline=GOLD, stroke=8)
        return _make_sprite(w, h, _toast, ss=2)

    if key in ("task_obtained", "task_unobtained"):
        def _task(c: VectorCanvas, W: int, H: int):
            bg = GOLD if key == "task_obtained" else CREAM
            c.rounded_rect(16, 16, W - 16, H - 16, min(W, H) * 0.26, fill=bg, outline=OUTLINE, stroke=12)
            c.rounded_rect(34, 34, W - 34, H - 34, min(W, H) * 0.18, fill=highlight(bg, 0.3), outline=WOOD, stroke=6)
        return _make_sprite(w, h, _task, ss=3)

    if key.startswith("world_thumb_"):
        idx = int(key[-1])
        def _thumb(c: VectorCanvas, W: int, H: int):
            sky = [SKY, PINK, LAVENDER][idx % 3]
            hill = [GRASS_BRIGHT, GOLD, MINT][idx % 3]
            c.rounded_rect(0, 0, W, H, 28, fill=sky, outline=OUTLINE, stroke=10)
            c.circle(W * 0.78, H * 0.28, H * 0.16, fill=GOLD if idx != 2 else CREAM, outline=OUTLINE, stroke=5)
            c.spline([(0, H * 0.68), (W * 0.35, H * 0.48), (W * 0.72, H * 0.66), (W, H * 0.56), (W, H), (0, H)], closed=True, fill=hill, outline=OUTLINE, stroke=6)
            c.spline([(W * 0.12, H * 0.85), (W * 0.55, H * 0.60), (W, H * 0.76), (W, H), (0, H)], closed=True, fill=shade(hill, 0.18), outline=OUTLINE, stroke=5)
        return _make_sprite(w, h, _thumb, ss=2)

    if key in ("crosshair", "touch_crosshair"):
        def _cross(c: VectorCanvas, W: int, H: int):
            cx, cy, s = W * 0.5, H * 0.5, min(W, H)
            c.circle(cx, cy, s * 0.11, fill=WHITE, outline=OUTLINE, stroke=max(4, s // 22))
            for dx, dy in [(1, 0), (-1, 0), (0, 1), (0, -1)]:
                c.capsule((cx + dx * s * 0.18, cy + dy * s * 0.18), (cx + dx * s * 0.34, cy + dy * s * 0.34), s * 0.055, fill=WHITE, outline=OUTLINE, stroke=max(3, s // 28))
        return _make_sprite(w, h, _cross)

    if key == "touch_joy_bg":
        def _jbg(c: VectorCanvas, W: int, H: int):
            c.circle(W * 0.5, H * 0.5, min(W, H) * 0.44, fill=CREAM, outline=OUTLINE, stroke=12, opacity=0.45)
            c.circle(W * 0.5, H * 0.5, min(W, H) * 0.36, fill=None, outline=WHITE, stroke=6, opacity=0.5)
        return _make_sprite(w, h, _jbg, ss=2)

    if key == "touch_joy_knob":
        def _jkb(c: VectorCanvas, W: int, H: int):
            c.circle(W * 0.5, H * 0.5, min(W, H) * 0.42, fill=CREAM, outline=OUTLINE, stroke=12, opacity=0.92)
            c.circle(W * 0.42, H * 0.40, min(W, H) * 0.14, fill=WHITE, opacity=0.7)
        return _make_sprite(w, h, _jkb, ss=3)

    if key in ("touch_jump", "touch_sneak", "touch_sprint", "touch_sword"):
        def _tbtn(c: VectorCanvas, W: int, H: int):
            cx, cy, s = W * 0.5, H * 0.5, min(W, H)
            c.circle(cx, cy, s * 0.42, fill=CREAM, outline=OUTLINE, stroke=10, opacity=0.78)
            if key == "touch_jump":
                c.poly([(cx, cy - s * 0.22), (cx + s * 0.18, cy + s * 0.04), (cx + s * 0.07, cy + s * 0.04), (cx + s * 0.07, cy + s * 0.22), (cx - s * 0.07, cy + s * 0.22), (cx - s * 0.07, cy + s * 0.04), (cx - s * 0.18, cy + s * 0.04)], fill=MINT, outline=OUTLINE, stroke=6, fillet=0.18)
            elif key == "touch_sneak":
                c.poly([(cx - s * 0.18, cy - s * 0.08), (cx + s * 0.18, cy - s * 0.08), (cx, cy + s * 0.18)], fill=SKY, outline=OUTLINE, stroke=6, fillet=0.22)
            elif key == "touch_sprint":
                for ox in (-s * 0.10, s * 0.08):
                    c.poly([(cx + ox - s * 0.06, cy - s * 0.18), (cx + ox + s * 0.10, cy), (cx + ox - s * 0.06, cy + s * 0.18)], fill=GOLD, outline=OUTLINE, stroke=5, fillet=0.2)
            else:
                c.capsule((cx - s * 0.18, cy + s * 0.18), (cx + s * 0.18, cy - s * 0.18), s * 0.055, fill=PINK, outline=OUTLINE, stroke=5)
                c.capsule((cx - s * 0.12, cy + s * 0.02), (cx - s * 0.02, cy + s * 0.12), s * 0.04, fill=GOLD, outline=OUTLINE, stroke=4)
        return _make_sprite(w, h, _tbtn)

    # Small HUD/Menu icons (`checkmark`, `cross_btn*`, `furnace_*`, `icon_*`, `role_*`, `tab_*`)
    def _icon(c: VectorCanvas, W: int, H: int):
        cx, cy, s = W * 0.5, H * 0.5, min(W, H)
        if key == "checkmark":
            c.polyline([(0.22 * W, 0.54 * H), (0.42 * W, 0.76 * H), (0.80 * W, 0.24 * H)], color=OUTLINE, stroke=max(10, s // 6))
            c.polyline([(0.22 * W, 0.54 * H), (0.42 * W, 0.76 * H), (0.80 * W, 0.24 * H)], color=GRASS_BRIGHT, stroke=max(6, s // 9))
        elif key.startswith("cross_btn"):
            bg = CRIMSON_BERRY if "hl" in key else CREAM
            c.rounded_rect(W * 0.08, H * 0.08, W * 0.92, H * 0.92, s * 0.28, fill=bg, outline=OUTLINE, stroke=max(6, s // 14))
            col = WHITE if "hl" in key else OUTLINE
            c.capsule((W * 0.30, H * 0.30), (W * 0.70, H * 0.70), s * 0.06, fill=col)
            c.capsule((W * 0.70, H * 0.30), (W * 0.30, H * 0.70), s * 0.06, fill=col)
        elif key == "furnace_burn":
            c.poly([(W * 0.12, H * 0.38), (W * 0.56, H * 0.38), (W * 0.56, H * 0.18), (W * 0.88, H * 0.50), (W * 0.56, H * 0.82), (W * 0.56, H * 0.62), (W * 0.12, H * 0.62)], fill=GOLD, outline=OUTLINE, stroke=max(6, H // 12), fillet=0.18)
        elif key == "furnace_lit":
            c.spline([(W * 0.50, H * 0.10), (W * 0.82, H * 0.54), (W * 0.70, H * 0.86), (W * 0.30, H * 0.86), (W * 0.18, H * 0.54)], closed=True, fill=LAVA_BRIGHT, outline=OUTLINE, stroke=max(6, s // 14))
            c.circle(W * 0.50, H * 0.64, s * 0.16, fill=GOLD)
        elif key in ("role_operator", "role_make_op"):
            bg = GOLD if key == "role_operator" else LAVENDER
            c.poly([(W * 0.12, H * 0.80), (W * 0.14, H * 0.28), (W * 0.34, H * 0.52), (W * 0.50, H * 0.18), (W * 0.66, H * 0.52), (W * 0.86, H * 0.28), (W * 0.88, H * 0.80)], fill=bg, outline=OUTLINE, stroke=max(5, s // 12), fillet=0.15)
        elif key in ("role_member", "role_visitor", "tab_friends", "tab_multiplayers", "tab_worlds", "icon_accessibility", "icon_invite", "icon_language", "icon_locked", "icon_search"):
            col_map = {
                "role_member": MINT,
                "role_visitor": SKY,
                "tab_friends": PINK,
                "tab_multiplayers": MINT,
                "tab_worlds": SKY,
                "icon_accessibility": SKY,
                "icon_invite": GOLD,
                "icon_language": LAVENDER,
                "icon_locked": PEACH,
                "icon_search": SKY,
            }
            bg = col_map[key]
            c.rounded_rect(W * 0.10, H * 0.10, W * 0.90, H * 0.90, s * 0.30, fill=bg, outline=OUTLINE, stroke=max(6, s // 14))
            if key == "icon_search":
                c.circle(W * 0.44, H * 0.44, s * 0.18, fill=WHITE, outline=OUTLINE, stroke=max(5, s // 14))
                c.capsule((W * 0.56, H * 0.56), (W * 0.76, H * 0.76), s * 0.06, fill=OUTLINE)
            elif key == "icon_locked":
                c.circle(W * 0.50, H * 0.38, s * 0.16, fill=None, outline=OUTLINE, stroke=max(6, s // 12))
                c.rounded_rect(W * 0.28, H * 0.42, W * 0.72, H * 0.76, s * 0.10, fill=GOLD, outline=OUTLINE, stroke=max(5, s // 14))
            elif key == "tab_worlds":
                c.circle(W * 0.50, H * 0.50, s * 0.26, fill=GRASS_BRIGHT, outline=OUTLINE, stroke=max(5, s // 14))
            elif key in ("icon_invite", "tab_friends", "role_member"):
                c.circle(W * 0.50, H * 0.38, s * 0.14, fill=CREAM, outline=OUTLINE, stroke=max(4, s // 15))
                c.ellipse(W * 0.50, H * 0.68, s * 0.24, s * 0.14, fill=CREAM, outline=OUTLINE, stroke=max(4, s // 15))
            else:
                c.star(W * 0.50, H * 0.50, s * 0.24, s * 0.12, points=5, fill=CREAM, outline=OUTLINE, stroke=max(4, s // 16))
        else:
            c.rounded_rect(W * 0.1, H * 0.1, W * 0.9, H * 0.9, s * 0.25, fill=CREAM, outline=OUTLINE, stroke=6)

    return _make_sprite(w, h, _icon)


def generate_gui_atlas(old_gui_rects: Dict[str, dict], scale: int = 4) -> Tuple[Image.Image, Dict[str, List[int]]]:
    """Pack all 54 GUI sprites scaled up into a <= 1024x1024 atlas sheet."""
    max_w = 1024
    items: List[Tuple[str, int, int, Image.Image]] = []
    for k, r in sorted(old_gui_rects.items()):
        w = min(max_w, r["oldW"] * scale)
        h = min(max_w, r["oldH"] * scale)
        im = _render_gui_sprite(k, w, h)
        items.append((k, w, h, im))

    # Shelf pack tallest-first cleanly within max_w = 1024
    items.sort(key=lambda t: (-t[2], -t[1], t[0]))
    pad = 4
    x, y, row_h = pad, pad, 0
    placed: Dict[str, Tuple[int, int, int, int, Image.Image]] = {}
    for k, w, h, im in items:
        if x + w + pad > max_w:
            x = pad
            y += row_h + pad
            row_h = 0
        placed[k] = (x, y, w, h, im)
        x += w + pad
        row_h = max(row_h, h)

    atlas_h = min(1024, y + row_h + pad)
    atlas = Image.new("RGBA", (max_w, atlas_h), (0, 0, 0, 0))
    rects: Dict[str, List[int]] = {}
    for k, (px, py, pw, ph, im) in sorted(placed.items()):
        atlas.paste(im, (px, py))
        rects[k] = [px, py, pw, ph]
    return atlas, rects


# ---------------------------------------------------------------------------
# Recipe Book Atlas (512x184, 4x of 128x46)
# ---------------------------------------------------------------------------


def _render_rb_sprite(key: str, w: int, h: int) -> Image.Image:
    def _draw(c: VectorCanvas, W: int, H: int):
        s = min(W, H)
        if key in ("recipe_btn", "recipe_btn_hl"):
            bg = GOLD if "hl" in key else CREAM
            c.rounded_rect(6, 6, W - 6, H - 6, s * 0.22, fill=bg, outline=OUTLINE, stroke=10)
            c.rounded_rect(W * 0.24, H * 0.18, W * 0.78, H * 0.82, s * 0.14, fill=GRASS_BRIGHT, outline=OUTLINE, stroke=8)
            c.rounded_rect(W * 0.24, H * 0.18, W * 0.36, H * 0.82, s * 0.08, fill=WOOD, outline=OUTLINE, stroke=6)
            c.rounded_rect(W * 0.44, H * 0.30, W * 0.68, H * 0.46, 8, fill=CREAM, outline=OUTLINE, stroke=4)
        elif key in ("recipe_filter_off", "recipe_filter_on"):
            on = "on" in key
            bg = MINT if on else PEACH
            c.rounded_rect(8, 8, W - 8, H - 8, H * 0.44, fill=bg, outline=OUTLINE, stroke=10)
            cx = W * (0.68 if on else 0.32)
            c.circle(cx, H * 0.50, H * 0.32, fill=WHITE, outline=OUTLINE, stroke=8)
        elif key in ("recipe_next", "recipe_prev"):
            c.rounded_rect(6, 6, W - 6, H - 6, min(W, H) * 0.28, fill=CREAM, outline=OUTLINE, stroke=10)
            if key == "recipe_next":
                c.poly([(W * 0.32, H * 0.24), (W * 0.74, H * 0.50), (W * 0.32, H * 0.76)], fill=GOLD, outline=OUTLINE, stroke=7, fillet=0.22)
            else:
                c.poly([(W * 0.68, H * 0.24), (W * 0.26, H * 0.50), (W * 0.68, H * 0.76)], fill=GOLD, outline=OUTLINE, stroke=7, fillet=0.22)
        elif key in ("recipe_slot_no", "recipe_slot_ok"):
            fill = mix(CREAM, PINK, 0.55) if "no" in key else mix(CREAM, MINT, 0.55)
            c.rounded_rect(10, 10, W - 10, H - 10, s * 0.26, fill=fill, outline=OUTLINE, stroke=10)
            c.rounded_rect(22, 22, W - 22, H - 22, s * 0.18, fill=highlight(fill, 0.35), outline=None)
        else:
            sel = "sel" in key
            fill = CREAM if sel else PEACH
            c.rounded_rect(8, 8, W - 8, H - 8, s * 0.26, fill=fill, outline=OUTLINE, stroke=10)
    return _make_sprite(w, h, _draw, ss=3)


def generate_recipe_book_atlas(old_rb: dict, scale: int = 4) -> Tuple[Image.Image, Dict[str, List[int]]]:
    """Generate 4x smooth Recipe Book sheet (512x184) preserving exact 10 sprite keys."""
    aw = old_rb["oldW"] * scale
    ah = old_rb["oldH"] * scale
    atlas = Image.new("RGBA", (aw, ah), (0, 0, 0, 0))
    rects: Dict[str, List[int]] = {}
    for k, r in sorted(old_rb["rects"].items()):
        x, y, w, h = r["oldX"] * scale, r["oldY"] * scale, r["oldW"] * scale, r["oldH"] * scale
        im = _render_rb_sprite(k, w, h)
        atlas.paste(im, (x, y))
        rects[k] = [x, y, w, h]
    return atlas, rects


# ---------------------------------------------------------------------------
# Capsule Widgets (button, button_hl, button_dis -> 400x48, slice 9-grid)
# ---------------------------------------------------------------------------


def generate_widgets() -> Dict[str, Tuple[Image.Image, List[int]]]:
    """Generate smooth rounded 9-slice buttons at 400x48."""
    w, h = 400, 48
    out: Dict[str, Tuple[Image.Image, List[int]]] = {}
    themes = {
        "button": (CREAM, WOOD),
        "button_hl": (GOLD, mix(GOLD, WOOD, 0.4)),
        "button_dis": ((210, 202, 198), STONE_MID),
    }
    for key, (top_c, lip_c) in themes.items():
        def _btn(c: VectorCanvas, W: int, H: int, tc=top_c, lc=lip_c):
            c.rounded_rect(8, 8, W - 8, H - 8, H * 0.42, fill=lc, outline=OUTLINE, stroke=12)
            c.rounded_rect(12, 10, W - 12, H - 22, H * 0.36, fill=tc, outline=None)
            c.rounded_rect(26, 16, W - 26, H * 0.40, H * 0.14, fill=WHITE, opacity=0.55)
        im = _make_sprite(w, h, _btn, ss=2)
        out[key] = (im, [18, 16, w - 18, h - 18])
    return out


# ---------------------------------------------------------------------------
# ENV Textures (sun, moon, nether_portal, end_portal_*, cylor_studio)
# ---------------------------------------------------------------------------


def generate_env_assets() -> Dict[str, Image.Image]:
    """Generate Happy Adventure environment, portal, celestial, and studio splash textures."""
    env: Dict[str, Image.Image] = {}

    # 1. Radiant Storybook Sun (128x128)
    def _sun(c: VectorCanvas, W: int, H: int):
        c.circle(W * 0.5, H * 0.5, W * 0.42, fill=GOLD, opacity=0.25, outline=None)
        c.star(W * 0.5, H * 0.5, W * 0.38, W * 0.25, points=12, fill=GOLD, outline=OUTLINE, stroke=8)
        c.circle(W * 0.5, H * 0.5, W * 0.24, fill=highlight(GOLD, 0.45), outline=OUTLINE, stroke=7)
        c.circle(W * 0.42, H * 0.42, W * 0.08, fill=WHITE, opacity=0.7)
    env["sun"] = _make_sprite(128, 128, _sun, ss=2)

    # 2. Dreamy Pastel Moon (128x128)
    def _moon(c: VectorCanvas, W: int, H: int):
        c.circle(W * 0.5, H * 0.5, W * 0.38, fill=LAVENDER, opacity=0.28, outline=None)
        c.circle(W * 0.5, H * 0.5, W * 0.28, fill=CREAM, outline=OUTLINE, stroke=8)
        for cx, cy, r in [(0.42, 0.44, 0.06), (0.60, 0.56, 0.08), (0.52, 0.35, 0.04)]:
            c.circle(W * cx, H * cy, W * r, fill=PEACH, outline=None, opacity=0.65)
    env["moon"] = _make_sprite(128, 128, _moon, ss=2)

    # 3. Animated Nether Portal strip (64 x 2048 -> 32 smooth frames of 64x64)
    fw = 64
    frames = 32
    strip = Image.new("RGBA", (fw, fw * frames), (0, 0, 0, 0))
    yy, xx = np.mgrid[0:fw, 0:fw]
    dx = (xx - fw * 0.5) / (fw * 0.5)
    dy = (yy - fw * 0.5) / (fw * 0.5)
    rr = np.sqrt(dx * dx + dy * dy)
    ang = np.arctan2(dy, dx)
    for f in range(frames):
        phase = (f / frames) * math.pi * 2.0
        wave = 0.5 + 0.5 * np.sin(rr * 7.0 - phase + ang * 2.0)
        wave2 = 0.5 + 0.5 * np.cos(xx * 0.22 + yy * 0.18 + phase)
        t = np.clip(wave * 0.65 + wave2 * 0.35, 0.0, 1.0)
        arr = np.zeros((fw, fw, 4), dtype=np.uint8)
        arr[:, :, 0] = np.clip(175 + t * 80, 0, 255).astype(np.uint8)
        arr[:, :, 1] = np.clip(120 + wave * 95, 0, 255).astype(np.uint8)
        arr[:, :, 2] = np.clip(225 + t * 30, 0, 255).astype(np.uint8)
        arr[:, :, 3] = np.clip(165 + t * 75, 0, 255).astype(np.uint8)
        strip.paste(Image.fromarray(arr, mode="RGBA"), (0, f * fw))
    env["nether_portal"] = strip

    # 4. End Portal Base + Parallax Starfield Layers (192x192 / 256x256)
    base_arr = np.zeros((256, 256, 4), dtype=np.uint8)
    y2, x2 = np.mgrid[0:256, 0:256]
    neb = 0.5 + 0.5 * np.sin(x2 * 0.049) * np.cos(y2 * 0.049)
    base_arr[:, :, 0] = np.clip(32 + neb * 42, 0, 255).astype(np.uint8)
    base_arr[:, :, 1] = np.clip(34 + neb * 48, 0, 255).astype(np.uint8)
    base_arr[:, :, 2] = np.clip(62 + neb * 74, 0, 255).astype(np.uint8)
    base_arr[:, :, 3] = 255
    env["end_portal_base"] = Image.fromarray(base_arr, mode="RGBA")

    for layer_idx, cols in [(1, [SKY, MINT, CREAM]), (2, [PINK, LAVENDER, GOLD])]:
        lc = VectorCanvas(256, 256)
        rng = random.Random(700 + layer_idx)
        for i in range(28):
            sx = rng.uniform(14, 242)
            sy = rng.uniform(14, 242)
            sr = rng.uniform(5, 13)
            lc.sparkle(sx, sy, sr, color=cols[i % len(cols)], opacity=0.9)
        env[f"end_portal_layer{layer_idx}"] = Image.fromarray(lc.buf, mode="RGBA")

    # 5. Cylor Studio Splash Banner (640x160)
    def _splash(c: VectorCanvas, W: int, H: int):
        c.rounded_rect(36, 22, W - 36, H - 22, 48, fill=CREAM, outline=OUTLINE, stroke=12)
        c.rounded_rect(54, 36, W - 54, H - 36, 36, fill=highlight(PEACH, 0.45), outline=GOLD, stroke=7)
        c.star(118, H * 0.5, 42, 20, points=5, fill=GOLD, outline=OUTLINE, stroke=6)
        c.star(W - 118, H * 0.5, 42, 20, points=5, fill=MINT, outline=OUTLINE, stroke=6)

        pil_im = Image.fromarray(c.buf, mode="RGBA")
        draw = ImageDraw.Draw(pil_im)
        font_path = r"C:\Windows\Fonts\arialbd.ttf"
        font = ImageFont.truetype(font_path, 76) if os.path.exists(font_path) else ImageFont.load_default()
        txt = "CYLOR STUDIO"
        bbox = draw.textbbox((0, 0), txt, font=font)
        tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
        tx = (W - tw) // 2 - bbox[0]
        ty = (H - th) // 2 - bbox[1] - 4
        draw.text((tx, ty), txt, font=font, fill=WHITE, stroke_width=8, stroke_fill=OUTLINE)
        c.buf = np.array(pil_im, dtype=np.uint8)

    env["cylor_studio"] = _make_sprite(640, 160, _splash, ss=2)
    return env


# ---------------------------------------------------------------------------
# Entity / Mob / Bed / Special Patches (3,483 keys -> smooth + deduplicated)
# ---------------------------------------------------------------------------


def _draw_cute_mob_face(c: VectorCanvas, W: int, H: int, pri: RGB, sec: RGB, mob: str) -> None:
    """Draw expressive storybook mob face with glossy eyes, rosy cheeks, and soft snout/smile."""
    s = min(W, H)
    thin = max(3, s // 30)
    c.buf[:, :] = (*pri, 255)
    c.rounded_rect(4, 4, W - 4, H - 4, s * 0.14, fill=pri, outline=OUTLINE, stroke=max(4, s // 22))
    # Hair fringe for humanoids or forehead highlight for animals
    if mob in ("steve", "alex", "villager", "pillager", "evoker", "vindicator"):
        hair = (118, 86, 66) if mob == "steve" else ((232, 138, 84) if mob == "alex" else shade(pri, 0.25))
        if mob not in ("villager", "pillager", "evoker", "vindicator"):
            c.spline([(W * 0.08, H * 0.28), (W * 0.28, H * 0.16), (W * 0.56, H * 0.24), (W * 0.92, H * 0.14), (W * 0.92, H * 0.06), (W * 0.08, H * 0.06)], closed=True, fill=hair, outline=OUTLINE, stroke=thin)
    else:
        c.ellipse(W * 0.50, H * 0.20, W * 0.30, H * 0.10, fill=highlight(pri, 0.32), opacity=0.7)

    # Big bright glossy storybook eyes (sclera + iris + twin catchlights)
    ey = H * 0.45
    sclera_r = s * 0.135
    iris_r = s * 0.072
    iris_c = CRIMSON_BERRY if "spider" in mob else (LAVENDER if "ender" in mob else OUTLINE)
    for ex in (W * 0.29, W * 0.71):
        c.circle(ex, ey, sclera_r, fill=WHITE, outline=OUTLINE, stroke=thin)
        c.circle(ex, ey, iris_r, fill=iris_c, outline=None)
        c.circle(ex - s * 0.025, ey - s * 0.025, s * 0.032, fill=CREAM, outline=None)
        c.circle(ex + s * 0.022, ey + s * 0.022, s * 0.015, fill=WHITE, outline=None)

    # Rosy cheeks
    for cx in (W * 0.19, W * 0.81):
        c.ellipse(cx, H * 0.62, W * 0.075, H * 0.045, fill=PINK, opacity=0.72, outline=None)

    # Snout / Beak / Friendly Smile
    if mob in ("pig", "cow", "mooshroom", "hoglin", "zoglin", "sheep"):
        c.rounded_rect(W * 0.34, H * 0.57, W * 0.66, H * 0.81, s * 0.09, fill=sec, outline=OUTLINE, stroke=thin)
        c.circle(W * 0.43, H * 0.69, s * 0.030, fill=OUTLINE, outline=None)
        c.circle(W * 0.57, H * 0.69, s * 0.030, fill=OUTLINE, outline=None)
    elif mob in ("chicken", "duck", "parrot"):
        c.poly([(W * 0.38, H * 0.58), (W * 0.62, H * 0.58), (W * 0.50, H * 0.77)], fill=GOLD, outline=OUTLINE, stroke=thin, fillet=0.25)
    elif mob == "creeper":
        c.rounded_rect(W * 0.40, H * 0.62, W * 0.60, H * 0.78, s * 0.05, fill=OUTLINE, outline=None)
    else:
        c.spline([(W * 0.38, H * 0.70), (W * 0.50, H * 0.77), (W * 0.62, H * 0.70)], closed=False, outline=OUTLINE, stroke=max(4, s // 26))


def _render_entity_patch(key: str, old_w: int, old_h: int) -> Image.Image:
    """Render one smooth Happy Adventure entity/mob/bed/special patch."""
    # Give head fronts generous 64px resolution so cartoon eyes are silky crisp
    is_head_front = key.endswith("_front") and (
        "_head_" in key or key.count("_") == 1 or "_body_" in key
    )
    scale = 4
    min_side = 64 if ("_head_" in key and key.endswith("_front")) else 16
    w = max(min_side, min(96, old_w * scale))
    h = max(min_side, min(96, old_h * scale))

    # 1. Special exact keys
    if key == "potion_overlay":
        def _ov(c: VectorCanvas, W: int, H: int):
            c.circle(W * 0.50, H * 0.60, W * 0.32, fill=WHITE, outline=None)
        return _make_sprite(w, h, _ov, ss=2)

    if key in ("splash_potion_bottle", "lingering_potion_bottle"):
        def _bot(c: VectorCanvas, W: int, H: int):
            c.rounded_rect(W * 0.40, H * 0.10, W * 0.60, H * 0.25, 6, fill=WOOD, outline=OUTLINE, stroke=5)
            c.circle(W * 0.50, H * 0.60, W * 0.35, fill=SKY, outline=OUTLINE, stroke=6, opacity=0.55)
            c.ellipse(W * 0.38, H * 0.50, W * 0.08, W * 0.14, fill=WHITE, angle=25, opacity=0.85)
        return _make_sprite(w, h, _bot, ss=2)

    if key in ("end_portal_eye_top", "end_portal_eye_side"):
        def _eye(c: VectorCanvas, W: int, H: int):
            c.rounded_rect(2, 2, W - 2, H - 2, min(W, H) * 0.25, fill=MINT, outline=OUTLINE, stroke=6)
            if "top" in key:
                c.ellipse(W * 0.5, H * 0.5, W * 0.18, H * 0.36, fill=OUTLINE)
                c.circle(W * 0.45, H * 0.40, min(W, H) * 0.08, fill=CREAM)
        return _make_sprite(w, h, _eye, ss=2)

    if key == "end_portal_frame_side":
        def _frame(c: VectorCanvas, W: int, H: int):
            c.rounded_rect(2, 2, W - 2, H - 2, 10, fill=CREAM, outline=OUTLINE, stroke=6)
            c.rounded_rect(2, 2, W - 2, H * 0.35, 10, fill=MINT, outline=OUTLINE, stroke=6)
        return _make_sprite(w, h, _frame, ss=2)

    if key.startswith("arrow"):
        def _arr(c: VectorCanvas, W: int, H: int):
            c.rounded_rect(2, 2, W - 2, H - 2, min(W, H) * 0.2, fill=WOOD if "blade" not in key else CREAM, outline=OUTLINE, stroke=5)
        return _make_sprite(w, h, _arr, ss=2)

    if key.startswith("wind_charge_"):
        def _wc(c: VectorCanvas, W: int, H: int):
            c.rounded_rect(2, 2, W - 2, H - 2, min(W, H) * 0.25, fill=SKY, outline=OUTLINE, stroke=5)
            c.ellipse(W * 0.5, H * 0.5, W * 0.35, H * 0.15, fill=CREAM, opacity=0.7)
        return _make_sprite(w, h, _wc, ss=2)

    if key.startswith("trident_"):
        def _tri(c: VectorCanvas, W: int, H: int):
            c.rounded_rect(2, 2, W - 2, H - 2, min(W, H) * 0.2, fill=MINT if "spike" in key else SKY, outline=OUTLINE, stroke=5)
        return _make_sprite(w, h, _tri, ss=2)

    # 2. Quilted 16-color Beds
    if key.startswith("bed_"):
        if key.startswith("bed_leg_"):
            return _make_sprite(w, h, lambda c, W, H: c.rounded_rect(2, 2, W - 2, H - 2, 6, fill=WOOD, outline=OUTLINE, stroke=5), ss=2)
        parts = key.split("_")
        # bed_<color>_<head|foot>_<face>
        dye = extract_color_prefix("_".join(parts[1:])) or "red"
        blanket = DYE_COLORS.get(dye, CRIMSON_BERRY)
        is_head = "_head_" in key
        is_top = key.endswith("_top")
        is_bottom = key.endswith("_bottom")
        def _bed(c: VectorCanvas, W: int, H: int):
            if is_bottom:
                c.rounded_rect(4, 4, W - 4, H - 4, 12, fill=WOOD, outline=OUTLINE, stroke=6)
            elif is_head and is_top:
                c.rounded_rect(4, 4, W - 4, H - 4, 12, fill=blanket, outline=OUTLINE, stroke=6)
                c.rounded_rect(W * 0.12, H * 0.12, W * 0.88, H * 0.62, 16, fill=CREAM, outline=OUTLINE, stroke=6)
                c.polyline([(W * 0.14, H * 0.72), (W * 0.86, H * 0.72)], color=highlight(blanket, 0.35), stroke=6)
            elif is_top:
                c.rounded_rect(4, 4, W - 4, H - 4, 12, fill=blanket, outline=OUTLINE, stroke=6)
                c.rounded_rect(W * 0.14, H * 0.14, W * 0.86, H * 0.86, 12, fill=None, outline=highlight(blanket, 0.35), stroke=5)
            else:
                c.rounded_rect(2, 2, W - 2, H - 2, 8, fill=WOOD, outline=OUTLINE, stroke=5)
                c.rounded_rect(2, 2, W - 2, H * 0.65, 8, fill=CREAM if (is_head and key.endswith("_front")) else blanket, outline=OUTLINE, stroke=5)
        return _make_sprite(w, h, _bed, ss=2)

    # 3. Steve / Alex Player & Mob skins
    mob_name = "steve"
    for m in sorted(list(MOB_THEMES.keys()) + ["steve", "alex"], key=len, reverse=True):
        if key == m or key.startswith(m + "_"):
            mob_name = m
            break

    pri, sec = MOB_THEMES.get(mob_name, (PEACH, SKY) if mob_name in ("steve", "alex") else (CREAM, WOOD))
    face_front = key.endswith("_front")
    is_head = "_head_" in key or (
        face_front
        and any(mob_name == s for s in ("ghast", "slime", "magma_cube", "bee", "allay", "vex", "breeze", "silverfish", "endermite", "guardian", "elder_guardian"))
        and key.count("_") == 1
    )

    if is_head and face_front:
        return _make_sprite(w, h, lambda c, W, H: _draw_cute_mob_face(c, W, H, pri, sec, mob_name), ss=2)

    # Limb/body/wing stylized rounded cloth/fur panel
    is_limb = any(t in key for t in ("_leg", "_arm", "_foot", "_tail", "_ear", "_horn"))
    base_fill = mix(pri, sec, 0.35 if is_limb else 0.0)
    if mob_name in ("steve", "alex") and ("_body_" in key):
        base_fill = SKY if mob_name == "steve" else MINT
    elif mob_name in ("steve", "alex") and ("_leg_" in key):
        base_fill = (108, 128, 188) if mob_name == "steve" else WOOD

    def _panel(c: VectorCanvas, W: int, H: int):
        rad = max(4, min(W, H) * 0.18)
        c.rounded_rect(2, 2, W - 2, H - 2, rad, fill=base_fill, outline=OUTLINE, stroke=max(4, min(W, H) // 12))
        c.rounded_rect(W * 0.16, H * 0.16, W * 0.84, H * 0.38, rad * 0.5, fill=highlight(base_fill, 0.30), opacity=0.45)
        if "_body_" in key and face_front:
            c.ellipse(W * 0.50, H * 0.56, W * 0.28, H * 0.24, fill=highlight(sec, 0.25), opacity=0.75)

    return _make_sprite(w, h, _panel, ss=2)


def generate_all_entity_patches(old_patches: Dict[str, dict]) -> Tuple[Dict[str, dict], Dict[str, Image.Image]]:
    """Render all entity patches and deduplicate identical raster content blobs cleanly."""
    # Canonical semantic cache so shared limbs/side panels share exact artwork & zero redundant encodes!
    canon_cache: Dict[tuple, Tuple[str, Image.Image]] = {}
    blobs: Dict[str, Image.Image] = {}
    patch_map: Dict[str, dict] = {}
    next_id = 1

    for k, info in sorted(old_patches.items()):
        ow, oh = info["oldW"], info["oldH"]
        scale = 4
        min_side = 64 if ("_head_" in k and k.endswith("_front")) else 16
        tw, th = max(min_side, min(96, ow * scale)), max(min_side, min(96, oh * scale))

        # Semantic canonical key for massive fast deduplication of symmetric left/right legs etc.
        mob_name = next((m for m in sorted(list(MOB_THEMES.keys()) + ["steve", "alex"], key=len, reverse=True) if k == m or k.startswith(m + "_")), None)
        face = next((f for f in ("top", "bottom", "front", "back", "left", "right") if k.endswith("_" + f)), "special")
        role = "head" if "_head_" in k else ("body" if "_body_" in k else ("wing" if "_wing" in k else ("leg_arm" if any(t in k for t in ("_leg", "_arm", "_foot", "_tail", "_ear", "_horn")) else k)))
        if k.startswith("bed_") or mob_name is None:
            canon_key = ("exact", k, tw, th)
        else:
            canon_key = ("mob", mob_name, role, face if face == "front" else "other", tw, th)

        if canon_key in canon_cache:
            blob_id, _ = canon_cache[canon_key]
        else:
            im = _render_entity_patch(k, ow, oh)
            blob_id = f"b{next_id}"
            next_id += 1
            blobs[blob_id] = im
            canon_cache[canon_key] = (blob_id, im)

        patch_map[k] = {"blobId": blob_id, "w": tw, "h": th}

    return patch_map, blobs
