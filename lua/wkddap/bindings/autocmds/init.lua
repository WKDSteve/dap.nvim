---@module 'wkddap.bindings.autocmds'
--- Cursorline in the nvim-dap-ui windows.
---
--- nvim-dap-ui sends no event when it opens or closes its windows, so the option is set when one of its
--- buffers is shown in a window. It is window-local and goes away with the window. The windows of the
--- default nvim-dap-view provider are left alone, except where it shows the `dap-repl` buffer.

local autocmd = require("lib.nvim.bindings.autocmd")

local M = {}

---@param filetype string
---@return boolean
local function is_panel_filetype(filetype)
  return filetype == "dap-repl" or vim.startswith(filetype, "dapui_")
end

--- Register the cursorline autocmd, if enabled.
---@param opts Dap.AutocmdOptions
---@return nil
function M.setup(opts)
  if not opts.enable then
    return
  end

  -- Created directly via nvim_create_augroup(..., { clear = true }) rather
  -- than lib.nvim.bindings.autocmd.group(): that helper caches groups by name and
  -- skips the clear on subsequent calls, which would stack duplicate
  -- autocmds if setup() ever re-runs.
  local group = vim.api.nvim_create_augroup("DapNvimAuto", { clear = true })

  autocmd.create("BufWinEnter", function(args)
    if is_panel_filetype(vim.bo[args.buf].filetype) then
      vim.api.nvim_set_option_value("cursorline", true, { scope = "local", win = 0 })
    end
  end, {
    group = group,
    desc = "Enable cursorline in the nvim-dap-ui windows",
  })
end

return M
