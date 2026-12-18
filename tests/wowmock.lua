-- Small WoW Forever API mock for Reputator. Widgets accept only methods that
-- Blizzard documents for every client (methods.lua), so a typo fails the test.
-- MOCK.secret marks values the fake API hands out as "secret" (Forever).
unpack = unpack or table.unpack
local METHODS = METHODS
local M = {
    combat = false, messages = {}, events = {}, timers = {}, hooks = {}, postCalls = {}, filters = {},
    done = {}, log = {}, rep = {}, secret = {}, items = {}, questID = nil, selected = nil,
    race = 6, class = 1, classFile = "WARRIOR", level = 30, faction = "Horde",
}
MOCK = M

local special = {}
local meta = {
    __index = function(_, key)
        local impl = special[key]
        if impl then return impl end
        if METHODS[key] then return function() end end
        if type(key) == "string" and key:match("^%u") then
            error("unknown widget method '" .. key .. "'", 2)
        end
        return nil
    end,
}

local function NewWidget(kind, name, parent)
    return setmetatable({ __kind = kind, __name = name, __parent = parent, __scripts = {}, __hooks = {},
        __shown = kind ~= "Frame" or name == nil or true, __width = 100 }, meta)
end

function M.Fire(widget, script, ...)
    local fn = widget.__scripts[script]
    local r
    if fn then r = fn(widget, ...) end
    for _, h in ipairs(widget.__hooks[script] or {}) do h(widget, ...) end
    return r
end

function M.Event(event, ...)
    for _, frame in ipairs(M.events[event] or {}) do M.Fire(frame, "OnEvent", event, ...) end
end

-- Runs every pending C_Timer callback (and ones they add).
function M.RunTimers()
    while #M.timers > 0 do
        local t = table.remove(M.timers, 1)
        t()
    end
end

function special.SetScript(self, name, fn) self.__scripts[name] = fn end
function special.GetScript(self, name) return self.__scripts[name] end
function special.HookScript(self, name, fn)
    self.__hooks[name] = self.__hooks[name] or {}
    table.insert(self.__hooks[name], fn)
end
function special.Show(self) if not self.__shown then self.__shown = true M.Fire(self, "OnShow") end end
function special.Hide(self) if self.__shown then self.__shown = false M.Fire(self, "OnHide") end end
function special.SetShown(self, shown) if shown then special.Show(self) else special.Hide(self) end end
function special.IsShown(self) return self.__shown end
function special.CreateTexture(self) return NewWidget("Texture", nil, self) end
function special.CreateFontString(self)
    local fs = NewWidget("FontString", nil, self)
    self.__children = self.__children or {}
    table.insert(self.__children, fs)
    return fs
end
function special.SetText(self, text)
    assert(text == nil or type(text) == "string" or type(text) == "number", "SetText needs a string")
    self.__text = text
end
function special.GetText(self) return self.__text end
function special.SetWidth(self, w) self.__width = w end
function special.GetWidth(self) return self.__width end
function special.SetSize(self, w, h) self.__width, self.__height = w, h end
function special.SetHeight(self, h) self.__height = h end
function special.GetStringHeight() return 12 end
function special.GetFrameLevel() return 1 end
function special.SetPoint(self, point, rel) self.__point = { point, rel } end
function special.GetPoint() return "CENTER", UIParent, "CENTER", 40, -25 end
function special.RegisterEvent(self, event)
    M.events[event] = M.events[event] or {}
    table.insert(M.events[event], self)
end

function CreateFrame(kind, name, parent)
    local widget = NewWidget(kind, name, parent)
    -- Frames created by addons start shown; Reputator hides its own windows.
    if name then _G[name] = widget end
    return widget
end

UIParent = NewWidget("Frame", "UIParent")
QuestFrame = NewWidget("Frame", "QuestFrame")
QuestFrame.__shown = false
WorldMapFrame = NewWidget("Frame", "WorldMapFrame")
WorldMapFrame.__shown = false

