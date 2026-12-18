-- Data, quest states, tooltips, quest panel and chat.
local ns = NS
local M = MOCK
local F, STATE = ns.F, ns.STATE

local function check(cond, msg) if not cond then error(msg, 2) end end
local function has(text, part, msg)
    if not (text or ""):find(part, 1, true) then error((msg or "missing") .. ": '" .. part .. "' in:\n" .. tostring(text), 2) end
end

-- 1) Data is well formed
local count = 0
for id, q in pairs(ns.QUESTS) do
    count = count + 1
    check(type(q[F.NAME]) == "string" and q[F.NAME] ~= "", "quest " .. id .. " has no name")
    check(type(q[F.REP]) == "table" and #q[F.REP] >= 2 and #q[F.REP] % 2 == 0, "quest " .. id .. " rep pairs")
    check(type(q[F.REPEAT]) == "boolean", "quest " .. id .. " repeat flag")
end
check(count > 2000, "expected the Forever reputation quests, got " .. count)

-- 2) Login as a level 30 Tauren warrior
M.Event("ADDON_LOADED", "Reputator")
M.Event("PLAYER_LOGIN")
M.RunTimers()
check(type(ReputatorDB) == "table" and ReputatorDB.chars, "saved variables set up")
check(ReputatorDB.chars["Testchar-Realm"], "character saved after login")

-- 3) Race masks, including Forever's 64-bit Skyborne bits
check(ns.IsForChar(2), "Sharptalon's Claw is for Tauren")
check(not ns.IsForChar(7), "Kobold Camp Cleanup is Alliance only")
check(ns.HasBit(8589934770, 8589934592), "bit 33 (Skyborne Horde) is found")
check(not ns.HasBit(4294967373, 8589934592), "bit 33 not in Alliance mask")
check(ns.HasBit(0, 32), "0 means everyone")

-- 4) Quest states
check(ns.QuestState(2) == STATE.LOCKED, "Sharptalon's Claw needs The Ashenvale Hunt")
check(ns.QuestState(6383) == STATE.OPEN, "The Ashenvale Hunt is open at 30")
M.level = 15
M.Event("PLAYER_LEVEL_UP", 15)
check(ns.QuestState(6383) == STATE.LATER, "level 20 quest is later at 15")
M.level = 30
M.Event("PLAYER_LEVEL_UP", 30)
M.done[6383] = true
check(ns.QuestState(6383) == STATE.DONE, "done quest")
check(ns.QuestState(2) == STATE.OPEN, "prequest done unlocks it")
M.log[2] = 5
check(ns.QuestState(2) == STATE.ACTIVE, "quest in log")
M.log[2] = nil
check(ns.QuestState(7) == STATE.OTHER, "Alliance quest is not for us")

-- 5) Summary for Thunder Bluff goes down when quests are done
M.done[6383] = nil
ns.ClearCache()
local before = ns.FactionSummary(81)
check(before > 0, "Thunder Bluff has open quests")
M.done[6383] = true
ns.ClearCache()
local after, earned = ns.FactionSummary(81)
check(after < before, "open rep shrinks after a quest is done")
check(earned >= 25, "earned rep counts done quests")
check(ns.FormatAmount(6.25) == "+6", "fractions round")
check(ns.FormatAmount(1500) == "+1.500", "thousands")

-- 6) Repeatable turn-in item tooltip (Minion's Scourgestones -> Argent Dawn)
M.items[12840] = 40
local tip = M.ShowItem(12840)
has(tip, "Argent Dawn", "faction on item tooltip")
has(tip, "+25", "amount on item tooltip")
has(tip, "40", "item count")
-- A quest-starting item
tip = M.ShowItem(16305)
has(tip, "Sharptalon's Claw", "starting item names the quest")
-- Items without reputation quests stay untouched
check(M.ShowItem(25) == "", "plain item has no lines")
-- Secret item ids (Forever) are skipped
M.secret[12840] = true
check(M.ShowItem(12840) == "", "secret item id skipped")
M.secret[12840] = nil

-- 7) NPC tooltip (Argent Dawn quartermaster 10840) and combat
M.guid = "Creature-0-1-0-1-10840-0000"
M.level = 55
M.Event("PLAYER_LEVEL_UP", 55)
tip = M.ShowUnit("mouseover")
has(tip, "Argent Dawn", "NPC tooltip lists the faction")
M.combat = true
check(M.ShowUnit("mouseover") == "", "no NPC lines in combat")
M.combat = false
M.secret[M.guid] = true
check(M.ShowUnit("mouseover") == "", "secret GUID skipped")
M.secret[M.guid] = nil
M.guid = "Player-1-0000"
check(M.ShowUnit("mouseover") == "", "players have no lines")

