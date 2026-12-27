-- Record the README GIFs from a pushed commit, in disposable sessions.
-- Usage: nvim -l docs/demo/record.lua [--out DIR] [--rehearse [--tape NAME]]
-- See README.md in this directory.
local uv = vim.uv
local DEMO = vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p:h")
local REPO = vim.fs.dirname(vim.fs.dirname(DEMO))
local IMAGES = vim.fs.joinpath(REPO, "docs", "images")
local MODULES = { "record.lua", "common.lua", "session.lua", "gates.lua" }

local common = dofile(vim.fs.joinpath(DEMO, "common.lua"))
local session = dofile(vim.fs.joinpath(DEMO, "session.lua"))
local gates = dofile(vim.fs.joinpath(DEMO, "gates.lua"))
local reject, read, write, run =
  common.reject, common.read, common.write, common.run

-- The font and luv come from this nixpkgs revision. README.md takes the tools
-- from it too.
local NIXPKGS = "github:NixOS/nixpkgs/9166c1c574e359658c018c4a8a852ded7e553a18"
local FONT = { family = "FiraCode Nerd Font", package = "nerd-fonts.fira-code" }
local LUV = "luajitPackages.luv"
local GIF_FILTER = "fps=15,split[a][b];[a]palettegen=max_colors=256:stats_mode=full[p];"
  .. "[b][p]paletteuse=dither=none:diff_mode=rectangle"

-- Each session shell has this prompt and writes one status line for each command.
-- Without HISTFILE unset, the first prompt repeats a command of an earlier shell.
-- luacheck: push ignore 631
local BASHRC = [[
PS1='$ '
unset HISTFILE
PROMPT_COMMAND='s=$?; printf "%s\t%s\n" "$s" "$(HISTTIMEFORMAT= history 1 | sed "s/^ *[0-9]* *//")" >>"$DEMO_STATUS"'
]]
-- luacheck: pop

---Build one output of the pinned nixpkgs revision. Return its store path.
---@param attribute string
---@return string
local function build(attribute)
  return (
    run({
      "nix",
      "build",
      "--no-link",
      "--print-out-paths",
      NIXPKGS .. "#" .. attribute,
    })
  )
end

---Write a fontconfig file that knows only the pinned font. Return its path.
---@param root string
---@return string
local function pin_font(root)
  local store = build(FONT.package)
  local config = vim.fs.joinpath(root, "fonts.conf")
  write(
    config,
    table.concat({
      '<?xml version="1.0"?>',
      '<!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">',
      "<fontconfig>",
      "  <dir>" .. store .. "/share/fonts</dir>",
      "  <cachedir>" .. vim.fs.joinpath(root, "fontcache") .. "</cachedir>",
      "</fontconfig>",
      "",
    }, "\n")
  )
  for _, style in ipairs({ "Regular", "Bold" }) do
    local file = run(
      { "fc-match", "--format", "%{file}", FONT.family .. ":style=" .. style },
      { env = { FONTCONFIG_FILE = config } }
    )
    if not vim.startswith(file, store .. "/") then
      local message = "%s %s resolves to %s, outside the pinned font"
      reject("Font", message:format(FONT.family, style, file))
    end

    print(("fc-match %s:style=%s -> %s"):format(FONT.family, style, file))
  end

  return config
end

---Reject a session whose nvim, luajit or luv is not the pinned one.
---@param root string
---@param luv string
local function check_tools(root, luv)
  local tools =
    session.run(root, luv, { "bash", "-c", "command -v nvim luajit" }, false)
  local paths = vim.split(tools, "\n", { trimempty = true })
  local pinned = #paths == 2
    and vim.iter(paths):all(function(path)
      return vim.startswith(path, "/nix/store/")
    end)
  if not pinned then
    reject("Tools", "nvim and luajit must come from /nix/store: " .. tools)
  end

  local probe = 'print(package.searchpath("luv", package.cpath))'
  local found = session.run(root, luv, { "luajit", "-e", probe }, false)
  if found ~= luv .. "/lib/lua/5.1/luv.so" then
    reject("Tools", "luajit finds luv at " .. found)
  end
end

