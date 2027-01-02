---@module 'wkddap.ui.provider'
--- Resolves and dispatches to the active DAP panel UI provider.
---
--- dap.nvim supports two mutually exclusive panel UIs: `nvim-dap-view` (the
--- default, modern and lighter) and `nvim-dap-ui` (opt-in, richer layout).
--- Exactly one is wired per session; keymaps and user commands route through
--- this module instead of hardcoding either plugin, so `<leader>du` / `:DapToggleUI`
--- behave the same whichever provider is active.

local notify = require("wkddap.utils.notify")

local M = {}

---@alias Dap.UiProvider 'dap-view'|'dap-ui'|'auto'|'none'

---@type Dap.UiProvider
local DEFAULT = "dap-view"

---Every value `ui.provider` accepts. Anything else is a typo, not a plugin
---name to probe: `"dapui"` would otherwise wire the nvim-dap-ui panel and
---then be stored as a provider that toggle()/eval() have no actions for.
---@type table<string, true>
local PREFERENCES = { ["dap-view"] = true, ["dap-ui"] = true, auto = true, none = true }

---Whether `value` is one of the accepted `ui.provider` values.
---@param value any
---@return boolean
function M.is_preference(value)
  return PREFERENCES[value] == true
end

---What is wired right now: the two concrete providers, or nothing. Narrower
---than `Dap.UiProvider`, which also has the two *requests* `'auto'` and
---`'none'` -- those are answered in `resolve`, not stored.
---@type 'dap-view'|'dap-ui'|nil
local _active = nil

---@internal
---@param name 'dap-view'|'dap-ui'
---@return boolean
local function installed(name)
  if name == "dap-view" then
    return (pcall(require, "dap-view"))
  end
  return (pcall(require, "dapui"))
end

--- Pick the provider to wire, honouring the configured preference and falling
--- back to the other one when the preferred plugin is not installed.
---@internal
---@param preference Dap.UiProvider
---@return 'dap-view'|'dap-ui'|nil provider
local function resolve(preference)
  if not M.is_preference(preference) then
    notify.warn(
      string.format(
        "ui.provider %s is not one of 'dap-view', 'dap-ui', 'auto', 'none' -- using '%s'",
        vim.inspect(preference),
        DEFAULT
      )
    )
    preference = DEFAULT
  end

  if preference == "none" then
    return nil
  end

  if preference == "auto" then
    if installed("dap-view") then
      return "dap-view"
    end
    if installed("dap-ui") then
      return "dap-ui"
    end
    return nil
  end

  -- Both requests are answered above, so what is left is a concrete provider.
  ---@cast preference 'dap-view'|'dap-ui'

  local other = preference == "dap-view" and "dap-ui" or "dap-view"

  if installed(preference) then
    return preference
  end

  if installed(other) then
    notify.warn(
      string.format("ui.provider '%s' is not installed, falling back to '%s'", preference, other)
    )
    return other
  end

  return nil
end

--- Wire the configured provider. Returns the provider that was actually set up.
---@param opts Dap.UiOptions
---@return 'dap-view'|'dap-ui'|nil provider
---@see wkddap.ui.dapview, wkddap.ui.dapui
function M.setup(opts)
  _active = nil

  local provider = resolve(opts.provider == nil and DEFAULT or opts.provider)
  if not provider then
    return nil
  end

  local module = provider == "dap-view" and "wkddap.ui.dapview" or "wkddap.ui.dapui"
  local ok, impl = pcall(require, module)
  if not ok then
    return nil
  end

  local ok_setup, done = pcall(impl.setup, opts)
  if not ok_setup or done == false then
    return nil
  end

  _active = provider
  return provider
end

---@return 'dap-view'|'dap-ui'|nil
function M.active()
  return _active
end

--- Call `fn_name` on the active provider, or report that no UI is available.
---@internal
---@param actions table<string, fun():nil>
---@param what string Human-readable action name, used in the fallback message.
local function dispatch(actions, what)
  local provider = _active
  if not provider then
    notify.warn(string.format("%s: no DAP UI active (install nvim-dap-view or nvim-dap-ui)", what))
    return
  end

  local action = actions[provider]
  if not action then
    notify.warn(string.format("%s is not supported by '%s'", what, provider))
    return
  end

  local ok, err = pcall(action)
  if not ok then
    notify.error(string.format("%s failed: %s", what, tostring(err)))
  end
end

--- Call `method` on nvim-dap-view, falling back to its user command when the
--- installed version does not expose that function on the module.
---@internal
---@param method string
---@param command string
---@param arg? string
local function dap_view_call(method, command, arg)
  local dv = require("dap-view")
  if type(dv[method]) == "function" then
    dv[method](arg)
    return
  end
  vim.cmd(arg and { cmd = command, args = { arg } } or command)
end

--- Toggle the panel UI of the active provider.
function M.toggle()
  dispatch({
    ["dap-view"] = function()
      dap_view_call("toggle", "DapViewToggle")
    end,
    ["dap-ui"] = function()
      require("dapui").toggle()
    end,
  }, "Toggle UI")
end

--- Evaluate the expression under the cursor / the visual selection.
--- nvim-dap-ui shows a floating evaluation window; nvim-dap-view has no float
--- and instead adds the expression to its watch list.
---@param expr? string evaluate this instead (a command has left Visual mode, so the panels would take the word under
---the cursor)
function M.eval(expr)
  dispatch({
    ["dap-view"] = function()
      dap_view_call("add_expr", "DapViewWatch", expr)
    end,
    ["dap-ui"] = function()
      require("dapui").eval(expr)
    end,
  }, "Evaluate Expression")
end

return M
