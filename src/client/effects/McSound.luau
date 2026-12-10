--!strict
-- Minecraft Creator Store hurt/death audio, Roblox audio fallbacks, blocky particles, 3D burning fire & crimson hurt tint.
local ContentProvider = game:GetService("ContentProvider")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")

local McSound = {}

local hurtHighlights: { [Model]: Highlight } = {}
local lastHurtBurstAt: { [Model]: number } = {}
local lastDeathSeen: { [Model]: number } = {}
local deathPlayed: { [Model]: boolean } = {}
local hookedChars: { [Model]: boolean } = {}
local fireAttachments: { [Model]: { fire: Fire, light: PointLight, smoke: ParticleEmitter } } = {}

type MobSoundProfile = {
	hurt: { number }?,
	death: { number }?,
}

-- Verified public Creator Store Minecraft audio assets (preloaded via ContentProvider).
local GENERIC_HURT_IDS: { number } = { 3362337129, 139459336979009, 3362346832 } -- damage/hit1..3
local FIRE_HURT_IDS: { number } = { 130412184952886, 108044435962433 } -- damage/fire_hurt
local FALL_HURT_IDS: { number } = { 105553540279039 } -- damage/fallbig & fallsmall

local ZOMBIE_SFX: MobSoundProfile = { hurt = { 574998869, 574999020 }, death = { 6845870387, 574998190 } }
local SKELETON_SFX: MobSoundProfile = { hurt = { 8923870615 }, death = { 71817882165368 } }
local VILLAGER_SFX: MobSoundProfile = { hurt = { 98759973995209 }, death = { 3732358952 } }
local SLIME_SFX: MobSoundProfile = { hurt = { 86447624914124 }, death = { 86447624914124 } }

local MOB_SOUND_IDS: { [string]: MobSoundProfile } = {
	Zombie = ZOMBIE_SFX,
	Husk = ZOMBIE_SFX,
	Drowned = ZOMBIE_SFX,
	ZombieVillager = ZOMBIE_SFX,
	Skeleton = SKELETON_SFX,
	Stray = SKELETON_SFX,
	WitherSkeleton = SKELETON_SFX,
	Bogged = SKELETON_SFX,
	Villager = VILLAGER_SFX,
	WanderingTrader = VILLAGER_SFX,
	Chicken = { hurt = { 8632384586 } },
	Pig = { death = { 73060443384896 } },
	Sheep = { hurt = { 122682835761619, 122228257954872 } },
	Creeper = { death = { 134018843979340 } },
	Warden = { hurt = { 8908223763 }, death = { 8908217287 } },
	Rabbit = { death = { 94216324605014 } },
	Horse = { death = { 101782231020414 } },
	SkeletonHorse = { death = { 124030767909586 } },
	IronGolem = { hurt = { 84298110712380 } },
	Enderman = { hurt = { 131966206333763 } },
	Blaze = { hurt = { 3360000345 } },
	Ghast = { hurt = { 80336654983421 } },
	EnderDragon = { hurt = { 132387504883003, 78062219363152 } },
	Slime = SLIME_SFX,
	MagmaCube = SLIME_SFX,
}

-- LivingEntity#getVoicePitch: (random - random) * 0.2 + 1.0
local function voicePitch(): number
	return 1.0 + (math.random() - math.random()) * 0.2
end

