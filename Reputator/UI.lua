local _, ns = ...
local L = ns.L
local F, STATE = ns.F, ns.STATE
local Q = ns.QUESTS

-- The book: factions on the left, their quests on the right.

local WIDTH, HEIGHT = 720, 470
local LEFT_W = 220
local ROW_H = 18
local FACTION_ROWS = 20
local QUEST_ROWS = 15

local win
local factions = {}           -- shown faction ids
local quests = {}             -- shown quest ids for the selected faction
local factionOffset, questOffset = 0, 0
local filter = "open"         -- "open", "done", "all"

local function Hex(c) return "|cff" .. c end

local function ZoneName(zone)
    if zone and zone > 0 and C_Map and C_Map.GetAreaInfo then
        local name = C_Map.GetAreaInfo(zone)
        if name and ns.NotSecret(name) then return name end
    end
    return L.ZONE_UNKNOWN
end

local function Text(parent, font, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
    fs:SetJustifyH(justify or "LEFT")
    fs:SetWordWrap(false)
    return fs
end

local function Background(frame, r, g, b, a)
    local t = frame:CreateTexture(nil, "BACKGROUND")
    t:SetAllPoints()
    t:SetColorTexture(r, g, b, a)
    return t
end

-- Plain text button with a hover highlight.
local function TextButton(parent, width, label)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(width, 20)
    b.bg = Background(b, 0.15, 0.15, 0.2, 1)
    b.text = Text(b, "GameFontNormalSmall", "CENTER")
    b.text:SetAllPoints()
    b.text:SetText(label)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.08)
    return b
end

------------------------------------------------------------------------
-- Data for the lists
------------------------------------------------------------------------
local function SelectedFaction()
    return ReputatorDB and ReputatorDB.selected
end

local function RebuildFactions()
    factions = ns.RelevantFactions(ReputatorDB.allFactions)
    local selected = SelectedFaction()
    local found = false
    for _, id in ipairs(factions) do if id == selected then found = true break end end
    if not found then ReputatorDB.selected = factions[1] end
end

