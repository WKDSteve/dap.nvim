---@module 'wkddap.languages.python'
--- Python: adapter (debugpy) + launch configurations

local config = require("wkddap.config")
local cross = require("lib.nvim.cross")
local paths = require("wkddap.utils.paths")
local configurations = require("wkddap.utils.configurations")

local M = {}

---@return boolean success
function M.setup()
  local ok_dap, dap = pcall(require, "dap")
  if not ok_dap then
    return false
  end

  local adapter_path = config.get_adapter_path("python")
  if not adapter_path then
    return false
  end

  -- `debugpy-adapter` already is `python -m debugpy.adapter` (Mason's wrapper,
  -- and what a manual install has to provide under that name). Handing it
  -- `-m debugpy.adapter` again made the process exit with a debugpy CLI
  -- usage error on the first Python session.
  dap.adapters.python = {
    type = "executable",
    command = adapter_path,
    args = {},
  }

  return true
end

---@return boolean success
function M.load()
  local ok, dap = pcall(require, "dap")
  if not ok then
    return false
  end

  configurations.add(dap, "python", {
    {
      type = "python",
      request = "launch",
      name = "Launch file",
      program = "${file}",
      pythonPath = function()
        local venv = vim.env.VIRTUAL_ENV
        if venv then
          if cross.is_windows() then
            return paths.join(venv, "Scripts", "python.exe")
          end
          return paths.join(venv, "bin", "python")
        end
        -- Windows installers ship no python3.exe; the `python3` on PATH there is
        -- usually the Microsoft Store's stand-in, which starts nothing.
        return cross.is_windows() and "python" or "python3"
      end,
    },
  })

  return true
end

return M
