-- Shock arrow: the metal arrow plus this lane's quarter of the lightning, which spans 4 lanes in
-- the game. 8 frames of 33ms, additive.
local reverse = ...
local button = Var "Button"

-- art, rotation, and which way the game mirrors it with reverse scroll
local Lanes = {
	Left    = { art = "shock left", rot = 0,   lane = 0, flip = "BaseZoomY" },
	Down    = { art = "shock down", rot = 0,   lane = 1, flip = "BaseZoomX" },
	Up      = { art = "shock down", rot = 180, lane = 2, flip = "BaseZoomX" },
	Right   = { art = "shock left", rot = 180, lane = 3, flip = "BaseZoomY" },
	UpLeft  = { art = "shock left", rot = 45,  lane = 1, flip = "BaseZoomY" },
	UpRight = { art = "shock left", rot = 135, lane = 2, flip = "BaseZoomY" },
}
local L = Lanes[button] or Lanes.Left

local frames = {}
for f = 0, 7 do
	-- the sheet is 2x4 pictures of 4 lanes each
	frames[f + 1] = { Frame = math.floor(f / 2) * 8 + (f % 2) * 4 + L.lane, Delay = 0.033 }
end

local arrow = Def.Sprite { Texture = NOTESKIN:GetPath("_left", L.art), BaseRotationZ = L.rot }
if reverse then arrow[L.flip] = -1 end

return Def.ActorFrame {
	arrow,
	Def.Sprite {
		Texture = NOTESKIN:GetPath("_left", "lightning"),
		Frames = frames,
		BaseZoomY = reverse and -1 or 1,
		InitCommand = function(self) self:blend(Blend.Add) end,
	},
}
