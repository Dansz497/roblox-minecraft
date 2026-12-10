--!strict
-- Port of net.minecraft.world.level.levelgen.synth.ImprovedNoise & SimplexNoise.GRADIENT.
-- Pure Luau for strict analysis compatibility.
local ImprovedNoise = {}
ImprovedNoise.__index = ImprovedNoise

local GRADIENT: { { number } } = {
	{ 1, 1, 0 }, { -1, 1, 0 }, { 1, -1, 0 }, { -1, -1, 0 },
	{ 1, 0, 1 }, { -1, 0, 1 }, { 1, 0, -1 }, { -1, 0, -1 },
	{ 0, 1, 1 }, { 0, -1, 1 }, { 0, 1, -1 }, { 0, -1, -1 },
	{ 1, 1, 0 }, { 0, -1, 1 }, { -1, 1, 0 }, { 0, -1, -1 },
}

export type NoiseSampler = typeof(setmetatable({} :: {
	p: { number },
	xo: number,
	yo: number,
	zo: number,
}, ImprovedNoise))

local function nextRand(state: number): (number, number)
	-- Numerical Recipes LCG modulo 2^31
	local s = (state * 1664525 + 1013904223) % 4294967296
	return s, s / 4294967296
end

function ImprovedNoise.new(seed: number): NoiseSampler
	local state = math.abs(math.floor(seed)) % 4294967296
	local r1: number
	local r2: number
	local r3: number
	state, r1 = nextRand(state)
	state, r2 = nextRand(state)
	state, r3 = nextRand(state)

	local p = table.create(256, 0)
	for i = 0, 255 do
		p[i + 1] = i
	end
	for i = 0, 255 do
		local u: number
		state, u = nextRand(state)
		local j = i + math.floor(u * (256 - i))
		local tmp = p[i + 1]
		p[i + 1] = p[j + 1]
		p[j + 1] = tmp
	end

	return setmetatable({
		p = p,
		xo = r1 * 256,
		yo = r2 * 256,
		zo = r3 * 256,
	}, ImprovedNoise)
end

local function smoothstep(t: number): number
	return t * t * t * (t * (t * 6 - 15) + 10)
end

local function lerp(t: number, a: number, b: number): number
	return a + t * (b - a)
end

local function lerp2(tx: number, ty: number, a: number, b: number, c: number, d: number): number
	return lerp(ty, lerp(tx, a, b), lerp(tx, c, d))
end

local function lerp3(tx: number, ty: number, tz: number, a: number, b: number, c: number, d: number, e: number, f: number, g: number, h: number): number
	return lerp(tz, lerp2(tx, ty, a, b, c, d), lerp2(tx, ty, e, f, g, h))
end

local function gradDot(hash: number, x: number, y: number, z: number): number
	local g = GRADIENT[(hash % 16) + 1]
	return g[1] * x + g[2] * y + g[3] * z
end

local function perm(p: { number }, i: number): number
	return p[(i % 256) + 1]
end

function ImprovedNoise.noise(self: NoiseSampler, x: number, y: number, z: number): number
	local sx = x + self.xo
	local sy = y + self.yo
	local sz = z + self.zo

	local ix = math.floor(sx)
	local iy = math.floor(sy)
	local iz = math.floor(sz)

	local dx = sx - ix
	local dy = sy - iy
	local dz = sz - iz

	local p = self.p
	local a = perm(p, ix)
	local b = perm(p, ix + 1)
	local aa = perm(p, a + iy)
	local ab = perm(p, a + iy + 1)
	local ba = perm(p, b + iy)
	local bb = perm(p, b + iy + 1)

	local v000 = gradDot(perm(p, aa + iz), dx, dy, dz)
	local v100 = gradDot(perm(p, ba + iz), dx - 1, dy, dz)
	local v010 = gradDot(perm(p, ab + iz), dx, dy - 1, dz)
	local v110 = gradDot(perm(p, bb + iz), dx - 1, dy - 1, dz)
	local v001 = gradDot(perm(p, aa + iz + 1), dx, dy, dz - 1)
	local v101 = gradDot(perm(p, ba + iz + 1), dx - 1, dy, dz - 1)
	local v011 = gradDot(perm(p, ab + iz + 1), dx, dy - 1, dz - 1)
	local v111 = gradDot(perm(p, bb + iz + 1), dx - 1, dy - 1, dz - 1)

	return lerp3(
		smoothstep(dx),
		smoothstep(dy),
		smoothstep(dz),
		v000, v100, v010, v110, v001, v101, v011, v111
	)
end

function ImprovedNoise.fractal2D(self: NoiseSampler, x: number, z: number, octaves: number, persistence: number, lacunarity: number): number
	local total = 0
	local freq = 1
	local amp = 1
	local maxAmp = 0
	for _ = 1, octaves do
		total += self:noise(x * freq, 0, z * freq) * amp
		maxAmp += amp
		amp *= persistence
		freq *= lacunarity
	end
	return total / maxAmp
end

return ImprovedNoise
