-- Entry point: lua/usr.lua links here and is found before usr/init.lua
-- by Neovim's normal startup loader. Upstream files remain unmodified.
local config = vim.fn.stdpath("config")
local function custom(name)
  return dofile(config .. "/custom/" .. name .. ".lua")
end

-- Intercept only the specified upstream module's imports. The real plugin
-- modules and Neovim's global require/vim remain untouched.
local function upstream(name, env)
  local path = config .. "/lua/" .. name:gsub("%.", "/") .. ".lua"
  package.preload[name] = function()
    local chunk = assert(loadfile(path))
    setfenv(chunk, setmetatable(env, { __index = _G }))
    return chunk()
  end
end

local function adapt_import(name, adapt)
  return function(requested)
    local plugin = require(requested)
    if requested == name then
      return adapt(plugin)
    end
    return plugin
  end
end

local function adapt_setup(name, transform)
  return adapt_import(name, function(plugin)
    return setmetatable({
      setup = function(opts, ...)
        transform(opts, ...)
        return plugin.setup(opts, ...)
      end,
    }, { __index = plugin })
  end)
end

local integrations = custom("integrations")
upstream("usr.lazy", {
  require = adapt_setup("lazy", function(spec, opts)
    vim.list_extend(spec, custom("plugins"))
    -- Unlimited parallel git processes burst more DNS queries than the network
    -- answers ("Could not resolve host: github.com").
    opts.concurrency = vim.uv.available_parallelism()
  end),
})
upstream("usr.cmp", { require = adapt_import("cmp", integrations.cmp) })
upstream("usr.nvim-tree", { require = adapt_setup("nvim-tree", integrations.tree) })
upstream("usr.code_runner", { require = adapt_setup("code_runner", integrations.runner) })
upstream("usr.mason", { vim = custom("lsp") })

require("usr.init")
custom("options")