---Fetch Plenary beside the clone, at the commit that scripts/deps.lua pins.
---@param clone string
local function fetch_plenary(clone)
  local deps = read(vim.fs.joinpath(clone, "scripts", "deps.lua"))
  local entry = deps:match('name = "plenary.nvim",(.-)}') or ""
  local url = entry:match('url = "([^"]+)"')
  local commit = entry:match('commit = "(%x+)"')
  if not url or not commit or #commit ~= 40 then
    reject("Plenary", "scripts/deps.lua pins no full commit")
  end

  local path = vim.fs.joinpath(vim.fs.dirname(clone), "plenary.nvim")
  local git = { "git", "-C", path }
  run({ "git", "init", "--quiet", path })
  run(
    vim.list_extend(
      vim.deepcopy(git),
      { "fetch", "--quiet", "--depth", "1", url, commit }
    ),
    { gate = "Plenary" }
  )
  run(vim.list_extend(git, { "checkout", "--quiet", commit }))
end

---Create the session home: the clone of the recorded commit at .deps of the
---fixture project, and the shell setup. Return the clone and the fixture.
---@param root string
---@param sha string
---@param luv string
---@return string clone
---@return string fixture
local function prepare(root, sha, luv)
  local home = vim.fs.joinpath(root, "home")
  local project = vim.fs.joinpath(home, vim.fs.basename(common.PROJECT))
  local clone = vim.fs.joinpath(project, common.DEPS)
  assert(vim.fn.mkdir(vim.fs.dirname(clone), "p") == 1)
  write(vim.fs.joinpath(home, ".bashrc"), BASHRC)

  -- A local clone hard-links objects, which fails across file systems.
  run({ "git", "clone", "--quiet", "--no-hardlinks", REPO, clone })
  -- The remote holds a path of the maintainer.
  run({ "git", "-C", clone, "remote", "remove", "origin" })
  gates.clean_tree(clone, sha, "before the tape")
  fetch_plenary(clone)

  local fixture = vim.fs.joinpath(clone, "docs", "demo", "fixture", "units")
  gates.fixture(fixture)
  for _, name in ipairs(common.files(fixture)) do
    local target = vim.fs.joinpath(project, name)
    vim.fn.mkdir(vim.fs.dirname(target), "p")
    assert(uv.fs_copyfile(vim.fs.joinpath(fixture, name), target))
  end

  check_tools(root, luv)
  return clone, fixture
end

---Run one tape in VHS. Return its GIF, reduced to its published form.
---@param root string
---@param luv string
---@param tape Telemetry.DemoTape
---@param fontconfig string
---@return string gif
local function render(root, luv, tape, fontconfig)
  local file = tape.name .. ".tape"
  local frames = vim.fs.joinpath(root, tape.name .. ".vhs.gif")
  local gif = vim.fs.joinpath(root, tape.name .. ".gif")
  local path = vim.fs.joinpath(root, file)
  write(
    path,
    ('Output "%s"\n%s'):format(frames, read(vim.fs.joinpath(DEMO, file)))
  )
  local shell = { "bash", "-c", "cd " .. common.PROJECT .. " && exec bash" }
  local command = table.concat(
    vim.tbl_map(vim.fn.shellescape, session.argv(root, luv, shell)),
    " "
  )
  local transcript = vim.fs.joinpath(root, "transcript")
  local script = "script --quiet --flush --append --command %s %s\n"
  write(
    vim.fs.joinpath(root, "enter.sh"),
    script:format(vim.fn.shellescape(command), vim.fn.shellescape(transcript))
  )
  local environment = {
    FONTCONFIG_FILE = fontconfig,
    DEMO_ENTER = vim.fs.joinpath(root, "enter.sh"),
  }
  run(
    { "vhs", "--quiet", path },
    { cwd = root, env = environment, gate = "Beats" }
  )
  run({
    "ffmpeg",
    "-v",
    "error",
    "-y",
    "-i",
    frames,
    "-filter_complex",
    GIF_FILTER,
    gif,
  })
  return gif
end

---Record one tape in its own session and run the gates. Return the GIF to
---publish.
---@param root string
---@param sha string
---@param tape Telemetry.DemoTape
---@return string
local function record(root, sha, tape)
  local fontconfig = pin_font(root)
  local luv = build(LUV)
  local clone, fixture = prepare(root, sha, luv)
  local project = vim.fs.dirname(vim.fs.dirname(clone))
  gates.project(project, fixture, tape, false)
  local gif = render(root, luv, tape, fontconfig)
  gates.clean_tree(clone, sha, "after the tape")
  gates.project(project, fixture, tape, true)
  gates.statuses(read(vim.fs.joinpath(root, "status")), tape)
  local raw = read(vim.fs.joinpath(root, "transcript"))
  local text = gates.clean(raw)
  gates.story(text, tape)
  gates.live(raw, tape)
  gates.identifiers(text)
  print(gates.budget(gif, tape))
  return gif
end