DEFAULT_CHAT_FRAME = { AddMessage = function(_, msg) M.messages[#M.messages + 1] = msg end }
UISpecialFrames = {}
SlashCmdList = {}
for i, label in ipairs({ "Hated", "Hostile", "Unfriendly", "Neutral", "Friendly", "Honored", "Revered", "Exalted" }) do
    _G["FACTION_STANDING_LABEL" .. i] = label
end
FACTION_STANDING_INCREASED = "Reputation with %s increased by %d."
FACTION_STANDING_DECREASED = "Reputation with %s decreased by %d."
RAID_CLASS_COLORS = { WARRIOR = { colorStr = "ffc69b6d" }, MAGE = { colorStr = "ff3fc7eb" } }
Enum = { TooltipDataType = { Item = 0, Unit = 2 } }

function GetLocale() return M.locale end
function InCombatLockdown() return M.combat end
function strtrim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
function strsplit(sep, s)
    local out = {}
    for part in (s .. sep):gmatch("(.-)" .. sep:gsub("%p", "%%%0")) do out[#out + 1] = part end
    return unpack(out)
end
function time() return 1000 end
function issecretvalue(v) return M.secret[v] == true end
function hooksecurefunc(name, fn)
    M.hooks[name] = M.hooks[name] or {}
    table.insert(M.hooks[name], fn)
end
function M.CallHooked(name, ...)
    for _, fn in ipairs(M.hooks[name] or {}) do fn(...) end
end

C_Timer = { After = function(_, fn) M.timers[#M.timers + 1] = fn end }

function UnitRace() return "Race", "Race", M.race end
function UnitClass() return "Class", M.classFile, M.class end
function UnitLevel() return M.level end
function UnitFactionGroup() return M.faction end
function UnitName() return M.name or "Testchar" end
function UnitFullName() return M.name or "Testchar", "Realm" end
function GetRealmName() return "Realm" end
function UnitGUID(unit) return M.guid end

local FACTION_NAMES = { [81] = "Thunder Bluff", [76] = "Orgrimmar", [68] = "Undercity", [530] = "Darkspear Trolls",
    [67] = "Horde", [529] = "Argent Dawn", [72] = "Stormwind", [47] = "Ironforge", [69] = "Darnassus", [54] = "Gnomeregan",
    [469] = "Alliance", [576] = "Timbermaw Hold", [609] = "Cenarion Circle" }
local THRESH = { -42000, -6000, -3000, 0, 3000, 9000, 21000, 42000, 42999 }
C_Reputation = {
    GetFactionDataByID = function(id)
        local name = FACTION_NAMES[id]
        if not name then return nil end
        local value = M.rep[id] or 0
        local reaction = 1
        for i = 1, 8 do if value >= THRESH[i] then reaction = i end end
        return { factionID = id, name = name, reaction = reaction, currentStanding = value,
            currentReactionThreshold = THRESH[reaction], nextReactionThreshold = THRESH[reaction + 1] }
    end,
}
C_QuestLog = {
    IsQuestFlaggedCompleted = function(id) return M.done[id] == true end,
    GetLogIndexForQuestID = function(id) return M.log[id] end,
    GetSelectedQuest = function() return M.selected end,
}
function GetQuestID() return M.questID end
C_Item = { GetItemCount = function(id) return M.items[id] or 0 end }
C_Map = { GetAreaInfo = function(id) return "Area " .. id end }

-- Tooltip that records its lines.
local function NewTooltip()
    local t = { lines = {} }
    function t:AddLine(text) self.lines[#self.lines + 1] = text end
    function t:AddDoubleLine(a, b) self.lines[#self.lines + 1] = a .. " | " .. b end
    function t:SetOwner() self.lines = {} end
    function t:Show() end
    function t:Hide() end
    function t:GetUnit() return "Name", M.unit end
    function t:Text() return table.concat(self.lines, "\n") end
    return t
end
GameTooltip = NewTooltip()
ItemRefTooltip = NewTooltip()
TooltipDataProcessor = {
    AddTooltipPostCall = function(kind, fn)
        M.postCalls[kind] = M.postCalls[kind] or {}
        table.insert(M.postCalls[kind], fn)
    end,
}
function M.ShowItem(itemID)
    GameTooltip.lines = {}
    for _, fn in ipairs(M.postCalls[0] or {}) do fn(GameTooltip, { id = itemID }) end
    return GameTooltip:Text()
end
function M.ShowUnit(unit)
    GameTooltip.lines = {}
    M.unit = unit
    for _, fn in ipairs(M.postCalls[2] or {}) do fn(GameTooltip, {}) end
    return GameTooltip:Text()
end

ChatFrameUtil = {
    AddMessageEventFilter = function(event, fn) M.filters[event] = fn end,
}
-- QuestInfo_Display exists so Reputator can hook it.
function QuestInfo_Display(template) M.CallHooked("QuestInfo_Display", template) end
