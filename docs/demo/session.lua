-- The disposable session of the demo recorder. See README.md here.
local common = dofile(
  vim.fs.joinpath(
    vim.fs.dirname(debug.getinfo(1, "S").source:sub(2)),
    "common.lua"
  )
)
local uv = vim.uv
local M = {}

---The caller's PATH as the session sees it: resolved, and without the hidden home.
---@return string
local function session_path()
  local entries = {}
  for _, entry in ipairs(vim.split(vim.env.PATH or "", ":", { plain = true })) do
    local real = uv.fs_realpath(entry)
    if
      real
      and not vim.startswith(real, "/home/")
      and not vim.list_contains(entries, real)
    then
      entries[#entries + 1] = real
    end
  end

  return table.concat(entries, ":")
end

---The argv that runs a command inside the session of a work directory.
---@param root string
---@param luv string the pinned luv package
---@param argv string[]
---@return string[]
function M.argv(root, luv, argv)
  -- The PID namespace ends each process of the session with it. The network
  -- namespace has no interface but loopback.
  local enter = {
    "unshare",
    "--map-root-user",
    "--mount",
    "--uts",
    "--net",
    "--pid",
    "--fork",
    "--kill-child",
    "--mount-proc",
    "--",
  }
  -- A copy in the work directory: the transcript then names no path of the
  -- maintainer, and the hidden /home cannot hide it.
  local script = vim.fs.joinpath(root, "record.lua")
  local progpath = assert(uv.fs_realpath(vim.v.progpath))
  vim.list_extend(enter, { progpath, "-l", script, "--enter", root, luv, "--" })
  return vim.list_extend(enter, argv)
end

---Run one command inside the session.
---@param root string
---@param luv string
---@param argv string[]
---@param check? boolean
---@return string output
---@return integer code
function M.run(root, luv, argv, check)
  return common.run(M.argv(root, luv, argv), { check = check })
end

---Become the session, then run a command in it. This runs in new user, mount,
---UTS, network and PID namespaces: a private /tmp, an empty /home that holds
---only the account `demo`, and the host name `demo`. So no command of the
---session can read or show the maintainer's home, account or host name. Lua
---has no API for these calls; LuaJIT FFI has.
---@param root string
---@param luv string
---@param argv string[]
function M.enter(root, luv, argv)
  local ffi = require("ffi")
  ffi.cdef([[
    int mount(const char *source, const char *target, const char *type,
      unsigned long flags, const void *data);
    int sethostname(const char *name, size_t length);
    int clearenv(void);
    int setenv(const char *name, const char *value, int overwrite);
    int chdir(const char *path);
    int execvp(const char *file, const char *const argv[]);
  ]])
  local bind = 4096 -- MS_BIND
  local environment = {
    HOME = common.HOME,
    USER = common.ACCOUNT,
    LOGNAME = common.ACCOUNT,
    SHELL = assert(uv.fs_realpath(vim.fn.exepath("bash")), "no bash on PATH"),
    PATH = session_path(),
    TERM = vim.env.TERM or "xterm-256color",
    COLORTERM = "truecolor",
    LANG = "C.UTF-8",
    -- nixpkgs LuaJIT does not search the luv package, so the session names it.
    -- ";;" keeps the default path.
    LUA_CPATH = luv .. "/lib/lua/5.1/?.so;;",
    DEMO_STATUS = vim.fs.joinpath(root, "status"),
  }
  assert(ffi.C.mount("tmpfs", "/tmp", "tmpfs", 0, nil) == 0, "cannot hide /tmp")
  assert(
    ffi.C.mount("tmpfs", "/home", "tmpfs", 0, nil) == 0,
    "cannot hide /home"
  )
  assert(uv.fs_mkdir(common.HOME, 493))
  local home = vim.fs.joinpath(root, "home")
  assert(ffi.C.mount(home, common.HOME, nil, bind, nil) == 0, "cannot bind")
  assert(ffi.C.sethostname(common.HOST, #common.HOST) == 0, "no host name")
  assert(ffi.C.clearenv() == 0)
  for name, value in pairs(environment) do
    assert(ffi.C.setenv(name, value, 1) == 0)
  end

  assert(ffi.C.chdir(common.HOME) == 0)
  local list = ffi.new("const char *[?]", #argv + 1)
  for index, value in ipairs(argv) do
    list[index - 1] = value
  end

  ffi.C.execvp(argv[1], list)
  error("cannot run " .. argv[1])
end

return M
