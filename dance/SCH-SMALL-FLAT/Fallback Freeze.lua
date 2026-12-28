-- Freeze arrow brightness, as the game does it: a counter per freeze that moves by one step per frame
-- (60 per second) and picks a row of the freeze colour table. The freeze pictures hold rows 1 to 8.
--   1 waiting    1>2>3>4 stepped on    4>5>6>7 foot off    ..>8 dropped    1>2>..>8 first step missed
-- StepMania draws every freeze of a lane with the same few sprites, from the first to the last: body and
-- tail cap, then the "Hold Tail" actor (only a hook here), then the head. So the sprites get their row
-- before every freeze: in the update of the step zone for the first one, in the hooks for the next ones.
local Freeze = {}

local WAITING, HELD, FOOTOFF, LOST = 1, 4, 7, 8
local STATES = {}
for r = 1, 8 do STATES[r] = { { Frame = r - 1, Delay = 1 } } end

local function SetRow(sprite, row)
	if sprite.ddrRow ~= row then
		sprite.ddrRow = row
		sprite:SetStateProperties(STATES[row])
	end
end
local function SetRows(sprites, row)
	for i = 1, #sprites do SetRow(sprites[i], row) end
end
local function Step(from, to, n)
	if from < to then return math.min(from + n, to) end
	return math.max(from - n, to)
end

---------------------------------------------------------------------------------------------------
-- Lane: the state of the freeze that is played now ("current"). Later ones wait, earlier ones are lost.
---------------------------------------------------------------------------------------------------
function Freeze.NewLane(player, controller, button)
	return {
		player = player, controller = controller, button = button,
		sprites = { Active = {}, Inactive = {} },
		mode = "waiting", from = WAITING, to = WAITING, t0 = 0, row = WAITING, last = WAITING,
		lost = {}, newlost = {}, speed = 0, limit = -130, now = 0,
	}
end

-- Lane number in the current style (1 = leftmost). Doubles has every button twice.
local function Column(L)
	if L.column then return L.column end
	local ok, col = pcall(function()
		local style = GAMESTATE:GetCurrentStyle(L.player)
		local want = tostring(L.controller) == "GameController_2" and 2 or 1
		local found, count
		count = 0
		for c = 1, style:ColumnsPerPlayer() do
			if style:GetColumnInfo(L.player, c).Name == L.button then
				count = count + 1
				if count <= want then found = c end
			end
		end
		return found
	end)
	L.column = ok and col or 1
	return L.column
end

local function Fade(L, f, to)
	return Step(f.from, to, 1 + math.floor((L.now - f.t0) * 60 + 0.5))
end
local function Now(L)
	if L.mode == "waiting" then return WAITING end
	return Fade(L, L, L.to)
end

-- Rows for the next body that is drawn, whether StepMania sees it as held (Active) or not.
local function Refresh(L)
	L.row = Now(L)
	if L.mode == "held" then
		L.active, L.inactive = L.row, Step(L.last, FOOTOFF, 1)
	elseif L.mode == "waiting" then
		L.active, L.inactive = Step(WAITING, HELD, 1), WAITING
	else
		L.active, L.inactive = Step(L.last, HELD, 1), L.row
	end
end

local function Change(L, mode, to)
	L.mode, L.from, L.to, L.t0 = mode, L.last, to, L.now
	Refresh(L)
end
local function Reset(L)
	L.mode, L.last, L.tail = "waiting", WAITING, nil
	Refresh(L)
end

-- L.lost: where the tails of lost freezes that are over were in the last frame. L.speed: how far the lane has
-- moved since then. Is the first freeze of this frame / the next one after a lost one a lost one, too?
local function CurrentIsLost(L)
	return (L.mode == "missed" or L.mode == "dropped") and L.tail ~= nil and L.tail + L.speed < 0
end
-- A very short freeze can be over before it has faded completely, so the newest one goes on fading (L.fade).
local function LostRow(L, i)
	if i > #L.lost then return CurrentIsLost(L) and L.row or L.inactive end
	if i == #L.lost and L.fade then return Fade(L, L.fade, LOST) end
	return LOST
