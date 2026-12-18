// Builds Reputator/Data.lua from the installed Questie data for WoW Forever.
//
// Reads only, never writes into the game folder:
//   QuestieDB/QuestieDB_Forever.toc  quest, NPC and object records (base64 CBOR in TOC metadata)
//   Questie/Database/Corrections/... the quest blacklist Questie applies in Forever
//                                    (removed, duplicate and holiday quests)
// Questie and QuestieDB are GPL-3.0, so the generated Data.lua and Reputator are GPL-3.0 too.
//
// Usage: node tools/build-data.js ["E:/Blizzard/World of Warcraft/_forever_/Interface/AddOns"]
const fs = require('fs');
const path = require('path');
const zlib = require('zlib');

const addons = process.argv[2] || 'E:/Blizzard/World of Warcraft/_forever_/Interface/AddOns';
const out = path.join(__dirname, '..', 'Reputator', 'Data.lua');

// ---------------------------------------------------------------- QuestieDB reader
const toc = fs.readFileSync(path.join(addons, 'QuestieDB', 'QuestieDB_Forever.toc'), 'utf8');
const meta = new Map();
for (const line of toc.split(/\r?\n/)) {
  const m = /^## (X-[^:]+): (.*)$/.exec(line);
  if (m) meta.set(m[1], m[2]);
}
const dbVersion = meta.get('X-BUILD-COMMIT') || '?';
const tocVersion = (/^## Version: (.*)$/m.exec(toc) || [])[1] || '?';

function stored(key) {
  let v = meta.get(key);
  if (v === undefined) return undefined;
  const chunks = /^~(\d+)~$/.exec(v);
  if (chunks) {
    let s = '';
    for (let i = 1; i <= +chunks[1]; i++) s += meta.get(key + '-' + i);
    v = s;
  }
  return v;
}

// Minimal CBOR decoder (RFC 8949), enough for QuestieDB rows.
function cbor(buf) {
  let p = 0;
  function len(ai) {
    if (ai < 24) return ai;
    if (ai === 24) return buf[p++];
    if (ai === 25) { const v = buf.readUInt16BE(p); p += 2; return v; }
    if (ai === 26) { const v = buf.readUInt32BE(p); p += 4; return v; }
    if (ai === 27) { const v = Number(buf.readBigUInt64BE(p)); p += 8; return v; }
    throw new Error('unsupported CBOR length ' + ai);
  }
  function item() {
    const b = buf[p++], major = b >> 5, ai = b & 31;
    switch (major) {
      case 0: return len(ai);
      case 1: return -1 - len(ai);
      case 2: case 3: { const n = len(ai); const s = buf.slice(p, p + n).toString('utf8'); p += n; return s; }
      case 4: { const n = len(ai); const a = []; for (let i = 0; i < n; i++) a.push(item()); return a; }
      case 5: { const n = len(ai); const o = {}; for (let i = 0; i < n; i++) { const k = item(); o[k] = item(); } return o; }
      case 7:
        if (ai === 20) return false;
        if (ai === 21) return true;
        if (ai === 22 || ai === 23) return null;
        if (ai === 25) { // half-precision float
          const h = buf.readUInt16BE(p); p += 2;
          const e = (h >> 10) & 31, f = h & 1023, s = h & 0x8000 ? -1 : 1;
          if (e === 0) return s * f * Math.pow(2, -24);
          if (e === 31) return f ? NaN : s * Infinity;
          return s * (1 + f / 1024) * Math.pow(2, e - 15);
        }
        if (ai === 26) { const v = buf.readFloatBE(p); p += 4; return v; }
        if (ai === 27) { const v = buf.readDoubleBE(p); p += 8; return v; }
        throw new Error('unsupported CBOR simple ' + ai);
      default: throw new Error('unsupported CBOR major ' + major);
    }
  }
  return item();
}
const decode = key => { const s = stored(key); return s === undefined ? undefined : cbor(Buffer.from(s, 'base64')); };
const ids = prefix => cbor(zlib.inflateSync(Buffer.from(stored('X-' + prefix + 'IDS'), 'base64')));
// One field of one record: scalar fields live in the "-S" row, tables in their own key.
const row = (prefix, id) => decode('X-' + prefix + id + '-S');
const field = (prefix, id, f) => decode('X-' + prefix + id + '-' + f);

// ---------------------------------------------------------------- Questie blacklist (run in Lua)
function loadBlacklist() {
  const { lua, lauxlib, lualib, to_luastring, to_jsstring } = require(path.join(__dirname, '..', 'tests', 'node_modules', 'fengari'));
  const L = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(L);
  const exec = (src, name) => {
    if (lauxlib.luaL_loadbuffer(L, to_luastring(src), null, to_luastring('@' + name)) !== lua.LUA_OK ||
        lua.lua_pcall(L, 0, 1, 0) !== lua.LUA_OK) throw new Error(to_jsstring(lua.lua_tostring(L, -1)));
    const r = lua.lua_isstring(L, -1) ? to_jsstring(lua.lua_tostring(L, -1)) : null;
    lua.lua_pop(L, 1);
    return r;
  };
  // Stand-ins for the parts of Questie the blacklist reads. Forever runs Era content
  // (Questie's Expansions module maps WOW_PROJECT_CAMELOT to Era).
  exec(`
    local modules = {}
    QuestieLoader = {
      CreateModule = function(_, n) modules[n] = modules[n] or {} return modules[n] end,
      ImportModule = function(_, n) modules[n] = modules[n] or {} return modules[n] end,
    }
    local E = QuestieLoader:CreateModule("Expansions")
    E.Era, E.Tbc, E.Wotlk, E.Cata, E.MoP, E.Current = 1, 2, 3, 4, 5, 1
    Questie = setmetatable({ IsForever = true, Debug = function() end, DEBUG_DEVELOP = 0 },
      { __index = function() return false end })
    function GetCVar() return nil end
    function GetCurrentRegion() return 3 end
    function GetServerTime() return os.time() end
    C_DateAndTime = { GetCurrentCalendarTime = function() return { year = 2026, month = 12, monthDay = 18 } end }
    return nil`, 'stubs');
  const corr = path.join(addons, 'Questie', 'Database', 'Corrections');
  for (const f of ['BlacklistFilter.lua', 'ContentPhases/ContentPhases.lua', 'ContentPhases/Forever.lua', 'QuestieQuestBlacklist.lua']) {
    exec(fs.readFileSync(path.join(corr, f), 'utf8') + '\nreturn nil', f);
  }
  const list = exec(`
    local CP = QuestieLoader:ImportModule("ContentPhases")
    if CP.IsInvasionActiveForCurrentFlavor == nil then CP.IsInvasionActiveForCurrentFlavor = function() return false end end
    local bl = QuestieLoader:ImportModule("BlacklistFilter").filterExpansion(QuestieLoader:ImportModule("QuestieQuestBlacklist"):Load())
    local t = {}
    for id, v in pairs(bl) do if v == true then t[#t + 1] = id end end
    return table.concat(t, ",")`, 'blacklist');
  return new Set(list.split(',').filter(Boolean).map(Number));
}

// ---------------------------------------------------------------- build
const blacklist = loadBlacklist();
const quests = [];
const npcs = new Map(), objects = new Map();
const factionCount = new Map();
let skippedBlacklist = 0;

for (const id of ids('Quest-')) {
  const rep = field('Quest-', id, 26);
  if (!rep || !rep.length) continue;
  if (blacklist.has(id)) { skippedBlacklist++; continue; }
  const S = row('Quest-', id) || {};
  const starts = field('Quest-', id, 2) || [];
  const ends = field('Quest-', id, 3) || [];
  const objectives = field('Quest-', id, 10) || {};
  const turnIn = (objectives[3] || objectives['3'] || []).map(o => o[0]).filter(Boolean);
  const pairs = [];
  for (const [f, v] of rep) { if (v) { pairs.push(f, v); factionCount.set(f, (factionCount.get(f) || 0) + 1); } }
  if (!pairs.length) continue;
  const q = {
    id, name: String(S[1] || ('Quest ' + id)), level: S[5] || 0, minLevel: S[4] || 0,
    races: S[6] || 0, classes: S[7] || 0, zone: S[17] || 0,
    repeatable: ((S[24] || 0) & 1) === 1, rep: pairs,
    startNpc: starts[0] || [], startObj: starts[1] || [], startItem: starts[2] || [],
    endNpc: ends[0] || [], endObj: ends[1] || [],
    items: turnIn,
    preOne: field('Quest-', id, 13) || [], preAll: field('Quest-', id, 12) || [],
    excl: field('Quest-', id, 16) || [],
    minRep: field('Quest-', id, 19) || null, maxRep: field('Quest-', id, 20) || null,
  };
  // Quests started by a dropped item often list no starter; the item handed
  // out at the start (sourceItemId) is that item.
  if (!q.startNpc.length && !q.startObj.length && !q.startItem.length && S[11]) q.startItem = [S[11]];
  q.startNpc.concat(q.endNpc).forEach(n => npcs.set(n, null));
  q.startObj.concat(q.endObj).forEach(o => objects.set(o, null));
  quests.push(q);
}
for (const id of npcs.keys()) { const S = row('Npc-', id); npcs.set(id, S && S[1] ? String(S[1]) : null); }
for (const id of objects.keys()) { const S = row('Object-', id); objects.set(id, S && S[1] ? String(S[1]) : null); }

// ---------------------------------------------------------------- write Lua
const str = s => '"' + String(s).replace(/\\/g, '\\\\').replace(/"/g, '\\"').replace(/\n/g, '\\n') + '"';
const list = a => '{' + a.join(',') + '}';
const opt = a => (a && a.length ? list(a) : 'nil');
let lua = `-- GENERATED by tools/build-data.js from Questie's WoW Forever database
-- (QuestieDB ${tocVersion}, commit ${dbVersion}). Do not edit by hand: rebuild instead.
-- Questie data: GPL-3.0, https://github.com/Questie/Questie
--
-- QUESTS[id] = { name, level, minLevel, races, classes, zone, repeatable,
--                rep {factionID, amount, ...}, startNpcs, endNpcs, turnInItems,
--                startItems, preQuestOneOf, preQuestAll, exclusiveTo,
--                minRep {factionID, value}, maxRep {factionID, value}, startObjects, endObjects }
-- races/classes are bit masks (0 = everyone), zone is an AreaTable id (negative = quest sort).
local _, ns = ...

ns.DATA_VERSION = ${str(tocVersion)}

ns.QUESTS = {
`;
quests.sort((a, b) => a.id - b.id);
for (const q of quests) {
  lua += `[${q.id}]={${str(q.name)},${q.level},${q.minLevel},${q.races},${q.classes},${q.zone},${q.repeatable ? 'true' : 'false'},` +
    `${list(q.rep)},${opt(q.startNpc)},${opt(q.endNpc)},${opt(q.items)},${opt(q.startItem)},${opt(q.preOne)},${opt(q.preAll)},` +
    `${opt(q.excl)},${opt(q.minRep)},${opt(q.maxRep)},${opt(q.startObj)},${opt(q.endObj)}},\n`;
}
lua += '}\n\nns.NPCS = {\n';
for (const [id, n] of [...npcs].sort((a, b) => a[0] - b[0])) if (n) lua += `[${id}]=${str(n)},\n`;
lua += '}\n\nns.OBJECTS = {\n';
for (const [id, n] of [...objects].sort((a, b) => a[0] - b[0])) if (n) lua += `[${id}]=${str(n)},\n`;
lua += '}\n';
fs.writeFileSync(out, lua);

console.log(`quests with reputation: ${quests.length} (blacklisted skipped: ${skippedBlacklist})`);
console.log(`repeatable: ${quests.filter(q => q.repeatable).length}, with turn-in items: ${quests.filter(q => q.items.length).length}`);
console.log(`npcs: ${npcs.size}, objects: ${objects.size}, size: ${(lua.length / 1024).toFixed(0)} KB`);
console.log('factions:', [...factionCount].sort((a, b) => b[1] - a[1]).map(([f, c]) => f + ':' + c).join(' '));
