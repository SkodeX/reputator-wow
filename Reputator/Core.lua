local ADDON, ns = ...
local L = ns.L

-- Reputator only reads and shows. It never accepts, turns in or picks quests,
-- never targets, never writes to chat in the player's name.

------------------------------------------------------------------------
-- Quest record access (layout: see Data.lua header)
------------------------------------------------------------------------
local Q = ns.QUESTS
local F_NAME, F_LEVEL, F_MIN, F_RACES, F_CLASSES, F_ZONE, F_REPEAT, F_REP,
      F_START, F_END, F_ITEMS, F_STARTITEM, F_PREONE, F_PREALL, F_EXCL,
      F_MINREP, F_MAXREP, F_STARTOBJ, F_ENDOBJ = 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19
ns.F = {
    NAME = F_NAME, LEVEL = F_LEVEL, MIN = F_MIN, RACES = F_RACES, CLASSES = F_CLASSES, ZONE = F_ZONE,
    REPEAT = F_REPEAT, REP = F_REP, START = F_START, END = F_END, ITEMS = F_ITEMS, STARTITEM = F_STARTITEM,
    PREONE = F_PREONE, PREALL = F_PREALL, EXCL = F_EXCL, MINREP = F_MINREP, MAXREP = F_MAXREP,
    STARTOBJ = F_STARTOBJ, ENDOBJ = F_ENDOBJ,
}

------------------------------------------------------------------------
-- Factions
------------------------------------------------------------------------
-- English fallback names, used only when the game has no name for an ID.
local FALLBACK_NAMES = {
    [21] = "Booty Bay", [47] = "Ironforge", [54] = "Gnomeregan", [59] = "Thorium Brotherhood",
    [67] = "Horde", [68] = "Undercity", [69] = "Darnassus", [70] = "Syndicate", [72] = "Stormwind",
    [76] = "Orgrimmar", [81] = "Thunder Bluff", [87] = "Bloodsail Buccaneers", [92] = "Gelkis Clan Centaur",
    [93] = "Magram Clan Centaur", [169] = "Steamwheedle Cartel", [270] = "Zandalar Tribe", [349] = "Ravenholdt",
    [369] = "Gadgetzan", [469] = "Alliance", [470] = "Ratchet", [471] = "Wildhammer Clan",
    [509] = "The League of Arathor", [510] = "The Defilers", [529] = "Argent Dawn", [530] = "Darkspear Trolls",
    [576] = "Timbermaw Hold", [577] = "Everlook", [589] = "Wintersaber Trainers", [609] = "Cenarion Circle",
    [630] = "Exodar", [729] = "Frostwolf Clan", [730] = "Stormpike Guard", [749] = "Hydraxian Waterlords",
    [809] = "Shen'dralar", [889] = "Warsong Outriders", [890] = "Silverwing Sentinels", [909] = "Darkmoon Faire",
    [910] = "Brood of Nozdormu",
}

-- Absolute reputation where each standing starts (Hated .. Exalted).
local THRESHOLDS = { -42000, -6000, -3000, 0, 3000, 9000, 21000, 42000 }
ns.THRESHOLDS = THRESHOLDS

local function NotSecret(v)
    return not (issecretvalue and issecretvalue(v))
end
ns.NotSecret = NotSecret

-- Returns name, standing (1-8), value (absolute), bottom, top or nil.
function ns.FactionInfo(factionID)
    local name, reaction, value, bottom, top
    if C_Reputation and C_Reputation.GetFactionDataByID then
        local d = C_Reputation.GetFactionDataByID(factionID)
        if d and NotSecret(d.name) and NotSecret(d.currentStanding) then
            name, reaction, value = d.name, d.reaction, d.currentStanding
            bottom, top = d.currentReactionThreshold, d.nextReactionThreshold
        end
    elseif GetFactionInfoByID then
        local n, _, standing, b, t, v = GetFactionInfoByID(factionID)
        name, reaction, value, bottom, top = n, standing, v, b, t
    end
    if name == "" then name = nil end
    return name, reaction, value, bottom, top
