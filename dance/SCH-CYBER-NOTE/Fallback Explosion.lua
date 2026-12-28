-- Hit effects. Sizes, colours and timing are the game's own (60 frames per second).
local reverse = ...
local button = Var "Button"
local FRAME = 1 / 60

---------------------------------------------------------------------------------------------------
-- Arrow flash: a white copy of the arrow, additive, that grows by 27.5px of 96 and fades in 0.2s.
---------------------------------------------------------------------------------------------------
local function Flash(r, g, b)
	return function(self)
		self:finishtweening():zoom(1):diffuse(r, g, b, 1)
			:linear(0.2):zoom(1 + 27.5 / 96):diffuse(0, 0, 0, 0)
	end
end
local Perfect = Flash(1, 1, 0.25)
local Great   = Flash(0.25, 1, 0.25)
local Good    = Flash(0.25, 1, 0.75)

-- Flashes overlap, so take turns between a few sprites.
local POOL = 4
local function Pool(t)
	for i = 1, POOL do
		t[#t + 1] = NOTESKIN:LoadActor(button, "Flash") .. {
			Name = "F" .. i,
			InitCommand = function(self) self:blend(Blend.Add):diffuse(0, 0, 0, 0) end,
		}
	end
	return t
end
local function Fire(self, flash)
	self.ddrNext = (self.ddrNext or 0) % POOL + 1
	flash(self:GetChild("F" .. self.ddrNext))
end

local function HoldOn(self)
	if self.ddrHolding then return end
	self.ddrHolding = true
	self:finishtweening():playcommand("Emit")
end
local function HoldOff(self) self.ddrHolding = false end

---------------------------------------------------------------------------------------------------
-- Star: one zoom value per frame, additive.
---------------------------------------------------------------------------------------------------
local BIG   = { 0.8, 0.85, 0.9, 0.95, 1, 1.05, 1.1, 1.15 }
local SMALL = { 0.4, 0.5, 0.6, 0.7, 0.8, 0.8, 0.8, 0.8 }
local function Burst(self, zooms)
	self:finishtweening():diffusealpha(203 / 255)
	for _, z in ipairs(zooms) do self:zoom(z):sleep(FRAME) end
	self:diffusealpha(0)
end
local function StarInit(self) self:blend(Blend.Add):diffusealpha(0) end

---------------------------------------------------------------------------------------------------
-- Stepping on a shock arrow: sparks on the lane, and lightning over all 4 lanes of the pad.
---------------------------------------------------------------------------------------------------
local lane = ({ Left = 0, Down = 1, Up = 2, Right = 3, UpLeft = 1, UpRight = 2 })[button] or 0
local pad = tostring(Var "Player") .. tostring(Var "Controller")

local function Frames(n, t)
	local f = {}
	for i = 1, n do f[i] = { Frame = i - 1, Delay = t } end
	return f
end

return Def.ActorFrame {
	Pool {
		Class = "ActorFrame",
		W2Command = function(self) Fire(self, Perfect) end,
		W3Command = function(self) Fire(self, Great) end,
		W4Command = function(self) Fire(self, Good) end,
	},
	-- while a freeze arrow is held: one flash every 4 frames
	Pool {
		Class = "ActorFrame",
		HoldingOnCommand = HoldOn, HoldingOffCommand = HoldOff,
		RollOnCommand = HoldOn, RollOffCommand = HoldOff,
		EmitCommand = function(self)
			if not self.ddrHolding then return end
			Fire(self, Perfect)
			self:sleep(4 * FRAME):queuecommand("Emit")
		end,
	},
	Def.Sprite {
		Texture = NOTESKIN:GetPath("_left", "star white"),
		InitCommand = StarInit,
		W1Command = function(self) Burst(self, BIG) end,
		W2Command = function(self) Burst(self, SMALL) end,
	},
	Def.Sprite {
		Texture = NOTESKIN:GetPath("_left", "star yellow"),
		InitCommand = StarInit,
		HeldCommand = function(self) Burst(self, BIG) end,
	},
	Def.Sprite {
		Texture = NOTESKIN:GetPath("_left", "shock spark"),
		Frames = Frames(20, FRAME),
		InitCommand = function(self) self:diffusealpha(0) end,
		HitMineCommand = function(self)
			self:finishtweening():setstate(0):diffusealpha(1):sleep(20 * FRAME):diffusealpha(0)
		end,
	},
	Def.Sprite {
		Texture = NOTESKIN:GetPath("_left", "shock lane"),
		Frames = Frames(7, 2 * FRAME),
		InitCommand = function(self)
			-- centred on the pad, no matter which lane was hit
			self:diffusealpha(0):x(100 - 64 * lane):y(reverse and -188 or 188):zoomy(reverse and -1 or 1)
		end,
		HitMineCommand = function(self)
			-- once per pad, also when several lanes are hit together
			local now = GetTimeSinceStart()
			DDRW_ShockLane = DDRW_ShockLane or {}
			local last = DDRW_ShockLane[pad]
			if last and now >= last and now - last < 0.05 then return end
			DDRW_ShockLane[pad] = now
			self:finishtweening():setstate(0):diffusealpha(1):sleep(14 * FRAME):diffusealpha(0)
		end,
	},
}
