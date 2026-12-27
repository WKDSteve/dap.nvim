---@module 'wkddap.bindings.usercmds'
--- Registers :Dap <subcommand>, one verb built via lib.nvim's
--- composer (:Verb sub … + <Tab> completion + Markdown docgen).
---
--- Every action mirrors a default keymap 1:1 (see bindings/keymaps/init.lua)
--- but is an independent entry point — the keymaps call dap()/ui() Lua
--- functions directly, not these commands.

local composer = require("lib.nvim.bindings.usercmd.composer")

local M = {}

--- Everything after the subcommand, as typed. A condition, a log message or an
--- expression is source text of the debuggee's language; `ctx.rest` is Neovim's
--- argument split of it, which collapses runs of blanks and turns `\\` into `\`.
---@param ctx table composer context
---@return string
local function typed_text(ctx)
  local raw = ctx.raw and ctx.raw.args
  if type(raw) ~= "string" then
    return table.concat(ctx.rest, " ")
  end
  return raw:match("^%s*%S+%s+(.-)%s*$") or ""
end

--- Register the :Dap user command and all its subcommands.
---@return nil
---@see wkddap.bindings.keymaps
function M.setup()
  local function dap()
    return require("dap")
  end
  local function ui()
    return require("wkddap.ui.provider")
  end

  composer.verb("Dap", {
    desc = "nvim-dap session, breakpoint, and UI control",
    routes = {
      {
        path = { "continue" },
        desc = "Continue",
        run = function()
          dap().continue()
        end,
      },
      {
        path = { "step-over" },
        desc = "Step Over",
        run = function()
          dap().step_over()
        end,
      },
      {
        path = { "step-into" },
        desc = "Step Into",
        run = function()
          dap().step_into()
        end,
      },
      {
        path = { "step-out" },
        desc = "Step Out",
        run = function()
          dap().step_out()
        end,
      },
      {
        path = { "terminate" },
        desc = "Terminate",
        run = function()
          dap().terminate()
        end,
      },
      {
        path = { "restart" },
        desc = "Restart",
        run = function()
          dap().restart()
        end,
      },
      {
        path = { "toggle-breakpoint" },
        desc = "Toggle Breakpoint",
        run = function()
          dap().toggle_breakpoint()
        end,
      },
      {
        path = { "conditional-breakpoint" },
        desc = "Conditional Breakpoint (condition, or prompts when omitted)",
        run = function(ctx)
          if #ctx.rest > 0 then
            require("wkddap.core.breakpoints").set_condition(typed_text(ctx))
            return
          end
          require("wkddap.core.breakpoints").prompt_condition()
        end,
      },
      {
        path = { "log-point" },
        desc = "Log Point (message, or prompts when omitted)",
        run = function(ctx)
          if #ctx.rest > 0 then
            require("wkddap.core.breakpoints").set_log_message(typed_text(ctx))
            return
          end
          require("wkddap.core.breakpoints").prompt_log_point()
        end,
      },
      {
        path = { "list-breakpoints" },
        desc = "List Breakpoints",
        run = function()
          dap().list_breakpoints()
        end,
      },
      {
        path = { "toggle-ui" },
        desc = "Toggle UI",
        run = function()
          ui().toggle()
        end,
      },
      {
        path = { "eval" },
        desc = "Evaluate Expression",
        run = function()
          ui().eval()
        end,
      },
      {
        path = { "repl" },
        desc = "Open REPL",
        run = function()
          dap().repl.open()
        end,
      },
      {
        path = { "memory" },
        desc = "Memory View (address or expression, or prompts when omitted)",
        run = function(ctx)
          require("wkddap.memory").open(typed_text(ctx))
        end,
      },
      {
        path = { "memory-window" },
        desc = "Memory View in a read-only companion window (second Neovim in its own terminal)",
        run = function(ctx)
          require("wkddap.memory").open(typed_text(ctx), { companion = true })
        end,
      },
    },
  })
end

return M
