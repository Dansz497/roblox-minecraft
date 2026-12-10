--!strict
local MovementConstants = {
    WALK_SPEED = 16,
    SPRINT_SPEED = 24,
    CROUCH_SPEED = 8.5,

    NORMAL_FOV = 70,
    SPRINT_FOV = 80,

    NORMAL_CAMERA_OFFSET = Vector3.zero,
    CROUCH_CAMERA_OFFSET = Vector3.new(0, -1.2, 0),

    ATTACK_RANGE = 12, -- studs (~4 Minecraft blocks)
    ATTACK_COOLDOWN = 0.5, -- seconds between swings

    KEY_SPRINT = Enum.KeyCode.LeftControl,
    KEY_CROUCH = Enum.KeyCode.LeftShift,
    KEY_ATTACK = Enum.UserInputType.MouseButton1,
}

return table.freeze(MovementConstants)
