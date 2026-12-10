"""Happy Adventure palette, color harmony helpers, and semantic material themes."""

from __future__ import annotations

import hashlib
from typing import Tuple

RGB = Tuple[int, int, int]
RGBA = Tuple[int, int, int, int]

# Official DESIGN.md Happy Adventure base palette
CREAM: RGB = (255, 241, 207)       # #FFF1CF Highlights / Canvas
MINT: RGB = (189, 232, 197)        # #BDE8C5 Foliage / Mint Accents
SKY: RGB = (169, 217, 255)         # #A9D9FF Water / Cool Sky Accents
PINK: RGB = (255, 197, 217)        # #FFC5D9 Playful Pink / Hearts
LAVENDER: RGB = (213, 197, 255)    # #D5C5FF Mystic / Magic / Amethyst
GOLD: RGB = (245, 198, 107)        # #F5C66B Gold / Torches / Coins / Warm Light
PEACH: RGB = (245, 199, 165)       # #F5C7A5 Warm Skin / Sand / Terracotta
WOOD: RGB = (185, 130, 85)         # #B98255 Cozy Warm Timber
OUTLINE: RGB = (81, 74, 71)        # #514A47 Uniform Cocoa Dark Outline
OUTLINE_RGBA: RGBA = (81, 74, 71, 255)
WHITE: RGB = (255, 252, 245)       # Warm Ivory White

# Expanded harmonious Happy Adventure tones derived from DESIGN.md palette
GRASS_BRIGHT: RGB = (146, 216, 132)
GRASS_DEEP: RGB = (98, 178, 102)
WATER_DEEP: RGB = (96, 174, 238)
WATER_FOAM: RGB = (240, 250, 255)
LAVA_BRIGHT: RGB = (255, 152, 86)
LAVA_CORE: RGB = (255, 224, 128)
LAVA_CRUST: RGB = (214, 96, 84)
STONE_LIGHT: RGB = (206, 198, 188)
STONE_MID: RGB = (168, 160, 154)
DEEPSLATE_MID: RGB = (118, 112, 124)
OBSIDIAN_MID: RGB = (88, 72, 118)
DIRT_WARM: RGB = (176, 128, 92)
SAND_WARM: RGB = (246, 226, 168)
RED_SAND_WARM: RGB = (232, 154, 108)
CRIMSON_BERRY: RGB = (234, 94, 112)
CORAL_WARM: RGB = (244, 128, 122)

# 16 Minecraft dye colors harmonized into bright cozy Happy Adventure hues
DYE_COLORS: dict[str, RGB] = {
    "white": (250, 246, 238),
    "orange": (248, 166, 98),
    "magenta": (236, 138, 206),
    "light_blue": (146, 212, 250),
    "yellow": (248, 214, 106),
    "lime": (166, 226, 118),
    "pink": (255, 182, 208),
    "gray": (132, 126, 128),
    "light_gray": (204, 198, 194),
    "cyan": (118, 210, 212),
    "purple": (182, 146, 238),
    "blue": (116, 164, 240),
    "brown": (168, 116, 78),
    "green": (118, 186, 122),
    "red": (236, 106, 116),
    "black": (88, 82, 92),
}

# Wood species palette
WOOD_COLORS: dict[str, Tuple[RGB, RGB]] = {
    "oak": ((198, 148, 96), (160, 112, 68)),
    "spruce": ((156, 112, 74), (118, 80, 52)),
    "birch": ((240, 224, 182), (210, 186, 140)),
    "jungle": ((208, 148, 112), (168, 112, 82)),
    "acacia": ((228, 136, 86), (176, 102, 72)),
    "dark_oak": ((124, 90, 68), (96, 68, 52)),
    "mangrove": ((188, 92, 90), (144, 72, 66)),
    "cherry": ((248, 198, 212), (178, 122, 136)),
    "bamboo": ((236, 212, 114), (178, 196, 92)),
    "crimson": ((184, 92, 126), (138, 66, 94)),
    "warped": ((96, 188, 182), (72, 142, 148)),
}

