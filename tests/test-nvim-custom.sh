#!/usr/bin/env bash
# Exercise the custom entry point after a raw upstream file overlay, without
# downloading plugins or using the user's runtime data.
set -euo pipefail
repo=$(cd -- "$(dirname -- "$0")/.." && pwd -P)
tmp=$(mktemp -d "${TMPDIR:-/tmp}/nvim-custom-test.XXXXXX")
trap 'rm -rf -- "$tmp"' EXIT
export XDG_CONFIG_HOME="$tmp/config"
export XDG_DATA_HOME="$tmp/data"
export XDG_STATE_HOME="$tmp/state"
export XDG_CACHE_HOME="$tmp/cache"
upstream="$tmp/upstream"
target="$XDG_CONFIG_HOME/nvim"
mkdir -p "$upstream/lua/usr" "$target/lua"
cp -a "$repo/.config/nvim/custom" "$target/"
ln -s ../custom/init.lua "$target/lua/usr.lua"

cat >"$upstream/init.vim" <<'VIM'
let g:mapleader = ','
lua require 'usr'
VIM
cat >"$upstream/lua/usr/init.lua" <<'LUA'
package.preload.lazy = function()
  return { setup = function(spec) _G.test_specs = spec end }
end
package.preload.cmp = function()
  return { setup = setmetatable({ cmdline = function() _G.test_cmdline = true end }, {
    __call = function(_, opts) _G.test_cmp = opts end,
  }) }
end
package.preload["nvim-tree"] = function()
  return { setup = function(opts) _G.test_tree = opts end }
end
package.preload.code_runner = function()
  return { setup = function(opts) _G.test_runner = opts end }
end
vim.lsp.enable = function(servers) _G.test_servers = servers end
require("usr.lazy")
require("usr.cmp")
require("usr.nvim-tree")
require("usr.code_runner")
require("usr.mason")
LUA
cat >"$upstream/lua/usr/lazy.lua" <<'LUA'
require("lazy").setup({ "upstream/plugin" }, {})
LUA
cat >"$upstream/lua/usr/cmp.lua" <<'LUA'
local cmp = require("cmp")
cmp.setup.cmdline(":", {})
cmp.setup({ sources = { { name = "look", option = { dict = "upstream path" } } } })
LUA
cat >"$upstream/lua/usr/nvim-tree.lua" <<'LUA'
require("nvim-tree").setup({ view = { side = "right" } })
LUA
cat >"$upstream/lua/usr/code_runner.lua" <<'LUA'
require("code_runner").setup({
  filetype = { cuda = "cuda", cpp = "cpp" },
  project = { ["/home/martins3/data/leetgpu-challenges"] = {} },
})
LUA
cat >"$upstream/lua/usr/mason.lua" <<'LUA'
vim.lsp.enable({ "ccls", "clangd", "nixd", "other" })
LUA

cp -a "$upstream/." "$target/"
cat >"$tmp/check.lua" <<'LUA'
local ok, err = xpcall(function()
  assert(vim.o.relativenumber and vim.fn.maparg("kj", "i") == "<Esc>")
  assert(vim.fn.maparg(",v", "n"):find("VenvSelect", 1, true))
  assert(test_specs[1] == "upstream/plugin")
  local specs = {}
  for _, spec in ipairs(test_specs) do
    if type(spec) == "table" then specs[spec[1]] = spec end
  end
  assert(specs["rimeinn/rime.nvim"].enabled == false)
  assert(specs["kevinhwang91/nvim-ufo"] and specs["greggh/claude-code.nvim"])
  assert(test_cmdline and test_cmp.sources[1].option.dict == vim.fn.stdpath("config") .. "/10k.txt")
  assert(test_tree.view.side == "left" and test_tree.view.relativenumber)
  assert(not test_runner.filetype.cuda and test_runner.filetype.cpp:find("g++", 1, true))
  assert(next(test_runner.project) == nil)
  for _, server in ipairs({ "ccls", "clangd", "nixd" }) do
    assert(vim.tbl_contains(test_servers, server) == (vim.fn.executable(server) == 1))
  end
  assert(vim.tbl_contains(test_servers, "other"))
  assert(#vim.api.nvim_get_autocmds({ group = "CustomInlayHints", event = "LspAttach" }) == 1)
end, debug.traceback)
if not ok then
  print(err)
  vim.cmd("cquit 1")
else
  print("PASS custom Lua after raw upstream overlay")
  vim.cmd("qa!")
end
LUA
nvim --headless -i NONE -c "luafile $tmp/check.lua"
