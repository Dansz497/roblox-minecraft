"""Prepare user custom resource pack assets + extract missing vanilla 1.21.1 fallbacks from client.jar.

1. Materializes OptiFine CTM grayscale tiles + colormap/blocks hex tints into textures/block/<name>.png
   (plus matching _n.png / _s.png PBR maps) BEFORE vanilla extraction so 128x128 custom textures are never
   replaced by vanilla 16x16 PNGs.
2. Fixes misplaced/malformed models/block/redstone_wire.json -> blockstates/redstone_wire.json and
   aliases blockstates/grass.json + textures/block/grass.png -> short_grass equivalents if absent.
3. Extracts any remaining missing files from minecraft-src-1.21.1/client.jar into
   minecraft-src-1.21.1/src/assets/minecraft WITHOUT overwriting any existing file.
"""

from __future__ import annotations

import json
import os
import re
import shutil
import zipfile
from pathlib import Path
from typing import Dict, List, Optional, Tuple

from PIL import Image

REPO = Path(r"C:\Users\sixsy\roblox-minecraft")
ASSETS = REPO / "minecraft-src-1.21.1" / "src" / "assets" / "minecraft"
JAR_PATH = REPO / "minecraft-src-1.21.1" / "client.jar"
OPTIFINE = ASSETS / "optifine"
TEX_BLOCK = ASSETS / "textures" / "block"
MODELS_BLOCK = ASSETS / "models" / "block"
BLOCKSTATES = ASSETS / "blockstates"


def parse_properties(path: Path) -> Dict[str, str]:
    out: Dict[str, str] = {}
    for raw in path.read_text(encoding="utf-8", errors="replace").splitlines():
        line = raw.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        k, v = line.split("=", 1)
        out[k.strip()] = v.strip()
    return out


def parse_hex_rgb(hex_str: str) -> Tuple[int, int, int]:
    s = hex_str.strip().lstrip("#")
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16))