# Tool, armor, and mineral material colors
MATERIAL_COLORS: dict[str, RGB] = {
    "wooden": WOOD,
    "wood": WOOD,
    "stone": STONE_MID,
    "iron": (218, 222, 232),
    "golden": GOLD,
    "gold": GOLD,
    "diamond": (116, 228, 240),
    "netherite": (122, 112, 134),
    "leather": (196, 134, 88),
    "chainmail": (182, 190, 206),
    "copper": (232, 148, 104),
    "exposed_copper": (188, 152, 136),
    "weathered_copper": (132, 186, 162),
    "oxidized_copper": (116, 204, 178),
    "amethyst": (196, 158, 248),
    "emerald": (116, 224, 156),
    "redstone": (240, 102, 112),
    "lapis": (108, 156, 238),
    "quartz": (246, 238, 224),
    "coal": (96, 90, 96),
    "prismarine": (124, 212, 198),
    "scute": MINT,
    "turtle": MINT,
    "armadillo": PEACH,
}

# Primary + secondary colors for spawn eggs & mob skins
MOB_THEMES: dict[str, Tuple[RGB, RGB]] = {
    "allay": ((146, 220, 255), CREAM),
    "armadillo": ((214, 164, 142), PEACH),
    "axolotl": (PINK, (252, 136, 178)),
    "bat": ((118, 98, 108), (176, 142, 154)),
    "bee": (GOLD, OUTLINE),
    "blaze": (GOLD, LAVA_BRIGHT),
    "bogged": ((148, 176, 136), MINT),
    "breeze": (LAVENDER, SKY),
    "camel": (SAND_WARM, WOOD),
    "cat": (PEACH, CREAM),
    "cave_spider": ((94, 138, 148), CRIMSON_BERRY),
    "chicken": (WHITE, GOLD),
    "cod": ((212, 184, 144), PEACH),
    "cow": (WOOD, WHITE),
    "creeper": (GRASS_BRIGHT, GRASS_DEEP),
    "dolphin": (SKY, WHITE),
    "donkey": ((166, 152, 142), CREAM),
    "drowned": ((132, 204, 190), SKY),
    "elder_guardian": ((214, 206, 188), LAVENDER),
    "ender_dragon": ((94, 86, 108), (222, 144, 248)),
    "enderman": ((88, 80, 98), (218, 144, 246)),
    "endermite": ((124, 104, 148), (186, 146, 224)),
    "evoker": ((156, 158, 166), GOLD),
    "fox": ((242, 146, 86), WHITE),
    "frog": ((236, 162, 114), MINT),
    "ghast": (WHITE, (218, 214, 220)),
    "glow_squid": ((118, 228, 218), MINT),
    "goat": ((242, 232, 214), (174, 156, 138)),
    "guardian": ((132, 198, 188), PEACH),
    "hoglin": ((224, 146, 132), CREAM),
    "horse": (WOOD, CREAM),
    "husk": ((196, 180, 140), (144, 128, 98)),
    "iron_golem": ((234, 226, 216), GRASS_BRIGHT),
    "llama": (PEACH, CREAM),
    "magma_cube": ((116, 78, 86), LAVA_BRIGHT),
    "mooshroom": (CRIMSON_BERRY, WHITE),
    "mule": ((168, 124, 94), CREAM),
    "ocelot": ((244, 206, 122), WOOD),
    "panda": (WHITE, OUTLINE),
    "parrot": (CRIMSON_BERRY, SKY),
    "phantom": ((122, 142, 206), MINT),
    "pig": (PINK, (242, 148, 178)),
    "piglin": ((234, 174, 148), GOLD),
    "piglin_brute": ((198, 132, 108), GOLD),
    "pillager": ((156, 152, 162), WOOD),
    "polar_bear": (WHITE, SKY),
    "pufferfish": (GOLD, WHITE),
    "rabbit": (PEACH, CREAM),
    "ravager": ((138, 134, 142), STONE_LIGHT),
    "salmon": ((236, 122, 116), MINT),
    "sheep": (WHITE, PEACH),
    "shulker": (LAVENDER, (186, 136, 228)),
    "silverfish": ((188, 192, 202), STONE_LIGHT),
    "skeleton": (CREAM, STONE_MID),
    "skeleton_horse": ((220, 222, 218), STONE_MID),
    "slime": (MINT, GRASS_BRIGHT),
    "sniffer": ((214, 106, 104), MINT),
    "snow_golem": (WHITE, GOLD),
    "spider": ((104, 94, 104), CRIMSON_BERRY),
    "squid": ((112, 144, 198), SKY),
    "stray": ((188, 210, 222), SKY),
    "strider": ((222, 116, 124), CREAM),
    "tadpole": ((156, 126, 98), PEACH),
    "trader_llama": ((240, 222, 192), SKY),
    "tropical_fish": ((248, 152, 92), WHITE),
    "turtle": (GRASS_BRIGHT, MINT),
    "vex": (SKY, LAVENDER),
    "villager": (PEACH, WOOD),
    "vindicator": ((156, 168, 178), (112, 178, 186)),
    "wandering_trader": ((118, 156, 226), GOLD),
    "warden": ((84, 122, 138), (126, 228, 226)),
    "witch": ((158, 122, 196), MINT),
    "wither": ((94, 88, 102), SKY),
    "wither_skeleton": ((98, 92, 100), STONE_MID),
    "wolf": ((222, 218, 214), (242, 122, 128)),
    "zoglin": ((216, 146, 148), GRASS_BRIGHT),
    "zombie": ((136, 202, 146), SKY),
    "zombie_horse": ((132, 192, 140), GRASS_DEEP),
    "zombie_villager": ((142, 198, 148), WOOD),
    "zombified_piglin": ((236, 162, 166), (138, 198, 142)),
}


