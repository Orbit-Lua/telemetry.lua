-- Install the pinned test dependencies into .deps/: git clones at their
-- commits, and luv for the host specs under LuaJIT and Lua 5.1.
-- Usage: nvim --headless --clean -u NONE -l scripts/deps.lua

---@class Telemetry.Dependency
---@field name string Directory name below .deps/.
---@field url string Git remote.
---@field commit string Pinned commit that exists on the remote.

---@type Telemetry.Dependency[]
local dependencies = {
  {
    name = "plenary.nvim",
    url = "https://github.com/nvim-lua/plenary.nvim.git",
    commit = "74b06c6c75e4eeb3108ec01852001636d85a932b",
  },
}

-- The release that Validate installs for the other interpreters.
local luv = "1.52.1-0"

---@param command string[]
local function run(command)
  local result = vim.system(command, { text = true }):wait(300000)

  if result.code ~= 0 then
    local message = table.concat(command, " ") .. " failed:\n"
    error(message .. (result.stderr or ""), 0)
  end
end

local root = vim.fn.getcwd() .. "/.deps"
vim.fn.mkdir(root, "p")

for _, dependency in ipairs(dependencies) do
  local path = root .. "/" .. dependency.name

  if vim.fn.isdirectory(path .. "/.git") == 0 then
    run({ "git", "clone", "--filter=blob:none", dependency.url, path })
  end

  run({ "git", "-C", path, "fetch", "--quiet", "origin", dependency.commit })
  run({
    "git",
    "-C",
    path,
    "checkout",
    "--quiet",
    "--detach",
    dependency.commit,
  })
end

-- `nvim` runs every other spec group without luv, so a host without LuaRocks
-- stays usable.
local luarocks = vim.fn.exepath("luarocks")

if luarocks == "" then
  print("luarocks not found, luv skipped: set LUA_CPATH for `just test-hosts`")
else
  run({
    luarocks,
    "--lua-version",
    "5.1",
    "--tree",
    root .. "/luarocks",
    "install",
    "luv",
    luv,
  })
end
