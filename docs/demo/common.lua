-- Shared constants and helpers of the demo recorder. See README.md here.
local M = {}

M.ACCOUNT = "demo"
M.HOME = "/home/" .. M.ACCOUNT
M.HOST = "demo"
M.PROJECT = M.HOME .. "/units"
-- The clone of the recorded commit sits where the README install puts it.
M.DEPS = ".deps/telemetry.lua"
M.SUITES = { "length", "mass", "temperature", "time" }
M.DEFECT = "5 / 8"
M.FIX = "5 / 9"

---@class Telemetry.DemoTape
---@field name string The tape NAME.tape makes NAME.gif.
---@field commands {command: string, status: integer}[] The commands in order, each with its expected status.
---@field live integer Runs with the live view.
---@field fixed boolean Whether the tape fixes the defect.
---@field seconds integer Longest GIF.
---@field bytes integer Largest GIF.

---@type Telemetry.DemoTape[]
M.TAPES = {
  {
    name = "demo",
    commands = {
      { command = "nvim --headless --clean -l scripts/test.lua", status = 1 },
      { command = "sed -i 's|5 / 8|5 / 9|' lua/units.lua", status = 0 },
      { command = "luajit scripts/test.lua", status = 0 },
    },
    live = 2,
    fixed = true,
    seconds = 30,
    bytes = 1000000,
  },
  {
    name = "runs",
    commands = {
      { command = "luajit scripts/test.lua | cat", status = 0 },
      {
        command = "nvim --headless --clean -l scripts/plenary.lua",
        status = 0,
      },
      { command = "luajit scripts/slow.lua 2000", status = 1 },
      { command = "luajit scripts/slow.lua", status = 130 },
    },
    live = 3,
    fixed = false,
    seconds = 45,
    bytes = 1500000,
  },
}

M.WIDTH, M.HEIGHT = 1280, 720

---Stop the run. The caller removes the work directory and publishes nothing.
---@param gate string
---@param message string
function M.reject(gate, message)
  error({ rejected = gate .. " gate: " .. message }, 0)
end

---@param path string
---@return string
function M.read(path)
  local file = assert(io.open(path, "rb"))
  local text = file:read("*a")
  file:close()
  return text
end

---@param path string
---@param text string
function M.write(path, text)
  local file = assert(io.open(path, "wb"))
  file:write(text)
  file:close()
end

---Run one command and return its trimmed output.
---@param argv string[]
---@param opts? {cwd?: string, env?: table<string, string>, check?: boolean, gate?: string}
---@return string output
---@return integer code
function M.run(argv, opts)
  opts = opts or {}
  local result =
    vim.system(argv, { cwd = opts.cwd, env = opts.env, text = true }):wait()
  if result.code ~= 0 and opts.check ~= false then
    io.stderr:write(result.stdout or "", result.stderr or "")
    M.reject(opts.gate or "Setup", table.concat(argv, " ") .. " failed")
  end

  return vim.trim(result.stdout or ""), result.code
end

---Each file below a directory, as sorted relative paths. Skips the subtree
---`skip` when given.
---@param root string
---@param skip? string
---@return string[]
function M.files(root, skip)
  local names = {}
  local walk = {
    depth = math.huge,
    skip = function(dir)
      return dir ~= skip
    end,
  }
  for name, kind in vim.fs.dir(root, walk) do
    local skipped = skip and vim.startswith(name, skip .. "/")
    if kind == "file" and not skipped then
      names[#names + 1] = name
    end
  end

  table.sort(names)
  return names
end

return M
