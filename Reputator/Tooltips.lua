local _, ns = ...
local L = ns.L
local F, STATE = ns.F, ns.STATE
local Q = ns.QUESTS

-- Adds reputation lines to item and NPC tooltips. Read-only.

local function Hex(c) return "|cff" .. c end

-- One line per faction: "+250 Thunder Bluff (Friendly 3200/9000)"
local function RepLines(tooltip, id, indent)
    local rep = Q[id][F.REP]
    for i = 1, #rep, 2 do
        local factionID, amount = rep[i], rep[i + 1]
        local name, reaction, value, _, top = ns.FactionInfo(factionID)
        local right = ""
        if reaction and value and top then
            right = Hex(ns.StandingColor(reaction)) .. ns.StandingLabel(reaction) .. "|r"
        end
        tooltip:AddDoubleLine((indent or "  ") .. Hex("66bbff") .. ns.FormatAmount(amount) .. "|r " ..
            (name or ns.FactionName(factionID)), right, 1, 1, 1, 1, 1, 1)
    end
end

local function QuestLine(tooltip, id)
    local q = Q[id]
    local state, reason = ns.QuestState(id)
    local text = ns.StateText(state, reason)
    if q[F.REPEAT] then text = L.REPEATABLE end
    tooltip:AddDoubleLine("|cffffd100" .. q[F.NAME] .. "|r", Hex(ns.STATE_COLORS[state]) .. text .. "|r")
end

local function AddItemLines(tooltip, itemID)
    if not itemID or not ns.NotSecret(itemID) then return end
    local idx = ns.Index()
    local starts, uses = idx.byStartItem[itemID], idx.byItem[itemID]
    if not starts and not uses then return end
    local shown = 0
    local function block(list, title)
        local header = false
        for _, id in ipairs(list or {}) do
            -- Repeatable turn-ins always; one-time quests only while still useful.
            local state = ns.QuestState(id)
            if state ~= STATE.OTHER and shown < 4 and (Q[id][F.REPEAT] or state ~= STATE.DONE) then
                if not header then
                    tooltip:AddLine(" ")
                    tooltip:AddLine(Hex("66bbff") .. L.TITLE .. ":|r " .. title)
                    header = true
                end
                QuestLine(tooltip, id)
                RepLines(tooltip, id)
                shown = shown + 1
            end
        end
        return header
    end
    block(starts, L.ITEM_STARTS)
    local anyRepeat = false
    for _, id in ipairs(uses or {}) do if Q[id][F.REPEAT] then anyRepeat = true break end end
    if block(uses, anyRepeat and L.ITEM_TURNIN or L.ITEM_QUEST) and C_Item and C_Item.GetItemCount then
        local count = C_Item.GetItemCount(itemID, true)
        if count and ns.NotSecret(count) and count > 0 then
            tooltip:AddLine("  " .. L.ITEM_HAVE:format(count), 0.7, 0.7, 0.7)
        end
    end
end

-- NPC id from a creature GUID ("Creature-0-...-npcID-spawn").
local function NpcID(guid)
    if not guid or not ns.NotSecret(guid) then return nil end
    local kind, _, _, _, _, npcID = strsplit("-", guid)
    if kind ~= "Creature" then return nil end
    return tonumber(npcID)
end

local function AddUnitLines(tooltip, unit)
    -- Unit identity can be secret in combat in Forever; just skip then.
    if InCombatLockdown() or not unit or not ns.NotSecret(unit) then return end
    local npcID = NpcID(UnitGUID(unit))
    if not npcID then return end
    local idx = ns.Index()
    local list = {}
    local seen = {}
    for _, t in ipairs({ idx.byStartNpc[npcID], idx.byEndNpc[npcID] }) do
        for _, id in ipairs(t or {}) do
            if not seen[id] then
                seen[id] = true
                local state = ns.QuestState(id)
                if state == STATE.OPEN or state == STATE.ACTIVE or (Q[id][F.REPEAT] and state ~= STATE.OTHER) then
                    list[#list + 1] = id
                end
            end
        end
    end
    if #list == 0 then return end
    local sums, order = {}, {}
    for _, id in ipairs(list) do
        local rep = Q[id][F.REP]
        for i = 1, #rep, 2 do
            if not sums[rep[i]] then order[#order + 1] = rep[i] sums[rep[i]] = 0 end
            sums[rep[i]] = sums[rep[i]] + rep[i + 1]
        end
    end
    table.sort(order, function(a, b) return sums[a] > sums[b] end)
    local parts = {}
    for i = 1, math.min(3, #order) do
        parts[#parts + 1] = ns.FormatAmount(sums[order[i]]) .. " " .. ns.FactionName(order[i])
    end
    tooltip:AddLine(Hex("66bbff") .. L.TITLE .. ":|r " .. L.NPC_QUESTS:format(#list, table.concat(parts, ", ")), 1, 1, 1, true)
end

function ns.SetupTooltips()
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
            if tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip then return end
            AddItemLines(tooltip, data and data.id)
        end)
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tooltip)
            if tooltip ~= GameTooltip then return end
            local _, unit = tooltip:GetUnit()
            AddUnitLines(tooltip, unit)
        end)
    end
end

-- Shared with the main window: full quest tooltip.
function ns.QuestTooltip(tooltip, id)
    local q = Q[id]
    tooltip:AddLine(q[F.NAME], 1, 0.82, 0)
    local state, reason = ns.QuestState(id)
    tooltip:AddLine(ns.StateText(state, reason) .. (q[F.REPEAT] and (" · " .. L.REPEATABLE) or ""), 0.8, 0.8, 0.8)
    RepLines(tooltip, id, "")
    local function names(list, source)
        local out = {}
        for _, n in ipairs(list or {}) do out[#out + 1] = source[n] or ("#" .. n) end
        return table.concat(out, ", ")
    end
    local starts = names(q[F.START], ns.NPCS)
    if starts == "" then starts = names(q[F.STARTOBJ], ns.OBJECTS) end
    if starts ~= "" then tooltip:AddLine(L.STARTS_AT:format(starts), 1, 1, 1, true)
    elseif q[F.STARTITEM] then tooltip:AddLine(L.STARTS_ITEM, 1, 1, 1) end
    local ends = names(q[F.END], ns.NPCS)
    if ends == "" then ends = names(q[F.ENDOBJ], ns.OBJECTS) end
    if ends ~= "" and ends ~= starts then tooltip:AddLine(L.ENDS_AT:format(ends), 1, 1, 1, true) end
    local function pre(list, title)
        if not list then return end
        local out = {}
        for _, p in ipairs(list) do
            local name = Q[p] and Q[p][F.NAME] or ("#" .. p)
            out[#out + 1] = (ns.IsDone(p) and "|cff40c040" or "|cffa0a0a0") .. name .. "|r"
        end
        tooltip:AddLine(title .. " " .. table.concat(out, ", "), 0.8, 0.8, 0.8, true)
    end
    if state == STATE.LOCKED then
        pre(q[F.PREALL], L.PRE_ALL)
        pre(q[F.PREONE], L.PRE_ONE)
    end
    local alts = ns.AltsWhoDid(id)
    if #alts > 0 then tooltip:AddLine(L.ALT_DONE:format(table.concat(alts, ", ")), 0.6, 0.8, 1, true) end
end
