--!strict
-- Pixel-art HUD sprites and container slot views backed by Minecraft 1.21.1 textures.
local McTexturePack = require(script.Parent.Parent.textures.McTexturePack)

local HudSprites = {}

export type Palette = { [string]: Color3 }
export type Icon = { root: Frame, layers: { { clip: Frame, sprite: Frame } } }
export type SpriteFallback = {
	pattern: { string },
	bgPal: Palette,
	blinkPal: Palette?,
	fillPals: { Palette },
	fromRight: boolean?,
}
export type SpriteIcon = {
	root: Frame,
	bg: ImageLabel,
	bgKey: string,
	specs: { { full: string, half: string? } },
	layers: { ImageLabel },
	amounts: { number },
	fallback: Icon?,
	fallbackBgPal: Palette?,
	fallbackBlinkPal: Palette?,
	fromRight: boolean?,
}

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local BLACK = rgb(0, 0, 0)
local EMPTY = rgb(46, 46, 46)

HudSprites.HEART = {
	".kkk.kkk.",
	"kwwrkrrrk",
	"kwrrrrrrk",
	"krrrrrrdk",
	".krrrrdk.",
	"..krrdk..",
	"...kdk...",
	"....k....",
	".........",
}

HudSprites.FOOD = {
	"....kkkk.",
	"...kllmmk",
	"..klmmmmk",
	"..kmmmmmk",
	".kbkmmmk.",
	"kbbbkkk..",
	"kbbk.....",
	".kk......",
	".........",
}

HudSprites.ARMOR = {
	".kkk.kkk.",
	"kllakaaak",
	"klaaaaaak",
	"kkaaaaakk",
	".kaaaaak.",
	".kaaaaak.",
	".kaaaask.",
	".kkkkkkk.",
	".........",
}

HudSprites.AIR = {
	"..kkkkk..",
	".kbbbbbk.",
	"kbwwbbbbk",
	"kbwbbbbbk",
	"kbbbbbbbk",
	"kbbbbbbbk",
	"kbbbbbbbk",
	".kbbbbbk.",
	"..kkkkk..",
}

HudSprites.AIR_BURSTING = {
	".........",
	"..k...k..",
	".k.....k.",
	".........",
	"k...w...k",
	".........",
	".k.....k.",
	"..k...k..",
	".........",
}

-- Container / empty palettes keep outline; fill palettes skip outline (k).
HudSprites.Palettes = {
	heartContainer = { k = BLACK, w = EMPTY, r = EMPTY, d = EMPTY } :: Palette,
	heartContainerBlink = { k = rgb(255, 255, 255), w = EMPTY, r = EMPTY, d = EMPTY } :: Palette,
	heart = { w = rgb(255, 160, 160), r = rgb(255, 19, 19), d = rgb(184, 0, 0) } :: Palette,
	heartBlink = { w = rgb(255, 255, 255), r = rgb(255, 210, 210), d = rgb(230, 170, 170) } :: Palette,
	heartAbsorb = { w = rgb(255, 245, 160), r = rgb(230, 190, 40), d = rgb(180, 140, 0) } :: Palette,
	foodEmpty = { k = BLACK, l = EMPTY, m = EMPTY, b = EMPTY } :: Palette,
	food = { l = rgb(234, 160, 96), m = rgb(184, 104, 56), b = rgb(232, 228, 210) } :: Palette,
	armorEmpty = { k = BLACK, l = EMPTY, a = EMPTY, s = EMPTY } :: Palette,
	armor = { l = rgb(255, 255, 255), a = rgb(198, 198, 198), s = rgb(140, 140, 140) } :: Palette,
	air = { k = rgb(30, 70, 170), b = rgb(90, 160, 255), w = rgb(255, 255, 255) } :: Palette,
}

function HudSprites.box(parent: GuiObject, x: number, y: number, w: number, h: number, color: Color3): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundColor3 = color
	f.Position = UDim2.fromOffset(x, y)
	f.Size = UDim2.fromOffset(w, h)
	f.Parent = parent
	return f
end

local function holder(parent: GuiObject, x: number, y: number, w: number, h: number): Frame
	local f = HudSprites.box(parent, x, y, w, h, BLACK)
	f.BackgroundTransparency = 1
	return f
end

