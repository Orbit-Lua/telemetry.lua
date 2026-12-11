-- Test helper of the demo specs: report each test and count the failures.
local event = require("telemetry.event")

local M = {}
local failed = 0

---@param name string
---@param body fun()
function M.test(name, body)
  local ok, err = event.test(name, function()
    -- Each test waits 0.4 s, so that a reader can follow the live view.
    os.execute("sleep 0.4")
    body()
  end)

  if not ok then
    failed = failed + 1
    io.stderr:write((err or ""):match("^[^\n]*"), "\n")
  end
end

---@param actual number
---@param expected number
function M.near(actual, expected)
  if math.abs(actual - expected) > 1e-9 then
    error(string.format("expected %s, got %s", expected, actual), 2)
  end
end

function M.finish()
  os.exit(failed == 0 and 0 or 1)
end

return M
