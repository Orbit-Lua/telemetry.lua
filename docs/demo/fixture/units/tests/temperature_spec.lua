local support = require("support")
local units = require("units")

support.test("converts freezing water", function()
  support.near(units.celsius(32), 0)
end)

support.test("converts boiling water", function()
  support.near(units.celsius(212), 100)
end)

support.test("converts body temperature", function()
  support.near(units.celsius(98.6), 37)
end)

support.finish()
