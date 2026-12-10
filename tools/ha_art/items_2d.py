"""Happy Adventure 64x64 bespoke anti-aliased vector generator for all 640 2D items."""

from __future__ import annotations

import math
import random
from typing import Tuple

from PIL import Image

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
    MATERIAL_COLORS,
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
from .vector import VectorCanvas


def _mat_col(name: str, fallback: RGB) -> RGB:
    mat = extract_material(name)
    if mat and mat in MATERIAL_COLORS:
        return MATERIAL_COLORS[mat]
    dye = extract_color_prefix(name)
    if dye and dye in DYE_COLORS:
        return DYE_COLORS[dye]
    wood = extract_wood_prefix(name)
    if wood and wood in WOOD_COLORS:
        return WOOD_COLORS[wood][0]
    return harmonize_rgb(fallback)


# ---------------------------------------------------------------------------
# Family drawers (each operates on 256x256 VectorCanvas)
# ---------------------------------------------------------------------------


def _draw_tool(c: VectorCanvas, name: str, head_col: RGB) -> bool:
    """Draw curved cartoonish swords, pickaxes, axes, shovels, hoes, trident, mace."""
    hi = highlight(head_col, 0.48)
    lo = shade(head_col, 0.28)
    handle = WOOD
    grip = shade(WOOD, 0.25)

    if name.endswith("_sword"):
        c.capsule((46, 210), (104, 152), 11, fill=handle, outline=OUTLINE, stroke=5)
        c.circle(42, 214, 15, fill=GOLD, outline=OUTLINE, stroke=5)
        # Curved crossguard
        c.spline([(74, 128), (104, 152), (128, 182)], closed=False, outline=GOLD, stroke=22)
        c.spline([(74, 128), (104, 152), (128, 182)], closed=False, outline=OUTLINE, stroke=5)
        # Wide glossy curved blade
        blade = [(108, 140), (186, 48), (218, 38), (208, 70), (118, 150)]
        c.poly(blade, fill=head_col, outline=OUTLINE, stroke=6, fillet=0.2)
        c.polyline([(126, 134), (196, 56)], color=hi, stroke=8, opacity=0.85)
        c.sparkle(194, 62, 16, color=CREAM)
        return True

    if name.endswith("_pickaxe"):
        c.capsule((46, 210), (188, 68), 11, fill=handle, outline=OUTLINE, stroke=5)
        c.circle(42, 214, 13, fill=grip, outline=OUTLINE, stroke=5)
        # Sweeping arch head
        arch = [(80, 56), (138, 52), (194, 72), (212, 136), (186, 166), (176, 102), (144, 76), (86, 76)]
        c.poly(arch, fill=head_col, outline=OUTLINE, stroke=6, fillet=0.25)
        c.polyline([(98, 62), (176, 80)], color=hi, stroke=7, opacity=0.8)
        c.rounded_rect(152, 68, 188, 102, 10, fill=GOLD, outline=OUTLINE, stroke=4)
        return True

    if name.endswith("_axe"):
        c.capsule((48, 212), (188, 68), 11, fill=handle, outline=OUTLINE, stroke=5)
        axe = [(134, 64), (182, 46), (212, 92), (184, 148), (130, 124)]
        c.poly(axe, fill=head_col, outline=OUTLINE, stroke=6, fillet=0.28)
        c.polyline([(178, 58), (198, 96), (178, 136)], color=hi, stroke=8, opacity=0.85)
        return True

    if name.endswith("_shovel"):
        c.capsule((46, 210), (154, 102), 11, fill=handle, outline=OUTLINE, stroke=5)
        c.circle(44, 212, 14, fill=GOLD, outline=OUTLINE, stroke=5)
        spade = [(134, 96), (174, 48), (216, 44), (212, 86), (164, 126)]
        c.poly(spade, fill=head_col, outline=OUTLINE, stroke=6, fillet=0.30)
        c.polyline([(152, 96), (198, 58)], color=hi, stroke=8, opacity=0.8)
        return True

    if name.endswith("_hoe"):
        c.capsule((46, 210), (186, 70), 11, fill=handle, outline=OUTLINE, stroke=5)
        blade = [(146, 56), (206, 56), (214, 114), (186, 132), (168, 86)]
        c.poly(blade, fill=head_col, outline=OUTLINE, stroke=6, fillet=0.25)
        c.polyline([(166, 66), (198, 72)], color=hi, stroke=7, opacity=0.85)
        return True

    if name == "mace":
        c.capsule((48, 210), (152, 106), 13, fill=WOOD, outline=OUTLINE, stroke=6)
        c.rounded_rect(128, 42, 216, 128, 28, fill=STONE_LIGHT, outline=OUTLINE, stroke=6)
        for bx, by in [(152, 66), (190, 66), (152, 104), (190, 104)]:
            c.circle(bx, by, 10, fill=GOLD, outline=OUTLINE, stroke=4)
        return True

    if name == "trident":
        c.capsule((46, 210), (166, 90), 10, fill=MATERIAL_COLORS["prismarine"], outline=OUTLINE, stroke=5)
        for ang_p in [(136, 46), (204, 52), (210, 120)]:
            c.capsule((166, 90), ang_p, 9, fill=SKY, outline=OUTLINE, stroke=5)
        return True

    if name == "bow":
        c.polyline([(66, 198), (198, 66)], color=CREAM, stroke=6)
        c.spline([(64, 198), (52, 118), (118, 52), (198, 64)], closed=False, outline=WOOD, stroke=20)
        c.circle(92, 92, 13, fill=GOLD, outline=OUTLINE, stroke=4)
        return True

    if name == "crossbow":
        c.capsule((58, 198), (186, 70), 12, fill=WOOD, outline=OUTLINE, stroke=5)
        c.spline([(68, 88), (124, 62), (188, 108), (170, 188)], closed=False, outline=STONE_LIGHT, stroke=18)
        c.polyline([(68, 88), (170, 188)], color=CREAM, stroke=5)
        return True

    if name in ("fishing_rod", "carrot_on_a_stick", "warped_fungus_on_a_stick"):
        c.spline([(52, 206), (108, 136), (184, 62)], closed=False, outline=WOOD, stroke=14)
        c.polyline([(184, 62), (186, 152)], color=CREAM, stroke=5)
        if "carrot" in name:
            c.ellipse(186, 174, 16, 24, fill=(248, 154, 86), outline=OUTLINE, stroke=5, angle=15)
        elif "warped" in name:
            c.circle(186, 170, 20, fill=WOOD_COLORS["warped"][0], outline=OUTLINE, stroke=5)
        else:
            c.spline([(176, 156), (192, 176), (176, 194), (160, 176)], closed=False, outline=STONE_LIGHT, stroke=7)
        return True

    if name == "shears":
        c.capsule((96, 132), (206, 54), 12, fill=STONE_LIGHT, outline=OUTLINE, stroke=5)
        c.capsule((118, 156), (204, 112), 12, fill=STONE_LIGHT, outline=OUTLINE, stroke=5)
        c.circle(72, 154, 24, fill=None, outline=CRIMSON_BERRY, stroke=14)
        c.circle(102, 184, 24, fill=None, outline=CRIMSON_BERRY, stroke=14)
        return True

    if name == "flint_and_steel":
        c.spline([(64, 118), (94, 58), (154, 64), (162, 118), (112, 162)], closed=True, fill=STONE_LIGHT, outline=OUTLINE, stroke=6)
        c.poly([(136, 128), (194, 108), (208, 186), (144, 204)], fill=(96, 94, 106), outline=OUTLINE, stroke=6, fillet=0.25)
        c.sparkle(160, 74, 20, color=GOLD)
        return True

    if name == "brush":
        c.capsule((52, 204), (138, 118), 11, fill=WOOD, outline=OUTLINE, stroke=5)
        c.rounded_rect(122, 92, 160, 130, 10, fill=MATERIAL_COLORS["copper"], outline=OUTLINE, stroke=5)
        c.poly([(144, 98), (196, 44), (218, 66), (208, 106), (164, 126)], fill=CREAM, outline=OUTLINE, stroke=5, fillet=0.25)
        return True

    if name == "spyglass":
        c.capsule((54, 202), (126, 130), 16, fill=MATERIAL_COLORS["copper"], outline=OUTLINE, stroke=5)
        c.capsule((112, 144), (192, 64), 22, fill=GOLD, outline=OUTLINE, stroke=5)
        c.circle(192, 64, 22, fill=LAVENDER, outline=OUTLINE, stroke=5)
        c.circle(186, 58, 8, fill=CREAM)
        return True

    if name in ("compass", "recovery_compass", "clock"):
        rim = SKY if "recovery" in name else (GOLD if name == "clock" else STONE_LIGHT)
        face = (88, 84, 118) if "recovery" in name else CREAM
        c.circle(128, 128, 86, fill=rim, outline=OUTLINE, stroke=6)
        c.circle(128, 128, 64, fill=face, outline=OUTLINE, stroke=5)
        if name == "clock":
            c.circle(128, 108, 36, fill=SKY, outline=None, opacity=0.55)
            c.capsule((128, 128), (128, 84), 6, fill=OUTLINE)
            c.capsule((128, 128), (164, 140), 6, fill=CRIMSON_BERRY)
        else:
            needle = MINT if "recovery" in name else CRIMSON_BERRY
            c.poly([(128, 72), (144, 128), (128, 140), (112, 128)], fill=needle, outline=OUTLINE, stroke=4)
            c.poly([(128, 184), (144, 128), (128, 118), (112, 128)], fill=STONE_LIGHT, outline=OUTLINE, stroke=4)
        c.circle(128, 128, 10, fill=GOLD, outline=OUTLINE, stroke=4)
        return True

    if name in ("wind_charge", "fire_charge", "ender_pearl", "ender_eye", "slime_ball", "magma_cream", "snowball", "clay_ball", "heart_of_the_sea"):
        col = {
            "wind_charge": SKY,
            "fire_charge": LAVA_BRIGHT,
            "ender_pearl": (88, 176, 178),
            "ender_eye": MINT,
            "slime_ball": GRASS_BRIGHT,
            "magma_cream": GOLD,
            "snowball": WHITE,
            "clay_ball": (182, 190, 206),
            "heart_of_the_sea": (96, 204, 240),
        }[name]
        c.circle(128, 128, 72, fill=col, outline=OUTLINE, stroke=6)
        if name == "wind_charge":
            c.ellipse(128, 128, 88, 34, fill=None, outline=CREAM, stroke=10, angle=-22)
        elif name == "ender_eye":
            c.ellipse(128, 128, 22, 46, fill=LAVENDER, outline=OUTLINE, stroke=4)
        elif name == "magma_cream":
            c.circle(128, 152, 42, fill=LAVA_BRIGHT, opacity=0.7)
        c.ellipse(100, 96, 24, 14, fill=CREAM, angle=-35, opacity=0.85)
        return True

    if name == "saddle":
        c.spline([(48, 134), (82, 78), (148, 86), (208, 118), (186, 176), (72, 176)], closed=True, fill=MATERIAL_COLORS["leather"], outline=OUTLINE, stroke=6)
        c.rounded_rect(94, 160, 128, 206, 10, fill=GOLD, outline=OUTLINE, stroke=5)
        return True

    if name in ("lead", "name_tag", "goat_horn", "arrow", "spectral_arrow", "tipped_arrow", "debug_stick"):
        if "arrow" in name:
            tip_c = GOLD if "spectral" in name else (LAVENDER if "tipped" in name else STONE_LIGHT)
            c.capsule((54, 202), (196, 60), 8, fill=WOOD, outline=OUTLINE, stroke=5)
            c.poly([(164, 52), (212, 44), (204, 92)], fill=tip_c, outline=OUTLINE, stroke=5, fillet=0.2)
            c.poly([(40, 190), (74, 168), (88, 182), (66, 216)], fill=CREAM, outline=OUTLINE, stroke=4, fillet=0.2)
            return True
        if name == "goat_horn":
            c.spline([(74, 186), (112, 172), (176, 114), (198, 56), (168, 72), (124, 134), (62, 166)], closed=True, fill=CREAM, outline=OUTLINE, stroke=6)
            return True
        if name == "name_tag":
            c.poly([(52, 150), (142, 60), (204, 60), (204, 122), (114, 212)], fill=PEACH, outline=OUTLINE, stroke=6, fillet=0.22)
            c.circle(174, 90, 12, fill=CREAM, outline=OUTLINE, stroke=4)
            return True
        if name == "lead":
            c.ellipse(128, 128, 68, 54, fill=None, outline=WOOD, stroke=18)
            c.ellipse(128, 128, 68, 54, fill=None, outline=OUTLINE, stroke=4)
            c.circle(176, 168, 18, fill=GOLD, outline=OUTLINE, stroke=5)
            return True
        # debug_stick
        c.capsule((52, 204), (196, 60), 12, fill=WOOD, outline=OUTLINE, stroke=5)
        c.sparkle(192, 64, 28, color=LAVENDER)
        return True

    return False


