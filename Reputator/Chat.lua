local _, ns = ...
local L = ns.L

-- Appends your standing to the game's own reputation lines in chat:
--   "Reputation with Thunder Bluff increased by 250. (Friendly 3200/6000)"
-- Only changes how the line looks on your screen; nothing is sent anywhere.
-- Can be turned off with /reputator chat off.

local patterns

local function ToPattern(s)
    -- Placeholders first (also "%1$s" style), then escape everything else.
    s = s:gsub("%%%d?%$?s", "\001"):gsub("%%%d?%$?d", "\002"):gsub("%%%.?%d?f", "\003")
    s = s:gsub("([%%%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")
    s = s:gsub("\001", "(.+)"):gsub("\002", "%%d+"):gsub("\003", "[%%d%%.]+")
    return "^" .. s
end

local function Patterns()
    if patterns then return patterns end
    patterns = {}
    for _, key in ipairs({ "FACTION_STANDING_INCREASED", "FACTION_STANDING_DECREASED",
            "FACTION_STANDING_INCREASED_BONUS", "FACTION_STANDING_INCREASED_ACH_BONUS",
            "FACTION_STANDING_INCREASED_DOUBLE_BONUS", "FACTION_STANDING_INCREASED_ACCOUNT_WIDE",
            "FACTION_STANDING_DECREASED_ACCOUNT_WIDE" }) do
        local s = _G[key]
        if type(s) == "string" then patterns[#patterns + 1] = ToPattern(s) end
    end
    return patterns
end
ns.ChatPatterns = Patterns

local byName
local function FactionByName(name)
    if not byName then
        byName = {}
        for _, factionID in ipairs(ns.Index().factions) do
            local n = ns.FactionInfo(factionID)
            if n then byName[n] = factionID end
        end
    end
    local id = byName[name]
    if not id then byName = nil end -- names can appear later (newly met factions)
    return id
end

function ns.StandingSuffix(factionID)
    local _, reaction, value, bottom, top = ns.FactionInfo(factionID)
    if not (reaction and value and bottom and top) then return nil end
    local text
    if top > bottom and reaction < 8 then
        text = L.CHAT_STANDING:format(ns.StandingLabel(reaction), math.floor(value - bottom), top - bottom)
    else
        text = ns.StandingLabel(reaction)
    end
    return " |cff" .. ns.StandingColor(reaction) .. "(" .. text .. ")|r"
end

local function Filter(_, _, msg, ...)
    if not ReputatorDB or not ReputatorDB.chat then return false end
    if type(msg) ~= "string" or not ns.NotSecret(msg) then return false end
    for _, pattern in ipairs(Patterns()) do
        local name = msg:match(pattern)
        if name then
            local factionID = FactionByName(name)
            local suffix = factionID and ns.StandingSuffix(factionID)
            if suffix then return false, msg .. suffix, ... end
            return false
        end
    end
    return false
end
ns.ChatFilter = Filter

function ns.SetupChat()
    local add = (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter) or ChatFrame_AddMessageEventFilter
    if add then add("CHAT_MSG_COMBAT_FACTION_CHANGE", Filter) end
end