end

function ns.FactionName(factionID)
    local name = ns.FactionInfo(factionID)
    return name or FALLBACK_NAMES[factionID] or ("#" .. factionID)
end

function ns.StandingLabel(reaction)
    return reaction and (_G["FACTION_STANDING_LABEL" .. reaction] or tostring(reaction)) or "?"
end

function ns.StandingForValue(value)
    local standing = 1
    for i, t in ipairs(THRESHOLDS) do if value >= t then standing = i end end
    return standing
end

-- Colors per standing, like the game's reputation bars.
local STANDING_COLORS = {
    "cc2222", "ff0000", "ee6622", "ffff00", "00ff00", "00ff88", "00ffcc", "00ffff",
}
function ns.StandingColor(reaction)
    return STANDING_COLORS[reaction or 4] or "ffffff"
end

-- Rewards can be fractional in the data (Forever shares part of a city's
-- reputation with the other cities); the game rounds them.
function ns.FormatAmount(v)
    local n = math.floor(math.abs(v) + 0.5)
    local s = tostring(n)
    if n >= 1000 then s = s:sub(1, -4) .. "." .. s:sub(-3) end
    return (v < 0 and "-" or "+") .. s
end

------------------------------------------------------------------------
-- Player
------------------------------------------------------------------------
-- Race masks use the PlayableRaceBit of each race (Forever's Skyborne races
-- sit on bits 32 and 33), class masks 2^(classID-1). Plain arithmetic instead
-- of the bit library, which only knows 32 bits.
local RACE_MASK = {
    [1] = 1, [2] = 2, [3] = 4, [4] = 8, [5] = 16, [6] = 32, [7] = 64, [8] = 128,
    [9] = 256, [10] = 512, [11] = 1024, [22] = 2097152, [24] = 8388608,
    [25] = 16777216, [26] = 33554432, [95] = 4294967296, [96] = 8589934592,
}
ns.RACE_MASK = RACE_MASK

local function HasBit(mask, bit)
    if not mask or mask == 0 then return true end
    if not bit then return false end
    return (mask % (bit * 2)) >= bit
end
ns.HasBit = HasBit

function ns.PlayerKey()
    local name, realm = UnitFullName("player")
    realm = (realm and realm ~= "") and realm or (GetRealmName and GetRealmName()) or "?"
    return (name or "?") .. "-" .. realm
end

local player = {}
ns.player = player

local function ReadPlayer()
    local _, _, raceID = UnitRace("player")
    local _, classFile, classID = UnitClass("player")
    player.raceBit = RACE_MASK[raceID]
    player.classBit = classID and 2 ^ (classID - 1)
    player.classFile = classFile
    player.level = UnitLevel("player") or 1
    player.faction = UnitFactionGroup("player")
end

-- Can this race/class ever do the quest? char defaults to the current one.
function ns.IsForChar(id, char)
    local q = Q[id]
    if not q then return false end
    char = char or player
    return HasBit(q[F_RACES], char.raceBit) and HasBit(q[F_CLASSES], char.classBit)
end

------------------------------------------------------------------------
-- Quest state for the current character
------------------------------------------------------------------------
local function IsDone(id)
    if C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted then
        local done = C_QuestLog.IsQuestFlaggedCompleted(id)
        if NotSecret(done) then return done and true or false end
        return false
    end
    return IsQuestFlaggedCompleted and IsQuestFlaggedCompleted(id) or false
end
ns.IsDone = IsDone

local function InLog(id)
    if C_QuestLog and C_QuestLog.GetLogIndexForQuestID then
        local index = C_QuestLog.GetLogIndexForQuestID(id)
        return NotSecret(index) and index ~= nil
    end
    return false
end
ns.InLog = InLog

