"""Generate TexPackExtraMeta.luau for Minecraft 1.21.1 extra texture subfolders and .png.mcmeta metadata."""

import base64
import json
import os
from PIL import Image
import zstandard as zstd

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MC_SRC = os.path.join(ROOT, "minecraft-src-1.21.1", "src")
ASSETS_TEX = os.path.join(MC_SRC, "assets", "minecraft", "textures")
PAINTING_VARIANT_DIR = os.path.join(MC_SRC, "data", "minecraft", "painting_variant")
OUT_DIR = os.path.join(ROOT, "src", "shared", "data", "generated")

ZSTD_COMP = zstd.ZstdCompressor(level=12)


def chunk_b64_luau(data_bytes: bytes, chunk_size: int = 7500) -> str:
    b64 = base64.b64encode(ZSTD_COMP.compress(data_bytes)).decode("ascii")
    lines = [f'\t\t"{b64[i:i + chunk_size]}",' for i in range(0, len(b64), chunk_size)]
    return "{\n" + "\n".join(lines) + "\n\t}"


def pack_atlas(entries: list[tuple[str, Image.Image]], max_w: int = 512, pad: int = 1):
    """Shelf-pack RGBA images sorted by height descending. Returns (atlas_im, rects_by_key)."""
    items = sorted(entries, key=lambda e: (-e[1].height, -e[1].width, e[0]))
    if not items:
        return Image.new("RGBA", (4, 4), (0, 0, 0, 0)), {}
    x = pad
    y = pad
    row_h = 0
    used_w = pad * 2
    placed: list[tuple[str, Image.Image, int, int]] = []
    for key, im in items:
        w, h = im.size
        if x + w + pad > max_w and x > pad:
            x = pad
            y += row_h + pad
            row_h = 0
        placed.append((key, im, x, y))
        used_w = max(used_w, x + w + pad)
        x += w + pad
        row_h = max(row_h, h)
    total_h = y + row_h + pad
    atlas_w = min(1024, max(4, ((used_w + 3) // 4) * 4))
    atlas_h = max(4, ((total_h + 3) // 4) * 4)
    assert atlas_w <= 1024 and atlas_h <= 1024, f"Atlas too big: {atlas_w}x{atlas_h}"
    atlas = Image.new("RGBA", (atlas_w, atlas_h), (0, 0, 0, 0))
    rects: dict[str, tuple[int, int, int, int]] = {}
    for key, im, px, py in placed:
        rgba = im.convert("RGBA")
        atlas.paste(rgba, (px, py))
        rects[key] = (px, py, rgba.width, rgba.height)
    return atlas, rects


def collect_pngs(subdir: str, include_pbr: bool = False) -> list[tuple[str, str]]:
    root_dir = os.path.join(ASSETS_TEX, subdir)
    out: list[tuple[str, str]] = []
    if not os.path.isdir(root_dir):
        return out
    for r, _, fs in os.walk(root_dir):
        for fn in sorted(fs):
            if fn.endswith(".png"):
                stem = fn[:-4]
                if not include_pbr and stem.endswith(("_n", "_s", "_e")):
                    continue
                full = os.path.join(r, fn)
                rel = os.path.relpath(full, root_dir).replace("\\", "/")
                out.append((rel[:-4], full))
    out.sort(key=lambda e: e[0])
    return out


def downscale_max_dim(im: Image.Image, max_dim: int) -> Image.Image:
    rgba = im.convert("RGBA")
    if rgba.width <= max_dim and rgba.height <= max_dim:
        return rgba
    scale = min(max_dim / rgba.width, max_dim / rgba.height)
    nw = max(1, int(round(rgba.width * scale)))
    nh = max(1, int(round(rgba.height * scale)))
    return rgba.resize((nw, nh), Image.BOX)


def collect_pbr_maps() -> dict[str, dict[str, bool]]:
    pbr: dict[str, dict[str, bool]] = {}
    for cat in ("block", "item", "entity", "models/armor"):
        for k, _ in collect_pngs(cat, include_pbr=True):
            for suffix, field in (("_n", "n"), ("_s", "s"), ("_e", "e")):
                if k.endswith(suffix):
                    base_k = f"{cat}/{k[:-len(suffix)]}"
                    entry = pbr.setdefault(base_k, {"n": False, "s": False, "e": False})
                    entry[field] = True
                    break
    return pbr


def build_extra_meta(out_dir: str = OUT_DIR, dry_run: bool = False) -> dict[str, int]:
    """Build TexPackExtraMeta.luau covering particle/, trims/, painting/, mob_effect/, map/, models/armor/, entity/, and .png.mcmeta."""
    atlases_out: dict[str, tuple[int, int, str]] = {}

    animated_rows: list[dict] = []
    mcmeta_paths: set[str] = set()
    counts = {"block": 0, "entity": 0, "particle": 0}
    for cat in ("block", "entity", "particle"):
        cdir = os.path.join(ASSETS_TEX, cat)
        for r, _, fs in os.walk(cdir):
            for fn in sorted(fs):
                if not fn.endswith(".png.mcmeta"):
                    continue
                mpath = os.path.join(r, fn)
                ppath = mpath[:-7]
                rel_key = os.path.relpath(ppath, ASSETS_TEX).replace("\\", "/")[:-4]
                mcmeta_paths.add(rel_key)
                counts[cat] += 1
                with open(mpath, "r", encoding="utf-8") as f:
                    meta = json.loads(f.read(), strict=False)
                with Image.open(ppath) as im:
                    w, h = im.size
                anim = meta.get("animation")
                vil = meta.get("villager")
                if anim is not None:
                    fw = int(anim.get("width", w))
                    fh = int(anim.get("height", w))
                    frame_count = max(1, (h // fh) * (w // fw))
                    animated_rows.append({
                        "key": rel_key,
                        "category": cat,
                        "kind": "animation",
                        "frametime": int(anim.get("frametime", 1)),
                        "interpolate": bool(anim.get("interpolate", False)),
                        "frames": anim.get("frames"),
                        "frameWidth": fw,
                        "frameHeight": fh,
                        "frameCount": frame_count,
                        "width": w,
                        "height": h,
                        "villagerHat": None,
                    })
                elif vil is not None:
                    animated_rows.append({
                        "key": rel_key,
                        "category": cat,
                        "kind": "villager",
                        "frametime": 0,
                        "interpolate": False,
                        "frames": None,
                        "frameWidth": w,
                        "frameHeight": h,
                        "frameCount": 1,
                        "width": w,
                        "height": h,
                        "villagerHat": str(vil.get("hat", "none")),
                    })
                else:
                    animated_rows.append({
                        "key": rel_key,
                        "category": cat,
                        "kind": ",".join(sorted(meta.keys())),
                        "frametime": 0,
                        "interpolate": False,
                        "frames": None,
                        "frameWidth": w,
                        "frameHeight": h,
                        "frameCount": 1,
                        "width": w,
                        "height": h,
                        "villagerHat": None,
                    })
    animated_rows.sort(key=lambda d: d["key"])

    me_imgs = []
    for k, p in collect_pngs("mob_effect"):
        with Image.open(p) as im:
            me_imgs.append((k, im.convert("RGBA")))
    me_atlas, me_rects = pack_atlas(me_imgs, max_w=256, pad=1)
    atlases_out["mob_effect"] = (me_atlas.width, me_atlas.height, chunk_b64_luau(me_atlas.tobytes()))

    pt_imgs = []
    for k, p in collect_pngs("painting"):
        with Image.open(p) as im:
            pt_imgs.append((k, downscale_max_dim(im, 64)))
    pt_atlas, pt_rects = pack_atlas(pt_imgs, max_w=512, pad=1)
    atlases_out["painting"] = (pt_atlas.width, pt_atlas.height, chunk_b64_luau(pt_atlas.tobytes()))

    pv_meta: dict[str, tuple[int, int]] = {}
    for fn in sorted(os.listdir(PAINTING_VARIANT_DIR)):
        if not fn.endswith(".json"):
            continue
        with open(os.path.join(PAINTING_VARIANT_DIR, fn), "r", encoding="utf-8") as f:
            d = json.loads(f.read(), strict=False)
        aid = d["asset_id"].replace("minecraft:", "")
        pv_meta[aid] = (int(d["width"]), int(d["height"]))

    trim_palettes: dict[str, list[tuple[int, int, int, int]]] = {}
    trim_overlay_imgs = []
    for k, p in collect_pngs("trims"):
        if k.startswith("color_palettes/"):
            pal_name = k.split("/", 1)[1]
            with Image.open(p) as im:
                rgba = im.convert("RGBA")
                trim_palettes[pal_name] = [rgba.getpixel((xx, 0)) for xx in range(rgba.width)]
        else:
            with Image.open(p) as im:
                trim_overlay_imgs.append((k, im.convert("RGBA")))
    trim_atlas, trim_rects = pack_atlas(trim_overlay_imgs, max_w=544, pad=1)
    atlases_out["trims"] = (trim_atlas.width, trim_atlas.height, chunk_b64_luau(trim_atlas.tobytes()))

    part_imgs = []
    part_anim_map = {r["key"]: r for r in animated_rows if r["category"] == "particle"}
    for k, p in collect_pngs("particle"):
        with Image.open(p) as im:
            part_imgs.append((k, downscale_max_dim(im, 32)))
    part_atlas, part_rects = pack_atlas(part_imgs, max_w=512, pad=1)
    atlases_out["particle"] = (part_atlas.width, part_atlas.height, chunk_b64_luau(part_atlas.tobytes()))

    map_imgs = []
    for k, p in collect_pngs("map"):
        with Image.open(p) as im:
            map_imgs.append((k, im.convert("RGBA")))
    map_atlas, map_rects = pack_atlas(map_imgs, max_w=512, pad=1)
    atlases_out["map"] = (map_atlas.width, map_atlas.height, chunk_b64_luau(map_atlas.tobytes()))

    armor_imgs = []
    for k, p in collect_pngs("models/armor"):
        with Image.open(p) as im:
            rgba = im.convert("RGBA")
            if rgba.size != (64, 32):
                rgba = rgba.resize((64, 32), Image.BOX if (rgba.width > 64 or rgba.height > 32) else Image.NEAREST)
            armor_imgs.append((k, rgba))
    armor_atlas, armor_rects = pack_atlas(armor_imgs, max_w=512, pad=1)
    atlases_out["armor"] = (armor_atlas.width, armor_atlas.height, chunk_b64_luau(armor_atlas.tobytes()))

    pbr_maps = collect_pbr_maps()
    font_pages: list[tuple[str, int, int]] = []
    for k, p in collect_pngs("font"):
        with Image.open(p) as im:
            font_pages.append((k, im.width, im.height))

    entity_rows = []
    for k, p in collect_pngs("entity"):
        with Image.open(p) as im:
            w, h = im.size
        parts = k.split("/")
        group = parts[0] if len(parts) > 1 else "root"
        variant = parts[-1]
        entity_rows.append({
            "key": k,
            "path": f"textures/entity/{k}.png",
            "group": group,
            "variant": variant,
            "w": w,
            "h": h,
            "hasMcmeta": f"entity/{k}" in mcmeta_paths,
        })

    if not dry_run:
        lines: list[str] = [
            "--!strict",
            "-- Auto-generated from Minecraft 1.21.1 assets/minecraft/textures & data/minecraft/painting_variant.",
            "-- Covers particle/ (228), trims/ (55), painting/ (51), mob_effect/ (39), map/ (37), models/armor/ (15), entity/ (524), and 66 .png.mcmeta files (49 block + 16 entity + 1 particle).",
            "",
            "export type AtlasEntry = {",
            "\tw: number,",
            "\th: number,",
            "\tchunks: { string },",
            "}",
            "",
            "export type AtlasRect = {",
            "\tatlas: string,",
            "\tx: number,",
            "\ty: number,",
            "\tw: number,",
            "\th: number,",
            "}",
            "",
            "export type AnimatedTextureMeta = {",
            "\tkey: string,",
            "\tcategory: string,",
            "\tkind: string,",
            "\tframetime: number,",
            "\tinterpolate: boolean,",
            "\tframes: { number }?,",
            "\tframeWidth: number,",
            "\tframeHeight: number,",
            "\tframeCount: number,",
            "\twidth: number,",
            "\theight: number,",
            "\tvillagerHat: string?,",
            "}",
            "",
            "export type PaintingVariantDef = {",
            "\tassetId: string,",
            "\twidthBlocks: number,",
            "\theightBlocks: number,",
            "\tatlas: string,",
            "\tx: number,",
            "\ty: number,",
            "\tw: number,",
            "\th: number,",
            "}",
            "",
            "export type TrimPaletteDef = {",
            "\tcolors: { Color3 },",
            "\thexColors: { string },",
            "}",
            "",
            "export type ParticleDef = {",
            "\tatlas: string,",
            "\tx: number,",
            "\ty: number,",
            "\tw: number,",
            "\th: number,",
            "\tanimated: boolean,",
            "\tframetime: number?,",
            "\tframeCount: number?,",
            "}",
            "",
            "export type EntityVariantTexDef = {",
            "\tkey: string,",
            "\tpath: string,",
            "\tgroup: string,",
            "\tvariant: string,",
            "\tw: number,",
            "\th: number,",
            "\thasMcmeta: boolean,",
            "}",
            "",
            "local TexPackExtraMeta = {}",
            "",
            f"TexPackExtraMeta.MCMETA_COUNTS = {{ block = {counts['block']}, entity = {counts['entity']}, particle = {counts['particle']}, total = {len(animated_rows)} }}",
            "",
            "TexPackExtraMeta.ATLASES = {",
        ]
        for aname in sorted(atlases_out):
            aw, ah, ch = atlases_out[aname]
            lines.append(f'\t["{aname}"] = {{ w = {aw}, h = {ah}, chunks = {ch} }},')
        lines.extend(["} :: { [string]: AtlasEntry }", "", "TexPackExtraMeta.ANIMATED_TEXTURES = {"])
        for row in animated_rows:
            f_str = "{ " + ", ".join(str(x) for x in row["frames"]) + " }" if row["frames"] is not None else "nil"
            vh_str = f'"{row["villagerHat"]}"' if row["villagerHat"] is not None else "nil"
            interp = "true" if row["interpolate"] else "false"
            lines.append(
                f'\t["{row["key"]}"] = {{ key = "{row["key"]}", category = "{row["category"]}", kind = "{row["kind"]}", '
                f'frametime = {row["frametime"]}, interpolate = {interp}, frames = {f_str}, '
                f'frameWidth = {row["frameWidth"]}, frameHeight = {row["frameHeight"]}, frameCount = {row["frameCount"]}, '
                f'width = {row["width"]}, height = {row["height"]}, villagerHat = {vh_str} }},'
            )
        lines.extend(["} :: { [string]: AnimatedTextureMeta }", "", "TexPackExtraMeta.MOB_EFFECT_ICONS = {"])
        for k in sorted(me_rects):
            x, y, w, h = me_rects[k]
            lines.append(f'\t["{k}"] = {{ atlas = "mob_effect", x = {x}, y = {y}, w = {w}, h = {h} }},')
        lines.extend(["} :: { [string]: AtlasRect }", "", "TexPackExtraMeta.PAINTING_TEXTURES = {"])
        for k in sorted(pt_rects):
            x, y, w, h = pt_rects[k]
            lines.append(f'\t["{k}"] = {{ atlas = "painting", x = {x}, y = {y}, w = {w}, h = {h} }},')
        lines.extend(["} :: { [string]: AtlasRect }", "", "TexPackExtraMeta.PAINTING_VARIANTS = {"])
        for k in sorted(pv_meta):
            wb, hb = pv_meta[k]
            x, y, w, h = pt_rects[k]
            lines.append(
                f'\t["{k}"] = {{ assetId = "{k}", widthBlocks = {wb}, heightBlocks = {hb}, atlas = "painting", x = {x}, y = {y}, w = {w}, h = {h} }},'
            )
        lines.extend(["} :: { [string]: PaintingVariantDef }", "", "TexPackExtraMeta.ARMOR_TRIM_PALETTES = {"])
        for pal_name in sorted(trim_palettes):
            cols = trim_palettes[pal_name]
            c3_list = ", ".join(f"Color3.fromRGB({r}, {g}, {b})" for (r, g, b, _) in cols)
            hx_list = ", ".join(f'"#{r:02X}{g:02X}{b:02X}"' for (r, g, b, _) in cols)
            lines.append(f'\t["{pal_name}"] = {{ colors = {{ {c3_list} }}, hexColors = {{ {hx_list} }} }},')
        lines.extend(["} :: { [string]: TrimPaletteDef }", "", "TexPackExtraMeta.TRIM_TEXTURES = {"])
        for k in sorted(trim_rects):
            x, y, w, h = trim_rects[k]
            lines.append(f'\t["{k}"] = {{ atlas = "trims", x = {x}, y = {y}, w = {w}, h = {h} }},')
        lines.extend(["} :: { [string]: AtlasRect }", "", "TexPackExtraMeta.PARTICLE_DEFS = {"])
        for k in sorted(part_rects):
            x, y, w, h = part_rects[k]
            am = part_anim_map.get(f"particle/{k}")
            if am:
                lines.append(
                    f'\t["{k}"] = {{ atlas = "particle", x = {x}, y = {y}, w = {w}, h = {h}, animated = true, frametime = {am["frametime"]}, frameCount = {am["frameCount"]} }},'
                )
            else:
                lines.append(f'\t["{k}"] = {{ atlas = "particle", x = {x}, y = {y}, w = {w}, h = {h}, animated = false }},')
        lines.extend(["} :: { [string]: ParticleDef }", "", "TexPackExtraMeta.MAP_DECORATION_ICONS = {"])
        for k in sorted(map_rects):
            x, y, w, h = map_rects[k]
            lines.append(f'\t["{k}"] = {{ atlas = "map", x = {x}, y = {y}, w = {w}, h = {h} }},')
        lines.extend(["} :: { [string]: AtlasRect }", "", "TexPackExtraMeta.ARMOR_LAYER_TEXTURES = {"])
        for k in sorted(armor_rects):
            x, y, w, h = armor_rects[k]
            lines.append(f'\t["{k}"] = {{ atlas = "armor", x = {x}, y = {y}, w = {w}, h = {h} }},')
        lines.extend(["} :: { [string]: AtlasRect }", "", "local entityVariants: { [string]: EntityVariantTexDef } = {}"])
        for start in range(0, len(entity_rows), 150):
            lines.append("do")
            for row in entity_rows[start : start + 150]:
                hm = "true" if row["hasMcmeta"] else "false"
                lines.append(
                    f'\tentityVariants["{row["key"]}"] = {{ key = "{row["key"]}", path = "{row["path"]}", group = "{row["group"]}", '
                    f'variant = "{row["variant"]}", w = {row["w"]}, h = {row["h"]}, hasMcmeta = {hm} }}'
                )
            lines.append("end")
        lines.extend(["TexPackExtraMeta.ENTITY_VARIANT_TEXTURES = entityVariants", "", "local pbrMaps: { [string]: { n: boolean, s: boolean, e: boolean } } = {}"])
        pbr_items = sorted(pbr_maps.items())
        for start in range(0, len(pbr_items), 150):
            lines.append("do")
            for k, flags in pbr_items[start : start + 150]:
                lines.append(
                    f'\tpbrMaps["{k}"] = {{ n = {"true" if flags["n"] else "false"}, s = {"true" if flags["s"] else "false"}, e = {"true" if flags["e"] else "false"} }}'
                )
            lines.append("end")
        lines.extend(["TexPackExtraMeta.PBR_MAPS = pbrMaps", "", "local fontPages: { [string]: { w: number, h: number } } = {}"])
        for start in range(0, len(font_pages), 150):
            lines.append("do")
            for fk, fw, fh in font_pages[start : start + 150]:
                lines.append(f'\tfontPages["{fk}"] = {{ w = {fw}, h = {fh} }}')
            lines.append("end")
        lines.extend(["TexPackExtraMeta.FONT_PAGES = fontPages", "", "return TexPackExtraMeta"])

        os.makedirs(out_dir, exist_ok=True)
        out_path = os.path.join(out_dir, "TexPackExtraMeta.luau")
        with open(out_path, "w", encoding="utf-8") as f:
            f.write("\n".join(lines) + "\n")
        print(f"Wrote TexPackExtraMeta.luau: {os.path.getsize(out_path) / 1024:.1f} KB")

    return {
        "mcmeta": len(animated_rows),
        "mob_effect": len(me_rects),
        "painting_tex": len(pt_rects),
        "painting_variants": len(pv_meta),
        "trim_palettes": len(trim_palettes),
        "trim_overlays": len(trim_rects),
        "particles": len(part_rects),
        "map": len(map_rects),
        "armor": len(armor_rects),
        "entity_variants": len(entity_rows),
        "pbr_maps": len(pbr_maps),
        "font_pages": len(font_pages),
    }


if __name__ == "__main__":
    import argparse
    ap = argparse.ArgumentParser()
    ap.add_argument("--check", action="store_true")
    ap.add_argument("--out", default=OUT_DIR)
    args = ap.parse_args()
    summary = build_extra_meta(out_dir=args.out, dry_run=args.check)
    print("Extra texture meta summary:", summary)
