-- DDR WORLD noteskin (textures and colours taken from the game data).
-- Like the game, everything is drawn facing LEFT and rotated per lane.
-- Freeze bodies/tails and shock arrows have their own art per lane.

local skin = {}

local Rotate = { Left = 0, Down = -90, Up = 90, Right = 180, UpLeft = 45, UpRight = 135 }

-- One left-facing piece that is rotated into the lane.
local Rotated = {
	["Receptor"] = true, ["Flash"] = true,
	["Tap Note"] = true, ["Tap Fake"] = true, ["Tap Lift"] = true,
	["Hold Head Active"] = true, ["Hold Head Inactive"] = true,
	["Roll Head Active"] = true, ["Roll Head Inactive"] = true,
}

-- One file that sorts out the lanes by itself.
local Shared = { ["Tap Mine"] = true, ["Explosion"] = true }

-- Parts DDR does not have.
local Blank = {
	["Hold Topcap Active"] = true, ["Hold Topcap Inactive"] = true,
	["Roll Topcap Active"] = true, ["Roll Topcap Inactive"] = true,
	["Hold Explosion"] = true, ["Roll Explosion"] = true,
}

local function LoadLua(name, ...)
	return assert(loadfile(NOTESKIN:GetPath("Fallback", name)))(...)
end

local function IsReverse()
	local pn = Var "Player"
	if not pn then return false end
	local ok, rev = pcall(function()
		return GAMESTATE:GetPlayerState(pn):GetPlayerOptions("ModsLevel_Preferred"):Reverse()
	end)
	return ok and type(rev) == "number" and rev > 0.5
end

local Freeze, Arrow
local lanes = {}

function skin.Load()
	local button = Var "Button"
	local element = Var "Element"

	if Blank[element] then
		if Var "SpriteOnly" then
			return Def.Sprite { Texture = NOTESKIN:GetPath("", "_blank") }
		end
		return Def.Actor {}
	end

	Freeze = Freeze or LoadLua("Freeze")
	Arrow = Arrow or LoadLua("Arrow", LoadLua("Colors"), LoadLua("Boxes"))

	-- Everything that belongs to one lane of one player shares a freeze tracker.
	-- StepMania loads the tap note first, so that starts a new one.
	local key = tostring(Var "Player") .. tostring(Var "Controller") .. button
	if element == "Tap Note" or not lanes[key] then
		lanes[key] = Freeze.NewLane(Var "Player", Var "Controller", button)
	end
	local lane = lanes[key]

	local kind, part, state = string.match(element, "^(%a+) (%a+) (%a+)$")
	if part == "Tail" then return Freeze.TailHook(lane, state) end

	local reverse = IsReverse()
	local actor
	if part == "Head" then
		actor = Freeze.Head(lane, state, NOTESKIN:GetPath("Left", kind .. " Head"),
			NOTESKIN:GetPath("_left", string.lower(kind) .. " arrows"))
	elseif part then
		-- Freeze bodies and tails. With reverse scroll the game flips them upside down and
		-- swaps the Up and Down art, so that the pattern still points the right way.
		local file = button
		if button == "UpLeft" or button == "UpRight" then file = "Up" end
		if reverse then
			if file == "Up" then file = "Down" elseif file == "Down" then file = "Up" end
		end
		-- StepMania's tail drawing error (see metrics.ini) is different with reverse scroll.
		local name = kind .. " " .. part
		if reverse and string.lower(part) == "bottomcap" then name = "Reverse " .. name end
		return Freeze.Part(lane, state, NOTESKIN:GetPath(file, name))
	elseif element == "Tap Note" or element == "Tap Fake" then
		actor = Arrow(Var "Player")
	else
		local path = NOTESKIN:GetPath(Shared[element] and "Fallback" or Rotated[element] and "Left" or button, element)
		if string.lower(string.sub(path, -4)) == ".lua" then
			actor = assert(loadfile(path))(reverse)
		else
			actor = Def.Sprite { Texture = path }
		end
		if element == "Receptor" then actor[#actor + 1] = Freeze.Ticker(lane) end
	end

	if Rotated[element] then
		actor.BaseRotationZ = Rotate[button] or 0
		-- Reverse scroll mirrors the art (visible on the designs that are not symmetrical).
		if reverse then actor.BaseZoomY = -1 end
	end
	return actor
end

return skin