-- States, best first for sorting.
ns.STATE = { ACTIVE = 1, OPEN = 2, LATER = 3, LOCKED = 4, DONE = 5, BLOCKED = 6, OTHER = 7 }
local STATE = ns.STATE

local function RepValue(factionID)
    local _, _, value = ns.FactionInfo(factionID)
    return value or 0
end

-- Returns state and, for LATER/LOCKED/BLOCKED, a short reason text.
function ns.QuestState(id)
    local q = Q[id]
    if not q then return STATE.OTHER end
    if not ns.IsForChar(id) then return STATE.OTHER end
    if InLog(id) then return STATE.ACTIVE end
    if not q[F_REPEAT] and IsDone(id) then return STATE.DONE end
    if q[F_EXCL] then
        for _, other in ipairs(q[F_EXCL]) do
            if IsDone(other) or InLog(other) then return STATE.BLOCKED, L.BLOCKED end
        end
    end
    if q[F_MAXREP] and RepValue(q[F_MAXREP][1]) >= q[F_MAXREP][2] then
        return STATE.BLOCKED, L.REP_TOO_HIGH:format(ns.StandingLabel(ns.StandingForValue(q[F_MAXREP][2])))
    end
    if q[F_PREALL] then
        for _, pre in ipairs(q[F_PREALL]) do
            if not IsDone(pre) then return STATE.LOCKED, L.LOCKED end
        end
    end
    if q[F_PREONE] then
        local any = false
        for _, pre in ipairs(q[F_PREONE]) do
            if IsDone(pre) then any = true break end
        end
        if not any then return STATE.LOCKED, L.LOCKED end
    end
    if q[F_MINREP] and RepValue(q[F_MINREP][1]) < q[F_MINREP][2] then
        return STATE.LOCKED, L.REP_NEEDED:format(ns.StandingLabel(ns.StandingForValue(q[F_MINREP][2])), ns.FactionName(q[F_MINREP][1]))
    end
    if (q[F_MIN] or 0) > (player.level or 1) then
        return STATE.LATER, L.LATER:format(q[F_MIN])
    end
    return STATE.OPEN
end

function ns.StateText(state, reason)
    if reason then return reason end
    if state == STATE.ACTIVE then return L.ACTIVE end
    if state == STATE.OPEN then return L.OPEN end
    if state == STATE.DONE then return L.DONE end
    return ""
end

ns.STATE_COLORS = {
    [STATE.ACTIVE] = "ffd100", [STATE.OPEN] = "ffffff", [STATE.LATER] = "a0a0a0",
    [STATE.LOCKED] = "a0a0a0", [STATE.DONE] = "40c040", [STATE.BLOCKED] = "806060", [STATE.OTHER] = "606060",
}

-- Reputation a quest gives to one faction, or nil.
function ns.QuestRepFor(id, factionID)
    local rep = Q[id] and Q[id][F_REP]
    if not rep then return nil end
    for i = 1, #rep, 2 do
        if rep[i] == factionID then return rep[i + 1] end
    end
end

