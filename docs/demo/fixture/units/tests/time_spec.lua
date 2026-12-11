local support = require("support")
local units = require("units")

support.test("converts one minute", function()
  support.near(units.seconds(1), 60)
end)

support.test("converts one hour", function()
  support.near(units.seconds(60), 3600)
end)

support.test("keeps zero", function()
  support.near(units.seconds(0), 0)
end)

support.finish()
