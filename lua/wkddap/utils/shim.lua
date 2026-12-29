---@module 'wkddap.utils.shim'
--- Starting a `.cmd` adapter (every Mason binary on Windows is one) that lies in
--- a folder whose name means something to cmd.exe.
---
--- Windows runs a script through `cmd.exe /c <command line>`, and nvim-dap's
--- `uv.spawn` puts a path in quotes only when it has a blank in it. A path like
--- `C:\Users\max(work)\...\codelldb.cmd` therefore reaches cmd.exe bare and is
--- cut at the `(`: the adapter exits with 1 before it ran. With a blank the
--- quotes are there, but cmd.exe drops them again when it sees one of `&^@%`.

local cross = require("lib.nvim.cross")

local M = {}

---@internal
---Whether cmd.exe misreads `path` in the command line Windows builds for it.
---@param path string
---@return boolean
local function misread(path)
  if path:find(" ", 1, true) then
    return path:find("[&%^@%%]") ~= nil
  end
  return path:find("[&%^%%(),;=]") ~= nil
end

--- The command and arguments that start the script `command`. Anything that
--- starts as it is comes back unchanged: another system, a program that is no
--- script, a path without such a character.
---@param command any
---@param args any
---@return any command
---@return any args
function M.resolve(command, args)
  if type(command) ~= "string" or not cross.is_windows() then
    return command, args
  end
  local ext = command:lower():match("%.%a+$")
  if (ext ~= ".cmd" and ext ~= ".bat") or not misread(command) then
    return command, args
  end
  if args ~= nil and type(args) ~= "table" then
    return command, args
  end
  -- `/s` drops the first and the last quote of the line, which are those of the
  -- path only as long as no argument is quoted.
  for _, arg in ipairs(args or {}) do
    if type(arg) ~= "string" or arg == "" or arg:find('[%s"]') then
      return command, args
    end
  end
  local script = command:gsub("/", "\\"):gsub("[ &%^@%%(),;=]", "^%0")
  local shell = vim.env.ComSpec or "cmd.exe"
  return shell, vim.list_extend({ "/d", "/s", "/c", script }, args or {})
end

--- Apply `resolve` to every adapter given as a table; a function adapter
--- decides at session start and is left alone.
---@param adapters table<string, any>  `dap.adapters`
---@return nil
function M.apply(adapters)
  for _, adapter in pairs(adapters) do
    if type(adapter) == "table" then
      local target = adapter.type == "executable" and adapter or adapter.executable
      if type(target) == "table" then
        target.command, target.args = M.resolve(target.command, target.args)
      end
    end
  end
end

return M
