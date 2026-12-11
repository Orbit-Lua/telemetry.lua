-- Run the demo specs through telemetry, as the README usage does.
local deps = ".deps/telemetry.lua/lua/?.lua;.deps/telemetry.lua/lua/?/init.lua;"
package.path = deps .. package.path

local telemetry = require("telemetry")

---@type Telemetry.Suite[]
local suites = {}
for _, name in ipairs({ "length", "mass", "temperature", "time" }) do
  local path = "tests/" .. name .. "_spec.lua"
  suites[#suites + 1] = {
    name = path,
    argv = { "luajit", path },
    -- The child finds the project and telemetry.event through LUA_PATH.
    env = { LUA_PATH = "lua/?.lua;tests/?.lua;" .. deps .. ";" },
  }
end

telemetry.exit(telemetry.run({ title = "test", suites = suites }))
