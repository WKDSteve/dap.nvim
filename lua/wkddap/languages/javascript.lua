---@module 'wkddap.languages.javascript'
--- JavaScript/TypeScript: adapter (js-debug-adapter) + launch configurations

local config = require("wkddap.config")
local configurations = require("wkddap.utils.configurations")

local M = {}

---@return boolean success
function M.setup()
  local ok_dap, dap = pcall(require, "dap")
  if not ok_dap then
    return false
  end

  local adapter_path = config.get_adapter_path("javascript")
  if not adapter_path then
    return false
  end

  -- The resolved binary is the server: Mason's `js-debug-adapter` wrapper is
  -- `node .../dapDebugServer.js "$@"`, and a PATH install provides the same
  -- entry point. Launching a hardcoded Mason script path instead meant the
  -- presence check could pass (PATH install) while the session then failed
  -- with node's "Cannot find module".
  dap.adapters["pwa-node"] = {
    type = "server",
    host = "localhost",
    port = "${port}",
    executable = {
      command = adapter_path,
      args = { "${port}" },
    },
  }

  return true
end

---@return boolean success
function M.load()
  local ok, dap = pcall(require, "dap")
  if not ok then
    return false
  end

  local node_configs = {
    {
      type = "pwa-node",
      request = "launch",
      name = "Launch file",
      program = "${file}",
      cwd = "${workspaceFolder}",
    },
    {
      type = "pwa-node",
      request = "attach",
      name = "Attach",
      processId = require("wkddap.utils.validation").pick_process,
      cwd = "${workspaceFolder}",
    },
  }

  -- `browser.lua` adds its pwa-chrome entries to the same filetype keys.
  for _, lang in ipairs({ "javascript", "typescript" }) do
    configurations.add(dap, lang, node_configs)
  end

  return true
end

return M