---@param message string
local function usage(message)
  io.stderr:write(
    message,
    "\nusage: nvim -l docs/demo/record.lua [--out DIR] [--rehearse [--tape NAME]]\n"
  )
  os.exit(2)
end

local function check_requirements()
  local tools = {
    "git",
    "nix",
    "unshare",
    "script",
    "bash",
    "fc-match",
    "vhs",
    "ffmpeg",
    "ffprobe",
    "luajit",
  }
  for _, tool in ipairs(tools) do
    if vim.fn.executable(tool) ~= 1 then
      usage(tool .. " is not on PATH")
    end
  end
end

---Read the options. Enter the session instead for `--enter ROOT LUV -- ARGV`.
---@return string? out
---@return boolean rehearse
---@return Telemetry.DemoTape[] tapes
local function options()
  local out, only, rehearse = nil, nil, false
  local index = 1
  while arg[index] do
    if
      arg[index] == "--enter"
      and arg[index + 3] == "--"
      and arg[index + 4]
    then
      session.enter(
        arg[index + 1],
        arg[index + 2],
        vim.list_slice(arg, index + 4)
      )
    elseif arg[index] == "--out" and arg[index + 1] then
      out = vim.fs.normalize(vim.fn.fnamemodify(arg[index + 1], ":p"))
      index = index + 1
    elseif arg[index] == "--tape" and arg[index + 1] then
      only = arg[index + 1]
      index = index + 1
    elseif arg[index] == "--rehearse" then
      rehearse = true
    else
      usage("unknown argument: " .. arg[index])
    end

    index = index + 1
  end

  if rehearse and not out then
    usage("--rehearse needs --out")
  end

  local tapes = vim.tbl_filter(function(tape)
    return not only or tape.name == only
  end, common.TAPES)
  if #tapes == 0 or (only and not rehearse) then
    usage("--tape needs --rehearse and the name of a tape")
  end

  check_requirements()
  return out, rehearse, tapes
end

---Record each tape in its own part of the work directory. Return the message.
---@param root string
---@param rehearse boolean
---@param tapes Telemetry.DemoTape[]
---@return string
local function attempt(root, rehearse, tapes)
  if not vim.startswith(uv.os_homedir(), "/home/") then
    reject("Setup", "the home must be under /home")
  end

  local sha = gates.source(REPO, rehearse)
  local gifs = {}
  for _, tape in ipairs(tapes) do
    gates.tape(tape.name, read(vim.fs.joinpath(DEMO, tape.name .. ".tape")))
    local work = vim.fs.joinpath(root, tape.name)
    assert(uv.fs_mkdir(work, 448))
    for _, name in ipairs(MODULES) do
      local target = vim.fs.joinpath(work, name)
      assert(uv.fs_copyfile(vim.fs.joinpath(DEMO, name), target))
    end

    gifs[#gifs + 1] = record(work, sha, tape)
  end

  if rehearse then
    return ("Rehearsed commit %s; nothing published"):format(sha)
  end

  vim.fn.mkdir(IMAGES, "p")
  for _, gif in ipairs(gifs) do
    local target = vim.fs.joinpath(IMAGES, vim.fs.basename(gif))
    assert(uv.fs_copyfile(gif, target))
  end

  return ("Recorded from commit %s. Inspect the frames before committing"):format(
    sha
  )
end

---Copy the files of each tape, without its session home, to `out`/<tape>.
---@param root string
---@param out string
local function copy_out(root, out)
  for tape in vim.fs.dir(root) do
    local from, to = vim.fs.joinpath(root, tape), vim.fs.joinpath(out, tape)
    assert(vim.fn.mkdir(to, "p") == 1)
    for name, kind in vim.fs.dir(from) do
      if kind == "file" then
        local target = vim.fs.joinpath(to, name)
        assert(uv.fs_copyfile(vim.fs.joinpath(from, name), target))
      end
    end
  end
end

local function main()
  local out, rehearse, tapes = options()
  -- The session hides /home and /tmp, so the work directory must be elsewhere.
  local root = assert(uv.fs_mkdtemp("/var/tmp/telemetry-demo-XXXXXX"))
  local ok, result = xpcall(function()
    return attempt(root, rehearse, tapes)
  end, function(failure)
    return type(failure) == "table" and failure.rejected
      or debug.traceback(failure)
  end)
  if out then
    copy_out(root, out)
  end

  vim.fn.delete(root, "rf")
  if not ok then
    io.stderr:write(result, "; nothing published\n")
    os.exit(1)
  end

  print(result)
end

main()
