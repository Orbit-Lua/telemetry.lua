-- The gates of the demo recorder. Each rejection names its gate.
-- See README.md here.
local common = dofile(
  vim.fs.joinpath(
    vim.fs.dirname(debug.getinfo(1, "S").source:sub(2)),
    "common.lua"
  )
)
local uv = vim.uv
local reject, read = common.reject, common.read
local M = {}

M.ENTER = [[Type 'source "$DEMO_ENTER"']]

---Reject a tape that types anything before its hidden line enters the session.
---@param name string
---@param tape string
function M.tape(name, tape)
  local hidden = false
  for line in vim.gsplit(tape, "\n") do
    if line == "Hide" or line == "Show" then
      hidden = line == "Hide"
    elseif vim.startswith(line, "Type") then
      if line ~= M.ENTER or not hidden then
        reject("Tape", name .. ".tape must enter the session first, hidden")
      end

      return
    end
  end

  reject("Tape", name .. ".tape never enters the session")
end

---The commit to record: a clean worktree whose HEAD is on origin/main.
---@param repo string
---@param rehearse boolean
---@return string sha
function M.source(repo, rehearse)
  if common.run({ "git", "-C", repo, "status", "--porcelain" }) ~= "" then
    reject("Source", "the worktree is dirty; commit first")
  end

  local ancestor = { "merge-base", "--is-ancestor", "HEAD", "origin/main" }
  local _, code = common.run(
    vim.list_extend({ "git", "-C", repo }, ancestor),
    { check = false }
  )
  if code ~= 0 and not rehearse then
    reject("Source", "HEAD is not on origin/main; push the recorder first")
  end

  return (common.run({ "git", "-C", repo, "rev-parse", "HEAD" }))
end

---Reject a clone that is not at the recorded commit or has a change.
---@param clone string
---@param sha string
---@param moment string
function M.clean_tree(clone, sha, moment)
  if common.run({ "git", "-C", clone, "rev-parse", "HEAD" }) ~= sha then
    reject("Clean trees", ("the clone is not at %s %s"):format(sha, moment))
  end

  local status = common.run({ "git", "-C", clone, "status", "--porcelain" })
  if status ~= "" then
    reject("Clean trees", ("the clone is dirty %s:\n%s"):format(moment, status))
  end
end

---Reject a fixture without exactly one defect.
---@param fixture string
function M.fixture(fixture)
  local text = read(vim.fs.joinpath(fixture, "lua", "units.lua"))
  local _, count = text:gsub(vim.pesc(common.DEFECT), "")
  if count ~= 1 then
    reject(
      "Fixture",
      ("lua/units.lua holds `%s` %d times, not 1"):format(common.DEFECT, count)
    )
  end
end

---Reject a project that differs from the fixture. After a tape that fixes the
---defect, only the fix of lua/units.lua differs.
---@param project string
---@param fixture string
---@param tape Telemetry.DemoTape
---@param after boolean
function M.project(project, fixture, tape, after)
  local moment = after and "after the tape" or "before the tape"
  local names = common.files(fixture)
  local found = common.files(project, ".deps")
  if not vim.deep_equal(found, names) then
    reject(
      "Project",
      ("~/units holds other files %s: %s"):format(
        moment,
        table.concat(found, ", ")
      )
    )
  end

  for _, name in ipairs(names) do
    local expected = read(vim.fs.joinpath(fixture, name))
    if after and tape.fixed and name == "lua/units.lua" then
      expected = expected:gsub(vim.pesc(common.DEFECT), common.FIX)
    end
    if read(vim.fs.joinpath(project, name)) ~= expected then
      reject("Project", ("%s differs %s"):format(name, moment))
    end
  end
end

