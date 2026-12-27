# Record the demo

[record.lua](record.lua) records the README GIFs in disposable sessions, one for each tape.
A session cannot read your configuration, your data or your home directory.

| Asset | Tape | Story |
| --- | --- | --- |
| `docs/images/demo.gif` | [demo.tape](demo.tape) | A runner script runs four suites under Neovim and reports two failed tests. `sed` fixes the defect. The script runs again with LuaJIT and luv, and each suite passes. |
| `docs/images/runs.gif` | [runs.tape](runs.tape) | A pipe gets the plain view. A Plenary spec reports its tests. One slow suite reaches its timeout, and Ctrl-C stops the next one. |

## Record

The host needs Linux with user namespaces, Nix and Git.
It also needs Bash, `script` and `unshare` from util-linux, and `fc-match` from fontconfig.
One nixpkgs revision pins [VHS](https://github.com/charmbracelet/vhs), ffmpeg, Neovim, LuaJIT, luv and the font.

1. Commit the recorder, the tapes and the fixture. Push the commit to `main`.
2. Run the recorder from the repository root:

   ```sh
   nix shell github:NixOS/nixpkgs/9166c1c574e359658c018c4a8a852ded7e553a18#{vhs,ffmpeg,neovim,luajit} -c nvim -l docs/demo/record.lua
   ```

3. Inspect the first, the middle and the last frame of each GIF, and the frame of each beat.
4. Commit the GIFs. Write `Recorded from commit <sha>.` in the commit body, with the commit that the recorder printed.

Never run the recorder automatically. Only the Plenary fetch needs the network, and it runs outside the session.

| Option | Effect |
| --- | --- |
| `--out DIR` | Also copy the GIF, the tape, the transcript and the status file of each tape to `DIR/<tape>`. |
| `--rehearse` | Record a commit that is not on `origin/main` into `--out`. Publish nothing. |
| `--tape NAME` | Rehearse only this tape. |

The recorder is split into [common.lua](common.lua), [session.lua](session.lua) and [gates.lua](gates.lua).

## What a run does

1. It stops unless the worktree is clean and `HEAD` is an ancestor of `origin/main`.
2. It builds the pinned font and luv. It writes a fontconfig file that knows no other font.
3. For each tape, it creates a new session home in a temporary directory under `/var/tmp`.
4. It runs each tape in VHS. ffmpeg reduces each GIF to 15 frames each second and 256 colors.
5. It runs the gates. Then it creates `docs/images/` when it is missing, and it replaces all GIFs there, or none.
6. It removes the temporary directory.

## The session

Each command runs in new user, mount, UTS, network and PID namespaces, as the mapped root.
There, `/home` holds only the account `demo`, `/tmp` is empty, and the host name is `demo`.
The network namespace has no interface but loopback.
The environment holds only `HOME`, `USER`, `LOGNAME`, `SHELL`, `PATH`, `TERM`, `COLORTERM`, `LANG`, `LUA_CPATH` and the status file path.
It holds no `CI`, `GITHUB_ACTIONS`, `NO_COLOR` or `TELEMETRY_` variable, so telemetry selects the live view on the terminal.
`PATH` keeps your entries that resolve outside `/home`. Neovim and LuaJIT must come from the pinned revision.

The session home holds these parts:

- `~/units` is a copy of [fixture/units](fixture/units), a project that uses telemetry as the README usage does.
- `~/units/.deps/telemetry.lua` is a clone of the recorded commit, without its remote.
- `~/units/.deps/plenary.nvim` is at the commit that `scripts/deps.lua` of the recorded commit pins.
- `~/.bashrc` sets the prompt to `$` and a space, and writes the status of each command to the status file.

These are the limits of the session:

- The session has no network. telemetry is the recorded commit at `.deps/telemetry.lua`, not a release tag.
- Neovim, LuaJIT, luv, VHS, ffmpeg and the font come from the pinned nixpkgs revision.
- nixpkgs LuaJIT does not find luv. The recorder sets `LUA_CPATH` to the pinned luv.
- Each fixture test waits 0.4 s, so that a reader can follow the live view.
- `lua/units.lua` of the fixture has a deliberate defect. Beat 2 of `demo.tape` fixes it, and `runs.tape` keeps it.
- `tests/slow_spec.lua` sleeps for 600 s. Only the timeout or Ctrl-C ends it.
- The recorder runs on Linux only.
- No hidden setup runs a program of the story. The speed factor is 1. No stand-in exists.

## Gates

A gate that fails publishes nothing. Each rejection names its gate.

- **Source.** The worktree is clean, and `HEAD` is on `origin/main`. `--rehearse` skips the second check.
- **Tape.** The first typed line of each tape is hidden and enters the session.
- **Font.** `fc-match` resolves the regular and the bold font to the pinned package.
- **Tools.** In the session, `nvim` and `luajit` come from `/nix/store`, and `luajit` finds the pinned luv.
- **Clean trees.** The clone is at the recorded commit, and it has no change before and after each tape.
- **Plenary.** `scripts/deps.lua` of the clone pins a full commit, and the fetch gets it.
- **Fixture.** `lua/units.lua` of the clone holds `5 / 8` exactly one time.
- **Project.** Before each tape, `~/units` equals the fixture, `.deps` aside. After `demo.tape`, only `5 / 9` in `lua/units.lua` differs. After `runs.tape`, nothing differs.
- **Beats.** Each `Wait+Screen` of a tape matches. A beat that fails stops VHS.
- **Statuses.** The shell ran only the commands that `TAPES` lists for the tape, each with its listed status. Ctrl-C gives 130.
- **Story of `demo.tape`.** The transcript shows each running suite, the failure and the summary of the first run. It shows four passed suites and no `FAIL` after the third command.
- **Story of `runs.tape`.** The transcript shows, in this order: the plain failure, the two Plenary tests, the timeout and the interruption.
- **Live.** The raw transcript holds one hide-cursor and one show-cursor sequence for each live run: two in `demo.tape`, three in `runs.tape`. The plain view writes neither.
- **Identifiers.** The transcript, without terminal controls, holds none of the patterns below.
- **Budget.** Each GIF is 1280x720. `demo.gif` has at most 30 s and 1 000 000 bytes. `runs.gif` has at most 45 s and 1 500 000 bytes.

The identifier gate searches for these patterns, with your account and host name:

- `-dirty`
- `/home/<account>` and `C:\Users\<account>`
- `<account>@` and `@<hostname>`
- An email address other than `git@<host>`
