-- Report each Plenary test to telemetry, then run one spec.
require("telemetry.busted").install()
require("plenary.busted").run(arg[1])
