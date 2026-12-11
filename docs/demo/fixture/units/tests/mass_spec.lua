local support = require("support")
local units = require("units")

support.test("converts one pound", function()
  support.near(units.kilograms(1), 0.45359237)
end)

support.test("converts a stone", function()
  support.near(units.kilograms(14), 6.35029318)
end)

support.test("keeps zero", function()
  support.near(units.kilograms(0), 0)
end)

support.finish()
