local M = {}

function M.cmp(plugin)
  -- nvim-cmp exposes setup as a callable table with cmdline/filetype methods.
  local setup = setmetatable({}, {
    __index = plugin.setup,
    __call = function(_, opts)
      for _, source in ipairs(opts.sources or {}) do
        if source.name == "look" then
          source.option = source.option or {}
          source.option.dict = vim.fn.stdpath("config") .. "/10k.txt"
        end
      end
      return plugin.setup(opts)
    end,
  })
  return setmetatable({ setup = setup }, { __index = plugin })
end

function M.tree(opts)
  opts.view = opts.view or {}
  opts.view.side = "left"
  opts.view.number = true
  opts.view.relativenumber = true
end

function M.runner(opts)
  -- Drop Martins3's machine-specific project runners and use generic C++.
  if opts.project then
    opts.project["/home/martins3/data/leetgpu-challenges"] = nil
  end
  opts.filetype.cuda = nil
  opts.filetype.cpp = "cd $dir && g++ -std=c++20 -lpthread -g $fileName -o"
    .. "$fileNameWithoutExt.out && $dir/$fileNameWithoutExt.out"
end

return M
