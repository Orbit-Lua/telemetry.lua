-- Check the code limits of AGENTS.md with the Lua parser of Neovim.
-- Usage: nvim --headless --clean -i NONE -l scripts/limits.lua <directory>...
--
-- A function counts from the line of `function` to the line of its `end`. Its
-- blocks start at level zero, also when another function contains it.

local limits = { file = 400, func = 60, level = 4 }

local functions = { function_declaration = true, function_definition = true }

-- An `elseif` or `else` belongs to the block of its `if`.
local blocks = {
  if_statement = true,
  for_statement = true,
  while_statement = true,
  repeat_statement = true,
  do_statement = true,
}

---@param path string
---@return string
local function read(path)
  local file = assert(io.open(path, "rb"))
  local text = file:read("*a")
  file:close()
  return text
end

---@param directory string
---@param paths string[]
local function collect(directory, paths)
  for name, kind in vim.fs.dir(directory, { depth = math.huge }) do
    if kind == "file" and name:match("%.lua$") then
      paths[#paths + 1] = directory .. "/" .. name
    end
  end
end

---@param node TSNode
---@param level integer Level of the block that contains the node.
---@param report fun(line: integer, message: string)
local function visit(node, level, report)
  local first, _, last = node:range()

  if functions[node:type()] then
    local count = last - first + 1
    level = 0

    if count > limits.func then
      report(
        first + 1,
        ("the function has %d lines, the limit is %d"):format(
          count,
          limits.func
        )
      )
    end
  elseif blocks[node:type()] then
    level = level + 1

    if level > limits.level then
      report(
        first + 1,
        ("the block is at level %d, the limit is %d"):format(
          level,
          limits.level
        )
      )
    end
  end

  for child in node:iter_children() do
    visit(child, level, report)
  end
end

---@param path string
---@return string[] findings
local function inspect(path)
  local findings = {}
  local function report(line, message)
    findings[#findings + 1] = ("%s:%d: %s"):format(path, line, message)
  end

  local text = read(path)
  local _, count = text:gsub("\n", "")

  if text:match("[^\n]$") then
    count = count + 1
  end

  if count > limits.file then
    report(
      limits.file + 1,
      ("the file has %d lines, the limit is %d"):format(count, limits.file)
    )
  end

  local root = vim.treesitter.get_string_parser(text, "lua"):parse()[1]:root()

  if root:has_error() then
    findings[#findings + 1] = path .. ": cannot parse the file"
  end

  visit(root, 0, report)
  return findings
end

local paths = {}
for _, directory in ipairs(arg) do
  collect(directory, paths)
end
table.sort(paths)

if #paths == 0 then
  io.stderr:write("no Lua files in: ", table.concat(arg, " "), "\n")
  os.exit(1)
end

local failed = false
for _, path in ipairs(paths) do
  for _, finding in ipairs(inspect(path)) do
    failed = true
    io.stderr:write(finding, "\n")
  end
end

os.exit(failed and 1 or 0)
