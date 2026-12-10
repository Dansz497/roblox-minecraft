--!strict
-- Authorized admin UserIds with access to Creative Mode and live Item Catalog spawning.
local AdminConfig = {
	AdminUserIds = {
		[11254933151] = true, -- vamosiiu
	} :: { [number]: boolean },
}

function AdminConfig.isAdminUserId(userId: number?): boolean
	return type(userId) == "number" and AdminConfig.AdminUserIds[userId] == true
end

function AdminConfig.isCreative(player: Player?): boolean
	return player ~= nil and player:GetAttribute("CreativeMode") == true
end

function AdminConfig.isVerifiedCreative(player: Player?): boolean
	return player ~= nil
		and AdminConfig.isAdminUserId(player.UserId)
		and player:GetAttribute("CreativeMode") == true
end

return AdminConfig