local function pickId(ids: { number }): number
	return ids[math.random(1, #ids)]
end

local function playSoundId(soundId: string, volume: number, pitch: number, parent: Instance?, worldPos: Vector3?, maxLifetime: number?)
	local s = Instance.new("Sound")
	s.SoundId = soundId
	s.Volume = volume
	s.PlaybackSpeed = pitch
	local anchor: Part? = nil
	local life = maxLifetime or 4.5
	if worldPos then
		local p = Instance.new("Part")
		p.Name = "_McAudioAnchor"
		p.Size = Vector3.one * 0.2
		p.Transparency = 1
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Position = worldPos
		p.Parent = workspace
		anchor = p
		s.RollOffMaxDistance = 48
		s.RollOffMinDistance = 8
		s.Parent = p
		s:Play()
		Debris:AddItem(p, life)
	elseif parent and parent:IsA("BasePart") then
		s.RollOffMaxDistance = 48
		s.RollOffMinDistance = 8
		s.Parent = parent
		s:Play()
	else
		s.Parent = SoundService
		SoundService:PlayLocalSound(s)
	end
	s.Ended:Connect(function()
		s:Destroy()
		if anchor and anchor.Parent then
			anchor:Destroy()
		end
	end)
	Debris:AddItem(s, life)
end

local function play(assetName: string, volume: number, pitch: number, parent: Instance?)
	playSoundId("rbxasset://sounds/" .. assetName, volume, pitch, parent, nil, 3.0)
end

local function playMcId(assetId: number, volume: number, pitch: number, parent: Instance?, worldPos: Vector3?)
	playSoundId("rbxassetid://" .. tostring(assetId), volume, pitch, parent, worldPos, 5.5)
end

function McSound.playFireHurt(parent: Instance?, worldPos: Vector3?)
	playMcId(pickId(FIRE_HURT_IDS), 0.9, voicePitch(), parent, worldPos)
end

function McSound.playHurt(parent: Instance?, cause: string?, worldPos: Vector3?)
	if cause == "fire" then
		McSound.playFireHurt(parent, worldPos)
		return
	end
	if cause == "fall_big" or cause == "fall_small" then
		local pitch = if cause == "fall_big" then 0.9 + math.random() * 0.1 else 1.15 + math.random() * 0.1
		playMcId(pickId(FALL_HURT_IDS), 0.9, pitch, parent, worldPos)
		return
	end
	playMcId(pickId(GENERIC_HURT_IDS), 0.9, voicePitch(), parent, worldPos)
end

function McSound.playHit(parent: Instance?)
	playMcId(pickId(GENERIC_HURT_IDS), 0.9, voicePitch(), parent, nil)
end

function McSound.playDeath(parent: Instance?, worldPos: Vector3?)
	playMcId(pickId(GENERIC_HURT_IDS), 0.95, voicePitch(), parent, worldPos)
end

function McSound.playLocalDeath(char: Model?)
	if char then
		if deathPlayed[char] then
			return
		end
		deathPlayed[char] = true
	end
	McSound.playDeath(nil, nil)
end

function McSound.playEntityHurt(model: Model, parent: Instance?)
	local causeAttr = model:GetAttribute("LastHurtCause")
	local cause = if type(causeAttr) == "string" then causeAttr else nil
	if cause == "fire" or cause == "fall_big" or cause == "fall_small" then
		McSound.playHurt(parent, cause, nil)
		return
	end
	local kindAttr = model:GetAttribute("MobKind")
	local profile = if type(kindAttr) == "string" then MOB_SOUND_IDS[kindAttr] else nil
	local ids = (profile and profile.hurt) or GENERIC_HURT_IDS
	playMcId(pickId(ids), 0.9, voicePitch(), parent, nil)
end

function McSound.playEntityDeath(model: Model, parent: Instance?)
	if deathPlayed[model] then
		return
	end
	deathPlayed[model] = true
	local kindAttr = model:GetAttribute("MobKind")
	local profile = if type(kindAttr) == "string" then MOB_SOUND_IDS[kindAttr] else nil
	local ids = (profile and profile.death) or GENERIC_HURT_IDS
	-- Detach 3D death audio onto an ephemeral anchor so MobManager's 0.6s destroy delay never clips death SFX.
	local worldPos = if parent and parent:IsA("BasePart") then parent.Position else nil
	playMcId(pickId(ids), 0.95, voicePitch(), if worldPos then nil else parent, worldPos)
end

function McSound.playSplash(parent: Instance?)
	play("impact_water.mp3", 0.5, 0.95 + math.random() * 0.15, parent)
end

function McSound.playSwim(parent: Instance?)
	play("action_swim.mp3", 0.24, 0.96 + math.random() * 0.16, parent)
end

function McSound.playBowShoot(parent: Instance?, power: number?)
	local p = math.clamp(power or 1, 0, 1)
	play("action_jump_land.mp3", 0.42, 1.85 - p * 0.3 + math.random() * 0.15, parent)
end

function McSound.playThrow(parent: Instance?)
	play("action_swim.mp3", 0.32, 1.9 + math.random() * 0.25, parent)
end

function McSound.playArrowHit(parent: Instance?)
	play("action_jump_land.mp3", 0.42, 1.9 + math.random() * 0.25, parent)
end

function McSound.playPowerSelect(parent: Instance?)
	play("action_jump_land.mp3", 0.42, 1.9, parent)
end

local POSITION_PRESETS: { [string]: { asset: string, vol: number, pitch: number } } = {
	Throw = { asset = "action_swim.mp3", vol = 0.32, pitch = 1.95 },
	ArrowHit = { asset = "action_jump_land.mp3", vol = 0.42, pitch = 1.95 },
	Hit = { asset = "action_jump_land.mp3", vol = 0.4, pitch = 1.6 },
	Teleport = { asset = "action_swim.mp3", vol = 0.52, pitch = 0.65 },
	PotionSplash = { asset = "impact_water.mp3", vol = 0.5, pitch = 1.45 },
	WindBurst = { asset = "action_swim.mp3", vol = 0.62, pitch = 1.15 },
	TridentThrow = { asset = "action_swim.mp3", vol = 0.48, pitch = 1.35 },
	TridentHit = { asset = "action_jump_land.mp3", vol = 0.5, pitch = 1.1 },
	FireCharge = { asset = "impact_explosion_03.mp3", vol = 0.34, pitch = 1.95 },
	FlintAndSteel = { asset = "action_jump_land.mp3", vol = 0.42, pitch = 2.25 },
	TntPrime = { asset = "action_swim.mp3", vol = 0.52, pitch = 1.55 },
	TntExplode = { asset = "impact_explosion_03.mp3", vol = 0.92, pitch = 0.85 },
	Firework = { asset = "impact_explosion_03.mp3", vol = 0.55, pitch = 1.45 },
	EyeInsert = { asset = "action_jump_land.mp3", vol = 0.5, pitch = 1.35 },
	BoneMeal = { asset = "action_swim.mp3", vol = 0.38, pitch = 1.75 },
	AxeStrip = { asset = "action_jump_land.mp3", vol = 0.45, pitch = 1.45 },
	BeaconActivate = { asset = "action_swim.mp3", vol = 0.55, pitch = 1.6 },
	BeaconDeactivate = { asset = "action_jump_land.mp3", vol = 0.5, pitch = 0.65 },
	BeaconAmbient = { asset = "action_swim.mp3", vol = 0.14, pitch = 0.85 },
	BeaconPowerSelect = { asset = "action_jump_land.mp3", vol = 0.45, pitch = 1.9 },
}

function McSound.playAtPosition(pos: Vector3, kind: string, power: number?)
	local anchor = Instance.new("Part")
	anchor.Size = Vector3.one * 0.2
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.CastShadow = false
	anchor.Position = pos
	anchor.Parent = workspace
	Debris:AddItem(anchor, 2.0)

	if kind == "BowShoot" then
		McSound.playBowShoot(anchor, power)
	else
		local p = POSITION_PRESETS[kind]
		if p then
			play(p.asset, p.vol, p.pitch + math.random() * 0.14, anchor)
		end
	end
end

local function spawnPixelBurst(pos: Vector3, colorA: Color3, colorB: Color3, count: number, upward: number, spread: number)
	for i = 1, count do
		local p = Instance.new("Part")
		p.Size = Vector3.one * (0.24 + math.random() * 0.16)
		p.Color = if i % 2 == 0 then colorA else colorB
		p.Material = Enum.Material.SmoothPlastic
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Position = pos + Vector3.new((math.random() - 0.5) * 1.4, (math.random() - 0.5) * 1.2, (math.random() - 0.5) * 1.4)
		p.AssemblyLinearVelocity = Vector3.new(
			(math.random() - 0.5) * spread,
			upward * (0.6 + math.random() * 0.6),
			(math.random() - 0.5) * spread
		)
		p.Parent = workspace
		Debris:AddItem(p, 0.42)
	end
end

function McSound.spawnSplashParticles(pos: Vector3, isLava: boolean)
	if isLava then
		spawnPixelBurst(pos, Color3.fromRGB(255, 130, 24), Color3.fromRGB(255, 210, 60), 8, 9, 10)
	else
		spawnPixelBurst(pos, Color3.fromRGB(70, 145, 245), Color3.fromRGB(165, 215, 255), 8, 10, 11)
	end
end

function McSound.spawnHurtParticles(pos: Vector3, onFire: boolean?)
	if onFire then
		spawnPixelBurst(pos, Color3.fromRGB(255, 110, 20), Color3.fromRGB(255, 200, 45), 6, 8, 9)
	else
		spawnPixelBurst(pos, Color3.fromRGB(235, 65, 65), Color3.fromRGB(185, 35, 35), 6, 7, 10)
	end
end

function McSound.spawnSnowballShatter(pos: Vector3)
	spawnPixelBurst(pos, Color3.fromRGB(240, 248, 255), Color3.fromRGB(205, 226, 242), 8, 7, 11)
end

function McSound.spawnCritBurst(pos: Vector3)
	spawnPixelBurst(pos, Color3.fromRGB(255, 236, 120), Color3.fromRGB(255, 255, 220), 6, 6, 8)
end

function McSound.spawnEnderPearlBurst(pos: Vector3)
	spawnPixelBurst(pos, Color3.fromRGB(168, 64, 232), Color3.fromRGB(24, 152, 134), 16, 10, 14)
end

function McSound.spawnEyeBurst(pos: Vector3)
	spawnPixelBurst(pos, Color3.fromRGB(76, 224, 148), Color3.fromRGB(154, 92, 228), 14, 9, 13)
end

function McSound.spawnEggShatter(pos: Vector3)
	spawnPixelBurst(pos, Color3.fromRGB(242, 232, 206), Color3.fromRGB(224, 206, 168), 8, 7, 10)
end

function McSound.spawnExperienceSplash(pos: Vector3)
	spawnPixelBurst(pos, Color3.fromRGB(132, 248, 64), Color3.fromRGB(238, 248, 92), 12, 11, 13)
end

function McSound.spawnPotionSplash(pos: Vector3, color: Color3?)
	local c = color or Color3.fromRGB(248, 36, 35)
	spawnPixelBurst(pos, c, Color3.fromRGB(232, 244, 252), 14, 9, 14)
end

function McSound.spawnWindBurst(pos: Vector3)
	spawnPixelBurst(pos, Color3.fromRGB(224, 244, 255), Color3.fromRGB(168, 212, 248), 16, 12, 18)
end

function McSound.spawnFireIgniteBurst(pos: Vector3)
	spawnPixelBurst(pos, Color3.fromRGB(255, 165, 36), Color3.fromRGB(255, 86, 20), 10, 9, 10)
end

function McSound.spawnExplosionBurst(pos: Vector3)
	spawnPixelBurst(pos, Color3.fromRGB(240, 240, 240), Color3.fromRGB(255, 140, 42), 26, 18, 28)
end

function McSound.spawnFireworkBurst(pos: Vector3, colorA: Color3?, colorB: Color3?)
	spawnPixelBurst(
		pos,
		colorA or Color3.fromRGB(255, 82, 92),
		colorB or Color3.fromRGB(255, 228, 86),
		24,
		15,
		26
	)
end

function McSound.spawnBoneMealParticles(pos: Vector3)
	spawnPixelBurst(pos, Color3.fromRGB(92, 238, 84), Color3.fromRGB(182, 255, 132), 14, 7, 10)
end

function McSound.spawnAxeStripParticles(pos: Vector3)
	spawnPixelBurst(pos, Color3.fromRGB(168, 134, 82), Color3.fromRGB(122, 94, 56), 10, 6, 8)
end

local function ensureFireNodes(model: Model, host: BasePart): { fire: Fire, light: PointLight, smoke: ParticleEmitter }
	local existing = fireAttachments[model]
	if existing and existing.fire.Parent == host then
		return existing
	end

	local fire = Instance.new("Fire")
	fire.Name = "_McEntityFire"
	fire.Heat = 6
	fire.Size = math.clamp(host.Size.Y * 1.6, 2.5, 5.5)
	fire.Color = Color3.fromRGB(255, 175, 40)
	fire.SecondaryColor = Color3.fromRGB(255, 65, 10)
	fire.Enabled = false
	fire.Parent = host

	local light = Instance.new("PointLight")
	light.Name = "_McEntityFireLight"
	light.Color = Color3.fromRGB(255, 135, 45)
	light.Range = 9
	light.Brightness = 0.65
	light.Shadows = false
	light.Enabled = false
	light.Parent = host

	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "_McEntityEmbers"
	smoke.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 190, 50)),
		ColorSequenceKeypoint.new(0.45, Color3.fromRGB(255, 85, 20)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(60, 55, 55)),
	})
	smoke.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(1, 0.05),
	})
	smoke.Lifetime = NumberRange.new(0.45, 0.85)
	smoke.Rate = 18
	smoke.Speed = NumberRange.new(3, 6)
	smoke.SpreadAngle = Vector2.new(25, 25)
	smoke.Enabled = false
	smoke.Parent = host

	local bundle = { fire = fire, light = light, smoke = smoke }
	fireAttachments[model] = bundle
	model.Destroying:Connect(function()
		fireAttachments[model] = nil
		hurtHighlights[model] = nil
		lastHurtBurstAt[model] = nil
		lastDeathSeen[model] = nil
		deathPlayed[model] = nil
	end)
	return bundle
