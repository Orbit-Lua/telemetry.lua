# The README GIF: a runner script runs four suites under Neovim and reports a
# failed test; a one-line fix follows; the script runs again with LuaJIT and
# luv, and each suite passes. Run it through record.lua, which supplies the
# output and the session that the hidden line enters.
# Each Wait+Screen names text that only the real output prints. A beat that
# fails ends the tape with an error, and the recorder publishes nothing.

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

# Beat 1: run the suites under Neovim. lua/units.lua has a deliberate defect.
Sleep 500ms
Type "nvim --headless --clean -l scripts/test.lua"
Enter
Wait+Screen /Failed: tests\/temperature_spec\.lua/
Wait
Sleep 3.5s

# Beat 2: fix the defect.
Type "sed -i 's|5 / 8|5 / 9|' lua/units.lua"
Enter
Wait
Sleep 800ms

# Beat 3: run the same script with LuaJIT and luv.
Type "luajit scripts/test.lua"
Enter
Wait+Screen /4 of 4 test suites passed/
Wait
Sleep 3s

Hide
Type "exit"
Enter
Sleep 500ms
