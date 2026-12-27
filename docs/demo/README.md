# Record the demo

[record.lua](record.lua) records `docs/images/demo.gif` in a disposable session.
The session cannot read your configuration, your data or your home directory.

| Asset | Tape | Story |
| --- | --- | --- |
| `docs/images/demo.gif` | [demo.tape](demo.tape) | A runner script runs four suites under Neovim and reports two failed tests. `sed` fixes the defect. The script runs again with LuaJIT and luv, and each suite passes. |

## Record

The host needs Linux with user namespaces, Nix and Git.
It also needs Bash, `script` and `unshare` from util-linux, and `fc-match` from fontconfig.
One nixpkgs revision pins [VHS](https://github.com/charmbracelet/vhs), ffmpeg, Neovim, LuaJIT, luv and the font.

1. Commit the recorder, the tape and the fixture. Push the commit to `main`.
2. Run the recorder from the repository root:

   ```sh
   nix shell github:NixOS/nixpkgs/9166c1c574e359658c018c4a8a852ded7e553a18#{vhs,ffmpeg,neovim,luajit} -c nvim -l docs/demo/record.lua
   ```

3. Inspect the first, the middle and the last frame of the GIF, and the frame of each beat.
4. Commit the GIF. Write `Recorded from commit <sha>.` in the commit body, with the commit that the recorder printed.

Never run the recorder automatically.

| Option | Effect |
| --- | --- |
| `--out DIR` | Also copy the GIF, the tape, the transcript and the status file to `DIR`. |
| `--rehearse` | Record a commit that is not on `origin/main` into `--out`. Publish nothing. |

The recorder is split into [common.lua](common.lua), [session.lua](session.lua) and [gates.lua](gates.lua).

## What a run does

1. It stops unless the worktree is clean and `HEAD` is an ancestor of `origin/main`.
2. It builds the pinned font and luv. It writes a fontconfig file that knows no other font.
3. It creates the session home in a new temporary directory under `/var/tmp`.
4. It runs the tape in VHS. ffmpeg reduces the GIF to 15 frames each second and 256 colors.
5. It runs the gates. Then it creates `docs/images/` when it is missing, and it replaces `docs/images/demo.gif`.
6. It removes the temporary directory.

## The session

Each command runs in new user, mount, UTS, network and PID namespaces, as the mapped root.
There, `/home` holds only the account `demo`, `/tmp` is empty, and the host name is `demo`.
The network namespace has no interface but loopback.
The environment holds only `HOME`, `USER`, `LOGNAME`, `SHELL`, `PATH`, `TERM`, `COLORTERM`, `LANG`, `LUA_CPATH` and the status file path.
It holds no `CI`, `GITHUB_ACTIONS`, `NO_COLOR` or `TELEMETRY_` variable, so telemetry selects the live view.
`PATH` keeps your entries that resolve outside `/home`. Neovim and LuaJIT must come from the pinned revision.

The session home holds these parts:

- `~/units` is a copy of [fixture/units](fixture/units), a project that uses telemetry as the README usage does.
- `~/units/.deps/telemetry.lua` is a clone of the recorded commit, without its remote.
- `~/.bashrc` sets the prompt to `$` and a space, and writes the status of each command to the status file.

These are the limits of the session:

- The session has no network. telemetry is the recorded commit at `.deps/telemetry.lua`, not a release tag.
- Neovim, LuaJIT, luv, VHS, ffmpeg and the font come from the pinned nixpkgs revision.
- nixpkgs LuaJIT does not find luv. The recorder sets `LUA_CPATH` to the pinned luv.
- Each fixture test waits 0.4 s, so that a reader can follow the live view.
- `lua/units.lua` of the fixture has a deliberate defect, which beat 2 fixes.
- The recorder runs on Linux only.
- No hidden setup runs a program of the story. The speed factor is 1. No stand-in exists.

## Gates

A gate that fails publishes nothing. Each rejection names its gate.

- **Source.** The worktree is clean, and `HEAD` is on `origin/main`. `--rehearse` skips the second check.
- **Tape.** The first typed line of the tape is hidden and enters the session.
- **Font.** `fc-match` resolves the regular and the bold font to the pinned package.
- **Tools.** In the session, `nvim` and `luajit` come from `/nix/store`, and `luajit` finds the pinned luv.
- **Clean trees.** The clone is at the recorded commit, and it has no change before and after the tape.
- **Fixture.** `lua/units.lua` of the clone holds `5 / 8` exactly one time.
- **Project.** Before the tape, `~/units` equals the fixture, `.deps` aside. After it, only `5 / 9` in `lua/units.lua` differs.
- **Beats.** Each `Wait+Screen` of the tape matches. A beat that fails stops VHS.
- **Statuses.** The shell ran only the three commands of the tape, with the statuses 1, 0 and 0.
- **Story.** The transcript shows each running suite, the failure and the summary of the first run. It shows four passed suites and no `FAIL` after the third command.
- **Live.** The raw transcript holds two hide-cursor and two show-cursor sequences. The plain view writes neither.
- **Identifiers.** The transcript, without terminal controls, holds none of the patterns below.
- **Budget.** The GIF is 1280x720, 30 s or shorter, and 1 000 000 bytes or smaller.

The identifier gate searches for these patterns, with your account and host name:

- `-dirty`
- `/home/<account>` and `C:\Users\<account>`
- `<account>@` and `@<hostname>`
- An email address other than `git@<host>`