-- One Frame per horizontal run of equal chars. Frame.Name stores the char for recolor().
function HudSprites.draw(parent: GuiObject, pattern: { string }, palette: Palette, x: number, y: number): Frame
	local root = holder(parent, x, y, #pattern[1], #pattern)
	for row, line in pattern do
		local col = 1
		while col <= #line do
			local ch = string.sub(line, col, col)
			local stop = col
			while string.sub(line, stop + 1, stop + 1) == ch do
				stop += 1
			end
			if ch ~= "." then
				HudSprites.box(root, col - 1, row - 1, stop - col + 1, 1, BLACK).Name = ch
			end
			col = stop + 1
		end
	end
	HudSprites.recolor(root, palette)
	return root
end

function HudSprites.recolor(sprite: Frame, palette: Palette)
	for _, px in sprite:GetChildren() do
		if px:IsA("Frame") then
			local c = palette[px.Name]
			px.Visible = c ~= nil
			if c then
				px.BackgroundColor3 = c
			end
		end
	end
end

-- 9x9 icon: background sprite + N clipped fill layers (for half icons).
function HudSprites.icon(parent: GuiObject, pattern: { string }, bg: Palette, fills: { Palette }, x: number, y: number): Icon
	local root = holder(parent, x, y, 9, 9)
	HudSprites.draw(root, pattern, bg, 0, 0).Name = "Bg"
	local layers = {}
	for i, pal in fills do
		local clip = holder(root, 0, 0, 9, 9)
		clip.ClipsDescendants = true
		clip.ZIndex = i + 1
		local sprite = HudSprites.draw(clip, pattern, pal, 0, 0)
		table.insert(layers, { clip = clip, sprite = sprite })
	end
	return { root = root, layers = layers }
end

function HudSprites.drawSprite(parent: GuiObject, key: string, x: number, y: number, w: number?, h: number?): ImageLabel
	local rw, rh = McTexturePack.getGuiRectSize(key)
	local img = Instance.new("ImageLabel")
	img.BorderSizePixel = 0
	img.BackgroundTransparency = 1
	img.Position = UDim2.fromOffset(x, y)
	img.Size = UDim2.fromOffset(w or rw, h or rh)
	img.Parent = parent
	if not McTexturePack.applyGuiSprite(img, key) then
		img.Visible = false
	end
	return img
end

function HudSprites.spriteIcon(
	parent: GuiObject,
	bgKey: string,
	specs: { { full: string, half: string? } },
	x: number,
	y: number,
	fb: SpriteFallback?
): SpriteIcon
	local root = holder(parent, x, y, 9, 9)
	local bg = HudSprites.drawSprite(root, bgKey, 0, 0, 9, 9)
	bg.Name = "Bg"
	bg.ZIndex = 1
	local layers: { ImageLabel } = {}
	local amounts: { number } = {}
	for i in specs do
		local img = Instance.new("ImageLabel")
		img.BorderSizePixel = 0
		img.BackgroundTransparency = 1
		img.Position = UDim2.fromOffset(0, 0)
		img.Size = UDim2.fromOffset(9, 9)
		img.ZIndex = i + 1
		img.Visible = false
		img.Parent = root
		layers[i] = img
		amounts[i] = 0
	end
	local fallback: Icon? = nil
	if not bg.Visible and fb then
		fallback = HudSprites.icon(root, fb.pattern, fb.bgPal, fb.fillPals, 0, 0)
	end
	return {
		root = root,
		bg = bg,
		bgKey = bgKey,
		specs = specs,
		layers = layers,
		amounts = amounts,
		fallback = fallback,
		fallbackBgPal = fb and fb.bgPal or nil,
		fallbackBlinkPal = fb and fb.blinkPal or nil,
		fromRight = fb and fb.fromRight or false,
	}
end

function HudSprites.setSpriteBg(icon: SpriteIcon, key: string)
	if icon.bgKey ~= key then
		icon.bgKey = key
		if icon.fallback then
			local bgFrame = icon.fallback.root:FindFirstChild("Bg")
			if bgFrame and bgFrame:IsA("Frame") then
				local pal = if key == "heart_container_blink" and icon.fallbackBlinkPal
					then icon.fallbackBlinkPal
					else icon.fallbackBgPal
				if pal then
					HudSprites.recolor(bgFrame, pal)
				end
			end
		else
			McTexturePack.applyGuiSprite(icon.bg, key)
		end
	end
end

function HudSprites.setSpriteFill(icon: SpriteIcon, layer: number, amount: number)
	if icon.amounts[layer] == amount then
		return
	end
	icon.amounts[layer] = amount
	if icon.fallback then
		HudSprites.setFill(icon.fallback, layer, amount, icon.fromRight)
		return
	end
	local img = icon.layers[layer]
	if amount <= 0 then
		img.Visible = false
		return
	end
	local spec = icon.specs[layer]
	if amount >= 2 then
		img.Size = UDim2.fromOffset(9, 9)
		McTexturePack.applyGuiSprite(img, spec.full)
	elseif spec.half then
		img.Size = UDim2.fromOffset(9, 9)
		McTexturePack.applyGuiSprite(img, spec.half)
	else
		img.Size = UDim2.fromOffset(5, 9)
		McTexturePack.applyGuiSprite(img, spec.full, 5 / 9, 1)
	end
end

-- amount: 0 empty, 1 half, 2 full. fromRight clips the left side away (food bar).
function HudSprites.setFill(icon: Icon, layer: number, amount: number, fromRight: boolean?)
	local l = icon.layers[layer]
	l.clip.Visible = amount > 0
	local w = if amount >= 2 then 9 else 5
	l.clip.Size = UDim2.fromOffset(w, 9)
	local offset = if fromRight then 9 - w else 0
	l.clip.Position = UDim2.fromOffset(offset, 0)
	l.sprite.Position = UDim2.fromOffset(-offset, 0)
end

export type DigitPair = {
	sh: ImageLabel,
	fg: ImageLabel,
}

export type SlotDisplay = {
	icon: Frame,
	texImg: ImageLabel,
	glyph: TextLabel,
	count: TextLabel,
	countDigits: { DigitPair },
	durBg: Frame,
	durFill: Frame,
	lastItemId: number?,
	lastCount: number?,
}

local COUNT_SHADOW = rgb(63, 63, 63)

local function hideCountDigits(digits: { DigitPair })
	for _, d in digits do
		d.sh.Visible = false
		d.fg.Visible = false
	end
end

-- Creates shared 16x16 item visual + glyph + durability bar + stack count inside any slot container.
function HudSprites.createSlotContent(parent: GuiObject, zBase: number): SlotDisplay
	local texImg = Instance.new("ImageLabel")
	texImg.BorderSizePixel = 0
	texImg.BackgroundTransparency = 1
	texImg.Position = UDim2.fromOffset(0, 0)
	texImg.Size = UDim2.fromOffset(16, 16)
	texImg.ZIndex = zBase + 1
	texImg.Visible = false
	texImg.Parent = parent

	local icon = HudSprites.box(parent, 1, 1, 14, 14, BLACK)
	icon.ZIndex = zBase
	icon.Visible = false

	local rim = Instance.new("UIStroke")
	rim.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	rim.Color = BLACK
	rim.Thickness = 1
	rim.Transparency = 0.55
	rim.Parent = icon

	local topShine = HudSprites.box(icon, 0, 0, 14, 1, rgb(255, 255, 255))
	topShine.BackgroundTransparency = 0.78
	topShine.ZIndex = zBase + 1

	local shade = HudSprites.box(icon, 0, 10, 14, 4, BLACK)
	shade.BackgroundTransparency = 0.78
	shade.ZIndex = zBase + 1

	local glyph = Instance.new("TextLabel")
	glyph.BackgroundTransparency = 1
	glyph.Size = UDim2.fromOffset(14, 14)
	glyph.Font = Enum.Font.Arcade
	glyph.TextSize = 10
	glyph.TextColor3 = rgb(255, 255, 255)
	glyph.TextStrokeTransparency = 0.3
	glyph.ZIndex = zBase + 2
	glyph.Parent = icon

	local durBg = HudSprites.box(parent, 1, 13, 13, 2, BLACK)
	durBg.ZIndex = zBase + 3
	durBg.Visible = false
	local durFill = HudSprites.box(durBg, 0, 0, 13, 1, rgb(0, 255, 0))
	durFill.ZIndex = zBase + 4

	local count = Instance.new("TextLabel")
	count.BackgroundTransparency = 1
	count.Position = UDim2.fromOffset(0, 7)
	count.Size = UDim2.fromOffset(16, 9)
	count.Font = Enum.Font.Arcade
	count.TextSize = 8
	count.TextColor3 = rgb(255, 255, 255)
	count.TextStrokeTransparency = 0
	count.TextXAlignment = Enum.TextXAlignment.Right
	count.ZIndex = zBase + 5
	count.Visible = false
	count.Parent = parent

	-- Crisp 4x nearest bitmap digits backed by Minecraft ascii.png (5x7 glyphs, +1,+1 #3F3F3F shadow).
	local countDigits: { DigitPair } = {}
	for _ = 1, 4 do
		local sh = Instance.new("ImageLabel")
		sh.BorderSizePixel = 0
		sh.BackgroundTransparency = 1
		sh.Size = UDim2.fromOffset(5, 7)
		sh.ZIndex = zBase + 5
		sh.Visible = false
		sh.Parent = parent

		local fg = Instance.new("ImageLabel")
		fg.BorderSizePixel = 0
		fg.BackgroundTransparency = 1
		fg.Size = UDim2.fromOffset(5, 7)
		fg.ZIndex = zBase + 6
		fg.Visible = false
		fg.Parent = parent

		table.insert(countDigits, { sh = sh, fg = fg })
	end

	return {
		icon = icon,
		texImg = texImg,
		glyph = glyph,
		count = count,
		countDigits = countDigits,
		durBg = durBg,
		durFill = durFill,
		lastItemId = nil,
		lastCount = nil,
	}
end

function HudSprites.updateSlotContent(view: SlotDisplay, itemId: number?, countNum: number?, durability: number?, defs: { [number]: any })
	local def = if itemId then defs[itemId] else nil
	if not (def and countNum and countNum > 0) then
		view.texImg.Visible = false
		view.icon.Visible = false
		view.count.Visible = false
		hideCountDigits(view.countDigits)
		view.durBg.Visible = false
		view.lastItemId = nil
		view.lastCount = nil
		return
	end
	if view.lastItemId ~= itemId then
		view.lastItemId = itemId
		if McTexturePack.applyItemIcon(view.texImg, itemId) then
			view.icon.Visible = false
		else
			view.texImg.Visible = false
			view.icon.Visible = true
			view.icon.BackgroundColor3 = def.iconColor
			view.glyph.Text = def.glyph or ""
		end
	elseif view.texImg.Visible then
		view.icon.Visible = false
	else
		view.icon.Visible = true
	end

	if view.lastCount ~= countNum then
		view.lastCount = countNum
		if countNum > 1 then
			local str = tostring(countNum)
			local n = math.min(#str, #view.countDigits)
			local usedBitmap = false
			local startX = 17 - n * 6
			local y = 9
			for idx = 1, #view.countDigits do
				local pair = view.countDigits[idx]
				if idx <= n then
					local ch = string.sub(str, idx, idx)
					local spriteKey = "font_" .. ch
					if McTexturePack.applyGuiSprite(pair.sh, spriteKey) and McTexturePack.applyGuiSprite(pair.fg, spriteKey) then
						usedBitmap = true
						local gx = startX + (idx - 1) * 6
						pair.sh.Position = UDim2.fromOffset(gx + 1, y + 1)
						pair.sh.ImageColor3 = COUNT_SHADOW
						pair.fg.Position = UDim2.fromOffset(gx, y)
					else
						pair.sh.Visible = false
						pair.fg.Visible = false
					end
				else
					pair.sh.Visible = false
					pair.fg.Visible = false
				end
			end
			if usedBitmap then
				view.count.Visible = false
			else
				view.count.Visible = true
				view.count.Text = str
			end
		else
			view.count.Visible = false
			hideCountDigits(view.countDigits)
		end
	end

	if def.maxDurability and durability and durability < def.maxDurability then
		local ratio = math.clamp(durability / def.maxDurability, 0, 1)
		view.durBg.Visible = true
		view.durFill.Size = UDim2.fromOffset(math.max(1, math.round(13 * ratio)), 1)
		view.durFill.BackgroundColor3 = rgb(math.round((1 - ratio) * 255), math.round(ratio * 255), 0)
	else
		view.durBg.Visible = false
	end
end

return HudSprites