end

-- Mute Roblox RbxCharacterSounds default "uuhhh.mp3" Died sound without destroying the Sound instance.
local function silenceDefaultDiedSound(s: Instance)
	if not (s:IsA("Sound") and s.Name == "Died") then
		return
	end
	s.Volume = 0
	s.RollOffMaxDistance = 0
	s:Stop()
	s:GetPropertyChangedSignal("Volume"):Connect(function()
		if s.Volume ~= 0 then
			s.Volume = 0
			s:Stop()
		end
	end)
	s:GetPropertyChangedSignal("Playing"):Connect(function()
		if s.Playing then
			s.Volume = 0
			s:Stop()
		end
	end)
end

local function hookRootAudio(root: Instance)
	for _, c in root:GetChildren() do
		silenceDefaultDiedSound(c)
	end
	root.ChildAdded:Connect(silenceDefaultDiedSound)
end

local function hookCharacterAudio(player: Player, char: Model)
	if hookedChars[char] then
		return
	end
	hookedChars[char] = true

	char.Destroying:Connect(function()
		hookedChars[char] = nil
		deathPlayed[char] = nil
		lastDeathSeen[char] = nil
		lastHurtBurstAt[char] = nil
		hurtHighlights[char] = nil
		fireAttachments[char] = nil
	end)

	local existingRoot = char:FindFirstChild("HumanoidRootPart")
	if existingRoot then
		hookRootAudio(existingRoot)
	end

	local boundHum = false
	local function bindHum(h: Humanoid)
		if boundHum then
			return
		end
		boundHum = true
		h.Died:Connect(function()
			task.defer(function()
				if deathPlayed[char] then
					return
				end
				if player == Players.LocalPlayer then
					McSound.playLocalDeath(char)
				else
					local r = char:FindFirstChild("HumanoidRootPart") :: BasePart?
					local cam = workspace.CurrentCamera
					if r and (not cam or (r.Position - cam.CFrame.Position).Magnitude <= 96) then
						McSound.playEntityDeath(char, r)
					else
						deathPlayed[char] = true
					end
				end
			end)
		end)
	end

	local existingHum = char:FindFirstChildOfClass("Humanoid")
	if existingHum then
		bindHum(existingHum)
	end

	char.ChildAdded:Connect(function(child)
		if child.Name == "HumanoidRootPart" then
			hookRootAudio(child)
		elseif child:IsA("Humanoid") then
			bindHum(child)
		end
	end)
