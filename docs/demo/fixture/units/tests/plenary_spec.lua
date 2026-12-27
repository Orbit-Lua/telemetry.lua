local units = require("units")

-- Each test waits 0.4 s, so that a reader can follow the live view.
describe("units", function()
  before_each(function()
    vim.uv.sleep(400)
  end)

  it("converts miles to kilometers", function()
    assert.is_true(math.abs(units.kilometers(1) - 1.609344) < 1e-9)
  end)

  it("converts pounds to kilograms", function()
    assert.is_true(math.abs(units.kilograms(1) - 0.45359237) < 1e-9)
  end)
end)
