local _, ns = ...
local L = ns.L
local F = ns.F
local Q = ns.QUESTS

-- A small panel beside the quest window (quest giver and quest log) that
-- shows the reputation the quest gives and where it leaves you.
-- The game itself hides these numbers in Forever.

local panel, lines

local function Build()
    panel = CreateFrame("Frame", "ReputatorQuestPanel", UIParent)
    panel:SetSize(230, 40)
    panel:SetFrameStrata("HIGH")
    panel:Hide()
    local bg = panel:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.05, 0.05, 0.08, 0.92)
    local edge = panel:CreateTexture(nil, "BORDER")
    edge:SetPoint("TOPLEFT")
    edge:SetPoint("BOTTOMLEFT")
    edge:SetWidth(3)
    edge:SetColorTexture(0.4, 0.73, 1, 1)
    local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT", 10, -8)
    title:SetText(L.QUEST_REP)
    panel.title = title
    lines = {}
end

local function Line(i)
    local fs = lines[i]
    if not fs then
        fs = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        fs:SetJustifyH("LEFT")
        fs:SetWidth(210)
        if i == 1 then fs:SetPoint("TOPLEFT", panel.title, "BOTTOMLEFT", 0, -6)
        else fs:SetPoint("TOPLEFT", lines[i - 1], "BOTTOMLEFT", 0, -4) end
        lines[i] = fs
    end
    fs:Show()
    return fs
end

-- The visible window that holds the quest text.
local function Host()
    if QuestFrame and QuestFrame:IsShown() then return QuestFrame end
    if QuestLogPopupDetailFrame and QuestLogPopupDetailFrame:IsShown() then return QuestLogPopupDetailFrame end
    if WorldMapFrame and WorldMapFrame:IsShown() then return WorldMapFrame end
    if QuestLogFrame and QuestLogFrame:IsShown() then return QuestLogFrame end
end

local hooked = {}
local function Show(questID)
    local q = questID and ns.NotSecret(questID) and Q[questID]
    local host = Host()
    if not q or not host then
        if panel then panel:Hide() end
        return
    end
    if not panel then Build() end
    panel.title:SetText(L.QUEST_REP .. (q[F.REPEAT] and (" |cffa0a0a0(" .. L.REPEATABLE .. ")|r") or ""))
    local rep, n = q[F.REP], 0
    for i = 1, #rep, 2 do
        local factionID, amount = rep[i], rep[i + 1]
        local name, reaction, value, _, top = ns.FactionInfo(factionID)
        n = n + 1
        local text = "|cff66bbff" .. ns.FormatAmount(amount) .. "|r " .. (name or ns.FactionName(factionID))
        if value and top and reaction then
            local after = value + amount
            local newStanding = ns.StandingForValue(after)
            local nextTop = ns.THRESHOLDS[newStanding + 1]
            local base = ns.THRESHOLDS[newStanding]
            text = text .. "\n   |cffa0a0a0" .. L.AFTER .. ":|r |cff" .. ns.StandingColor(newStanding) ..
                ns.StandingLabel(newStanding) .. "|r " ..
                (nextTop and ((math.floor(after - base + 0.5)) .. "/" .. (nextTop - base)) or "")
        end
        Line(n):SetText(text)
    end
    for i = n + 1, #lines do lines[i]:Hide() end
    local height = 30
    for i = 1, n do height = height + lines[i]:GetStringHeight() + 4 end
    panel:SetHeight(height)
    panel:ClearAllPoints()
    panel:SetPoint("TOPLEFT", host, "TOPRIGHT", 4, -30)
    panel:Show()
    if not hooked[host] then
        hooked[host] = true
        host:HookScript("OnHide", function() if panel then panel:Hide() end end)
    end
end

function ns.SetupQuestPanel()
    if not QuestInfo_Display then return end
    hooksecurefunc("QuestInfo_Display", function(template)
        local questID
        if template and template.questLog and C_QuestLog and C_QuestLog.GetSelectedQuest then
            questID = C_QuestLog.GetSelectedQuest()
        elseif GetQuestID then
            questID = GetQuestID()
        end
        Show(questID)
    end)
    -- Leaving the quest details in the log hides the panel too.
    if QuestMapFrame_ReturnFromQuestDetails then
        hooksecurefunc("QuestMapFrame_ReturnFromQuestDetails", function() if panel then panel:Hide() end end)
    end
end