def clamp_rgb(r: float, g: float, b: float) -> RGB:
    """Clamp RGB floats to 0..255 uint8 ints."""
    return (
        max(0, min(255, int(round(r)))),
        max(0, min(255, int(round(g)))),
        max(0, min(255, int(round(b)))),
    )


def mix(c1: RGB, c2: RGB, t: float) -> RGB:
    """Linearly interpolate between two RGB colors."""
    t = max(0.0, min(1.0, t))
    return clamp_rgb(
        c1[0] + (c2[0] - c1[0]) * t,
        c1[1] + (c2[1] - c1[1]) * t,
        c1[2] + (c2[2] - c1[2]) * t,
    )


def highlight(c: RGB, amount: float = 0.35) -> RGB:
    """Shift a color toward warm Happy Adventure cream highlight."""
    return mix(c, CREAM, amount)


def shade(c: RGB, amount: float = 0.30) -> RGB:
    """Shift a color gently toward warm cocoa outline for stylized shadows."""
    return mix(c, OUTLINE, amount)


def rgba(c: RGB, a: int = 255) -> RGBA:
    """Convert RGB tuple to RGBA tuple."""
    return (c[0], c[1], c[2], max(0, min(255, a)))


def harmonize_rgb(rgb: Tuple[int, int, int] | list[int]) -> RGB:
    """Lift dull or harsh catalog RGB colors into the cheerful Happy Adventure gamut."""
    r, g, b = int(rgb[0]), int(rgb[1]), int(rgb[2])
    lum = (r * 0.299 + g * 0.587 + b * 0.114) / 255.0
    # Lift very dark values off pure black so shapes keep readable interior shading
    if lum < 0.25:
        r, g, b = mix((r, g, b), (98, 92, 104), 0.45)
    # Warm very bright whites subtly toward cream canvas
    elif lum > 0.90:
        r, g, b = mix((r, g, b), CREAM, 0.22)
    else:
        # Soft pastel warmth blend toward cream + boost saturation gently
        mean = (r + g + b) / 3.0
        sat = 1.12
        r2 = mean + (r - mean) * sat
        g2 = mean + (g - mean) * sat
        b2 = mean + (b - mean) * sat
        r, g, b = mix(clamp_rgb(r2, g2, b2), CREAM, 0.10)
    return (r, g, b)


def stable_seed(key: str) -> int:
    """Return a deterministic integer seed for procedural details."""
    return int.from_bytes(hashlib.blake2b(key.encode("utf-8"), digest_size=4).digest(), "little")


def extract_color_prefix(name: str) -> str | None:
    """Return longest matching 16-dye color prefix from an identifier."""
    for dye in sorted(DYE_COLORS.keys(), key=len, reverse=True):
        if name == dye or name.startswith(dye + "_"):
            return dye
    return None


def extract_wood_prefix(name: str) -> str | None:
    """Return matching wood species name from an identifier."""
    for wood in sorted(WOOD_COLORS.keys(), key=len, reverse=True):
        if name == wood or name.startswith(wood + "_") or ("_" + wood + "_") in name:
            return wood
    return None


def extract_material(name: str) -> str | None:
    """Return matching material/tier token from an identifier."""
    for mat in sorted(MATERIAL_COLORS.keys(), key=len, reverse=True):
        if name.startswith(mat + "_") or ("_" + mat + "_") in name or name == mat:
            return mat
    return None
