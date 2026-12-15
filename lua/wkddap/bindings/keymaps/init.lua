---@module 'wkddap.bindings.keymaps'
--- Default normal/visual-mode keymaps on top of nvim-dap and the panel UI.
---
--- All keys default to sitting under a single, user-configurable prefix
--- (`Dap.KeymapOptions.prefix`, default `<leader>d`) and are only installed
--- when `keymaps.enable` is true.
---
--- Declared through `lib.nvim.bindings.keymap`'s registry, which is what makes
--- each one *individually* overridable: the prefix used to be the only lever,
--- so a user whose `<leader>db` was already taken had to move all fourteen or
--- none. `keymaps = { toggle_breakpoint = "<leader>xb" }` now moves exactly
--- one, and `= false` drops one.
---
--- Every mapping carries its own `desc`, so which-key needs nothing beyond the
--- group label for the prefix -- which the spec below hands it.

local M = {}

--- Install the default DAP keymaps under `opts.prefix`, if enabled.
---@param opts Dap.KeymapOptions
---@param which_key boolean|nil  # `false` skips the group label only.
---@return Lib.Keymap.Registered[]
---@see wkddap.bindings.usercmds
function M.setup(opts, which_key)
  local dap = require("dap")
  local prefix = opts.prefix

  local keymap = require("lib.nvim.bindings.keymap")
  -- A count prefix (`5<leader>ds`) is nvim-dap's own: `Session:_step` reads `vim.v.count1` and waits for each
  -- `stopped` event before the next step (nvim-dap dc69846, 0.4.0). The step functions are bound as they are; a
  -- second chain here would send its steps while nvim-dap's are still running.

  --- The active UI provider (nvim-dap-view or nvim-dap-ui).
  ---@return table
  local function ui()
    return require("wkddap.ui.provider")
  end

  ---@type Lib.Keymap.Spec
  local spec = {
    prefix = prefix,
    which_key = which_key ~= false and { group = "DAP" } or nil,
    order = {
      "continue",
      "step_over",
      "step_into",
      "step_out",
      "terminate",
      "restart",
      "toggle_breakpoint",
      "conditional_breakpoint",
      "log_point",
      "list_breakpoints",
      "toggle_ui",
      "eval",
      "repl",
      "memory_view",
      "memory_window",
    },
    actions = {
      -- Session control
      continue = { default = prefix .. "c", rhs = dap.continue, desc = "Continue" },
      step_over = {
        default = prefix .. "s",
        rhs = dap.step_over,
        desc = "Step Over",
      },
      step_into = {
        default = prefix .. "i",
        rhs = dap.step_into,
        desc = "Step Into",
      },
      step_out = {
        default = prefix .. "o",
        rhs = dap.step_out,
        desc = "Step Out",
      },
      terminate = { default = prefix .. "t", rhs = dap.terminate, desc = "Terminate" },
      restart = { default = prefix .. "r", rhs = dap.restart, desc = "Restart" },

      -- Breakpoints
      toggle_breakpoint = {
        default = prefix .. "b",
        rhs = dap.toggle_breakpoint,
        desc = "Toggle Breakpoint",
      },
      conditional_breakpoint = {
        default = prefix .. "B",
        rhs = function()
          require("wkddap.core.breakpoints").prompt_condition()
        end,
        desc = "Conditional Breakpoint",
      },
      log_point = {
        default = prefix .. "L",
        rhs = function()
          require("wkddap.core.breakpoints").prompt_log_point()
        end,
        desc = "Log Point",
      },
      list_breakpoints = {
        default = prefix .. "l",
        rhs = dap.list_breakpoints,
        desc = "List Breakpoints",
      },

      -- UI, routed through the active provider
      toggle_ui = {
        default = prefix .. "u",
        rhs = function()
          ui().toggle()
        end,
        desc = "Toggle UI",
      },

      -- One key, one intent, two modes -- and two labels, because what is
      -- evaluated differs: whatever is under the cursor, or the selection.
      eval = {
        default = prefix .. "e",
        binds = {
          {
            mode = "n",
            rhs = function()
              ui().eval()
            end,
            desc = "Evaluate Expression",
          },
          {
            mode = "v",
            rhs = function()
              ui().eval()
            end,
            desc = "Evaluate Selection",
          },
        },
      },

      -- REPL
      repl = { default = prefix .. "R", rhs = dap.repl.open, desc = "Open REPL" },

      -- Memory view (hex/bits over readMemory/writeMemory of the session);
      -- prompts for the address or expression.
      memory_view = {
        default = prefix .. "m",
        rhs = function()
          require("wkddap.memory").open()
        end,
        desc = "Memory View",
      },
      -- The same view in a read-only companion window (a second Neovim in
      -- its own terminal, for a second monitor); edits stay in the float.
      memory_window = {
        default = prefix .. "M",
        rhs = function()
          require("wkddap.memory").open(nil, { companion = true })
        end,
        desc = "Memory View in a companion window",
      },
    },
  }

  return keymap.register("DAP", spec, opts)
end

return M
