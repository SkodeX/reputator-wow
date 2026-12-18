-- Smoke test for the main window.
local ns = NS
local M = MOCK

local function check(cond, msg) if not cond then error(msg, 2) end end

M.Event("ADDON_LOADED", "Reputator")
M.Event("PLAYER_LOGIN")
M.RunTimers()
ReputatorDB.chars["Alt-Realm"] = { name = "Alt", class = "MAGE", done = { 6383 }, rep = { [81] = 9500 } }

SlashCmdList.REPUTATOR("")
local win = _G.ReputatorFrame
check(win and win:IsShown(), "window opens")
check(ReputatorDB.selected, "a faction is selected")

-- Pick Thunder Bluff
ReputatorDB.selected = 81
ns.RefreshWindow()
local rows = 0
for _, row in ipairs(win.questRows) do if row:IsShown() then rows = rows + 1 end end
check(rows > 0, "quests listed for Thunder Bluff")
check((win.header.name:GetText() or ""):find("Thunder Bluff", 1, true), "header shows the faction")
check((win.alts:GetText() or ""):find("Alt", 1, true), "alts line shows saved alt")

-- Filters
M.Fire(win.filters.done, "OnClick")
for _, row in ipairs(win.questRows) do check(not row:IsShown(), "nothing done yet") end
M.done[6383] = true
ns.ClearCache()
ns.RefreshWindow()
check(win.questRows[1]:IsShown(), "done quest shows under Done")
M.Fire(win.filters.all, "OnClick")
M.Fire(win.filters.open, "OnClick")

-- Quest row tooltip
local first = win.questRows[1]
M.Fire(first, "OnEnter")
check(#GameTooltip.lines > 0, "row tooltip has lines")
M.Fire(first, "OnLeave")

-- Scrolling and faction clicks
M.Fire(win.factionRows[1], "OnClick")
M.Fire(win.allButton, "OnClick")
check(ReputatorDB.allFactions, "all factions on")
for _, row in ipairs(win.factionRows) do
    if row:IsShown() then M.Fire(row, "OnClick") end
end

-- Esc support, close, slash commands
local listed = false
for _, name in ipairs(UISpecialFrames) do if name == "ReputatorFrame" then listed = true end end
check(listed, "Esc closes the window")
SlashCmdList.REPUTATOR("")
check(not win:IsShown(), "slash toggles closed")
SlashCmdList.REPUTATOR("reset")
SlashCmdList.REPUTATOR("lang de")
check(ns.L.STATE_OPEN == "Noch offen", "German strings")
SlashCmdList.REPUTATOR("lang en")
check(ns.L.STATE_OPEN == "Still to do", "English strings")
SlashCmdList.REPUTATOR("help")
Reputator_OnAddonCompartmentClick()
check(win:IsShown(), "compartment opens")
M.Event("PLAYER_LOGOUT")
