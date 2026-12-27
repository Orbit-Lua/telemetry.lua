local support = require("support")

support.test("waits for a sensor that never answers", function()
  os.execute("sleep 600")
end)

support.finish()