-- 8) Quest panel beside the quest giver window
QuestFrame:Show()
M.questID = 2
QuestInfo_Display({})
local panel = _G.ReputatorQuestPanel
check(panel and panel:IsShown(), "panel shows for a reputation quest")
local panelText = {}
for _, fs in ipairs(panel.__children) do panelText[#panelText + 1] = fs.__shown and fs.__text or "" end
panelText = table.concat(panelText, "\n")
has(panelText, "+100", "Thunder Bluff amount in quest panel")
has(panelText, "Thunder Bluff", "faction name in quest panel")
M.questID = 999999
QuestInfo_Display({})
check(not panel:IsShown(), "panel hides for quests without reputation")
M.questID = 2
QuestInfo_Display({})
QuestFrame:Hide()
check(not panel:IsShown(), "panel hides with the quest window")
-- Quest log (world map) uses the selected quest
WorldMapFrame:Show()
M.selected = 6383
QuestInfo_Display({ questLog = true })
check(panel:IsShown(), "panel shows for the quest log")
WorldMapFrame:Hide()
M.selected = 999999
QuestInfo_Display({ questLog = true })
check(not panel:IsShown(), "panel stays hidden without a host")

-- 9) Chat: standing appended to the game's reputation line
local filter = M.filters.CHAT_MSG_COMBAT_FACTION_CHANGE
check(filter, "chat filter registered")
M.rep[81] = 3200
local discard, msg = filter(nil, "CHAT_MSG_COMBAT_FACTION_CHANGE", "Reputation with Thunder Bluff increased by 250.")
check(discard == false, "never discards")
has(msg, "Friendly 200/6000", "standing in chat")
discard, msg = filter(nil, "CHAT_MSG_COMBAT_FACTION_CHANGE", "Reputation with Nobody increased by 5.")
check(msg == nil, "unknown faction left alone")
local secretMsg = "Reputation with Thunder Bluff increased by 10."
M.secret[secretMsg] = true
discard, msg = filter(nil, "CHAT_MSG_COMBAT_FACTION_CHANGE", secretMsg)
check(msg == nil, "secret chat text left alone")
SlashCmdList.REPUTATOR("chat aus")
check(ReputatorDB.chat == false, "chat off")
discard, msg = filter(nil, "CHAT_MSG_COMBAT_FACTION_CHANGE", "Reputation with Thunder Bluff increased by 250.")
check(msg == nil, "chat off leaves lines alone")

-- 10) Session gains and saved alts
M.Event("UPDATE_FACTION")
M.RunTimers()
local gained = ns.session[81] or 0
M.rep[81] = M.rep[81] + 250
M.Event("UPDATE_FACTION")
M.RunTimers()
check(ns.session[81] == gained + 250, "session gain tracked, got " .. tostring(ns.session[81]))
M.Event("QUEST_TURNED_IN", 2)
local me = ReputatorDB.chars["Testchar-Realm"]
local listed = false
for _, id in ipairs(me.done) do if id == 2 then listed = true end end
check(listed, "turned-in quest remembered at once")
ReputatorDB.chars["Alt-Realm"] = { name = "Alt", class = "MAGE", done = { 6383 }, rep = { [81] = 9500 } }
local alts = ns.AltsWhoDid(6383)
check(#alts == 1 and alts[1] == "Alt", "alt who did the quest")

-- 11) No chat output in the player's name, only local prints
for _, m in ipairs(M.messages) do check(type(m) == "string", "messages are local prints") end