end

local function watchPlayerAudio(p: Player)
	p.CharacterAdded:Connect(function(char)
		hookCharacterAudio(p, char)
	end)
	if p.Character then
		hookCharacterAudio(p, p.Character)
	end
end

local function preloadAllMcAudio()
	local old = SoundService:FindFirstChild("_McAudioPreload")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "_McAudioPreload"
	folder.Parent = SoundService

	local seen: { [number]: boolean } = {}
	local sounds: { Sound } = {}
	local function collect(list: { number }?)
		if not list then
			return
		end
		for _, id in list do
			if not seen[id] then
				seen[id] = true
				local s = Instance.new("Sound")
				s.SoundId = "rbxassetid://" .. tostring(id)
				s.Volume = 0
				s.Parent = folder
				table.insert(sounds, s)
			end
		end
	end

	collect(GENERIC_HURT_IDS)
	collect(FIRE_HURT_IDS)
	collect(FALL_HURT_IDS)
	for _, profile in MOB_SOUND_IDS do
		collect(profile.hurt)
		collect(profile.death)
	end

	task.spawn(function()
		pcall(function()
			ContentProvider:PreloadAsync(sounds)
		end)
	end)
end

for _, p in Players:GetPlayers() do
	watchPlayerAudio(p)
end
Players.PlayerAdded:Connect(watchPlayerAudio)
preloadAllMcAudio()