def _draw_armor_or_defense(c: VectorCanvas, name: str, col: RGB) -> bool:
    """Draw smooth contoured helmets, chestplates, leggings, boots, shields, elytra, totem."""
    hi = highlight(col, 0.45)
    if "helmet" in name or name == "turtle_helmet":
        use_c = MINT if "turtle" in name else col
        c.spline([(46, 152), (56, 72), (128, 48), (200, 72), (210, 152), (180, 182), (156, 134), (100, 134), (76, 182)], closed=True, fill=use_c, outline=OUTLINE, stroke=6)
        c.ellipse(104, 86, 26, 12, fill=highlight(use_c, 0.45), angle=-20, opacity=0.75)
        return True
    if "chestplate" in name or name == "wolf_armor":
        c.poly([(54, 64), (96, 52), (128, 78), (160, 52), (202, 64), (214, 118), (184, 126), (178, 204), (78, 204), (72, 126), (42, 118)], fill=col, outline=OUTLINE, stroke=6, fillet=0.22)
        c.circle(128, 118, 18, fill=hi, outline=OUTLINE, stroke=4)
        return True
    if "leggings" in name:
        c.poly([(64, 52), (192, 52), (202, 198), (152, 198), (128, 126), (104, 198), (54, 198)], fill=col, outline=OUTLINE, stroke=6, fillet=0.18)
        c.rounded_rect(60, 52, 196, 82, 10, fill=shade(col, 0.2), outline=OUTLINE, stroke=5)
        c.rounded_rect(114, 54, 142, 80, 6, fill=GOLD, outline=OUTLINE, stroke=4)
        return True
    if "boots" in name:
        c.rounded_rect(48, 76, 110, 178, 20, fill=col, outline=OUTLINE, stroke=6)
        c.rounded_rect(44, 146, 120, 192, 16, fill=col, outline=OUTLINE, stroke=6)
        c.rounded_rect(142, 76, 204, 178, 20, fill=col, outline=OUTLINE, stroke=6)
        c.rounded_rect(136, 146, 212, 192, 16, fill=col, outline=OUTLINE, stroke=6)
        return True
    if "horse_armor" in name:
        c.spline([(58, 192), (76, 102), (138, 62), (194, 72), (206, 106), (162, 134), (170, 192)], closed=True, fill=col, outline=OUTLINE, stroke=6)
        return True
    if name == "shield":
        c.poly([(60, 48), (196, 48), (196, 152), (128, 214), (60, 152)], fill=WOOD, outline=OUTLINE, stroke=7, fillet=0.25)
        c.poly([(80, 68), (176, 68), (176, 144), (128, 192), (80, 144)], fill=STONE_LIGHT, outline=OUTLINE, stroke=5, fillet=0.2)
        c.circle(128, 118, 20, fill=GOLD, outline=OUTLINE, stroke=5)
        return True
    if name == "elytra":
        c.spline([(124, 96), (72, 48), (44, 112), (68, 198), (118, 174)], closed=True, fill=LAVENDER, outline=OUTLINE, stroke=6)
        c.spline([(132, 96), (184, 48), (212, 112), (188, 198), (138, 174)], closed=True, fill=LAVENDER, outline=OUTLINE, stroke=6)
        c.circle(86, 106, 14, fill=SKY, opacity=0.7)
        c.circle(170, 106, 14, fill=SKY, opacity=0.7)
        return True
    if name == "totem_of_undying":
        c.poly([(40, 96), (92, 96), (108, 60), (148, 60), (164, 96), (216, 96), (190, 138), (160, 138), (154, 204), (102, 204), (96, 138), (66, 138)], fill=GOLD, outline=OUTLINE, stroke=6, fillet=0.22)
        c.circle(114, 96, 10, fill=MINT, outline=OUTLINE, stroke=4)
        c.circle(142, 96, 10, fill=MINT, outline=OUTLINE, stroke=4)
        return True
    return False


