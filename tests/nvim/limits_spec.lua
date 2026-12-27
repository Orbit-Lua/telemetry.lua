-- The code limits check on small files, run as `just lint` runs it.
local root = vim.env.TELEMETRY_REPOSITORY
local directory

---@return integer code
---@return string output
local function run()
  local result = vim
    .system({
      vim.v.progpath,
      "--headless",
      "--clean",
      "-i",
      "NONE",
      "-l",
      root .. "/scripts/limits.lua",
      directory,
    }, { text = true })
    :wait(30000)

  return result.code, result.stdout .. result.stderr
end

---@param lines string[]
---@return integer code
---@return string output
local function check(lines)
  vim.fn.writefile(lines, directory .. "/sample.lua")
  return run()
end

---@param count integer
---@return string[]
local function filler(count)
  local lines = {}
  for index = 1, count do
    lines[index] = "print(" .. index .. ")"
  end

  return lines
end

-- Returns a function whose innermost statement is `depth` blocks deep. It
-- uses each kind of block, and its innermost block calls a nested function
-- with one more block, which starts at zero.
---@param depth integer
---@return string[]
local function nested(depth)
  local pairs_of = {
    { "if x then", "elseif y then print(1) else print(2) end" },
    { "for _ = 1, 2 do", "end" },
    { "while x do", "end" },
    { "repeat", "until x" },
    { "do", "end" },
  }
  local lines = { "return function(x, y)" }

  for level = 1, depth do
    lines[#lines + 1] = pairs_of[level][1]
  end

  lines[#lines + 1] = "x(function() if y then print(3) end end)"

  for level = depth, 1, -1 do
    lines[#lines + 1] = pairs_of[level][2]
  end

  lines[#lines + 1] = "end"
  return lines
end

---@param expected string
---@param lines string[]
local function rejects(expected, lines)
  local code, output = check(lines)
  assert.are.equal(1, code, output)
  assert.is_truthy(output:find(expected, 1, true), output)
end

---@param lines string[]
local function accepts(lines)
  local code, output = check(lines)
  assert.are.equal(0, code, output)
end

---@param count integer
---@return string[]
local function long_function(count)
  local lines = filler(count - 2)
  table.insert(lines, 1, "local function long()")
  lines[#lines + 1] = "end"
  return vim.list_extend({ "local x = 1" }, lines)
end

describe("the limits check", function()
  before_each(function()
    directory = vim.fs.normalize(vim.fn.tempname())
    vim.fn.mkdir(directory, "p")
  end)

  after_each(function()
    vim.fn.delete(directory, "rf")
  end)

  it("limits a file to 400 lines", function()
    accepts(filler(400))
    rejects(
      "sample.lua:401: the file has 401 lines, the limit is 400",
      filler(401)
    )
  end)

  it("limits a function to 60 lines", function()
    accepts(long_function(60))
    rejects(
      "sample.lua:2: the function has 61 lines, the limit is 60",
      long_function(61)
    )
  end)

  it("limits the nesting to four levels", function()
    accepts(nested(4))
    rejects("sample.lua:6: the block is at level 5, the limit is 4", nested(5))
  end)

  it("rejects a file that it cannot parse", function()
    rejects("sample.lua: cannot parse the file", { "local = = 1" })
  end)

  it("rejects a directory without Lua files", function()
    local code, output = run()
    assert.are.equal(1, code, output)
    assert.is_truthy(output:find("no Lua files", 1, true), output)
  end)
end)
