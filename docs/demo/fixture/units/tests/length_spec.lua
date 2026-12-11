local support = require("support")
local units = require("units")

support.test("converts one mile", function()
  support.near(units.kilometers(1), 1.609344)
end)

support.test("converts ten miles", function()
  support.near(units.kilometers(10), 16.09344)
end)

support.test("keeps zero", function()
  support.near(units.kilometers(0), 0)
end)

support.finish()
