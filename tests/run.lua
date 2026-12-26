-- Runs HerbMineralSwap.lua against a small mock of the 3.3.5a addon API.
-- Usage, from the repository root:  lua5.1 tests/run.lua

local now = 0
local state
local tracking
local setCalls
local chat = {}
local frames = {}

local function reset()
	now = 0
	state = {
		dead = false, combat = false, taxi = false, instance = false,
		casting = false, channeling = false, targeting = false,
		vehicle = false, speed = 7,
	}
	tracking = {
		{ name = "Find Fish", texture = "Interface\\Icons\\INV_Misc_Fish_02", active = nil },
		{ name = "Find Herbs", texture = "Interface\\Icons\\INV_Misc_Flower_02", active = nil },
		{ name = "Find Minerals", texture = "Interface\\Icons\\Spell_Nature_Earthquake", active = nil },
	}
	setCalls = {}
end
reset()

local cooldownStart = {}

DEFAULT_CHAT_FRAME = { AddMessage = function(_, msg) chat[#chat + 1] = msg end }
SlashCmdList = {}

function CreateFrame()
	local f = { scripts = {}, events = {} }
	function f:SetScript(name, fn) self.scripts[name] = fn end
	function f:RegisterEvent(e) self.events[e] = true end
	function f:UnregisterEvent(e) self.events[e] = nil end
	frames[#frames + 1] = f
	return f
end

function GetSpellInfo(id)
	if id == 2383 then return "Find Herbs" end
	if id == 2580 then return "Find Minerals" end
end
function GetNumTrackingTypes() return #tracking end
function GetTrackingInfo(id)
	local t = tracking[id]
	return t.name, t.texture, t.active, "spell"
end
function SetTracking(id)
	assert(tracking[id], "SetTracking called with a bad id")
	-- Like the real client, the cast fails while the shared cooldown runs.
	assert(not (cooldownStart.t and now - cooldownStart.t < 1.5), "SetTracking called during the cooldown")
	for i, t in ipairs(tracking) do t.active = (i == id) and 1 or nil end
	cooldownStart.t = now
	setCalls[#setCalls + 1] = { time = now, name = tracking[id].name }
end
function GetSpellCooldown()
	if cooldownStart.t and now - cooldownStart.t < 1.5 then return cooldownStart.t, 1.5, 1 end
	return 0, 0, 1
end
function UnitIsDeadOrGhost() return state.dead and 1 or nil end
function UnitAffectingCombat() return state.combat and 1 or nil end
function UnitOnTaxi() return state.taxi and 1 or nil end
function IsInInstance() if state.instance then return 1, "party" end return nil, "none" end
function UnitCastingInfo() return state.casting and "Herb Gathering" or nil end
function UnitChannelInfo() return state.channeling and "Fishing" or nil end
function SpellIsTargeting() return state.targeting and 1 or nil end
function UnitInVehicle() return state.vehicle and 1 or nil end
function GetUnitSpeed() return state.speed end

local frame
local function load()
	frames = {}
	cooldownStart.t = nil
	dofile("HerbMineralSwap/HerbMineralSwap.lua")
	frame = frames[1]
	frame.scripts.OnEvent(frame, "ADDON_LOADED", "SomeOtherAddon")
	frame.scripts.OnEvent(frame, "ADDON_LOADED", "HerbMineralSwap")
	frame.scripts.OnEvent(frame, "PLAYER_LOGIN")
end

-- Advances the clock in 50 ms frames, as the game would.
local function run(seconds)
	local steps = math.floor(seconds / 0.05 + 0.5)
	for _ = 1, steps do
		now = now + 0.05
		local onUpdate = frame.scripts.OnUpdate
		if onUpdate then onUpdate(frame, 0.05) end
	end
end

local failures, count = 0, 0
local function check(cond, label)
	count = count + 1
	if cond then
		print("ok   - " .. label)
	else
		failures = failures + 1
		print("FAIL - " .. label)
	end
end
local function names()
	local out = {}
	for i, c in ipairs(setCalls) do out[i] = c.name end
	return table.concat(out, ",")
end

-- 1. Default behaviour: alternates every 4 seconds while moving.
reset(); HerbMineralSwapDB = nil; load()
check(HerbMineralSwapDB.enabled == true and HerbMineralSwapDB.interval == 4
	and HerbMineralSwapDB.movingOnly == true, "defaults are written to the saved variables")
run(17)
check(names() == "Find Herbs,Find Minerals,Find Herbs,Find Minerals", "alternates herbs and minerals: " .. names())
local gapsOk = true
for i = 2, #setCalls do
	local gap = setCalls[i].time - setCalls[i - 1].time
	if gap < 3.9 or gap > 4.3 then gapsOk = false end
end
check(gapsOk, "switches are about 4 seconds apart")

-- 2. Starts from the opposite of what is already active.
reset(); load(); tracking[2].active = 1
run(4.5)
check(names() == "Find Minerals", "with herbs active the first switch goes to minerals")

-- 3. Each pause condition blocks switching, and switching resumes afterwards.
for _, key in ipairs({ "dead", "combat", "taxi", "instance", "casting", "channeling", "targeting", "vehicle" }) do
	reset(); load(); state[key] = true
	run(12)
	local blocked = #setCalls == 0
	state[key] = false
	run(1)
	check(blocked and #setCalls == 1, "paused while " .. key .. ", resumes afterwards")
end

-- 4. Looting pauses between LOOT_OPENED and LOOT_CLOSED.
reset(); load()
frame.scripts.OnEvent(frame, "LOOT_OPENED")
run(12)
local blocked = #setCalls == 0
frame.scripts.OnEvent(frame, "LOOT_CLOSED")
run(1)
check(blocked and #setCalls == 1, "paused while looting, resumes afterwards")

-- 5. Standing still pauses by default; "/hms moving" lifts that.
reset(); load(); state.speed = 0
run(12)
check(#setCalls == 0, "paused while standing still")
SlashCmdList["HERBMINERALSWAP"]("moving")
run(1)
check(#setCalls == 1 and HerbMineralSwapDB.movingOnly == false, "/hms moving allows switching while standing still")
SlashCmdList["HERBMINERALSWAP"]("moving")

-- 6. Never calls SetTracking during the shared cooldown (the mock asserts).
reset(); load()
SlashCmdList["HERBMINERALSWAP"]("2")
check(HerbMineralSwapDB.interval == 2, "/hms 2 sets the interval")
run(1)
tracking[1].active = 1; tracking[2].active = nil; tracking[3].active = nil
cooldownStart.t = now -- the player just changed tracking by hand
run(10)
check(#setCalls >= 4, "runs at a 2 second interval without hitting the cooldown")

-- 7. Interval limits.
SlashCmdList["HERBMINERALSWAP"]("1")
check(HerbMineralSwapDB.interval == 2, "/hms 1 is rejected")
SlashCmdList["HERBMINERALSWAP"]("61")
check(HerbMineralSwapDB.interval == 2, "/hms 61 is rejected")
SlashCmdList["HERBMINERALSWAP"](" 5 ")
check(HerbMineralSwapDB.interval == 5, "/hms 5 with spaces is accepted")
SlashCmdList["HERBMINERALSWAP"]("4")

-- 8. Toggling off stops switching; on resumes.
reset(); load()
SlashCmdList["HERBMINERALSWAP"]("")
check(HerbMineralSwapDB.enabled == false, "/hms turns it off")
run(12)
check(#setCalls == 0, "no switching while off")
SlashCmdList["HERBMINERALSWAP"]("on")
run(5)
check(#setCalls == 1, "switching resumes after /hms on")

-- 9. A character with only one of the two spells is left alone.
reset(); load(); table.remove(tracking, 3); tracking[1].active = 1
run(20)
check(#setCalls == 0 and tracking[1].active == 1, "does nothing without Find Minerals")
chat = {}
SlashCmdList["HERBMINERALSWAP"]("status")
check(table.concat(chat, "\n"):find("does not have Find Minerals", 1, true) ~= nil, "status explains the missing spell")

-- 10. Falls back to the icon when the names do not match (other locales).
reset()
tracking[2].name = "Kräutersuche"; tracking[3].name = "Mineraliensuche"
load()
run(9)
check(names() == "Find Herbs,Find Minerals" or names() == "Kräutersuche,Mineraliensuche",
	"matches by icon when the spell names differ: " .. names())

-- 11. Bad saved variables are repaired.
reset(); HerbMineralSwapDB = { enabled = "yes", interval = 900 }; load()
check(HerbMineralSwapDB.enabled == true and HerbMineralSwapDB.interval == 60
	and HerbMineralSwapDB.movingOnly == true, "invalid saved settings are repaired")
HerbMineralSwapDB = nil

print(string.format("\n%d checks, %d failed", count, failures))
os.exit(failures == 0 and 0 or 1)
