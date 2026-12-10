--!strict
-- Shared types and static definitions for Pause Menu: Marketplace, Achievements, Report, and Dressing Room.

export type MarketListing = {
	listingId: string,
	sellerUserId: number,
	sellerName: string,
	itemId: number,
	count: number,
	durability: number?,
	priceCoins: number,
	createdAt: number,
	expiresAt: number,
}

export type MailItem = {
	mailId: string,
	itemId: number,
	count: number,
	durability: number?,
	reason: string,
	title: string,
	returnedAt: number,
	expiresAt: number,
}

export type PvpWagerStatus = {
	active: boolean,
	opponentUserId: number?,
	opponentName: string?,
	incomingFromUserId: number?,
	incomingFromName: string?,
	incomingExpiresAt: number?,
}

export type AchievementDef = {
	id: string,
	title: string,
	description: string,
	goal: number,
	iconColor: Color3,
	glyph: string,
}

export type AchievementProgress = {
	count: number,
	unlockedAt: number?,
}

export type WorldRole = "visitor" | "member" | "operator"

export type BannedPlayerInfo = {
	userId: number,
	name: string,
}

export type WorldMemberInfo = {
	userId: number,
	name: string,
	displayName: string,
	isOwner: boolean,
	role: WorldRole,
}

export type WorldAccessInfo = {
	worldId: string,
	worldName: string,
	ownerUserId: number,
	ownerName: string,
	myRole: WorldRole,
	salePriceCoins: number?,
	maxPlayers: number,
	isOpen: boolean,
	visitorDefaultRole: WorldRole,
	currentPlayers: number,
	subServerMode: string?,
	subServerId: string?,
	bannedUsers: { BannedPlayerInfo }?,
}

export type ClusterPlayerInfo = {
	userId: number,
	name: string,
	displayName: string,
	worldId: string?,
	worldName: string?,
	serverId: string?,
}

export type WorldSaleOffer = {
	worldId: string,
	worldName: string,
	sellerUserId: number,
	sellerName: string,
	priceCoins: number,
	expiresAt: number,
}

export type SkinPreset = {
	id: string,
	name: string,
	headColor: Color3,
	torsoColor: Color3,
	armColor: Color3,
	legColor: Color3,
}

local PauseSystemTypes = {}

PauseSystemTypes.MAX_LISTING_PRICE = 1000000
PauseSystemTypes.MAX_LISTINGS_PER_PLAYER = 12
PauseSystemTypes.MAX_REPORT_LEN = 300
PauseSystemTypes.DEFAULT_KEEP_INVENTORY = true
PauseSystemTypes.MARKET_EXPIRE_SEC = 3 * 24 * 60 * 60 -- 259200s (3 days)
PauseSystemTypes.MAIL_EXPIRE_SEC = 3 * 24 * 60 * 60 -- 259200s (3 days)
PauseSystemTypes.PVP_CHALLENGE_TIMEOUT_SEC = 45
PauseSystemTypes.WORLD_SALE_OFFER_TIMEOUT_SEC = 60
PauseSystemTypes.MAX_WORLD_SALE_PRICE = 10000000
PauseSystemTypes.MAX_MAIL_ITEMS = 64

PauseSystemTypes.REPORT_CATEGORIES = {
	"Griefing / Stealing",
	"Inappropriate Chat/Name",
	"Exploit / Cheating",
	"Bug / Glitch",
	"Other",
}

