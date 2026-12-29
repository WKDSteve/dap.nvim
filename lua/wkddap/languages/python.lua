---@module 'wkddap.languages.python'
--- Python: adapter (debugpy) + launch configurations

local config = require("wkddap.config")
local cross = require("lib.nvim.cross")
local paths = require("wkddap.utils.paths")
local notify = require("lib.nvim.notify").create("[dap.nvim.languages.python]")
local configurations = require("wkddap.utils.configurations")

local M = {}

--- The interpreter of the virtual environment in `venv`. On Windows it lies in `Scripts`, in one that the Python of
--- MSYS2 made in `bin`.
---@param venv string
---@return string
local function venv_python(venv)
  if cross.is_windows() then
    local python = paths.join(venv, "Scripts", "python.exe")
    local msys = paths.join(venv, "bin", "python.exe")
    if not vim.uv.fs_stat(python) and vim.uv.fs_stat(msys) then
      return msys
    end
    return python
  end
  return paths.join(venv, "bin", "python")
end

--- The interpreter of a `.venv` or `venv` of the project: looked for beside the file and above it, then from the
--- working directory up. The home directory and what is above it are not a project.
---@return string|nil
local function project_python()
  local starts = { vim.fn.getcwd() }
  local file = vim.api.nvim_buf_get_name(0)
  if file ~= "" then
    table.insert(starts, 1, vim.fs.dirname(file))
  end
  local home = vim.fs.normalize(vim.uv.os_homedir() or "")
  for _, start in ipairs(starts) do
    start = vim.fs.normalize(start)
    -- `stop` is compared as text: a path typed as `c:/users/me` has to meet `C:/Users/Me`.
    if cross.is_windows() and (start:lower() .. "/"):sub(1, #home + 1) == home:lower() .. "/" then
      start = home .. start:sub(#home + 1)
    end
    local found = vim.fs.find({ ".venv", "venv" }, {
      upward = true,
      path = start,
      stop = home,
      type = "directory",
      limit = math.huge,
    })
    for _, venv in ipairs(found) do
      local python = venv_python(venv)
      if vim.uv.fs_stat(python) then
        return python
      end
    end
  end
  return nil
end

--- `python.exe` on PATH that is not the Microsoft Store's stand-in, which starts nothing. What lies under
--- WindowsApps counts only when it answers `--version` (a Python installed from the Store lives there too).
---@return string|nil
local function windows_python()
  local store = {}
  for dir in vim.gsplit(vim.env.PATH or "", ";", { plain = true, trimempty = true }) do
    local candidate = paths.join((dir:gsub('"', "")), "python.exe")
    if dir:lower():find("windowsapps", 1, true) then
      table.insert(store, candidate)
    elseif vim.uv.fs_stat(candidate) then
      return candidate
    end
  end
  for _, candidate in ipairs(store) do
    local started, result = pcall(function()
      return vim.system({ candidate, "--version" }):wait(5000)
    end)
    if started and result.code == 0 then
      return candidate
    end
  end
  return nil
end

--- The interpreter the debugged program runs in: the activated environment, else one of the project, else the
--- one on PATH.
---@return string|nil python  nil on Windows when no Python is installed
local function interpreter()
  local active = vim.env.VIRTUAL_ENV
  if active and active ~= "" then
    return venv_python(active)
  end
  local found = project_python()
  if found then
    return found
  end
  -- Windows installers ship no python3.exe.
  if cross.is_windows() then
    return windows_python()
  end
  return "python3"
end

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
        local python = interpreter()
        if python then
          return python
        end
        notify.error("No Python found: activate or create a virtual environment, or install Python")
        return dap.ABORT
      end,
    },
  })

  return true
end

return M