-- Syncs 3D burning flames/embers, crimson hurt flash, and Minecraft hurt/death audio on mobs & players.
function McSound.syncEntityVisualState(model: Model, onFire: boolean, lastHurtTime: number, serverNow: number, playAudio: boolean?)
	local root = (model:FindFirstChild("UpperTorso")
		or model:FindFirstChild("Torso")
		or model:FindFirstChild("HumanoidRootPart")
		or model.PrimaryPart) :: BasePart?
	if not root then
		return
	end

	-- Death audio detection (evaluated independently of activeHurt window so short deaths never miss)
	local deathAttr = model:GetAttribute("LastDeathTime")
	local lastDeathTime = if type(deathAttr) == "number" then deathAttr else 0
	if lastDeathTime > 0 and (lastDeathSeen[model] or 0) ~= lastDeathTime then
		lastDeathSeen[model] = lastDeathTime
		lastHurtBurstAt[model] = lastHurtTime
		if playAudio then
			McSound.playEntityDeath(model, root)
		end
	end

	-- Fire state
	local existingFire = fireAttachments[model]
	if onFire then
		local bundle = ensureFireNodes(model, root)
		bundle.fire.Enabled = true
		bundle.light.Enabled = true
		bundle.smoke.Enabled = true
	elseif existingFire then
		existingFire.fire.Enabled = false
		existingFire.light.Enabled = false
		existingFire.smoke.Enabled = false
	end

	-- Hurt tint (Minecraft 0.5s hurt flash; lastHurtTime uses workspace:GetServerTimeNow())
	local hurtAge = serverNow - lastHurtTime
	local activeHurt = lastHurtTime > 0 and hurtAge >= 0 and hurtAge < 0.45
	if activeHurt then
		local hl = hurtHighlights[model]
		if not hl or not hl.Parent then
			hl = Instance.new("Highlight")
			hl.Name = "_McHurtTint"
			hl.FillColor = Color3.fromRGB(255, 24, 24)
			hl.OutlineTransparency = 1
			hl.DepthMode = Enum.HighlightDepthMode.Occluded
			hl.Adornee = model
			hl.Parent = model
			hurtHighlights[model] = hl
		end
		hl.Enabled = true
		hl.FillTransparency = 0.35 + (hurtAge / 0.45) * 0.6
		if (lastHurtBurstAt[model] or 0) ~= lastHurtTime then
			lastHurtBurstAt[model] = lastHurtTime
			McSound.spawnHurtParticles(root.Position, onFire)
			local hum = model:FindFirstChildOfClass("Humanoid")
			local isDead = hum ~= nil and hum.Health <= 0
			if playAudio and not isDead and not deathPlayed[model] then
				McSound.playEntityHurt(model, root)
			end
		end
	else
		local hl = hurtHighlights[model]
		if hl then
			hl:Destroy()
			hurtHighlights[model] = nil
		end
	end
end

return McSound
