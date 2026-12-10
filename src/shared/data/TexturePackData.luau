--!strict
-- Unified shared facade over generated Minecraft 1.21.1 block, item, shape, and extra texture metadata catalogs.

local TexPackBlocks = require(script.Parent.generated.TexPackBlocks)
local TexPackBlockShapes = require(script.Parent.generated.TexPackBlockShapes)
local TexPackItems = require(script.Parent.generated.TexPackItems)
local TexPackExtraMeta = require(script.Parent.generated.TexPackExtraMeta)

export type ShapeTemplate = TexPackBlockShapes.ShapeTemplate
export type BlockShapeDef = TexPackBlockShapes.BlockShapeDef
export type AtlasEntry = TexPackExtraMeta.AtlasEntry
export type AtlasRect = TexPackExtraMeta.AtlasRect
export type AnimatedTextureMeta = TexPackExtraMeta.AnimatedTextureMeta
export type PaintingVariantDef = TexPackExtraMeta.PaintingVariantDef
export type TrimPaletteDef = TexPackExtraMeta.TrimPaletteDef
export type ParticleDef = TexPackExtraMeta.ParticleDef
export type EntityVariantTexDef = TexPackExtraMeta.EntityVariantTexDef

local TexturePackData = {}

TexturePackData.Blocks = TexPackBlocks
TexturePackData.BlockShapes = TexPackBlockShapes
TexturePackData.Items = TexPackItems
TexturePackData.ExtraMeta = TexPackExtraMeta

TexturePackData.BLOCK_TEX_COUNT = TexPackBlocks.TEX_COUNT
TexturePackData.CRACK_INDICES = TexPackBlocks.CRACK_INDICES
TexturePackData.BLOCK_FACES = TexPackBlocks.FACES
TexturePackData.ITEM_ATLASES = TexPackItems.ATLASES
TexturePackData.ITEM_RECTS = TexPackItems.RECTS
TexturePackData.CONNECTABLE_GROUPS = TexPackBlockShapes.CONNECTABLE_GROUPS
TexturePackData.MULTIPART_STATES = TexPackBlockShapes.MULTIPART_STATES

TexturePackData.MCMETA_COUNTS = TexPackExtraMeta.MCMETA_COUNTS
TexturePackData.EXTRA_ATLASES = TexPackExtraMeta.ATLASES
TexturePackData.ANIMATED_TEXTURES = TexPackExtraMeta.ANIMATED_TEXTURES
TexturePackData.MOB_EFFECT_ICONS = TexPackExtraMeta.MOB_EFFECT_ICONS
TexturePackData.PAINTING_TEXTURES = TexPackExtraMeta.PAINTING_TEXTURES
TexturePackData.PAINTING_VARIANTS = TexPackExtraMeta.PAINTING_VARIANTS
TexturePackData.ARMOR_TRIM_PALETTES = TexPackExtraMeta.ARMOR_TRIM_PALETTES
TexturePackData.TRIM_TEXTURES = TexPackExtraMeta.TRIM_TEXTURES
TexturePackData.PARTICLE_DEFS = TexPackExtraMeta.PARTICLE_DEFS
TexturePackData.MAP_DECORATION_ICONS = TexPackExtraMeta.MAP_DECORATION_ICONS
TexturePackData.ARMOR_LAYER_TEXTURES = TexPackExtraMeta.ARMOR_LAYER_TEXTURES
TexturePackData.ENTITY_VARIANT_TEXTURES = TexPackExtraMeta.ENTITY_VARIANT_TEXTURES

local entityVariantsByGroup: { [string]: { EntityVariantTexDef } } = {}
for _, def in TexPackExtraMeta.ENTITY_VARIANT_TEXTURES do
	local list = entityVariantsByGroup[def.group]
	if not list then
		local newList: { EntityVariantTexDef } = {}
		entityVariantsByGroup[def.group] = newList
		list = newList
	end
	if list then
		table.insert(list, def)
	end
end
for _, list in entityVariantsByGroup do
	table.sort(list :: { EntityVariantTexDef }, function(a: EntityVariantTexDef, b: EntityVariantTexDef): boolean
		return a.key < b.key
	end)
end