def _draw_food(c: VectorCanvas, name: str, base_col: RGB) -> bool:
    """Draw plump, glossy illustrated food and crop treats."""
    if "apple" in name:
        fill = GOLD if "golden" in name else CRIMSON_BERRY
        c.circle(106, 140, 56, fill=fill, outline=OUTLINE, stroke=5)
        c.circle(150, 140, 56, fill=fill, outline=OUTLINE, stroke=5)
        c.poly([(80, 94), (176, 94), (154, 192), (102, 192)], fill=fill, outline=None)
        c.spline([(128, 92), (134, 58)], closed=False, outline=WOOD, stroke=12)
        c.ellipse(158, 68, 22, 11, fill=GRASS_BRIGHT, outline=OUTLINE, stroke=4, angle=-25)
        c.ellipse(94, 116, 14, 24, fill=CREAM, angle=25, opacity=0.75)
        if "enchanted" in name:
            c.sparkle(62, 74, 20, color=PINK)
            c.sparkle(194, 178, 18, color=LAVENDER)
        return True

    if name == "bread":
        c.ellipse(128, 138, 86, 48, fill=GOLD, outline=OUTLINE, stroke=6, angle=-14)
        for sx in (88, 126, 164):
            c.polyline([(sx - 10, 106), (sx + 12, 136)], color=WOOD, stroke=8)
        c.ellipse(110, 108, 40, 12, fill=CREAM, angle=-14, opacity=0.65)
        return True

    if name in ("beef", "cooked_beef", "porkchop", "cooked_porkchop", "mutton", "cooked_mutton", "chicken", "cooked_chicken", "rabbit", "cooked_rabbit"):
        cooked = "cooked" in name
        col = WOOD if cooked else CORAL_WARM
        if "chicken" in name or "rabbit" in name:
            c.capsule((134, 126), (192, 184), 12, fill=CREAM, outline=OUTLINE, stroke=5)
            c.circle(196, 188, 16, fill=CREAM, outline=OUTLINE, stroke=5)
            c.ellipse(106, 104, 58, 44, fill=GOLD if cooked else PEACH, outline=OUTLINE, stroke=6, angle=35)
        else:
            c.ellipse(128, 130, 74, 52, fill=col, outline=OUTLINE, stroke=6, angle=-18)
            c.ellipse(106, 122, 24, 16, fill=CREAM if not cooked else PEACH, angle=-18)
            c.ellipse(154, 138, 18, 11, fill=CREAM if not cooked else PEACH, angle=15)
        return True

    if any(k in name for k in ("cod", "salmon", "tropical_fish", "pufferfish")) and "bucket" not in name and "egg" not in name:
        col = CRIMSON_BERRY if "salmon" in name else (GOLD if "puffer" in name else (SKY if "cod" in name else PEACH))
        if "cooked" in name:
            col = mix(col, WOOD, 0.45)
        if "puffer" in name:
            c.circle(128, 128, 64, fill=col, outline=OUTLINE, stroke=6)
            c.circle(128, 148, 42, fill=CREAM, opacity=0.7)
            c.circle(102, 112, 9, fill=OUTLINE)
            c.circle(154, 112, 9, fill=OUTLINE)
        else:
            c.poly([(46, 152), (56, 104), (92, 128)], fill=highlight(col, 0.3), outline=OUTLINE, stroke=5, fillet=0.2)
            c.ellipse(140, 128, 66, 36, fill=col, outline=OUTLINE, stroke=6, angle=-10)
            c.circle(182, 118, 8, fill=CREAM, outline=OUTLINE, stroke=3)
            c.circle(184, 118, 4, fill=OUTLINE)
        return True

    if name == "cookie":
        c.circle(128, 128, 72, fill=PEACH, outline=OUTLINE, stroke=6)
        for cx, cy in [(100, 100), (154, 96), (118, 144), (160, 148), (94, 154)]:
            c.circle(cx, cy, 11, fill=OUTLINE)
        return True

    if name == "pumpkin_pie":
        c.poly([(48, 152), (168, 78), (212, 158), (64, 186)], fill=(242, 154, 84), outline=OUTLINE, stroke=6, fillet=0.2)
        c.spline([(48, 152), (54, 184), (210, 180), (212, 158)], closed=False, outline=WOOD, stroke=16)
        c.circle(128, 114, 22, fill=WHITE, outline=OUTLINE, stroke=4)
        return True

    if name == "cake":
        c.rounded_rect(50, 118, 206, 198, 22, fill=PEACH, outline=OUTLINE, stroke=6)
        c.rounded_rect(48, 92, 208, 142, 20, fill=WHITE, outline=OUTLINE, stroke=6)
        c.circle(128, 78, 22, fill=CRIMSON_BERRY, outline=OUTLINE, stroke=5)
        c.circle(82, 92, 14, fill=CRIMSON_BERRY, outline=OUTLINE, stroke=4)
        c.circle(174, 92, 14, fill=CRIMSON_BERRY, outline=OUTLINE, stroke=4)
        return True

    if "melon_slice" in name:
        c.poly([(52, 166), (186, 58), (206, 158)], fill=GRASS_BRIGHT, outline=OUTLINE, stroke=6, fillet=0.25)
        c.poly([(66, 156), (180, 74), (188, 148)], fill=GOLD if "glistering" in name else CRIMSON_BERRY, outline=OUTLINE, stroke=4, fillet=0.2)
        for sx, sy in [(116, 134), (144, 122), (162, 138)]:
            c.circle(sx, sy, 5, fill=OUTLINE)
        return True

    if "carrot" in name or name == "beetroot" or "potato" in name:
        if "carrot" in name:
            col = GOLD if "golden" in name else (248, 146, 78)
            c.poly([(64, 192), (156, 68), (192, 102)], fill=col, outline=OUTLINE, stroke=6, fillet=0.35)
            c.spline([(168, 78), (196, 46)], closed=False, outline=GRASS_BRIGHT, stroke=12)
            c.spline([(176, 86), (212, 72)], closed=False, outline=GRASS_BRIGHT, stroke=10)
        elif name == "beetroot":
            c.circle(128, 146, 52, fill=CRIMSON_BERRY, outline=OUTLINE, stroke=6)
            c.ellipse(116, 72, 14, 28, fill=GRASS_BRIGHT, outline=OUTLINE, stroke=5, angle=-20)
            c.ellipse(144, 72, 14, 28, fill=GRASS_BRIGHT, outline=OUTLINE, stroke=5, angle=20)
        else:
            col = GRASS_BRIGHT if "poison" in name else (GOLD if "baked" in name else PEACH)
            c.ellipse(128, 132, 68, 48, fill=col, outline=OUTLINE, stroke=6, angle=-18)
            for dx, dy in [(98, 124), (148, 140), (126, 114)]:
                c.circle(dx, dy, 5, fill=shade(col, 0.38))
        return True

    if any(k in name for k in ("stew", "soup", "bowl")):
        c.poly([(46, 124), (210, 124), (186, 192), (70, 192)], fill=WOOD, outline=OUTLINE, stroke=6, fillet=0.3)
        if name != "bowl":
            fill = CRIMSON_BERRY if "beet" in name else (PEACH if "rabbit" in name else (MINT if "susp" in name else GOLD))
            c.ellipse(128, 122, 76, 24, fill=fill, outline=OUTLINE, stroke=5)
            c.circle(110, 120, 11, fill=CREAM)
            c.circle(146, 124, 9, fill=GRASS_BRIGHT)
        return True

    if "berries" in name:
        col = GOLD if "glow" in name else CRIMSON_BERRY
        c.polyline([(128, 52), (128, 168)], color=GRASS_DEEP, stroke=10)
        for bx, by in [(104, 114), (154, 126), (120, 164)]:
            c.circle(bx, by, 22, fill=col, outline=OUTLINE, stroke=5)
            c.circle(bx - 6, by - 6, 6, fill=CREAM)
        return True

    if name in ("wheat", "sugar_cane", "bamboo", "dried_kelp"):
        col = GRASS_BRIGHT if name in ("bamboo", "sugar_cane") else (GOLD if name == "wheat" else GRASS_DEEP)
        for dx in (-22, 0, 22):
            c.capsule((128 + dx, 198), (128 + dx + 8, 58), 9, fill=col, outline=OUTLINE, stroke=4)
        return True

    if name in ("honeycomb",):
        c.poly([(86, 72), (170, 72), (206, 128), (170, 184), (86, 184), (50, 128)], fill=GOLD, outline=OUTLINE, stroke=6, fillet=0.22)
        for hx, hy in [(112, 108), (146, 116), (124, 148)]:
            c.circle(hx, hy, 14, fill=WOOD, outline=OUTLINE, stroke=3)
        return True

    if name in ("egg", "sniffer_egg", "turtle_egg"):
        col = MINT if "turtle" in name else (PINK if "sniffer" in name else CREAM)
        c.ellipse(128, 132, 54, 68, fill=col, outline=OUTLINE, stroke=6)
        c.ellipse(106, 106, 14, 24, fill=WHITE, angle=20, opacity=0.8)
        return True

    if name == "sugar":
        c.spline([(48, 186), (112, 82), (144, 82), (208, 186)], closed=True, fill=WHITE, outline=OUTLINE, stroke=6)
        c.sparkle(128, 72, 16, color=CREAM)
        return True

    if name in ("chorus_fruit", "popped_chorus_fruit", "cocoa_beans", "seeds", "rotten_flesh", "spider_eye", "fermented_spider_eye") or "_seeds" in name or "pod" in name:
        col = LAVENDER if "chorus" in name else (WOOD if "cocoa" in name else (GRASS_BRIGHT if "seeds" in name else CRIMSON_BERRY))
        c.circle(128, 128, 56, fill=col, outline=OUTLINE, stroke=6)
        c.circle(110, 108, 16, fill=CREAM, opacity=0.75)
        return True

    return False