---Accept only the commands of the tape, each with its expected status.
---@param status string
---@param tape Telemetry.DemoTape
function M.statuses(status, tape)
  local ran = {}
  for line in vim.gsplit(status, "\n", { trimempty = true }) do
    local code, command = line:match("^(%d+)\t(.*)$")
    -- The first prompt of a shell writes a line without a command.
    if command ~= "" and command ~= "clear" then
      ran[#ran + 1] = { command = command, status = tonumber(code) }
    end
  end

  if not vim.deep_equal(ran, tape.commands) then
    local lines = vim.tbl_map(function(entry)
      return ("`%s` -> %s"):format(entry.command, entry.status)
    end, ran)
    reject("Statuses", "the shell ran " .. table.concat(lines, "; "))
  end
end

---Find each needle in order, starting at `from`. Return the end of the last.
---@param text string
---@param from integer
---@param needles string[]
---@param part string
---@return integer
local function in_order(text, from, needles, part)
  for _, needle in ipairs(needles) do
    local _, finish = text:find(needle, from, true)
    if not finish then
      reject("Story", ("%s lacks `%s` in order"):format(part, needle))
    end
    from = finish + 1
  end

  return from
end

---The story of each tape, by its name.
---@type table<string, fun(text: string, commands: {command: string}[])>
local stories = {}

function stories.demo(text, commands)
  local first, third = commands[1].command, commands[3].command
  local start = text:find(first, 1, true)
  local proof = start and text:find(third, start, true)
  if not proof then
    reject("Story", "the transcript lacks the first or the third command")
  end

  local before = text:sub(start, proof - 1)
  local after = text:sub(proof)
  local running, passed = {}, {}
  for _, name in ipairs(common.SUITES) do
    running[#running + 1] = "▶ tests/" .. name .. "_spec.lua"
    passed[#passed + 1] = "ok tests/" .. name .. "_spec.lua"
  end
  in_order(before, 1, running, "the first run")
  in_order(before, 1, {
    "FAIL tests/temperature_spec.lua",
    "expected 100, got 112.5",
    "3 of 4 test suites passed",
    "Tests: 10 passed, 2 failed.",
    "Failed: tests/temperature_spec.lua",
  }, "the first run")
  local from = in_order(after, 1, passed, "the third run")
  in_order(
    after,
    from,
    { "4 of 4 test suites passed", "Tests: 12 passed, 0 failed." },
    "the third run"
  )
  if after:find("FAIL", 1, true) then
    reject("Story", "the third run prints FAIL")
  end
end

function stories.runs(text, commands)
  in_order(text, 1, {
    commands[1].command,
    "ok tests/length_spec.lua",
    "FAIL tests/temperature_spec.lua",
    "expected 100, got 112.5",
    "3 of 4 test suites passed",
    commands[2].command,
    "converts miles to kilometers",
    "1 of 1 plenary suites passed",
    "Tests: 2 passed, 0 failed.",
    commands[3].command,
    "TIMEOUT tests/slow_spec.lua",
    "timed out after 2000 ms",
    commands[4].command,
    "waits for a sensor that never answers",
    "Interrupted.",
  }, "the transcript")
end

---Reject a transcript that lacks a line of the story.
---@param text string the cleaned transcript
---@param tape Telemetry.DemoTape
function M.story(text, tape)
  stories[tape.name](text, tape.commands)
end

---Reject a transcript without the live view in each run that shows it. The
---plain view writes no cursor control.
---@param raw string
---@param tape Telemetry.DemoTape
function M.live(raw, tape)
  for _, sequence in ipairs({ "\27[?25l", "\27[?25h" }) do
    local _, count = raw:gsub(vim.pesc(sequence), "")
    if count ~= tape.live then
      local name = sequence:sub(-1) == "l" and "hide" or "show"
      local message = "the transcript holds %d %s-cursor sequences, not %d"
      reject("Live", message:format(count, name, tape.live))
    end
  end
end

---A transcript as text, without terminal controls.
---@param raw string
---@return string
function M.clean(raw)
  raw = raw:gsub("\27%][^\7\27]*\7", ""):gsub("\27%][^\7\27]*\27\\", "")
  raw = raw:gsub("\27%[[0-?]*[ -/]*[@-~]", "")
  return (
    raw:gsub("\27[()][0-9A-Za-z]", ""):gsub("\27[=>78]", ""):gsub("%z", "")
  )
end

---Reject a transcript that holds a maintainer identifier. The account and the
---host name come from the host at run time.
---@param text string the cleaned transcript
function M.identifiers(text)
  local account, hostname = uv.os_get_passwd().username, uv.os_gethostname()
  local found = {}
  local lower = text:lower()
  local fixed = {
    "-dirty",
    "/home/" .. account,
    "c:\\users\\" .. account,
    account .. "@",
    "@" .. hostname,
  }
  for _, needle in ipairs(fixed) do
    if lower:find(needle:lower(), 1, true) then
      found[#found + 1] = needle
    end
  end

  for address in text:gmatch("[%w.+-]+@[%w-]+%.[%w.-]*%a%a") do
    if not vim.startswith(address, "git@") then
      found[#found + 1] = address
    end
  end

  if #found > 0 then
    reject("Identifiers", "a maintainer identifier reached the transcript")
  end
end

---Reject a GIF outside its budget. Return its summary.
---@param path string
---@param tape Telemetry.DemoTape
---@return string
function M.budget(path, tape)
  local probe = common.run({
    "ffprobe",
    "-v",
    "error",
    "-show_entries",
    "stream=width,height:format=duration",
    "-of",
    "json",
    path,
  })
  local data = vim.json.decode(probe)
  local width, height = data.streams[1].width, data.streams[1].height
  local bytes = assert(uv.fs_stat(path)).size
  local seconds = tonumber(data.format.duration)
  local summary = ("%s: %dx%d, %d bytes, %.1f s"):format(
    vim.fs.basename(path),
    width,
    height,
    bytes,
    seconds
  )
  if width ~= common.WIDTH or height ~= common.HEIGHT then
    reject(
      "Budget",
      ("%s; expected %dx%d"):format(summary, common.WIDTH, common.HEIGHT)
    )
  end

  if bytes > tape.bytes or seconds > tape.seconds then
    reject("Budget", summary .. "; over its budget")
  end

  return summary
end

return M