local function normalizeKey(key: string): string
	local k = key
	if string.sub(k, 1, 10) == "minecraft:" then
		k = string.sub(k, 11)
	end
	if string.sub(k, 1, 9) == "textures/" then
		k = string.sub(k, 10)
	end
	if string.sub(k, -7) == ".mcmeta" then
		k = string.sub(k, 1, #k - 7)
	end
	if string.sub(k, -4) == ".png" then
		k = string.sub(k, 1, #k - 4)
	end
	return k
end

--- Looks up a precomputed block face record `{ top, bottom, front, back, left, right, mode, r, g, b }`.
function TexturePackData.getBlockFaces(blockId: number): { number }?
	return TexPackBlocks.FACES[blockId]
end

--- Looks up the canonical non-cube voxel shape definition for `blockId`.
function TexturePackData.getBlockShape(blockId: number): BlockShapeDef?
	return TexPackBlockShapes.SHAPES[blockId]
end

--- Looks up a reusable voxel geometry template by `templateIdx`.
function TexturePackData.getShapeTemplate(templateIdx: number): ShapeTemplate?
	return TexPackBlockShapes.TEMPLATES[templateIdx]
end

--- Looks up the 2D or 3D sprite atlas rect `{ atlasIdx, x, y, w, h }` for `itemId`.
function TexturePackData.getItemRect(itemId: number): { number }?
	return TexPackItems.RECTS[itemId]
end

--- Looks up `.png.mcmeta` flipbook/villager animation metadata by normalized key (e.g. `"block/lava_still"` or `"lava_still"`).
function TexturePackData.getAnimatedTextureMeta(key: string): AnimatedTextureMeta?
	local direct = TexPackExtraMeta.ANIMATED_TEXTURES[key]
	if direct then
		return direct
	end
	local norm = normalizeKey(key)
	return TexPackExtraMeta.ANIMATED_TEXTURES[norm]
		or TexPackExtraMeta.ANIMATED_TEXTURES["block/" .. norm]
		or TexPackExtraMeta.ANIMATED_TEXTURES["entity/" .. norm]
		or TexPackExtraMeta.ANIMATED_TEXTURES["particle/" .. norm]
end

--- Looks up a mob effect HUD icon rect (`mob_effect/`).
function TexturePackData.getMobEffectIcon(effectId: string): AtlasRect?
	return TexPackExtraMeta.MOB_EFFECT_ICONS[effectId]
		or TexPackExtraMeta.MOB_EFFECT_ICONS[normalizeKey(effectId)]
end

--- Looks up a painting canvas texture rect (`painting/`).
function TexturePackData.getPaintingTexture(paintingId: string): AtlasRect?
	return TexPackExtraMeta.PAINTING_TEXTURES[paintingId]
		or TexPackExtraMeta.PAINTING_TEXTURES[normalizeKey(paintingId)]
end

--- Looks up a registered 1.21.1 painting variant definition including world block dimensions.
function TexturePackData.getPaintingVariant(variantId: string): PaintingVariantDef?
	return TexPackExtraMeta.PAINTING_VARIANTS[variantId]
		or TexPackExtraMeta.PAINTING_VARIANTS[normalizeKey(variantId)]
end

--- Looks up an armor trim material color palette (`trims/color_palettes/`).
function TexturePackData.getTrimPalette(materialId: string): TrimPaletteDef?
	return TexPackExtraMeta.ARMOR_TRIM_PALETTES[materialId]
		or TexPackExtraMeta.ARMOR_TRIM_PALETTES[normalizeKey(materialId)]
end

--- Looks up an armor trim overlay texture rect (`trims/` excluding color palettes).
function TexturePackData.getTrimOverlay(key: string): AtlasRect?
	local norm = normalizeKey(key)
	if string.sub(norm, 1, 6) == "trims/" then
		norm = string.sub(norm, 7)
	end
	return TexPackExtraMeta.TRIM_TEXTURES[key] or TexPackExtraMeta.TRIM_TEXTURES[norm]
end

--- Looks up a particle texture rect and flipbook metadata (`particle/`).
function TexturePackData.getParticleDef(particleId: string): ParticleDef?
	return TexPackExtraMeta.PARTICLE_DEFS[particleId]
		or TexPackExtraMeta.PARTICLE_DEFS[normalizeKey(particleId)]
end

--- Looks up a map item or cartography decoration icon rect (`map/`).
function TexturePackData.getMapDecorationIcon(iconId: string): AtlasRect?
	local norm = normalizeKey(iconId)
	if string.sub(norm, 1, 4) == "map/" then
		norm = string.sub(norm, 5)
	end
	return TexPackExtraMeta.MAP_DECORATION_ICONS[iconId]
		or TexPackExtraMeta.MAP_DECORATION_ICONS[norm]
		or TexPackExtraMeta.MAP_DECORATION_ICONS["decorations/" .. norm]
end

--- Looks up a humanoid/equippable armor layer texture rect (`models/armor/`).
function TexturePackData.getArmorLayerTexture(key: string): AtlasRect?
	return TexPackExtraMeta.ARMOR_LAYER_TEXTURES[key]
		or TexPackExtraMeta.ARMOR_LAYER_TEXTURES[normalizeKey(key)]
end

--- Looks up an entity variant texture record (`entity/`).
function TexturePackData.getEntityVariantTexture(key: string): EntityVariantTexDef?
	local norm = normalizeKey(key)
	if string.sub(norm, 1, 7) == "entity/" then
		norm = string.sub(norm, 8)
	end
	return TexPackExtraMeta.ENTITY_VARIANT_TEXTURES[key]
		or TexPackExtraMeta.ENTITY_VARIANT_TEXTURES[norm]
end

--- Returns all indexed entity texture variants belonging to `group` (e.g. `"cat"`, `"wolf"`, `"villager"`, `"frog"`).
function TexturePackData.getEntityVariantsByGroup(group: string): { EntityVariantTexDef }
	return entityVariantsByGroup[group] or {}
end

return TexturePackData
