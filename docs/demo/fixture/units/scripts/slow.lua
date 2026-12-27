-- Run a suite that never ends. The argument is its timeout in milliseconds.
-- Without it, the default of 120 s applies.
local deps = ".deps/telemetry.lua/lua/?.lua;.deps/telemetry.lua/lua/?/init.lua;"
package.path = deps .. package.path

local telemetry = require("telemetry")
local path = "tests/slow_spec.lua"

telemetry.exit(telemetry.run({
  title = "slow",
  suites = {
    {
      name = path,
      argv = { "luajit", path },
      env = { LUA_PATH = "lua/?.lua;tests/?.lua;" .. deps .. ";" },
      timeout = tonumber(arg[1]),
    },
  },
}))
