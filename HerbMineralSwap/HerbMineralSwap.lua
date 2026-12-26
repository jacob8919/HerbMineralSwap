-- HerbMineralSwap
-- Alternates the minimap tracking between Find Herbs and Find Minerals.
-- Written for the 3.3.5a client (Interface 30300, Lua 5.1).
--
-- 3.3.5a only allows one tracking type at a time. SetTracking(id) is a plain
-- (unprotected) function there, so an addon may call it from a timer.

local HERBS_SPELL_ID = 2383
local MINERALS_SPELL_ID = 2580

-- Icon paths, used as a fallback when the tracking entry cannot be matched by
-- spell name.
local HERBS_TEXTURE = "interface\\icons\\inv_misc_flower_02"
local MINERALS_TEXTURE = "interface\\icons\\spell_nature_earthquake"

-- The two spells share a 1.5 second cooldown, so shorter intervals cannot work.
local MIN_INTERVAL = 2
local MAX_INTERVAL = 60
local CHECK_PERIOD = 0.2

local defaults = {
	enabled = true,
	interval = 4,
	movingOnly = true,
}

local db
local herbName, mineralName
local looting = false
local sinceSwap = 0
local sinceCheck = 0

local function Print(msg)
	DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99HerbMineralSwap|r: " .. msg)
end

local function ResolveSpellNames()
	herbName = GetSpellInfo(HERBS_SPELL_ID)
	mineralName = GetSpellInfo(MINERALS_SPELL_ID)
end

-- Returns the tracking ids of Find Herbs and Find Minerals (nil when the
-- character does not have one) and which of the two is active, if either.
local function FindTracking()
	local herbId, mineralId, active
	for id = 1, GetNumTrackingTypes() do
		local name, texture, isActive = GetTrackingInfo(id)
		local tex = type(texture) == "string" and texture:lower() or ""
		if (herbName and name == herbName) or tex == HERBS_TEXTURE then
			herbId = id
			if isActive then active = "herbs" end
		elseif (mineralName and name == mineralName) or tex == MINERALS_TEXTURE then
			mineralId = id
			if isActive then active = "minerals" end
		end
	end
	return herbId, mineralId, active
end

local function OnCooldown(spellName)
	if not spellName then return false end
	local start, duration = GetSpellCooldown(spellName)
	return start ~= nil and start > 0 and duration ~= nil and duration > 0
end

-- Returns nil when it is fine to switch, otherwise a short reason.
local function PauseReason()
	if UnitIsDeadOrGhost("player") then return "dead" end
	if UnitAffectingCombat("player") then return "in combat" end
	if UnitOnTaxi("player") then return "on a flight path" end
	if IsInInstance() then return "in an instance" end
	if looting then return "looting" end
	if UnitCastingInfo("player") or UnitChannelInfo("player") then return "casting" end
	if SpellIsTargeting() then return "choosing a spell target" end
	if UnitInVehicle and UnitInVehicle("player") then return "in a vehicle" end
	if db.movingOnly and GetUnitSpeed and GetUnitSpeed("player") == 0 then
		return "standing still"
	end
	if OnCooldown(herbName) or OnCooldown(mineralName) then return "tracking on cooldown" end
	return nil
end

local function Swap()
	local herbId, mineralId, active = FindTracking()
	if not herbId or not mineralId then return false end
	if active == "herbs" then
		SetTracking(mineralId)
	else
		SetTracking(herbId)
	end
	return true
end

local frame = CreateFrame("Frame")

local function OnUpdate(self, elapsed)
	sinceSwap = sinceSwap + elapsed
	sinceCheck = sinceCheck + elapsed
	if sinceCheck < CHECK_PERIOD then return end
	sinceCheck = 0
	if sinceSwap < db.interval then return end
	if PauseReason() then return end
	-- Reset even when the character lacks a tracking spell, so the tracking
	-- list is not rescanned five times a second.
	sinceSwap = 0
	Swap()
end

local function ApplyEnabled()
	if db.enabled then
		frame:SetScript("OnUpdate", OnUpdate)
	else
		frame:SetScript("OnUpdate", nil)
	end
end

frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("LOOT_OPENED")
frame:RegisterEvent("LOOT_CLOSED")
frame:SetScript("OnEvent", function(self, event, arg1)
	if event == "ADDON_LOADED" then
		if arg1 ~= "HerbMineralSwap" then return end
		if type(HerbMineralSwapDB) ~= "table" then HerbMineralSwapDB = {} end
		db = HerbMineralSwapDB
		for key, value in pairs(defaults) do
			if type(db[key]) ~= type(value) then db[key] = value end
		end
		if db.interval < MIN_INTERVAL then db.interval = MIN_INTERVAL end
		if db.interval > MAX_INTERVAL then db.interval = MAX_INTERVAL end
		self:UnregisterEvent("ADDON_LOADED")
	elseif event == "PLAYER_LOGIN" then
		ResolveSpellNames()
		ApplyEnabled()
	elseif event == "LOOT_OPENED" then
		looting = true
	elseif event == "LOOT_CLOSED" then
		looting = false
	end
end)

local function Status()
	Print((db.enabled and "|cff00ff00on|r" or "|cffff0000off|r")
		.. ", switching every " .. db.interval .. " seconds"
		.. (db.movingOnly and ", only while moving" or ", also while standing still"))
	local herbId, mineralId = FindTracking()
	if not herbId or not mineralId then
		local missing
		if not herbId and not mineralId then
			missing = "Find Herbs or Find Minerals"
		elseif not herbId then
			missing = "Find Herbs"
		else
			missing = "Find Minerals"
		end
		Print("this character does not have " .. missing .. ", so nothing is switched.")
	elseif db.enabled then
		local reason = PauseReason()
		if reason then Print("paused right now: " .. reason .. ".") end
	end
end

SLASH_HERBMINERALSWAP1 = "/hms"
SLASH_HERBMINERALSWAP2 = "/herbmineralswap"
SlashCmdList["HERBMINERALSWAP"] = function(msg)
	if not db then return end
	msg = (msg or ""):lower():match("^%s*(.-)%s*$")
	local number = tonumber(msg)
	if msg == "" or msg == "toggle" then
		db.enabled = not db.enabled
		ApplyEnabled()
		Status()
	elseif msg == "on" or msg == "off" then
		db.enabled = (msg == "on")
		ApplyEnabled()
		Status()
	elseif number then
		if number < MIN_INTERVAL or number > MAX_INTERVAL then
			Print("the interval must be between " .. MIN_INTERVAL .. " and " .. MAX_INTERVAL .. " seconds.")
		else
			db.interval = number
			Status()
		end
	elseif msg == "moving" then
		db.movingOnly = not db.movingOnly
		Status()
	elseif msg == "status" then
		Status()
	else
		Print("commands:")
		Print("/hms - turn switching on or off")
		Print("/hms <seconds> - time between switches (" .. MIN_INTERVAL .. " to " .. MAX_INTERVAL .. ")")
		Print("/hms moving - switch only while moving, or also while standing still")
		Print("/hms status - show the settings and why it is paused")
	end
end