PauseSystemTypes.ACHIEVEMENTS = {
	{ id = "first_world", title = "Taking Root", description = "Enter your first Skyblock world", goal = 1, iconColor = Color3.fromRGB(93, 152, 66), glyph = "W" },
	{ id = "break_10", title = "Stonecutter", description = "Break 10 blocks in Survival", goal = 10, iconColor = Color3.fromRGB(145, 145, 145), glyph = "B" },
	{ id = "break_100", title = "Master Miner", description = "Break 100 blocks in Survival", goal = 100, iconColor = Color3.fromRGB(74, 207, 212), glyph = "M" },
	{ id = "place_25", title = "Sky Architect", description = "Place 25 blocks on your island", goal = 25, iconColor = Color3.fromRGB(162, 130, 78), glyph = "P" },
	{ id = "craft_table", title = "Benchmarking", description = "Craft a Crafting Table", goal = 1, iconColor = Color3.fromRGB(176, 126, 76), glyph = "#" },
	{ id = "craft_pick", title = "Time to Mine!", description = "Craft any Pickaxe", goal = 1, iconColor = Color3.fromRGB(190, 150, 95), glyph = "T" },
	{ id = "smelt_item", title = "Hot Topic", description = "Collect a smelted item from Furnace", goal = 1, iconColor = Color3.fromRGB(232, 128, 44), glyph = "F" },
	{ id = "slay_mob", title = "Monster Hunter", description = "Defeat a mob in combat", goal = 1, iconColor = Color3.fromRGB(205, 65, 65), glyph = "/" },
	{ id = "market_seller", title = "Entrepreneur", description = "List an item on the Marketplace", goal = 1, iconColor = Color3.fromRGB(252, 209, 22), glyph = "$" },
	{ id = "rich_coins", title = "Minecoins Tycoon", description = "Hold 100+ Coins or trade Coins", goal = 1, iconColor = Color3.fromRGB(255, 224, 66), glyph = "C" },
	{ id = "beacon_active", title = "Bring Home the Beacon", description = "Construct and power a Beacon", goal = 1, iconColor = Color3.fromRGB(117, 220, 215), glyph = "B" },
	{ id = "beacon_full", title = "Beaconator", description = "Power a Beacon to full Pyramid Tier 4", goal = 1, iconColor = Color3.fromRGB(80, 250, 230), glyph = "B" },
	{ id = "nether_portal", title = "We Need to Go Deeper", description = "Travel through a Nether Portal", goal = 1, iconColor = Color3.fromRGB(145, 58, 212), glyph = "N" },
	{ id = "end_portal", title = "The End?", description = "Enter an End Portal", goal = 1, iconColor = Color3.fromRGB(45, 165, 148), glyph = "E" },
	{ id = "free_the_end", title = "Free the End", description = "Defeat the Ender Dragon", goal = 1, iconColor = Color3.fromRGB(195, 72, 230), glyph = "D" },
	{ id = "enchanter", title = "Enchanter", description = "Enchant an item at an Enchanting Table", goal = 1, iconColor = Color3.fromRGB(152, 92, 245), glyph = "*" },
	{ id = "local_brewery", title = "Local Brewery", description = "Brew a potion in a Brewing Stand", goal = 1, iconColor = Color3.fromRGB(235, 118, 56), glyph = "!" },
	{ id = "smithing_netherite", title = "Cover Me in Debris", description = "Upgrade diamond gear at a Smithing Table", goal = 1, iconColor = Color3.fromRGB(76, 68, 72), glyph = "S" },
	{ id = "trial_vault", title = "Under Lock and Key", description = "Unlock a Trial Vault with a Trial Key", goal = 1, iconColor = Color3.fromRGB(224, 152, 52), glyph = "V" },
	{ id = "elytra_flight", title = "Sky's the Limit", description = "Glide in the air with an Elytra", goal = 1, iconColor = Color3.fromRGB(150, 156, 174), glyph = "^" },
} :: { AchievementDef }

PauseSystemTypes.SKIN_PRESETS = {
	{ id = "default", name = "Default Avatar", headColor = Color3.fromRGB(220, 175, 138), torsoColor = Color3.fromRGB(72, 152, 172), armColor = Color3.fromRGB(220, 175, 138), legColor = Color3.fromRGB(58, 68, 148) },
	{ id = "steve", name = "Classic Steve", headColor = Color3.fromRGB(206, 154, 118), torsoColor = Color3.fromRGB(18, 144, 156), armColor = Color3.fromRGB(206, 154, 118), legColor = Color3.fromRGB(56, 52, 146) },
	{ id = "alex", name = "Classic Alex", headColor = Color3.fromRGB(235, 188, 156), torsoColor = Color3.fromRGB(102, 148, 62), armColor = Color3.fromRGB(235, 188, 156), legColor = Color3.fromRGB(82, 62, 46) },
	{ id = "miner", name = "Cave Miner", headColor = Color3.fromRGB(210, 165, 130), torsoColor = Color3.fromRGB(78, 86, 98), armColor = Color3.fromRGB(98, 106, 118), legColor = Color3.fromRGB(52, 56, 66) },
	{ id = "knight", name = "Iron Knight", headColor = Color3.fromRGB(190, 195, 202), torsoColor = Color3.fromRGB(165, 172, 182), armColor = Color3.fromRGB(145, 152, 162), legColor = Color3.fromRGB(108, 114, 124) },
	{ id = "crimson", name = "Nether Explorer", headColor = Color3.fromRGB(218, 172, 142), torsoColor = Color3.fromRGB(148, 38, 44), armColor = Color3.fromRGB(122, 30, 36), legColor = Color3.fromRGB(48, 34, 42) },
	{ id = "emerald", name = "Sky Warden", headColor = Color3.fromRGB(214, 168, 134), torsoColor = Color3.fromRGB(42, 138, 68), armColor = Color3.fromRGB(52, 162, 82), legColor = Color3.fromRGB(46, 58, 72) },
} :: { SkinPreset }

function PauseSystemTypes.findAchievement(id: string): AchievementDef?
	for _, a in PauseSystemTypes.ACHIEVEMENTS do
		if a.id == id then
			return a
		end
	end
	return nil
end

function PauseSystemTypes.findSkinPreset(id: string): SkinPreset?
	for _, s in PauseSystemTypes.SKIN_PRESETS do
		if s.id == id then
			return s
		end
	end
	return nil
end

return table.freeze(PauseSystemTypes)