def _draw_potion_or_bucket(c: VectorCanvas, name: str, base_col: RGB) -> bool:
    """Draw rounded glass flasks, potions, experience bottles, and spouted buckets."""
    if "bucket" in name:
        c.spline([(74, 86), (128, 38), (182, 86)], closed=False, outline=STONE_MID, stroke=9)
        c.poly([(62, 86), (194, 86), (176, 198), (80, 198)], fill=STONE_LIGHT, outline=OUTLINE, stroke=6, fillet=0.22)
        fill_c = None
        if "water" in name or "cod" in name or "salmon" in name or "tropical" in name or "puffer" in name or "axolotl" in name or "tadpole" in name:
            fill_c = SKY
        elif "lava" in name:
            fill_c = LAVA_BRIGHT
        elif "milk" in name or "snow" in name:
            fill_c = WHITE
        if fill_c:
            c.ellipse(128, 92, 62, 18, fill=fill_c, outline=OUTLINE, stroke=5)
        if any(f in name for f in ("cod", "salmon", "tropical", "puffer", "axolotl", "tadpole")):
            fish_c = PINK if "axolotl" in name else GOLD
            c.circle(128, 86, 20, fill=fish_c, outline=OUTLINE, stroke=4)
            c.circle(122, 82, 4, fill=OUTLINE)
            c.circle(136, 82, 4, fill=OUTLINE)
        return True

    if any(k in name for k in ("potion", "bottle", "dragon_breath")):
        liq = SKY if "experience" in name else (GOLD if "honey" in name else (LAVENDER if "dragon" in name or "lingering" in name else (PINK if "splash" in name else (132, 114, 152) if "ominous" in name else MINT)))
        if name == "glass_bottle":
            liq = highlight(SKY, 0.5)
        c.rounded_rect(108, 42, 148, 68, 8, fill=WOOD, outline=OUTLINE, stroke=5)
        c.rounded_rect(104, 64, 152, 92, 10, fill=SKY, outline=OUTLINE, stroke=5)
        c.circle(128, 148, 60, fill=SKY, outline=OUTLINE, stroke=6)
        c.circle(128, 154, 48, fill=liq, outline=None)
        c.ellipse(104, 134, 12, 22, fill=WHITE, angle=25, opacity=0.8)
        return True

    return False


