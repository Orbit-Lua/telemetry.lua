-- Run a Plenary busted spec through telemetry, as the README describes.
local deps = ".deps/telemetry.lua/lua/?.lua;.deps/telemetry.lua/lua/?/init.lua;"
package.path = deps .. package.path

local telemetry = require("telemetry")
local path = "tests/plenary_spec.lua"

telemetry.exit(telemetry.run({
  title = "plenary",
  suites = {
    {
      name = path,
      argv = {
        "nvim",
        "--headless",
        "--clean",
        "--cmd",
        "set runtimepath^=.,.deps/telemetry.lua,.deps/plenary.nvim",
        "-l",
        "tests/busted.lua",
        path,
      },
    },
  },
}))
