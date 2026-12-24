--- Covers wkddap.bindings.autocmds.setup(): the enable gate, and that 'cursorline' is set in a window
--- showing a buffer of nvim-dap-ui. The windows are opened the way dapui's layout does it (split, then
--- the buffer into the current window), without nvim-dap-ui itself.

local autocmds = require("wkddap.bindings.autocmds")

local function augroup_exists(name)
  return pcall(vim.api.nvim_get_autocmds, { group = name })
end

describe("wkddap.bindings.autocmds.setup()", function()
  after_each(function()
    pcall(vim.api.nvim_del_augroup_by_name, "DapNvimAuto")
  end)

  it("does not create the augroup when disabled", function()
    autocmds.setup({ enable = false })
    assert.is_false(augroup_exists("DapNvimAuto"))
  end)

  --- Show a new buffer of `filetype` in a new split, as dapui's layout does, and return the window.
  local function open_panel(filetype)
    local buf = vim.api.nvim_create_buf(false, true)
    vim.bo[buf].filetype = filetype
    vim.cmd("split")
    vim.api.nvim_set_current_buf(buf)
    return vim.api.nvim_get_current_win()
  end

  local function cursorline(win)
    return vim.api.nvim_get_option_value("cursorline", { win = win })
  end

  it("enables cursorline in the dap-ui windows and leaves the source window alone", function()
    autocmds.setup({ enable = true })

    local source = vim.api.nvim_get_current_win()
    vim.wo[source].cursorline = false

    for _, filetype in ipairs({ "dapui_scopes", "dapui_console", "dap-repl" }) do
      local win = open_panel(filetype)
      assert.is_true(cursorline(win), filetype)
      vim.api.nvim_win_close(win, true)
    end

    assert.is_false(cursorline(source))
  end)

  it("leaves cursorline alone for any other buffer", function()
    autocmds.setup({ enable = true })
    vim.wo.cursorline = false

    local win = open_panel("lua")
    assert.is_false(cursorline(win))
    vim.api.nvim_win_close(win, true)
  end)

  it("re-running setup() clears the group instead of stacking duplicate autocmds", function()
    autocmds.setup({ enable = true })
    autocmds.setup({ enable = true })

    local cmds = vim.api.nvim_get_autocmds({ group = "DapNvimAuto" })
    assert.are.equal(1, #cmds)
  end)
end)