local function RebuildQuests()
    quests = {}
    local factionID = SelectedFaction()
    if not factionID then return end
    local states = {}
    for _, id in ipairs(ns.Index().byFaction[factionID] or {}) do
        if ns.IsForChar(id) and (ns.QuestRepFor(id, factionID) or 0) ~= 0 then
            local state = ns.QuestState(id)
            local keep = filter == "all"
                or (filter == "done" and state == STATE.DONE)
                or (filter == "open" and state ~= STATE.DONE and state ~= STATE.BLOCKED)
            if keep then
                quests[#quests + 1] = id
                states[id] = state
            end
        end
    end
    table.sort(quests, function(a, b)
        if states[a] ~= states[b] then return states[a] < states[b] end
        local la, lb = Q[a][F.MIN] or 0, Q[b][F.MIN] or 0
        if la ~= lb then return la < lb end
        return Q[a][F.NAME] < Q[b][F.NAME]
    end)
end

------------------------------------------------------------------------
-- Drawing
------------------------------------------------------------------------
local function DrawFactions()
    local selected = SelectedFaction()
    for i = 1, FACTION_ROWS do
        local row = win.factionRows[i]
        local factionID = factions[i + factionOffset]
        if factionID then
            local name, reaction = ns.FactionInfo(factionID)
            local open = ns.FactionSummary(factionID)
            row.factionID = factionID
            row.name:SetText(Hex(reaction and ns.StandingColor(reaction) or "a0a0a0") .. "" .. (name or ns.FactionName(factionID)) .. "|r")
            row.amount:SetText(open > 0 and (Hex("66bbff") .. ns.FormatAmount(open) .. "|r") or "")
            row.selected:SetShown(factionID == selected)
            row:Show()
        else
            row.factionID = nil
            row:Hide()
        end
    end
end

local function DrawHeader()
    local factionID = SelectedFaction()
    local h = win.header
    if not factionID then
        h.name:SetText("")
        h.standing:SetText("")
        h.bar:Hide()
        h.remaining:SetText("")
        h.extra:SetText("")
        return
    end
    local name, reaction, value, bottom, top = ns.FactionInfo(factionID)
    h.name:SetText(name or ns.FactionName(factionID))
    if reaction and value and bottom and top then
        local span = top - bottom
        local part = span > 0 and math.max(0, math.min(1, (value - bottom) / span)) or 1
        h.bar:Show()
        h.bar.fill:SetWidth(math.max(1, part * (h.bar:GetWidth() or 300)))
        local hex = ns.StandingColor(reaction)
        h.bar.fill:SetColorTexture(tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255, 0.8)
        h.standing:SetText(ns.StandingLabel(reaction) .. (span > 0 and reaction < 8 and ("  " .. math.floor(value - bottom) .. " / " .. span) or ""))
    else
        h.bar:Hide()
        h.standing:SetText(Hex("a0a0a0") .. L.NOT_STARTED .. "|r")
    end
    local open, _, repeats = ns.FactionSummary(factionID)
    h.remaining:SetText(open > 0 and L.REMAINING:format(ns.FormatAmount(open)) or L.REMAINING_NONE)
    local extra = {}
    if repeats > 0 then extra[#extra + 1] = L.REPEATS:format(repeats) end
    local gain = ns.session[factionID]
    if gain and gain ~= 0 then extra[#extra + 1] = L.SESSION:format(ns.FormatAmount(gain)) end
    h.extra:SetText(table.concat(extra, "   "))
end

local function DrawQuests()
    local factionID = SelectedFaction()
    for i = 1, QUEST_ROWS do
        local row = win.questRows[i]
        local id = quests[i + questOffset]
        if id and factionID then
            local q = Q[id]
            local state, reason = ns.QuestState(id)
            local color = ns.STATE_COLORS[state]
            row.questID = id
            row.level:SetText(Hex(color) .. (q[F.LEVEL] > 0 and q[F.LEVEL] or "") .. "|r")
            row.name:SetText(Hex(color) .. q[F.NAME] .. "|r" .. (q[F.REPEAT] and (Hex("a0a0a0") .. " (w)|r") or ""))
            row.zone:SetText(Hex("a0a0a0") .. ZoneName(q[F.ZONE]) .. "|r")
            row.amount:SetText(Hex("66bbff") .. ns.FormatAmount(ns.QuestRepFor(id, factionID) or 0) .. "|r")
            row.state:SetText(Hex(color) .. (q[F.REPEAT] and L.REPEATABLE or ns.StateText(state, reason)) .. "|r")
            row:Show()
        else
            row.questID = nil
            row:Hide()
        end
    end
    local total = #quests
    win.questCount:SetText(total > 0 and ((questOffset + 1) .. "-" .. math.min(total, questOffset + QUEST_ROWS) .. " / " .. total) or "")
end

local function DrawAlts()
    local factionID = SelectedFaction()
    local alts = ns.Alts()
    if #alts == 0 then
        win.alts:SetText(Hex("a0a0a0") .. L.NO_ALTS .. "|r")
        return
    end
    local parts = {}
    for _, c in ipairs(alts) do
        local value = factionID and c.rep and c.rep[factionID]
        if value then
            local standing = ns.StandingForValue(value)
            local color = RAID_CLASS_COLORS and c.class and RAID_CLASS_COLORS[c.class]
            local nameText = color and color.colorStr and ("|c" .. color.colorStr .. c.name .. "|r") or c.name
            parts[#parts + 1] = nameText .. " " .. Hex(ns.StandingColor(standing)) .. ns.StandingLabel(standing) .. "|r"
        end
    end
    win.alts:SetText(Hex("ffd100") .. L.ALTS .. ":|r " .. (#parts > 0 and table.concat(parts, ", ") or "-"))
end

local function DrawFilters()
    for key, b in pairs(win.filters) do
        if key == filter then b.bg:SetColorTexture(0.2, 0.35, 0.55, 1) else b.bg:SetColorTexture(0.15, 0.15, 0.2, 1) end
    end
    win.allButton.text:SetText((ReputatorDB.allFactions and "[x] " or "[  ] ") .. L.SHOW_ALL_FACTIONS)
end

local function Refresh()
    if not win or not win:IsShown() then return end
    RebuildFactions()
    RebuildQuests()
    factionOffset = math.max(0, math.min(factionOffset, #factions - FACTION_ROWS))
    questOffset = math.max(0, math.min(questOffset, #quests - QUEST_ROWS))
    DrawFactions()
    DrawHeader()
    DrawQuests()
    DrawAlts()
    DrawFilters()
end
ns.RefreshWindow = Refresh

------------------------------------------------------------------------
-- Building the window
------------------------------------------------------------------------
local function SavePosition()
    local point, _, relPoint, x, y = win:GetPoint()
    ReputatorDB.point = { point, relPoint, x, y }
end

local function PlaceWindow()
    win:ClearAllPoints()
    local p = ReputatorDB.point
    if p then win:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    else win:SetPoint("CENTER", UIParent, "CENTER", 0, 40) end
end

local function Build()
    win = CreateFrame("Frame", "ReputatorFrame", UIParent)
    win:SetSize(WIDTH, HEIGHT)
    win:SetFrameStrata("HIGH")
    win:SetClampedToScreen(true)
    win:EnableMouse(true)
    win:SetMovable(true)
    win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", win.StartMoving)
    win:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() SavePosition() end)
    win:Hide()
    Background(win, 0.04, 0.04, 0.06, 0.95)
    table.insert(UISpecialFrames, "ReputatorFrame") -- Esc closes it

    local titleBar = win:CreateTexture(nil, "BORDER")
    titleBar:SetPoint("TOPLEFT")
    titleBar:SetPoint("TOPRIGHT")
    titleBar:SetHeight(26)
    titleBar:SetColorTexture(0.1, 0.18, 0.28, 1)
    local title = Text(win, "GameFontNormal")
    title:SetPoint("TOPLEFT", 10, -7)
    title:SetText(L.TITLE)

    local close = TextButton(win, 22, "X")
    close:SetPoint("TOPRIGHT", -2, -2)
    close:SetScript("OnClick", function() win:Hide() end)

    -- Left: factions
    local left = CreateFrame("Frame", nil, win)
    left:SetPoint("TOPLEFT", 6, -32)
    left:SetSize(LEFT_W, FACTION_ROWS * ROW_H)
    Background(left, 0.08, 0.08, 0.11, 1)
    left:EnableMouseWheel(true)
    left:SetScript("OnMouseWheel", function(_, delta)
        factionOffset = math.max(0, math.min(factionOffset - delta * 3, #factions - FACTION_ROWS))
        DrawFactions()
    end)
    win.factionRows = {}
    for i = 1, FACTION_ROWS do
        local row = CreateFrame("Button", nil, left)
        row:SetSize(LEFT_W, ROW_H)
        row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
        row.selected = row:CreateTexture(nil, "BACKGROUND")
        row.selected:SetAllPoints()
        row.selected:SetColorTexture(0.2, 0.35, 0.55, 0.6)
        local hl = row:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 1, 1, 0.08)
        row.name = Text(row)
        row.name:SetPoint("LEFT", 6, 0)
        row.name:SetWidth(LEFT_W - 60)
        row.amount = Text(row, nil, "RIGHT")
        row.amount:SetPoint("RIGHT", -6, 0)
        row:SetScript("OnClick", function(self)
            ReputatorDB.selected = self.factionID
            questOffset = 0
            Refresh()
        end)
        win.factionRows[i] = row
    end

    win.allButton = TextButton(win, LEFT_W, L.SHOW_ALL_FACTIONS)
    win.allButton:SetPoint("TOPLEFT", left, "BOTTOMLEFT", 0, -6)
    win.allButton:SetScript("OnClick", function()
        ReputatorDB.allFactions = not ReputatorDB.allFactions
        factionOffset = 0
        Refresh()
    end)

    -- Right: header
    local right = LEFT_W + 18
    local h = {}
    win.header = h
    h.name = Text(win, "GameFontNormalLarge")
    h.name:SetPoint("TOPLEFT", right, -36)
    h.bar = CreateFrame("Frame", nil, win)
    h.bar:SetPoint("TOPLEFT", right, -62)
    h.bar:SetSize(WIDTH - right - 16, 14)
    Background(h.bar, 0.12, 0.12, 0.15, 1)
    h.bar.fill = h.bar:CreateTexture(nil, "ARTWORK")
    h.bar.fill:SetPoint("TOPLEFT")
    h.bar.fill:SetPoint("BOTTOMLEFT")
    h.bar.fill:SetWidth(1)
    h.standing = Text(h.bar, "GameFontHighlightSmall", "CENTER")
    h.standing:SetPoint("CENTER")
    h.remaining = Text(win, "GameFontNormalSmall")
    h.remaining:SetPoint("TOPLEFT", right, -84)
    h.extra = Text(win, "GameFontHighlightSmall")
    h.extra:SetPoint("TOPLEFT", right, -100)

    -- Filter buttons
    win.filters = {}
    local x = right
    for _, def in ipairs({ { "open", L.STATE_OPEN }, { "done", L.STATE_DONE }, { "all", L.STATE_ALL } }) do
        local b = TextButton(win, 100, def[2])
        b:SetPoint("TOPLEFT", x, -120)
        b:SetScript("OnClick", function()
            filter = def[1]
            questOffset = 0
            Refresh()
        end)
        win.filters[def[1]] = b
        x = x + 104
    end
    win.questCount = Text(win, "GameFontHighlightSmall", "RIGHT")
    win.questCount:SetPoint("TOPRIGHT", -14, -124)

    -- Quest list
    local list = CreateFrame("Frame", nil, win)
    list:SetPoint("TOPLEFT", right, -146)
    list:SetSize(WIDTH - right - 10, QUEST_ROWS * ROW_H)
    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel", function(_, delta)
        questOffset = math.max(0, math.min(questOffset - delta * 3, #quests - QUEST_ROWS))
        DrawQuests()
    end)
    local listW = WIDTH - right - 10
    win.questRows = {}
    for i = 1, QUEST_ROWS do
        local row = CreateFrame("Button", nil, list)
        row:SetSize(listW, ROW_H)
        row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
        if i % 2 == 0 then Background(row, 1, 1, 1, 0.03) end
        local hl = row:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 1, 1, 0.08)
        row.level = Text(row, nil, "RIGHT")
        row.level:SetPoint("LEFT", 0, 0)
        row.level:SetWidth(22)
        row.name = Text(row)
        row.name:SetPoint("LEFT", 28, 0)
        row.name:SetWidth(170)
        row.zone = Text(row)
        row.zone:SetPoint("LEFT", 202, 0)
        row.zone:SetWidth(100)
        row.amount = Text(row, nil, "RIGHT")
        row.amount:SetPoint("LEFT", 304, 0)
        row.amount:SetWidth(44)
        row.state = Text(row)
        row.state:SetPoint("LEFT", 356, 0)
        row.state:SetWidth(listW - 358)
        row:SetScript("OnEnter", function(self)
            if not self.questID then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            ns.QuestTooltip(GameTooltip, self.questID)
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        win.questRows[i] = row
    end

    -- Alts
    win.alts = Text(win, "GameFontHighlightSmall")
    win.alts:SetPoint("BOTTOMLEFT", right, 14)
    win.alts:SetWidth(WIDTH - right - 14)
    win.alts:SetWordWrap(true)
    win.alts:SetJustifyV("BOTTOM")

    win:SetScript("OnShow", Refresh)
    PlaceWindow()
end

function ns.ToggleWindow()
    if not win then Build() end
    win:SetShown(not win:IsShown())
end

function ns.ResetWindow()
    if win then PlaceWindow() end
end

ns.OnChange(Refresh)

function ns.OnLogin()
    ns.SetupTooltips()
    ns.SetupQuestPanel()
    ns.SetupChat()
end
