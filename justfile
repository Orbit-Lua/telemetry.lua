set shell := ["sh", "-cu"]
set windows-shell := ["cmd.exe", "/d", "/c"]

lua_paths := "lua tests scripts docs"
format_paths := lua_paths + " .luacheckrc"

# Check formatting and lint, then run the specs
all: fmt-check lint test

# Rewrite Lua formatting
fmt:
    stylua {{ format_paths }} --config-path=.stylua.toml

# Check formatting without rewriting
fmt-check:
    stylua --check {{ format_paths }} --config-path=.stylua.toml

nvim := "nvim --headless --clean -i NONE -l"

# Run Luacheck and check the code limits
lint:
    luacheck {{ lua_paths }}
    {{ nvim }} scripts/limits.lua {{ lua_paths }}

# Check the files that are not Lua, with tools that Nix pins
[unix]
check-files:
    scripts/check-files.sh

# Format the files that are not Lua
[unix]
fmt-files:
    scripts/check-files.sh --fix

# Run every spec group under Neovim, or the specs whose path contains the pattern
test pattern="":
    {{ nvim }} scripts/test.lua all "{{ pattern }}"

# Run the core specs on the fake host under an interpreter: nvim, luajit, lua5.1, lua5.4 or lua5.5
test-core interpreter="nvim":
    {{ nvim }} scripts/test.lua core "" {{ if interpreter == "nvim" { "" } else { interpreter } }}

# Run the host specs on real processes: nvim, or LuaJIT or Lua 5.1 to 5.4 with luv from LUA_CPATH or `just deps`
test-hosts interpreter="nvim":
    {{ if interpreter == "nvim" { nvim } else { interpreter } }} scripts/test.lua host

# Install the pinned test dependencies into .deps/: Plenary, and luv through LuaRocks
deps:
    nvim --headless --clean -u NONE -l scripts/deps.lua