------------------------------------------------------------------------
-- Indexes, built once on first use
------------------------------------------------------------------------
local index
function ns.Index()
    if index then return index end
    index = { byFaction = {}, byStartNpc = {}, byEndNpc = {}, byItem = {}, byStartItem = {}, factions = {} }
    local function add(t, key, id)
        local list = t[key]
        if not list then list = {} t[key] = list end
        list[#list + 1] = id
    end
    for id, q in pairs(Q) do
        local rep = q[F_REP]
        for i = 1, #rep, 2 do add(index.byFaction, rep[i], id) end
        for _, n in ipairs(q[F_START] or {}) do add(index.byStartNpc, n, id) end
        for _, n in ipairs(q[F_END] or {}) do add(index.byEndNpc, n, id) end
        for _, item in ipairs(q[F_ITEMS] or {}) do add(index.byItem, item, id) end
        for _, item in ipairs(q[F_STARTITEM] or {}) do add(index.byStartItem, item, id) end
    end
    for factionID in pairs(index.byFaction) do index.factions[#index.factions + 1] = factionID end
    return index
end

-- Sum of reputation still to get from one-time quests, repeatable count,
-- reputation already earned from quests. Quests that exclude each other
-- count once.
local summaryCache = {}
function ns.ClearCache() summaryCache = {} end

function ns.FactionSummary(factionID)
    local cached = summaryCache[factionID]
    if cached then return cached[1], cached[2], cached[3] end
    local open, done, repeats = 0, 0, 0
    local counted = {}
    for _, id in ipairs(ns.Index().byFaction[factionID] or {}) do
        local q = Q[id]
        local amount = ns.QuestRepFor(id, factionID) or 0
        if ns.IsForChar(id) then
            if q[F_REPEAT] then
                repeats = repeats + 1
            else
                local state = ns.QuestState(id)
                if state == STATE.DONE then
                    done = done + amount
                elseif state ~= STATE.BLOCKED and state ~= STATE.OTHER and amount > 0 then
                    local twin = false
                    for _, other in ipairs(q[F_EXCL] or {}) do
                        if counted[other] then twin = true break end
                    end
                    if not twin then
                        open = open + amount
                        counted[id] = true
                    end
                end
            end
        end
    end
    summaryCache[factionID] = { open, done, repeats }
    return open, done, repeats
end

-- Factions the current character can earn something with through quests.
function ns.RelevantFactions(all)
    local list = {}
    for _, factionID in ipairs(ns.Index().factions) do
        local useful = all
        if not useful then
            for _, id in ipairs(ns.Index().byFaction[factionID]) do
                if ns.IsForChar(id) and (ns.QuestRepFor(id, factionID) or 0) > 0 then useful = true break end
            end
        end
        if useful then list[#list + 1] = factionID end
    end
    table.sort(list, function(a, b) return ns.FactionName(a) < ns.FactionName(b) end)
    return list
end

------------------------------------------------------------------------
-- Saved characters (for alt overviews)
------------------------------------------------------------------------
local function SaveCharacter()
    if not ReputatorDB then return end
    local key = ns.PlayerKey()
    local c = ReputatorDB.chars[key] or {}
    ReputatorDB.chars[key] = c
    c.name = UnitName("player")
    c.class = player.classFile
    c.raceBit = player.raceBit
    c.classBit = player.classBit
    c.level = player.level
    c.faction = player.faction
    c.rep = {}
    for _, factionID in ipairs(ns.Index().factions) do
        local name, _, value = ns.FactionInfo(factionID)
        if name and value then c.rep[factionID] = value end
    end
    -- Only quests Reputator knows, kept as a list to stay small.
    local done = {}
    for id, q in pairs(Q) do
        if not q[F_REPEAT] and IsDone(id) then done[#done + 1] = id end
    end
    table.sort(done)
    c.done = done
    c.updated = time()
end
ns.SaveCharacter = SaveCharacter

-- Other characters (not the current one), sorted by name.
function ns.Alts()
    local list, me = {}, ns.PlayerKey()
    for key, c in pairs(ReputatorDB and ReputatorDB.chars or {}) do
        if key ~= me then list[#list + 1] = c end
    end
    table.sort(list, function(a, b) return (a.name or "") < (b.name or "") end)
    return list
end

-- Names of saved alts that finished a quest.
function ns.AltsWhoDid(id)
    local names = {}
    for _, c in ipairs(ns.Alts()) do
        for _, done in ipairs(c.done or {}) do
            if done == id then names[#names + 1] = c.name break end
            if done > id then break end
        end
    end
    return names
end

------------------------------------------------------------------------
-- Session gains
------------------------------------------------------------------------
ns.session = {}
local lastValues = {}

local function TrackGains()
    for _, factionID in ipairs(ns.Index().factions) do
        local _, _, value = ns.FactionInfo(factionID)
        if value then
            local before = lastValues[factionID]
            if before and value ~= before then
                ns.session[factionID] = (ns.session[factionID] or 0) + (value - before)
            end
            lastValues[factionID] = value
        end
    end
end

------------------------------------------------------------------------
-- Events
------------------------------------------------------------------------
local listeners = {}
function ns.OnChange(fn) listeners[#listeners + 1] = fn end
local function Changed()
    ns.ClearCache()
    for _, fn in ipairs(listeners) do fn() end
end

local frame = CreateFrame("Frame")
ns.eventFrame = frame
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("PLAYER_LOGOUT")
frame:RegisterEvent("UPDATE_FACTION")
frame:RegisterEvent("QUEST_TURNED_IN")
frame:RegisterEvent("QUEST_LOG_UPDATE")
frame:RegisterEvent("PLAYER_LEVEL_UP")

-- QUEST_LOG_UPDATE and UPDATE_FACTION can fire in bursts: refresh at most
-- every half second.
local pending = false
local function Throttled()
    if pending then return end
    pending = true
    C_Timer.After(0.5, function()
        pending = false
        TrackGains()
        Changed()
    end)
end

frame:SetScript("OnEvent", function(_, event, arg1, arg2)
    if event == "ADDON_LOADED" and arg1 == ADDON then
        ReputatorDB = ReputatorDB or {}
        ReputatorDB.chars = ReputatorDB.chars or {}
        if ReputatorDB.chat == nil then ReputatorDB.chat = true end
        if ReputatorDB.lang then ns.SetLanguage(ReputatorDB.lang) end
    elseif event == "PLAYER_LOGIN" then
        ReadPlayer()
        TrackGains()
        -- Saving checks every quest once; do it after the login rush.
        C_Timer.After(5, SaveCharacter)
        if ns.OnLogin then ns.OnLogin() end
    elseif event == "PLAYER_LOGOUT" then
        SaveCharacter()
    elseif event == "PLAYER_LEVEL_UP" then
        player.level = arg1 or UnitLevel("player")
        ns.ClearCache()
        Throttled()
    elseif event == "QUEST_TURNED_IN" then
        -- Remember right away, the flag can lag behind this event.
        local c = ReputatorDB and ReputatorDB.chars[ns.PlayerKey()]
        if c and c.done and Q[arg1] and not Q[arg1][F_REPEAT] then
            local found = false
            for _, id in ipairs(c.done) do if id == arg1 then found = true break end end
            if not found then c.done[#c.done + 1] = arg1 table.sort(c.done) end
        end
        Throttled()
    else
        Throttled()
    end
end)

------------------------------------------------------------------------
-- Slash command
------------------------------------------------------------------------
local function Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cff66bbff" .. L.TITLE .. ":|r " .. msg)
end
ns.Print = Print

SLASH_REPUTATOR1 = "/reputator"
SLASH_REPUTATOR2 = "/ruf"
SlashCmdList.REPUTATOR = function(msg)
    msg = strtrim((msg or ""):lower())
    local cmd, arg = msg:match("^(%S*)%s*(.-)$")
    if cmd == "" then
        ns.ToggleWindow()
    elseif cmd == "chat" then
        if arg == "" then ReputatorDB.chat = not ReputatorDB.chat
        else ReputatorDB.chat = (arg == "on" or arg == "an") end
        Print(ReputatorDB.chat and L.CHAT_ON or L.CHAT_OFF)
    elseif cmd == "lang" and (arg == "de" or arg == "en") then
        ReputatorDB.lang = arg
        ns.SetLanguage(arg)
        Print(L.LANG)
    elseif cmd == "reset" then
        ReputatorDB.point = nil
        if ns.ResetWindow then ns.ResetWindow() end
        Print(L.RESET)
    else
        Print(L.USAGE)
    end
end

-- Addon compartment (the addon button on the minimap) calls this.
function Reputator_OnAddonCompartmentClick()
    ns.ToggleWindow()
end
