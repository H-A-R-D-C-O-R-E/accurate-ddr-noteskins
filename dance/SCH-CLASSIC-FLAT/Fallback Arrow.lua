-- The arrow with the game's colours for the exact beat (1024 steps per beat).
-- An arrow is at most 13 flat areas. Every frame they are painted into a small texture, one slot per
-- note colour, and all arrows of the lane are drawn from it. metrics.ini makes StepMania pick the slot.
local Colors, Boxes = ...

local SLOTS = 8                 -- 128px each, see NoteColorTextureCoordSpacingY
local SLOT, CELL, ART = 128, 112, 96
local SHEETW, SHEETH = 2048, 1024
local AREAS = 13

local function Beat(player)
	local ps = player and GAMESTATE:GetPlayerState(player)
	return (ps or GAMESTATE):GetSongPosition():GetSongBeatVisible()
end

-- The mask sheet has the same row 8 times. While a note is drawn, StepMania shifts all textures by up to half of
-- their height to pick the note's colour; reading only the first row keeps the masks inside the sheet then.
-- box = the part of the 112x128 cell that is not empty: left, top, right, bottom
local function Quad(verts, x, y, cell, box, color)
	local l, t, r, b = box[1], box[2], box[3], box[4]
	local u0, u1 = (cell * CELL + l) / SHEETW, (cell * CELL + r) / SHEETW
	local v0, v1 = t / SHEETH, b / SHEETH
	local n = #verts
	verts[n + 1] = { { x + l, y + t, 0 }, color, { u0, v0 } }
	verts[n + 2] = { { x + r, y + t, 0 }, color, { u1, v0 } }
	verts[n + 3] = { { x + r, y + b, 0 }, color, { u1, v1 } }
	verts[n + 4] = { { x + l, y + b, 0 }, color, { u0, v1 } }
end

-- The colours of this moment, the same for all lanes
local used = #Colors.Slots
local color, colortick = {}, nil
for s = 1, used do
	color[s] = {}
	for a = 1, AREAS do color[s][a] = { 0, 0, 0, 0 } end
end
local function Update(tick)
	if tick == colortick then return end
	colortick = tick
	Colors.At(tick, color)
end

return function(player)
	DDRWORLD_ARROWS = (DDRWORLD_ARROWS or 0) + 1
	local name = "ddrworld arrow " .. DDRWORLD_ARROWS
	local masks = NOTESKIN:GetPath("_left", "arrow masks")
	local left = (SLOT - CELL) / 2

	local paint, cut, tint = {}, {}, {}
	for s = 1, used do
		for a = 1, AREAS do
			if Boxes[a] then
				Quad(paint, left, (s - 1) * SLOT, a - 1, Boxes[a], color[s][a])
				for _ = 1, 4 do tint[#tint + 1] = { color[s][a] } end
			end
		end
		Quad(cut, left, (s - 1) * SLOT, AREAS, { 0, 0, CELL, SLOT }, { 1, 1, 1, 1 })
	end

	local areas, canvas, last
	local function Paint()
		local tick = math.floor(Beat(player) * 1024)
		if tick == last then return end
		last = tick
		Update(tick)
		areas:SetVertices(tint)
		canvas:Draw()
	end

	return Def.ActorFrame {
		Def.ActorFrame {
			InitCommand = function(self) self:SetDrawFunction(Paint) end,
			Def.ActorFrameTexture {
				InitCommand = function(self)
					canvas = self
					self:SetWidth(SLOT):SetHeight(SLOTS * SLOT)
					self:EnableAlphaBuffer(true)
					self:SetTextureName(name)
					self:Create()
				end,
				-- the 13 areas, slightly larger than the arrow so that its edge has no dark fringe ...
				Def.ActorMultiVertex {
					InitCommand = function(self)
						areas = self
						self:LoadTexture(masks)
						self:SetTextureFiltering(false)
						self:SetDrawState { Mode = "DrawMode_Quads", First = 1, Num = -1 }
						self:SetVertices(paint)
					end,
				},
				-- ... and then cut to the arrow's shape
				Def.ActorMultiVertex {
					InitCommand = function(self)
						self:LoadTexture(masks)
						self:SetTextureFiltering(false)
						self:SetDrawState { Mode = "DrawMode_Quads", First = 1, Num = -1 }
						self:SetVertices(cut)
						self:blend("BlendMode_AlphaMask")
					end,
				},
			},
		},
		Def.Sprite {
			Texture = name,
			InitCommand = function(self)
				local e = (SLOT - ART) / 2
				self:setsize(64, 64)
				self:customtexturerect(e / SLOT, e / (SLOTS * SLOT), 1 - e / SLOT, (SLOT - e) / (SLOTS * SLOT))
			end,
		},
	}
end
