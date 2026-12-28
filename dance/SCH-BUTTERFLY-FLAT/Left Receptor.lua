-- Step zone. States: 0 = lit (first quarter of every beat), 1 = dark, 2 = before beat 0.
local player = Var "Player"

local function Beat()
	local pos
	if player and GAMESTATE:GetPlayerState(player) then
		pos = GAMESTATE:GetPlayerState(player):GetSongPosition()
	else
		pos = GAMESTATE:GetSongPosition()
	end
	return pos:GetSongBeatVisible()
end

local function Update(self)
	local beat = Beat()
	local state = 2
	if beat >= 0 then state = (beat % 1 < 0.25) and 0 or 1 end
	if state ~= self.ddrState then
		self.ddrState = state
		self:GetChild("Zone"):setstate(state)
	end
end

-- Pressing shrinks the 96px step zone by 4, 3, 2 and 1 pixels per side, 20ms each.
local function Press(self)
	self:finishtweening()
	for px = 4, 1, -1 do self:zoom((96 - 2 * px) / 96):sleep(0.02) end
	self:zoom(1)
end

return Def.ActorFrame {
	InitCommand = function(self) self:SetUpdateFunction(Update) end,
	Def.Sprite {
		Name = "Zone",
		Texture = NOTESKIN:GetPath("_left", "step zone"),
		InitCommand = function(self) self:animate(false):setstate(2) end,
		PressCommand = Press,
	},
}