def _draw_material_or_gem(c: VectorCanvas, name: str, col: RGB) -> bool:
    """Draw ingots, nuggets, gems, crystals, dusts, dyes, books, discs, sherds, trims, eggs."""
    if name.endswith("_spawn_egg"):
        mob = name[: -len("_spawn_egg")]
        pri, sec = MOB_THEMES.get(mob, (col, CREAM))
        c.ellipse(128, 132, 62, 78, fill=pri, outline=OUTLINE, stroke=6)
        for sx, sy, sr in [(104, 102, 16), (154, 130, 18), (112, 164, 14), (144, 86, 11)]:
            c.circle(sx, sy, sr, fill=sec, outline=OUTLINE, stroke=3)
        c.ellipse(100, 96, 14, 24, fill=CREAM, angle=25, opacity=0.8)
        return True

    if name.endswith("_ingot") or name == "brick" or name == "nether_brick":
        fill = CRIMSON_BERRY if name == "brick" else (shade(CRIMSON_BERRY, 0.4) if "nether_brick" in name else col)
        c.poly([(46, 136), (116, 76), (208, 96), (138, 158)], fill=highlight(fill, 0.3), outline=OUTLINE, stroke=6, fillet=0.22)
        c.poly([(46, 136), (138, 158), (138, 186), (46, 164)], fill=fill, outline=OUTLINE, stroke=5, fillet=0.18)
        c.poly([(138, 158), (208, 96), (208, 124), (138, 186)], fill=shade(fill, 0.25), outline=OUTLINE, stroke=5, fillet=0.18)
        return True

    if name.endswith("_nugget") or name.startswith("raw_"):
        if name.endswith("_nugget"):
            c.poly([(86, 98), (144, 72), (186, 118), (156, 178), (94, 172), (72, 134)], fill=col, outline=OUTLINE, stroke=6, fillet=0.35)
            c.circle(114, 108, 12, fill=highlight(col, 0.5), opacity=0.85)
        else:
            for cx, cy, rx in [(96, 146, 42), (160, 146, 38), (128, 98, 44)]:
                c.circle(cx, cy, rx, fill=col, outline=OUTLINE, stroke=6)
            for sx, sy in [(112, 86), (86, 136), (148, 132)]:
                c.circle(sx, sy, 12, fill=highlight(col, 0.55), opacity=0.88)
        return True

    if name in ("diamond", "emerald", "amethyst_shard", "quartz", "lapis_lazuli", "prismarine_shard", "prismarine_crystals", "echo_shard", "ghast_tear", "nether_star", "heavy_core", "coal", "charcoal", "flint"):
        if name == "nether_star":
            c.star(128, 128, 86, 36, points=4, fill=CREAM, outline=OUTLINE, stroke=6, rot_deg=0)
            c.circle(128, 128, 22, fill=GOLD, outline=OUTLINE, stroke=4)
            return True
        gem = {
            "diamond": MATERIAL_COLORS["diamond"],
            "emerald": MATERIAL_COLORS["emerald"],
            "amethyst_shard": LAVENDER,
            "quartz": WHITE,
            "lapis_lazuli": MATERIAL_COLORS["lapis"],
            "prismarine_shard": MINT,
            "prismarine_crystals": SKY,
            "echo_shard": (92, 186, 204),
            "ghast_tear": SKY,
            "heavy_core": STONE_MID,
            "coal": (86, 82, 92),
            "charcoal": (104, 92, 86),
            "flint": (118, 114, 122),
        }[name]
        if "shard" in name or name == "flint":
            c.poly([(128, 44), (184, 114), (156, 204), (92, 196), (72, 122)], fill=gem, outline=OUTLINE, stroke=6, fillet=0.22)
        else:
            c.poly([(128, 46), (194, 98), (168, 194), (88, 194), (62, 98)], fill=gem, outline=OUTLINE, stroke=6, fillet=0.25)
            c.poly([(128, 66), (168, 106), (128, 170), (88, 106)], fill=highlight(gem, 0.45), outline=OUTLINE, stroke=4, fillet=0.2)
        c.sparkle(96, 86, 16, color=CREAM)
        return True

    if name.endswith("_dye") or name in ("redstone", "glowstone_dust", "gunpowder", "blaze_powder", "bone_meal"):
        fill = DYE_COLORS.get(extract_color_prefix(name) or "", CRIMSON_BERRY if name == "redstone" else (GOLD if "glow" in name or "blaze" in name else (CREAM if "bone" in name else STONE_MID)))
        c.spline([(46, 184), (72, 108), (128, 76), (184, 108), (210, 184)], closed=True, fill=fill, outline=OUTLINE, stroke=6)
        c.circle(110, 116, 10, fill=highlight(fill, 0.4))
        c.sparkle(162, 74, 16, color=CREAM if name != "gunpowder" else GOLD)
        return True

    if name.startswith("music_disc_") or name == "disc_fragment_5":
        c.circle(128, 128, 82, fill=(92, 86, 102), outline=OUTLINE, stroke=6)
        c.circle(128, 128, 60, fill=None, outline=(126, 120, 138), stroke=5)
        c.circle(128, 128, 28, fill=col, outline=OUTLINE, stroke=4)
        c.circle(128, 128, 8, fill=CREAM, outline=OUTLINE, stroke=3)
        return True

    if name.endswith("_pottery_sherd"):
        c.poly([(58, 66), (126, 48), (198, 72), (184, 196), (72, 196)], fill=(214, 132, 98), outline=OUTLINE, stroke=6, fillet=0.22)
        c.star(128, 128, 36, 18, points=4, fill=CREAM, outline=OUTLINE, stroke=4)
        return True

    if name.endswith("_smithing_template") or name.endswith("_banner_pattern"):
        fill = LAVENDER if "smithing" in name else CREAM
        c.rounded_rect(58, 46, 198, 210, 22, fill=fill, outline=OUTLINE, stroke=6)
        c.rounded_rect(78, 66, 178, 190, 14, fill=highlight(fill, 0.3), outline=OUTLINE, stroke=4)
        c.star(128, 128, 30, 14, points=5, fill=GOLD, outline=OUTLINE, stroke=4)
        return True

    if "book" in name or name in ("paper", "map", "filled_map"):
        if name in ("paper", "map", "filled_map"):
            c.rounded_rect(56, 52, 200, 204, 18, fill=CREAM, outline=OUTLINE, stroke=6)
            if "filled" in name:
                c.ellipse(128, 132, 46, 36, fill=MINT, outline=OUTLINE, stroke=4)
            else:
                for ly in (96, 128, 160):
                    c.polyline([(82, ly), (174, ly)], color=STONE_MID, stroke=7)
        else:
            cover = LAVENDER if "enchanted" in name else (GRASS_BRIGHT if "knowledge" in name else WOOD)
            c.rounded_rect(64, 52, 196, 204, 16, fill=cover, outline=OUTLINE, stroke=6)
            c.rounded_rect(64, 52, 94, 204, 12, fill=shade(cover, 0.25), outline=OUTLINE, stroke=5)
            c.rounded_rect(108, 86, 176, 118, 8, fill=CREAM, outline=OUTLINE, stroke=4)
            if "enchanted" in name:
                c.sparkle(182, 66, 20, color=GOLD)
        return True

    if any(k in name for k in ("_boat", "_raft", "minecart")):
        hull = WOOD if ("boat" in name or "raft" in name) else STONE_MID
        c.poly([(42, 122), (214, 122), (186, 188), (70, 188)], fill=hull, outline=OUTLINE, stroke=6, fillet=0.25)
        if "chest" in name:
            c.rounded_rect(94, 86, 162, 134, 12, fill=WOOD, outline=OUTLINE, stroke=5)
        elif "tnt" in name:
            c.rounded_rect(94, 86, 162, 134, 12, fill=CRIMSON_BERRY, outline=OUTLINE, stroke=5)
        elif "minecart" in name:
            c.circle(86, 194, 16, fill=OUTLINE)
            c.circle(170, 194, 16, fill=OUTLINE)
        return True

    if name in ("stick", "blaze_rod", "breeze_rod", "bone", "feather", "string", "cobweb", "leather", "rabbit_hide", "armadillo_scute", "turtle_scute", "phantom_membrane", "shulker_shell", "nautilus_shell", "rabbit_foot", "ink_sac", "glow_ink_sac", "firework_rocket", "firework_star", "trial_key", "ominous_trial_key", "bundle"):
        if name in ("stick", "blaze_rod", "breeze_rod"):
            rc = GOLD if "blaze" in name else (SKY if "breeze" in name else WOOD)
            c.capsule((52, 204), (204, 52), 14, fill=rc, outline=OUTLINE, stroke=6)
        elif name == "bone":
            c.capsule((68, 188), (188, 68), 14, fill=CREAM, outline=OUTLINE, stroke=6)
            for cx, cy in [(60, 176), (78, 198), (176, 58), (198, 78)]:
                c.circle(cx, cy, 16, fill=CREAM, outline=OUTLINE, stroke=5)
        elif name == "feather":
            c.ellipse(130, 126, 78, 32, fill=WHITE, outline=OUTLINE, stroke=6, angle=-45)
            c.polyline([(56, 200), (188, 68)], color=GOLD, stroke=7)
        elif "key" in name:
            kc = SKY if "ominous" in name else GOLD
            c.circle(92, 164, 34, fill=None, outline=kc, stroke=18)
            c.capsule((114, 142), (196, 60), 10, fill=kc, outline=OUTLINE, stroke=5)
        elif name == "bundle":
            c.circle(128, 146, 62, fill=WOOD, outline=OUTLINE, stroke=6)
            c.poly([(92, 62), (164, 62), (144, 102), (112, 102)], fill=PEACH, outline=OUTLINE, stroke=5, fillet=0.2)
            c.rounded_rect(96, 94, 160, 114, 8, fill=GOLD, outline=OUTLINE, stroke=4)
        elif name in ("leather", "rabbit_hide", "phantom_membrane"):
            pelt_c = CREAM if "membrane" in name else (PEACH if "rabbit" in name else col)
            c.poly([(64, 76), (104, 88), (152, 88), (192, 76), (182, 128), (198, 186), (152, 174), (104, 174), (58, 186), (74, 128)], fill=pelt_c, outline=OUTLINE, stroke=6, fillet=0.28)
            c.rounded_rect(94, 104, 162, 158, 14, fill=None, outline=highlight(pelt_c, 0.35), stroke=4)
        elif name in ("string", "cobweb"):
            c.circle(128, 128, 62, fill=WHITE, outline=OUTLINE, stroke=6)
            c.circle(128, 128, 38, fill=None, outline=STONE_MID, stroke=5)
            c.spline([(168, 168), (206, 198), (188, 212)], closed=False, outline=WHITE, stroke=10)
        elif "shell" in name or "scute" in name:
            sc = LAVENDER if "shulker" in name else (MINT if "turtle" in name else CREAM)
            c.circle(128, 134, 64, fill=sc, outline=OUTLINE, stroke=6)
            c.ellipse(116, 126, 36, 26, fill=PEACH if "nautilus" in name else highlight(sc, 0.3), outline=OUTLINE, stroke=5, angle=-20)
            c.circle(110, 124, 12, fill=OUTLINE)
        else:
            c.ellipse(128, 130, 62, 48, fill=col, outline=OUTLINE, stroke=6, angle=-20)
            c.ellipse(108, 112, 20, 12, fill=CREAM, angle=-20, opacity=0.75)
        return True

    return False


