local _, ns = ...

-- English is the fallback; German replaces it on German clients and when the
-- player picks German with /reputator lang de.
local EN = {
    TITLE = "Reputator",
    REP = "Reputation",
    QUEST_REP = "Reputation reward",
    AFTER = "afterwards",
    NOT_STARTED = "not yet met",
    DONE = "done",
    ACTIVE = "in quest log",
    OPEN = "available",
    LATER = "from level %d",
    LOCKED = "needs an earlier quest",
    BLOCKED = "no longer possible",
    REPEATABLE = "repeatable",
    REP_NEEDED = "needs %s with %s",
    REP_TOO_HIGH = "only below %s",
    STATE_ALL = "All",
    STATE_OPEN = "Still to do",
    STATE_DONE = "Done",
    SHOW_ALL_FACTIONS = "All factions",
    REMAINING = "Still to get from quests: |cffffffff%s|r",
    REMAINING_NONE = "No more quests with reputation for this faction.",
    REPEATS = "Repeatable turn-ins: %d",
    SESSION = "This session: %s",
    ALTS = "Your other characters",
    NO_ALTS = "Log in with your other characters once so Reputator knows them.",
    STARTS_AT = "Starts: %s",
    ENDS_AT = "Ends: %s",
    STARTS_ITEM = "Starts with an item",
    ZONE_UNKNOWN = "Other",
    PRE_ONE = "Needs one of:",
    PRE_ALL = "Needs:",
    ITEM_TURNIN = "Turn in for reputation",
    ITEM_QUEST = "Quest item with reputation",
    ITEM_STARTS = "Starts a quest with reputation",
    ITEM_HAVE = "You have %d",
    NPC_QUESTS = "Reputation quests: %d (%s)",
    ALT_DONE = "Done by: %s",
    CHAT_STANDING = "%s %s/%s",
    HIDE_DONE = "Hide done",
    CLICK_HINT = "Click: open Reputator",
    COMBAT = "Reputator opens again after combat.",
    USAGE = "/reputator: open or close | /reputator chat on/off | /reputator lang de/en | /reputator reset",
    CHAT_ON = "Reputation lines in chat show your standing.",
    CHAT_OFF = "Chat is left as it is.",
    RESET = "Window position reset.",
    LANG = "Language set. Type /reload to apply it everywhere.",
    LOADED = "%d quests with reputation for WoW Forever. /reputator opens the book.",
    LEVEL = "Lvl",
    QUEST = "Quest",
    ZONE = "Zone",
    AMOUNT = "Rep",
}

local DE = {
    TITLE = "Reputator",
    REP = "Ruf",
    QUEST_REP = "Ruf als Belohnung",
    AFTER = "danach",
    NOT_STARTED = "noch nicht begegnet",
    DONE = "erledigt",
    ACTIVE = "im Questlog",
    OPEN = "verfügbar",
    LATER = "ab Stufe %d",
    LOCKED = "braucht eine Vorquest",
    BLOCKED = "nicht mehr möglich",
    REPEATABLE = "wiederholbar",
    REP_NEEDED = "braucht %s bei %s",
    REP_TOO_HIGH = "nur unter %s",
    STATE_ALL = "Alle",
    STATE_OPEN = "Noch offen",
    STATE_DONE = "Erledigt",
    SHOW_ALL_FACTIONS = "Alle Fraktionen",
    REMAINING = "Noch aus Quests zu holen: |cffffffff%s|r",
    REMAINING_NONE = "Keine Ruf-Quests mehr für diese Fraktion.",
    REPEATS = "Wiederholbare Abgaben: %d",
    SESSION = "Diese Sitzung: %s",
    ALTS = "Deine anderen Charaktere",
    NO_ALTS = "Logg dich einmal mit deinen anderen Charakteren ein, damit Reputator sie kennt.",
    STARTS_AT = "Start: %s",
    ENDS_AT = "Abgabe: %s",
    STARTS_ITEM = "Startet mit einem Gegenstand",
    ZONE_UNKNOWN = "Sonstiges",
    PRE_ONE = "Braucht eine von:",
    PRE_ALL = "Braucht:",
    ITEM_TURNIN = "Abgabe für Ruf",
    ITEM_QUEST = "Questgegenstand mit Ruf",
    ITEM_STARTS = "Startet eine Quest mit Ruf",
    ITEM_HAVE = "Du hast %d",
    NPC_QUESTS = "Ruf-Quests: %d (%s)",
    ALT_DONE = "Erledigt von: %s",
    CHAT_STANDING = "%s %s/%s",
    HIDE_DONE = "Erledigte ausblenden",
    CLICK_HINT = "Klick: Reputator öffnen",
    COMBAT = "Reputator öffnet sich nach dem Kampf wieder.",
    USAGE = "/reputator: öffnen oder schließen | /reputator chat an/aus | /reputator lang de/en | /reputator reset",
    CHAT_ON = "Ruf-Zeilen im Chat zeigen deinen Stand.",
    CHAT_OFF = "Der Chat bleibt, wie er ist.",
    RESET = "Fensterposition zurückgesetzt.",
    LANG = "Sprache gesetzt. Mit /reload gilt sie überall.",
    LOADED = "%d Quests mit Ruf für WoW Forever. /reputator öffnet das Buch.",
    LEVEL = "Stufe",
    QUEST = "Quest",
    ZONE = "Gebiet",
    AMOUNT = "Ruf",
}

ns.L = setmetatable({}, { __index = EN })

-- Called once the saved settings are known (Core.lua, ADDON_LOADED).
function ns.SetLanguage(lang)
    if not lang then lang = (GetLocale() == "deDE") and "de" or "en" end
    ns.lang = lang
    local L = ns.L
    for k in pairs(EN) do L[k] = nil end
    if lang == "de" then
        for k, v in pairs(DE) do L[k] = v end
    end
end

ns.SetLanguage()
