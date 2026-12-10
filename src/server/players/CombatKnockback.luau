--!strict
-- Shared damage + knockback resolution for melee and ranged hits on players and mobs.
local Players = game:GetService("Players")

local AchievementsService = require(script.Parent.Parent.systems.AchievementsService)
local PlayerStats = require(script.Parent.Parent.players.PlayerStats)

local CombatKnockback = {}

function CombatKnockback.applyEntityHit(
	attacker: Player?,
	targetModel: Model,
	dmg: number,
	attackerPos: Vector3,
	horiz: number,
	vertGround: number,
	vertAir: number,
	maxHoriz: number,
	allowZeroDamageHurt: boolean?
)
	local targetHum = targetModel:FindFirstChildOfClass("Humanoid")
	if not targetHum or targetHum.Health <= 0 then
		return
	end

	local targetPlayer = Players:GetPlayerFromCharacter(targetModel)
	if targetPlayer then
		if attacker then
			targetPlayer:SetAttribute("LastAttackerUserId", attacker.UserId)
			targetPlayer:SetAttribute("LastAttackTime", os.clock())
		end
		if dmg > 0 then
			PlayerStats.applyDamage(targetPlayer, dmg, false, attackerPos, "generic")
		elseif allowZeroDamageHurt then
			PlayerStats.applyKnockbackOnly(targetPlayer, attackerPos)
		end
		return
	end

	if dmg > 0 then
		targetHum:TakeDamage(dmg)
		if attacker and targetHum.Health <= 0 then
			AchievementsService.recordProgress(attacker, "slay_mob", 1)
		end
	elseif not allowZeroDamageHurt then
		return
	end

	local targetRoot = targetModel:FindFirstChild("HumanoidRootPart") :: BasePart?
	local dir = Vector3.new(0, 0, -1)
	if targetRoot then
		local diff = targetRoot.Position - attackerPos
		local flat = Vector3.new(diff.X, 0, diff.Z)
		if flat.Magnitude > 0.01 then
			dir = flat.Unit
		end
		targetModel:SetAttribute("LastHurtDirX", dir.X)
		targetModel:SetAttribute("LastHurtDirZ", dir.Z)
	end
	local serverNow = workspace:GetServerTimeNow()
	targetModel:SetAttribute("LastHurtCause", "generic")
	targetModel:SetAttribute("LastHurtTime", serverNow)
	if targetHum.Health <= 0 then
		targetModel:SetAttribute("LastDeathTime", serverNow)
	end

	if targetRoot and not targetRoot.Anchored then
		local grounded = targetHum.FloorMaterial ~= Enum.Material.Air
		local vert = if grounded then vertGround else vertAir
		local curVel = targetRoot.AssemblyLinearVelocity
		local nextHoriz = Vector3.new(curVel.X * 0.25 + dir.X * horiz, 0, curVel.Z * 0.25 + dir.Z * horiz)
		if nextHoriz.Magnitude > maxHoriz then
			nextHoriz = nextHoriz.Unit * maxHoriz
		end
		pcall(function()
			if targetRoot:CanSetNetworkOwnership() then
				targetRoot:SetNetworkOwner(nil)
			end
		end)
		local flyVel = targetRoot:FindFirstChild("FlyVelocity") :: LinearVelocity?
		if flyVel then
			flyVel.Enabled = false
		end
		if targetModel:GetAttribute("IsFlying") ~= true then
			targetHum:ChangeState(Enum.HumanoidStateType.Freefall)
		end
		targetRoot.AssemblyLinearVelocity = Vector3.new(
			nextHoriz.X,
			math.clamp(math.max(curVel.Y * 0.25, 0) + vert, 0, 24),
			nextHoriz.Z
		)
		targetModel:SetAttribute("KnockbackUntil", os.clock() + 0.28)
	end
end

return CombatKnockback