def _draw_2d_block_item(c: VectorCanvas, name: str, col: RGB) -> bool:
    """Draw cozy doors, signs, banners, saplings, flowers, candles, panes, rails, torches, lamps."""
    if name.endswith("_door"):
        wood = extract_wood_prefix(name)
        dc = WOOD_COLORS.get(wood or "oak", (col, col))[0]
        if "iron" in name:
            dc = STONE_LIGHT
        elif "copper" in name:
            dc = _mat_col(name, col)
        c.rounded_rect(64, 42, 192, 214, 24, fill=dc, outline=OUTLINE, stroke=6)
        c.rounded_rect(84, 60, 172, 120, 16, fill=SKY, outline=OUTLINE, stroke=5)
        c.rounded_rect(84, 134, 172, 196, 12, fill=shade(dc, 0.22), outline=OUTLINE, stroke=4)
        c.circle(170, 130, 10, fill=GOLD, outline=OUTLINE, stroke=3)
        return True

    if name.endswith("_sign") or name.endswith("_hanging_sign"):
        wc = WOOD_COLORS.get(extract_wood_prefix(name) or "oak", (WOOD, WOOD))[0]
        if "hanging" in name:
            c.polyline([(84, 48), (84, 92)], color=OUTLINE, stroke=8)
            c.polyline([(172, 48), (172, 92)], color=OUTLINE, stroke=8)
            c.rounded_rect(54, 88, 202, 196, 20, fill=wc, outline=OUTLINE, stroke=6)
        else:
            c.capsule((128, 130), (128, 212), 11, fill=shade(wc, 0.25), outline=OUTLINE, stroke=5)
            c.rounded_rect(50, 56, 206, 148, 18, fill=wc, outline=OUTLINE, stroke=6)
        return True

    if name.endswith("_banner"):
        bc = DYE_COLORS.get(extract_color_prefix(name) or "white", CREAM)
        c.capsule((80, 46), (80, 214), 8, fill=WOOD, outline=OUTLINE, stroke=5)
        c.poly([(86, 50), (186, 50), (186, 176), (136, 152), (86, 176)], fill=bc, outline=OUTLINE, stroke=6, fillet=0.15)
        return True

    if name.endswith("_candle"):
        cc = DYE_COLORS.get(extract_color_prefix(name) or "", CREAM)
        c.rounded_rect(98, 104, 158, 206, 16, fill=cc, outline=OUTLINE, stroke=6)
        c.spline([(128, 44), (150, 78), (128, 102), (106, 78)], closed=True, fill=GOLD, outline=OUTLINE, stroke=5)
        c.circle(128, 82, 8, fill=CREAM)
        return True

    if "glass_pane" in name or name == "iron_bars":
        gc = DYE_COLORS.get(extract_color_prefix(name) or "", SKY)
        if name == "iron_bars":
            for bx in (86, 128, 170):
                c.capsule((bx, 48), (bx, 208), 8, fill=STONE_MID, outline=OUTLINE, stroke=4)
            c.capsule((62, 128), (194, 128), 8, fill=STONE_MID, outline=OUTLINE, stroke=4)
        else:
            c.rounded_rect(58, 48, 198, 208, 24, fill=gc, outline=OUTLINE, stroke=6)
            c.polyline([(82, 124), (126, 80)], color=CREAM, stroke=10)
            c.polyline([(98, 164), (168, 94)], color=WHITE, stroke=7)
        return True

    if name.endswith("_sapling") or name == "mangrove_propagule":
        fol = PINK if "cherry" in name else (highlight(MINT, 0.1) if "birch" in name else GRASS_BRIGHT)
        c.capsule((128, 126), (128, 208), 10, fill=WOOD, outline=OUTLINE, stroke=5)
        c.circle(96, 106, 36, fill=fol, outline=OUTLINE, stroke=5)
        c.circle(160, 106, 36, fill=fol, outline=OUTLINE, stroke=5)
        c.circle(128, 78, 42, fill=highlight(fol, 0.25), outline=OUTLINE, stroke=5)
        return True

    if "torch" in name or "lantern" in name or "campfire" in name:
        fl_c = SKY if "soul" in name else (CRIMSON_BERRY if "redstone" in name else GOLD)
        if "lantern" in name:
            c.rounded_rect(80, 84, 176, 196, 24, fill=(88, 94, 106), outline=OUTLINE, stroke=6)
            c.rounded_rect(96, 104, 160, 178, 16, fill=fl_c, outline=OUTLINE, stroke=4)
            c.circle(128, 62, 18, fill=None, outline=OUTLINE, stroke=10)
        elif "campfire" in name:
            c.capsule((56, 182), (200, 152), 14, fill=WOOD, outline=OUTLINE, stroke=5)
            c.capsule((56, 152), (200, 182), 14, fill=WOOD, outline=OUTLINE, stroke=5)
            c.spline([(128, 52), (176, 118), (154, 162), (102, 162), (80, 118)], closed=True, fill=fl_c, outline=OUTLINE, stroke=6)
        else:
            c.capsule((86, 196), (154, 104), 14, fill=WOOD, outline=OUTLINE, stroke=6)
            c.spline([(168, 44), (192, 86), (156, 114), (134, 86)], closed=True, fill=fl_c, outline=OUTLINE, stroke=5)
            c.circle(162, 86, 12, fill=CREAM)
        return True

    if "rail" in name:
        rc = GOLD if "powered" in name else STONE_LIGHT
        for ry in (74, 128, 182):
            c.rounded_rect(64, ry - 10, 192, ry + 10, 8, fill=WOOD, outline=OUTLINE, stroke=5)
        c.capsule((84, 48), (84, 208), 10, fill=rc, outline=OUTLINE, stroke=5)
        c.capsule((172, 48), (172, 208), 10, fill=rc, outline=OUTLINE, stroke=5)
        return True

    if name in ("repeater", "comparator", "lever", "tripwire_hook", "bell", "cauldron", "hopper", "brewing_stand", "chain", "ladder", "scaffolding", "flower_pot", "end_crystal", "armor_stand"):
        if name == "bell":
            c.spline([(74, 170), (88, 76), (168, 76), (182, 170)], closed=True, fill=GOLD, outline=OUTLINE, stroke=6)
            c.circle(128, 182, 14, fill=WOOD, outline=OUTLINE, stroke=5)
        elif name in ("cauldron", "hopper", "flower_pot"):
            pot_c = WOOD if name == "flower_pot" else STONE_MID
            c.poly([(64, 86), (192, 86), (170, 194), (86, 194)], fill=pot_c, outline=OUTLINE, stroke=6, fillet=0.2)
            c.rounded_rect(56, 70, 200, 96, 10, fill=highlight(pot_c, 0.2), outline=OUTLINE, stroke=5)
        elif name == "ladder":
            for sx in (82, 174):
                c.capsule((sx, 48), (sx, 208), 10, fill=WOOD, outline=OUTLINE, stroke=5)
            for ry in (78, 128, 178):
                c.capsule((82, ry), (174, ry), 9, fill=WOOD, outline=OUTLINE, stroke=4)
        elif name == "end_crystal":
            c.poly([(128, 46), (196, 128), (128, 210), (60, 128)], fill=PINK, outline=OUTLINE, stroke=6, fillet=0.25)
            c.circle(128, 128, 26, fill=LAVENDER, outline=OUTLINE, stroke=4)
        else:
            c.rounded_rect(58, 92, 198, 186, 22, fill=STONE_LIGHT, outline=OUTLINE, stroke=6)
            c.circle(96, 136, 16, fill=CRIMSON_BERRY, outline=OUTLINE, stroke=4)
            c.circle(160, 136, 16, fill=CRIMSON_BERRY, outline=OUTLINE, stroke=4)
        return True

    if name in ("barrier", "light", "structure_void"):
        c.circle(128, 128, 76, fill=CRIMSON_BERRY if name == "barrier" else (GOLD if name == "light" else LAVENDER), outline=OUTLINE, stroke=6)
        if name == "barrier":
            c.polyline([(84, 84), (172, 172)], color=CREAM, stroke=18)
        else:
            c.sparkle(128, 128, 34, color=CREAM)
        return True

    # Botanical grasses, ferns, vines, coral, mushrooms, or flowers
    if any(k in name for k in ("grass", "fern", "kelp", "seagrass", "sprouts", "roots", "vine", "dripleaf", "sugar_cane", "bamboo")):
        gc = CRIMSON_BERRY if "crimson" in name else (WOOD_COLORS["warped"][0] if "warped" in name else (PEACH if "dead" in name else GRASS_BRIGHT))
        for dx, tip_x, h_top in [(-32, -48, 86), (0, 6, 56), (32, 48, 92)]:
            c.spline([(128 + dx, 204), (128 + dx * 0.7, 136), (128 + tip_x, h_top)], closed=False, outline=gc, stroke=18)
        return True

    c.spline([(128, 204), (120, 152), (132, 98)], closed=False, outline=GRASS_DEEP, stroke=12)
    c.ellipse(100, 166, 20, 10, fill=GRASS_BRIGHT, outline=OUTLINE, stroke=4, angle=-25)
    if "mushroom" in name or "fungus" in name:
        cap = CRIMSON_BERRY if ("red" in name or "crimson" in name) else (WOOD_COLORS["warped"][0] if "warped" in name else PEACH)
        c.spline([(64, 126), (86, 66), (170, 66), (192, 126)], closed=True, fill=cap, outline=OUTLINE, stroke=6)
        c.circle(106, 94, 9, fill=CREAM)
        c.circle(146, 86, 8, fill=CREAM)
    elif "amethyst" in name or "dripstone" in name:
        c.poly([(100, 192), (128, 52), (162, 192)], fill=LAVENDER if "amethyst" in name else PEACH, outline=OUTLINE, stroke=6, fillet=0.18)
        c.poly([(64, 192), (88, 96), (118, 192)], fill=highlight(LAVENDER if "amethyst" in name else PEACH, 0.3), outline=OUTLINE, stroke=5, fillet=0.18)
        c.poly([(142, 192), (172, 102), (196, 192)], fill=shade(LAVENDER if "amethyst" in name else PEACH, 0.2), outline=OUTLINE, stroke=5, fillet=0.18)
    else:
        pc = col if col != (200, 200, 200) else PINK
        if "dandelion" in name or "sunflower" in name:
            pc = GOLD
        elif "poppy" in name or "rose" in name or "red_tulip" in name:
            pc = CRIMSON_BERRY
        elif "orange_tulip" in name:
            pc = (248, 154, 86)
        elif "blue_orchid" in name or "cornflower" in name:
            pc = SKY
        elif "allium" in name or "lilac" in name or "peony" in name:
            pc = LAVENDER
        elif "pink" in name or "spore_blossom" in name:
            pc = PINK
        elif "white" in name or "daisy" in name or "lily_of_the_valley" in name or "azure" in name:
            pc = WHITE
        if "tulip" in name:
            c.poly([(86, 64), (108, 92), (128, 56), (148, 92), (170, 64), (164, 122), (128, 134), (92, 122)], fill=pc, outline=OUTLINE, stroke=6, fillet=0.22)
        else:
            for i in range(6):
                a = math.radians(i * 60)
                c.circle(128 + math.cos(a) * 32, 92 + math.sin(a) * 32, 22, fill=pc, outline=OUTLINE, stroke=5)
            c.circle(128, 92, 18, fill=GOLD, outline=OUTLINE, stroke=4)
    return True


def generate_2d_item_icon(name: str, icon_color: Tuple[int, int, int], target_size: int = 64) -> Image.Image:
    """Generate a smooth 64x64 Happy Adventure vector-cartoon icon for a 2D item."""
    c = VectorCanvas(256, 256)
    col = _mat_col(name, tuple(icon_color))  # type: ignore[arg-type]

    if not _draw_tool(c, name, col):
        if not _draw_armor_or_defense(c, name, col):
            if not _draw_potion_or_bucket(c, name, col):
                if not _draw_food(c, name, col):
                    if not _draw_material_or_gem(c, name, col):
                        if not _draw_2d_block_item(c, name, col):
                            # Generic fallback badge (should be unreachable; keep stylish charm token)
                            c.rounded_rect(64, 64, 192, 192, 40, fill=col, outline=OUTLINE, stroke=6)
                            c.sparkle(128, 128, 28, color=CREAM)

    return c.finish(target_size=target_size, outline_thickness=8)