def multiply_tint_save(src_png: Path, rgb: Tuple[int, int, int], dst_png: Path, overwrite: bool = False) -> bool:
    if not src_png.exists():
        return False
    if dst_png.exists() and not overwrite:
        return False
    dst_png.parent.mkdir(parents=True, exist_ok=True)
    with Image.open(src_png) as raw_im:
        im = raw_im.convert("RGBA")
        tr, tg, tb = rgb
        px = im.load()
        for y in range(im.height):
            for x in range(im.width):
                r, g, b, a = px[x, y]
                if a == 0:
                    continue
                px[x, y] = (r * tr // 255, g * tg // 255, b * tb // 255, a)
        im.save(dst_png)
    return True


def copy_if_missing(src: Path, dst: Path) -> bool:
    if not src.exists() or dst.exists():
        return False
    dst.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(src, dst)
    return True


def copy_ctm_pbr(ctm_dir: Path, tile_stem: str, tex_name: str) -> None:
    for suffix in ("_n", "_s", "_e"):
        src_pbr = ctm_dir / f"{tile_stem}{suffix}.png"
        dst_pbr = TEX_BLOCK / f"{tex_name}{suffix}.png"
        copy_if_missing(src_pbr, dst_pbr)


def synthesize_ctm_colormap_textures() -> Dict[str, int]:
    """Synthesize tinted 128x128 block PNGs + PBR maps from OptiFine colormap + CTM folders."""
    stats = {"synthesized": 0, "pbr_copied": 0}
    cm_root = OPTIFINE / "colormap" / "blocks"
    ctm_root = OPTIFINE / "ctm"
    if not cm_root.exists() or not ctm_root.exists():
        return stats

    def emit_tex(ctm_folder: str, tile_stem: str, tex_name: str, rgb: Tuple[int, int, int]) -> None:
        cdir = ctm_root / ctm_folder
        src_png = cdir / f"{tile_stem}.png"
        dst_png = TEX_BLOCK / f"{tex_name}.png"
        if multiply_tint_save(src_png, rgb, dst_png):
            stats["synthesized"] += 1
        for suffix in ("_n", "_s", "_e"):
            if copy_if_missing(cdir / f"{tile_stem}{suffix}.png", TEX_BLOCK / f"{tex_name}{suffix}.png"):
                stats["pbr_copied"] += 1

    # 1) Direct simple groups where target texture stems match block tokens directly
    simple_groups = [
        ("all_wool", "all_wool", lambda b: b.endswith("_wool")),
        ("all_concrete", "all_concrete", lambda b: b.endswith("_concrete")),
        ("all_concrete_powder", "all_concrete_powder", lambda b: b.endswith("_concrete_powder")),
        ("all_terracotta", "all_terracotta", lambda b: b == "terracotta" or b.endswith("_terracotta")),
        ("all_coral", "all_coral", lambda b: b.endswith("_coral_block")),
    ]
    for cm_sub, ctm_folder, pred in simple_groups:
        gdir = cm_root / cm_sub
        if not gdir.exists():
            continue
        for pr in sorted(gdir.glob("*.properties")):
            props = parse_properties(pr)
            if "color" not in props or "blocks" not in props:
                continue
            rgb = parse_hex_rgb(props["color"])
            for raw_b in props["blocks"].split():
                b = raw_b.removeprefix("minecraft:").split(":", 1)[0]
                if pred(b):
                    emit_tex(ctm_folder, "1", b, rgb)

    # 2) Planks, stripped logs/stems/bamboo, and wood doors
    planks_dir = cm_root / "all_planks"
    if planks_dir.exists():
        for pr in sorted(planks_dir.glob("*.properties")):
            props = parse_properties(pr)
            if "color" not in props or "blocks" not in props:
                continue
            rgb = parse_hex_rgb(props["color"])
            for raw_b in props["blocks"].split():
                b = raw_b.removeprefix("minecraft:").split(":", 1)[0]
                if b.endswith("_planks"):
                    emit_tex("all_planks", "1", b, rgb)
                elif b.startswith("stripped_") and (b.endswith("_log") or b.endswith("_stem") or b == "stripped_bamboo_block"):
                    emit_tex("all_stripped_logs", "1", b, rgb)
                    emit_tex("all_stripped_logs", "2", f"{b}_top", rgb)
                elif b.endswith("_door"):
                    emit_tex("all_door_bottom", "1", f"{b}_bottom", rgb)
                    emit_tex("all_door_top", "1", f"{b}_top", rgb)

    # 3) Copper family (copper_block, cut, chiseled, grate, trapdoor, door bottom/top, 4 bulb states)
    copper_dir = cm_root / "all_copper"
    if copper_dir.exists():
        for pr in sorted(copper_dir.glob("*.properties")):
            props = parse_properties(pr)
            if "color" not in props or "blocks" not in props:
                continue
            rgb = parse_hex_rgb(props["color"])
            for raw_b in props["blocks"].split():
                b = raw_b.removeprefix("minecraft:").split(":", 1)[0]
                if b.startswith("waxed_"):
                    b = b[len("waxed_"):]
                if b in ("copper_block", "exposed_copper", "weathered_copper", "oxidized_copper"):
                    emit_tex("all_copper_block", "1", b, rgb)
                elif b.endswith("cut_copper"):
                    emit_tex("all_cut_copper", "1", b, rgb)
                elif b.endswith("chiseled_copper"):
                    emit_tex("all_chiseled_copper", "1", b, rgb)
                elif b.endswith("copper_grate"):
                    emit_tex("all_copper_grate", "1", b, rgb)
                elif b.endswith("copper_trapdoor"):
                    emit_tex("all_copper_trapdoor", "1", b, rgb)
                elif b.endswith("copper_door"):
                    emit_tex("all_copper_door_bottom", "1", f"{b}_bottom", rgb)
                    emit_tex("all_copper_door_top", "1", f"{b}_top", rgb)
                elif b.endswith("copper_bulb"):
                    emit_tex("all_copper_bulb", "1", b, rgb)
                    emit_tex("all_copper_bulb_lit", "1", f"{b}_lit", rgb)
                    emit_tex("all_copper_bulb_powered", "1", f"{b}_powered", rgb)
                    emit_tex("all_copper_bulb_lit_powered", "1", f"{b}_lit_powered", rgb)

    # 4) Clear glass fallback only if textures/block/glass.png does not exist
    glass_clear = ctm_root / "glass" / "clear" / "0.png"
    copy_if_missing(glass_clear, TEX_BLOCK / "glass.png")
    copy_if_missing(glass_clear, TEX_BLOCK / "glass_pane_top.png")

    return stats


def fix_custom_jsons_and_aliases() -> Dict[str, int]:
    """Fix misplaced/control-char models/block/redstone_wire.json and alias grass -> short_grass."""
    fixed = {"redstone_wire_fixed": 0, "short_grass_aliased": 0}

    rw_model = MODELS_BLOCK / "redstone_wire.json"
    rw_bs = BLOCKSTATES / "redstone_wire.json"
    if rw_model.exists():
        raw = rw_model.read_text(encoding="utf-8", errors="replace")
        # Clean accidental literal newline inside "LEGENDARY_RT_T_2\n"
        cleaned = re.sub(r'("\s*[^"\n]*?)\r?\n([^"\n]*?")', r'\1\2', raw)
        try:
            data = json.loads(cleaned, strict=False)
        except json.JSONDecodeError:
            data = json.loads(raw, strict=False)
        if "multipart" in data:
            if not rw_bs.exists():
                rw_bs.parent.mkdir(parents=True, exist_ok=True)
                rw_bs.write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")
            # Remove misplaced multipart file from models/block so vanilla models/block/redstone_wire*.json can extract
            rw_model.unlink()
            fixed["redstone_wire_fixed"] = 1

    # Alias 1.20 grass.json / grass.png -> 1.21.1 short_grass equivalents when absent
    if copy_if_missing(BLOCKSTATES / "grass.json", BLOCKSTATES / "short_grass.json"):
        fixed["short_grass_aliased"] += 1
    if copy_if_missing(TEX_BLOCK / "grass.png", TEX_BLOCK / "short_grass.png"):
        fixed["short_grass_aliased"] += 1
    copy_if_missing(TEX_BLOCK / "grass_n.png", TEX_BLOCK / "short_grass_n.png")
    copy_if_missing(TEX_BLOCK / "grass_s.png", TEX_BLOCK / "short_grass_s.png")

    return fixed


def extract_missing_vanilla_fallbacks() -> Dict[str, int]:
    """Extract missing assets/minecraft/** entries from client.jar without overwriting custom files."""
    counts = {"extracted": 0, "skipped_existing": 0}
    if not JAR_PATH.exists():
        raise FileNotFoundError(f"Vanilla client.jar not found at {JAR_PATH}")

    prefix = "assets/minecraft/"
    with zipfile.ZipFile(JAR_PATH, "r") as zf:
        for info in zf.infolist():
            if info.is_dir() or not info.filename.startswith(prefix):
                continue
            rel = info.filename[len(prefix):]
            if not rel:
                continue
            dst = ASSETS / rel
            if dst.exists():
                counts["skipped_existing"] += 1
                continue
            dst.parent.mkdir(parents=True, exist_ok=True)
            with zf.open(info, "r") as src_f, open(dst, "wb") as dst_f:
                shutil.copyfileobj(src_f, dst_f)
            counts["extracted"] += 1
    return counts


def main() -> None:
    ctm_stats = synthesize_ctm_colormap_textures()
    print("CTM/Colormap synthesis:", ctm_stats)
    fix_stats = fix_custom_jsons_and_aliases()
    print("Custom JSON/alias fixes:", fix_stats)
    jar_stats = extract_missing_vanilla_fallbacks()
    print("Vanilla fallback extraction:", jar_stats)


if __name__ == "__main__":
    main()
