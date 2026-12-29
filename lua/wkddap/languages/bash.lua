---@module 'wkddap.languages.bash'
--- Shell scripts: adapter (bash-debug-adapter) + launch configuration.
---
--- Ported from the nvim config's dead `lsp/debug_adapters/bash.lua`, which
--- registered `dap.adapters`/`dap.configurations` at module load and was never
--- required by anything. Here it follows the registry's contract: `setup()`
--- registers the adapter, `load()` the configurations, and the binary is
--- resolved through `config.get_adapter_path` instead of a bare
--- `vim.fn.exepath` at load time.

local config = require("wkddap.config")
local cross = require("lib.nvim.cross")
local paths = require("wkddap.utils.paths")
local notify = require("wkddap.utils.notify")
local executable = require("wkddap.utils.executable")
local configurations = require("wkddap.utils.configurations")

local M = {}

---@internal
---@param path string
---@return boolean
local function is_file(path)
  local stat = (vim.uv or vim.loop).fs_stat(path)
  return stat ~= nil and stat.type == "file"
end

---@internal
---The bash of the Git for Windows installation `dir` belongs to: `dir` or up to
---two folders above it (`cmd`, `bin`, `usr\bin`, `mingw64\bin`) that holds both
---`cmd\git.exe` and `bin\bash.exe`. The WSL launchers have no Git around them.
---@param dir string
---@return string|nil bash
local function git_bash_around(dir)
  local root = vim.fs.normalize(dir, { expand_env = false })
  for _ = 1, 3 do
    if is_file(root .. "/cmd/git.exe") and is_file(root .. "/bin/bash.exe") then
      return paths.native(root .. "/bin/bash.exe")
    end
    root = vim.fs.dirname(root)
  end
  return nil
end

---@internal
---Where Git's installer (or Scoop) puts it, for a Git that is not on PATH.
---@type { [1]: string, [2]: string }[]
local GIT_FOLDERS = {
  { "ProgramFiles", "Git" },
  { "ProgramW6432", "Git" },
  { "ProgramFiles(x86)", "Git" },
  { "LOCALAPPDATA", "Programs/Git" },
  { "USERPROFILE", "scoop/apps/git/current" },
}

---@internal
---@return string|nil bash
local function git_bash()
  local git = executable.path("git")
  ---@type string|false|nil
  local found = git
    and git_bash_around(vim.fs.dirname(vim.fs.normalize(git, { expand_env = false })))
  if found then
    return found
  end
  for _, dir in ipairs(vim.split(vim.env.PATH or "", ";", { plain = true, trimempty = true })) do
    found = is_file(dir .. "/bash.exe") and git_bash_around(dir)
    if found then
      return found
    end
  end
  for _, folder in ipairs(GIT_FOLDERS) do
    local base = vim.env[folder[1]]
    found = base and base ~= "" and git_bash_around(base .. "/" .. folder[2])
    if found then
      return found
    end
  end
  return nil
end

---@internal
---The bash the adapter runs the script with. On Windows only Git Bash: the
---`bash` in System32 and WindowsApps starts WSL, which knows none of the
---Windows paths the session is handed.
---@return string|nil
local function find_bash()
  if cross.is_windows() then
    return git_bash()
  end
  return executable.path("bash")
end

---@internal
---`pathBash` when load() found none: looked up again when a session starts
---(installed meanwhile), else said, and nothing is started.
---@return string|table
local function missing_bash()
  local found = find_bash()
  if found then
    return found
  end
  notify.warn(
    cross.is_windows()
        and "No Git Bash found (the WSL bash is not used): install Git for Windows, or give your own 'Debug current shell script' configuration a pathBash"
      or "No bash found on PATH: install it, or give your own 'Debug current shell script' configuration a pathBash"
  )
  return require("dap").ABORT
end

---@return boolean success
function M.setup()
  local ok_dap, dap = pcall(require, "dap")
  if not ok_dap then
    return false
  end

  local adapter_path = config.get_adapter_path("bash")
  if not adapter_path then
    return false
  end

  dap.adapters.bashdb = {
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

  local entries = {
    {
      type = "bashdb",
      request = "launch",
      name = "Debug current shell script",
      program = "${file}",
      cwd = "${workspaceFolder}",
      -- `pathBash` must point at a real bash: the adapter shells out to it
      -- (see find_bash()).
      -- `pathBashdb` is a separately installed bashdb when there is one on
      -- PATH; empty otherwise (with `pathBashdbLib`), so the adapter falls
      -- back to the copy it bundles -- the working default on machines that
      -- do not have bashdb installed separately (Windows in particular).
      --
      -- Memoized lookups, not vim.fn.exepath: the bashdb probe is a
      -- guaranteed miss on most machines, and a miss walks every PATH entry
      -- against every PATHEXT suffix on Windows, uncached, on every setup().
      pathBash = find_bash() or missing_bash,
      pathBashdb = executable.path("bashdb") or "",
      pathBashdbLib = "",
      trace = false,
      args = {},
      env = {},
      terminalKind = "integrated",
    },
  }

  -- One configuration list, three filetypes. bashdb only really understands
  -- bash, but a zsh/ksh script that stays inside the common subset debugs
  -- fine, and refusing to offer it would be less useful than letting it fail
  -- on a shell-specific construct.
  for _, ft in ipairs({ "sh", "bash", "zsh", "ksh" }) do
    configurations.add(dap, ft, entries)
  end

  return true
end

return M
