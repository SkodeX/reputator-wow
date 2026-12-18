// Runs the Reputator addon in a Lua VM (fengari) against wowmock.lua.
// Usage: npm install, then node run.js
// methods.lua lists the widget methods Blizzard documents for every
// supported client (copied from klarsicht-wow/tests, made by methods.js there).
const fs = require('fs');
const path = require('path');
const luaparse = require('luaparse');
const { lua, lauxlib, lualib, to_luastring, to_jsstring } = require('fengari');

const here = __dirname;
const addonDir = path.join(here, '..', 'Reputator');
const toc = fs.readFileSync(path.join(addonDir, 'Reputator.toc'), 'utf8');
const files = toc.split(/\r?\n/).map(l => l.trim()).filter(l => l && !l.startsWith('#'));

// 1) Lua 5.1 syntax, the game's dialect
for (const f of files) {
  luaparse.parse(fs.readFileSync(path.join(addonDir, f), 'utf8'), { luaVersion: '5.1' });
}

function run(scenario, locale) {
  const L = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(L);
  const fail = () => { throw new Error(to_jsstring(lua.lua_tostring(L, -1))); };
  const exec = (src, name) => {
    if (lauxlib.luaL_loadbuffer(L, to_luastring(src), null, to_luastring('@' + name)) !== lua.LUA_OK ||
        lua.lua_pcall(L, 0, 0, 0) !== lua.LUA_OK) fail();
  };
  const read = f => fs.readFileSync(f, 'utf8');
  exec('METHODS = (function() ' + read(path.join(here, 'methods.lua')) + ' end)()', 'methods.lua');
  exec(read(path.join(here, 'wowmock.lua')), 'wowmock.lua');
  exec(`MOCK.locale = "${locale}"; NS = {}`, 'setup');
  // Load the addon files in TOC order with the (addonName, namespace) varargs.
  for (const f of files) {
    if (lauxlib.luaL_loadbuffer(L, to_luastring(read(path.join(addonDir, f))), null,
        to_luastring('@Reputator/' + f)) !== lua.LUA_OK) fail();
    lua.lua_pushstring(L, to_luastring('Reputator'));
    lua.lua_getglobal(L, to_luastring('NS'));
    if (lua.lua_pcall(L, 2, 0, 0) !== lua.LUA_OK) fail();
  }
  exec(`local ok, err = xpcall(function() ${read(path.join(here, scenario + '.lua'))} end, debug.traceback)
        if not ok then error(err, 0) end`, scenario + '.lua');
}

let failed = 0, passed = 0;
for (const scenario of ['logic', 'ui']) {
  for (const locale of ['deDE', 'enUS']) {
    try { run(scenario, locale); passed++; console.log(`ok   ${scenario} ${locale}`); }
    catch (e) { failed++; console.log(`FAIL ${scenario} ${locale}:\n${e.message}\n`); }
  }
}
console.log(`${passed} passed, ${failed} failed`);
process.exit(failed ? 1 : 0);
