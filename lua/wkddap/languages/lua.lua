---@module 'wkddap.languages.lua'
--- Lua: adapter + launch configurations for debugging via
--- one-small-step-for-vimkind (OSV)

local notify = require("lib.nvim.notify").create("[dap.nvim.languages.lua]")
local configurations = require("wkddap.utils.configurations")

local M = {}

--- Setup Lua debugging adapter
---@return boolean success
function M.setup()
  local ok_osv = pcall(require, "osv")
  if not ok_osv then
    return false
  end

  local ok_dap, dap = pcall(require, "dap")
  if not ok_dap then
    return false
  end

  dap.adapters.nlua = function(callback, config)
    callback({
      type = "server",
      host = config.host or "127.0.0.1",
      port = config.port or 8086,
    })
  end

  return true
end

---@return boolean success
function M.load()
  local ok, dap = pcall(require, "dap")
  if not ok then
    return false
  end

  configurations.add(dap, "lua", {
    {
      type = "nlua",
      request = "attach",
      name = "Attach to running Neovim instance",
      -- Async prompts via nvim-dap's coroutine.wrap() config resolution; see
      -- docs/FEATURES/LANGUAGES.md.
      host = function()
        local co = assert(coroutine.running(), "must run inside a coroutine")
        require("ui.kit").input({
          title = "Host [127.0.0.1]: ",
          default = "127.0.0.1",
          on_submit = function(input)
            -- An emptied line means the default the title announces.
            local host = vim.trim(input or "")
            coroutine.resume(co, host ~= "" and host or "127.0.0.1")
          end,
          on_cancel = function()
            coroutine.resume(co, dap.ABORT)
          end,
        })
        return coroutine.yield()
      end,
      port = function()
        local co = assert(coroutine.running(), "must run inside a coroutine")
        require("ui.kit").input({
          title = "Port [8086]: ",
          default = "8086",
          on_submit = function(input)
            coroutine.resume(co, tonumber(input) or 8086)
          end,
          on_cancel = function()
            coroutine.resume(co, dap.ABORT)
          end,
        })
        return coroutine.yield()
      end,
    },
    {
      type = "nlua",
      request = "attach",
      name = "Attach (default: localhost:8086)",
      host = "127.0.0.1",
      port = 8086,
    },
  })

  return true
end

--- Start debug server for current Neovim instance
---@param port? integer Port number (default: 8086)
---@return boolean success false when OSV started none (port taken, a server is
---  running already, Neovim waits for input)
function M.launch_server(port)
  local ok, osv = pcall(require, "osv")
  if not ok then
    notify.error("one-small-step-for-vimkind not available")
    return false
  end

  port = port or 8086
  -- OSV answers the server it started, and nil after showing why there is none.
  local launched, server = pcall(osv.launch, { port = port })
  if not launched or not server then
    notify.error(
      string.format(
        "No debug server started on port %d%s",
        port,
        launched and " (:messages has the reason)" or ": " .. tostring(server)
      )
    )
    return false
  end
  notify.info(string.format("Debug server started on port %d", port))
  return true
end

return M