end
local function LostFirst(L)
	for i = 1, #L.lost do
		if L.lost[i] + L.speed > L.limit then return LostRow(L, i) end
	end
	return LostRow(L, #L.lost + 1)
end
local function LostIndex(L, offset)
	local best, at
	for i = 1, #L.lost do
		local d = math.abs(L.lost[i] + L.speed - offset)
		if not best or d < best then best, at = d, i end
	end
	return at or 0
end

-- StepMania stops drawing a freeze when its tail is this far past the step zone. By then it is off the
-- screen, so count it as gone slightly early: too late would darken the freeze behind it for a frame.
local distance
local function Limit(L, ps)
	if not distance then
		local ok, px = pcall(function() return THEME:GetMetric("Player", "DrawDistanceAfterTargetsPixels") end)
		distance = ok and tonumber(px) or -130
	end
	local po = ps:GetPlayerOptions("ModsLevel_Current")
	return distance * (1 + 0.5 * math.abs((po:Tilt()))) * (1 + math.abs((po:Mini()))) + 3
end

-- How far has the lane moved since the last frame?
local function Move(L, ps)
	local column = Column(L)
	if L.beat then L.speed = ArrowEffects.GetYOffset(ps, column, L.beat) - L.beatat end
	L.beat = ps:GetSongPosition():GetSongBeatVisible()
	L.beatat = ArrowEffects.GetYOffset(ps, column, L.beat)
end

local function Apply(L)
	SetRows(L.sprites.Active, L.active)
	SetRows(L.sprites.Inactive, LostFirst(L))
end

---------------------------------------------------------------------------------------------------
-- Once per frame, before anything is drawn
---------------------------------------------------------------------------------------------------
local function Tick(L)
	L.now = GetTimeSinceStart()   -- one time for the whole frame
	L.last = L.row
	if L.mode == "held" and not L.seen then Reset(L) end   -- finished: StepMania hides it
	L.lost, L.newlost = L.newlost, {}
	local ps = L.player and GAMESTATE:GetPlayerState(L.player)
	if ps then
		Move(L, ps)
		if #L.lost > 0 then L.limit = Limit(L, ps) end
	end
	L.group, L.done, L.seen = nil, false, false
	Refresh(L)
	Apply(L)
end

function Freeze.Ticker(L)
	return Def.ActorFrame {
		InitCommand = function(self) self:SetUpdateFunction(function() Tick(L) end) end,
		JudgmentMessageCommand = function(self, p)
			if p.Player ~= L.player then return end
			local col = Column(L)
			if p.HoldNoteScore then
				if p.FirstTrack ~= col - 1 then return end
				if p.HoldNoteScore == "HoldNoteScore_Held" then
					Reset(L)
				elseif p.HoldNoteScore == "HoldNoteScore_LetGo" and L.mode ~= "missed" and L.mode ~= "waiting" then
					Change(L, "dropped", LOST)
				end
			elseif p.TapNoteScore == "TapNoteScore_Miss" and p.Notes and p.Notes[col] and L.mode == "waiting" then
				if p.Notes[col]:GetTapNoteType() == "TapNoteType_HoldHead" then Change(L, "missed", LOST) end
			end
			Apply(L)
		end,
	}
end

---------------------------------------------------------------------------------------------------
-- While drawing: which freeze is this, and which row does it have?
---------------------------------------------------------------------------------------------------
local function Visit(L, part, active, actor)
	local offset = ArrowEffects.GetYOffsetFromYPos(GAMESTATE:GetPlayerState(L.player), Column(L), actor:GetY())
	local g = L.group
	if not g or part == "Tail" or g.head or (g.tail and offset > g.tail + 0.5) then
		g = {}
		L.group = g
		if part == "Tail" and offset < 0 and not active then
			g.lost = true
			-- the current freeze has just gone past the step zone
			if L.tail and offset > L.tail + 2 * L.speed - 8 then
				L.fade = { from = L.from, t0 = L.t0 }
				g.row, g.new = L.row, true
				Reset(L)
			else
				local i = LostIndex(L, offset)
				g.row, g.index = LostRow(L, i), i
			end
		elseif active or not L.done then
			g.current, L.done = true, true
		end
	end
	if part == "Tail" then
		g.tail = offset
		if g.lost then L.newlost[#L.newlost + 1] = offset end
		if g.current then L.tail = offset end
	else
		g.head = true
	end

	if g.lost then
		SetRows(L.sprites.Inactive, g.new and L.inactive or LostRow(L, g.index + 1))
		return g.row
	end
	if not g.current then return WAITING end

	if active then
		L.seen = true
		if L.mode ~= "held" then Change(L, "held", HELD) end
	elseif L.mode == "held" then
		Change(L, "footoff", FOOTOFF)
	end
	SetRows(L.sprites.Inactive, WAITING)
	return L.row
end

local function Hook(L, part, state, draw)
	local active = state == "Active"
	return function(self)
		if not L.player then return end
		local parent = part == "Head" and self:GetParent() or self
		local row = Visit(L, part, active, parent)
		if draw then draw(row) end
	end
end

function Freeze.TailHook(L, state)
	return Def.ActorFrame { InitCommand = function(self) self:SetDrawFunction(Hook(L, "Tail", state)) end }
end

function Freeze.Head(L, state, path)
	local sprite
	return Def.ActorFrame {
		Def.ActorFrame {
			InitCommand = function(self)
				self:SetDrawFunction(Hook(L, "Head", state, function(row) SetRow(sprite, row) end))
			end,
		},
		Def.Sprite {
			Texture = path,
			InitCommand = function(self)
				sprite = self
				SetRow(self, state == "Active" and HELD or WAITING)
			end,
		},
	}
end

function Freeze.Part(L, state, path)
	return Def.Sprite {
		Texture = path,
		InitCommand = function(self)
			local list = L.sprites[state]
			list[#list + 1] = self
			SetRow(self, state == "Active" and HELD or WAITING)
		end,
	}
end

return Freeze
