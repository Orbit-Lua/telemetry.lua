# The runs GIF: the plain view on a pipe, a Plenary spec, a timeout and Ctrl-C.
# Run it through record.lua, which supplies the output and the session that the
# hidden line enters.
# Each Wait+Screen names text that only the real output prints. A beat that
# fails ends the tape with an error, and the recorder publishes nothing.
# Wait+Screen reads the first screen of the scrollback, so a hidden `clear` stands
# before each beat that would scroll.

Set Shell bash
Set FontSize 18
Set LetterSpacing 0
Set FontFamily "FiraCode Nerd Font"
Set Width 1280
Set Height 720
Set Padding 24
Set Theme "TokyoNight"
Set TypingSpeed 60ms
Set WaitPattern /^\$\s*$/
Set WaitTimeout 30s

Hide
Type 'source "$DEMO_ENTER"'
Enter
Wait
Type "clear"
Enter
Wait
Show

# Beat 1: a pipe gets the plain view. lua/units.lua has a deliberate defect.
Sleep 500ms
Type "luajit scripts/test.lua | cat"
Enter
Wait+Screen /Failed: tests\/temperature_spec\.lua/
Wait
Sleep 3s

# Beat 2: a Plenary spec reports each test.
Type "nvim --headless --clean -l scripts/plenary.lua"
Enter
Wait+Screen /1 of 1 plenary suites passed/
Wait
Sleep 2s

Hide
Type "clear"
Enter
Wait
Show

# Beat 3: a suite that never ends reaches its timeout.
Type "luajit scripts/slow.lua 2000"
Enter
Wait+Screen /timed out after 2000 ms/
Wait
Sleep 2500ms

Hide
Type "clear"
Enter
Wait
Show

# Beat 4: Ctrl-C stops the suite, and the prompt comes back.
Type "luajit scripts/slow.lua"
Enter
Wait+Screen /slow_spec\.lua\s+waits for a sensor/
Sleep 1500ms
Ctrl+C
Wait+Screen /Interrupted\./
Wait
Sleep 3s

Hide
Type "exit"
Enter
Sleep 500ms
