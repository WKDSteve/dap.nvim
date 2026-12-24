---@module 'wkddap.utils.exit_code'
--- The exit code of a finished `vim.system` process, a signal included.
---
--- libuv reports a process that a signal ended (the OOM killer, a `kill`) as `code = 0` plus the
--- signal, and its output stops wherever it was. Read by `code` alone, half an answer passes for a
--- whole one. Like a shell, this makes it `128 + signal`.
---
--- Pure Lua: safe inside a `vim.system` callback. Load the module at the top of a file, not there.

---@param res { code: integer, signal: integer|nil }
---@return integer code
return function(res)
  if res.code == 0 and (res.signal or 0) ~= 0 then
    return 128 + res.signal
  end
  return res.code
end
