-- The panel of the checklist's section 3 with a real session: nvim-dap-view as the provider (task
-- dap.nvim/manual-checklist-run; ALL/manual-test-checklists/dap.md). Same debuggee as `dap.lua-session` (osv's server in
-- a second Neovim, the child attaches through dap.nvim's own prompts). With the session stopped: the panel is the one
-- window of nvim-dap-view (not nvim-dap-ui's several), `:Dap toggle-ui` closes and opens it again, `:Dap eval` adds the
-- word under the cursor, or a selection (by key and by command), to the watch list instead of opening a float, and opening and closing the panel does not touch
-- `cursorline` (the cursorline autocmd matches nvim-dap-ui's buffers only). `ui.dap_view` reaches
-- nvim-dap-view's setup unchanged. nvim-dap, nvim-dap-view and osv come from this machine (TESTS/sheets/_helpers.lua
-- `add_live`): no `feature`, a skip on the hosted CI.
return {
  id = "dap.view-panel",
  title = "dap.nvim (real nvim-dap, nvim-dap-view and osv): the panel, eval as a watch, cursorline untouched",
  task = "dap.nvim/manual-checklist-run",
  sizes = { { rows = 30, cols = 120 } },
  requires = {
    {
      lua = [[(function()
        dofile(vim.fn.getcwd() .. "/TESTS/sheets/_helpers.lua")
        local rtp = vim.o.runtimepath
        local ok = _G.add_live("nvim-dap", "nvim-dap-view", "one-small-step-for-vimkind")
        vim.o.runtimepath = rtp
        return ok
      end)()]],
      reason = "nvim-dap, nvim-dap-view or one-small-step-for-vimkind (osv) is not installed here",
    },
  },
  steps = {
    {
      lua = [[dofile(vim.fn.getcwd() .. "/TESTS/sheets/_helpers.lua")
      assert(_G.add_live("nvim-dap", "nvim-dap-view", "one-small-step-for-vimkind"))
      require("wkddap").setup({
        languages = { "lua" },
        ui = { provider = "dap-view", dap_view = { winbar = { default_section = "scopes" } } },
        which_key = { enable = false },
      })
      local lines = { "local function inner(x)", "  local y = x * 2", "  return y", "end", "local t = 0", "t = t + 1",
        "t = inner(t)" }
      for _ = 8, 16 do
        lines[#lines + 1] = "t = t + 1"
      end
      lines[#lines + 1] = "return t"
      _G.target = _G.open_file(lines)
      -- the debuggee: an embedded Neovim with osv's server on a free port. osv also opens a socket of its own
      -- (`serverstart()` without an address, below stdpath("run")): under a suite's long temp path that is past the
      -- 108 bytes of a Unix socket path ("Failed to start server: invalid argument"), so it gets a short one
      local short = vim.fn.has("win32") == 0 and { TMPDIR = "/tmp", XDG_RUNTIME_DIR = "/tmp" } or nil
      _G.debuggee = vim.fn.jobstart({ vim.v.progpath, "-u", "NONE", "-i", "NONE", "-n", "--embed", "--headless" },
        { rpc = true, env = short })
      vim.fn.rpcrequest(_G.debuggee, "nvim_exec_lua", "vim.opt.rtp:append(...)",
        { _G.live_dirs["one-small-step-for-vimkind"] })
      _G.port = vim.fn.rpcrequest(_G.debuggee, "nvim_exec_lua", "return require('osv').launch({ port = 0 }).port", {})
      -- nvim-dap asks which configuration: the one with the host and port prompts
      vim.ui.select = function(items, opts, on_choice)
        for i, item in ipairs(items) do
          local name = opts.format_item and opts.format_item(item) or tostring(item.name or item)
          if name:find("Attach to running Neovim instance", 1, true) then
            return on_choice(item, i)
          end
        end
        on_choice(nil, nil)
      end
      -- the host keeps its default (127.0.0.1), the port is the debuggee's
      _G.answered = {}
      _G.answer = function()
        if _G.asks("Host") then
          _G.answered.Host = _G.prompt_text()
          vim.api.nvim_input("<CR>")
        else
          assert(_G.asks("Port"), "neither the host nor the port prompt is open")
          _G.answered.Port = _G.prompt_text()
          vim.api.nvim_input("<C-u>" .. tostring(_G.port) .. "<CR>")
        end
      end
      _G.frame_line = function()
        local s = require("dap").session()
        return s and s.current_frame and s.current_frame.line or nil
      end]],
      timeout = 30000,
      note = "a Lua file in the child; the debuggee runs osv's server",
    },
    { lua = "_G.line(6)" },
    { input = "<Space>db", note = "a breakpoint" },
    { wait = [[_G.bp(6) ~= nil]] },
    {
      expect = [[#vim.fn.sign_getplaced(0, { group = "dap_breakpoints", lnum = 6 })[1].signs == 1]],
      note = "its sign in the gutter",
    },
    { input = "<Space>dc", note = "continue: no session yet, so pick a configuration" },
    -- nvim-dap resolves the configuration's fields with `pairs()`: the host and the port prompt come in either order
    {
      wait = [[_G.asks("Host") or _G.asks("Port")]],
      timeout = 15000,
      note = "dap.nvim asks for the host or the port",
    },
    { lua = "_G.answer()" },
    {
      wait = [[_G.asks(_G.answered.Host and "Port" or "Host")]],
      timeout = 15000,
      note = "and then for the other",
    },
    { lua = "_G.answer()" },
    {
      wait = [[require("dap").session() ~= nil and require("dap").session().initialized]],
      timeout = 30000,
    },
    {
      expect = [[_G.eq(_G.answered, { Host = "127.0.0.1", Port = "8086" })]],
      note = "both prompts came prefilled with their defaults",
    },
    {
      lua = [[vim.fn.rpcnotify(_G.debuggee, "nvim_exec_lua", "dofile(...)", { _G.target })]],
      note = "the debuggee runs the file",
    },
    { wait = [[_G.frame_line() == 6]], timeout = 30000, note = "stopped at the breakpoint" },
    { lua = "vim.cmd('stopinsert')" },

    -- the panel opened itself when the session was initialized
    {
      lua = [[_G.panel = function()
        local out = {}
        for _, w in ipairs(vim.api.nvim_list_wins()) do
          if vim.bo[vim.api.nvim_win_get_buf(w)].filetype == "dap-view" then
            out[#out + 1] = w
          end
        end
        return out
      end
      _G.src_win = vim.api.nvim_get_current_win()
      _G.cursorline = vim.wo[_G.src_win].cursorline]],
    },
    {
      wait = [[#_G.panel() == 1]],
      timeout = 15000,
      note = "the session started: one panel window",
    },
    {
      expect = [[#vim.tbl_filter(function(b) return vim.bo[b].filetype:find("^dapui_") ~= nil end, vim.api.nvim_list_bufs()) == 0]],
      note = "nvim-dap-view's single window, none of nvim-dap-ui's panels",
    },
    {
      expect = [[require("dap-view.setup").config.winbar.default_section == "scopes"]],
      note = "ui.dap_view reached nvim-dap-view's setup unchanged",
    },

    -- :Dap toggle-ui, a few times
    { keys = ":Dap toggle-ui<CR>", note = "toggle: the panel closes" },
    { wait = [[#_G.panel() == 0]], timeout = 10000 },
    { keys = ":Dap toggle-ui<CR>", note = "toggle: it opens again" },
    { wait = [[#_G.panel() == 1]], timeout = 10000 },
    { keys = ":Dap toggle-ui<CR>" },
    { wait = [[#_G.panel() == 0]], timeout = 10000 },
    { keys = ":Dap toggle-ui<CR>" },
    { wait = [[#_G.panel() == 1]], timeout = 10000 },
    {
      expect = [[vim.wo[_G.src_win].cursorline == _G.cursorline]],
      note = "opening and closing the panel left cursorline of the source window alone",
    },

    -- :Dap eval: the word under the cursor goes to the watch list, no float. osv never answers `evaluate` in the
    -- context "watch" (it does in "repl" and "hover"), so the evaluation is recorded where nvim-dap-view starts it
    {
      lua = [[vim.api.nvim_set_current_win(_G.src_win)
      vim.api.nvim_win_set_cursor(0, { 6, 0 })
      _G.watched = {}
      local eval = require("dap-view.watches.eval")
      eval.evaluate_expression = function(expression)
        _G.watched[#_G.watched + 1] = expression
      end
      _G.floats = function()
        local n = 0
        for _, w in ipairs(vim.api.nvim_list_wins()) do
          if vim.api.nvim_win_get_config(w).relative ~= "" then n = n + 1 end
        end
        return n
      end
      _G.floats0 = _G.floats()]],
      note = "the cursor on `t` in `t = t + 1`; nvim-dap-view's evaluation is recorded",
    },
    { keys = ":Dap eval<CR>", note = ":Dap eval on the word under the cursor" },
    {
      wait = [[#_G.watched == 1]],
      timeout = 10000,
      note = "one expression went to nvim-dap-view's watch list",
    },
    { expect = [[_G.watched[1] == "t"]], note = "it is the word under the cursor" },
    {
      expect = [[_G.floats() == _G.floats0]],
      note = "and no float opened (that is nvim-dap-ui's way)",
    },

    -- a selection: by the key, which still is in visual mode, and by the command, which has left it
    {
      lua = [[vim.api.nvim_set_current_win(_G.src_win)
      vim.api.nvim_win_set_cursor(0, { 2, 12 })]],
      note = "the cursor on the x of `local y = x * 2`",
    },
    { input = "vee<Space>de", note = "select `x * 2` and press the key" },
    { wait = [[#_G.watched == 2]], timeout = 10000 },
    { expect = [[_G.eq(_G.watched[2], "x * 2")]], note = "the key watches the selection" },
    {
      lua = [[vim.api.nvim_set_current_win(_G.src_win)
      vim.api.nvim_win_set_cursor(0, { 7, 4 })]],
      note = "the cursor on `inner(t)` of line 7",
    },
    {
      keys = "v$h:Dap eval<CR>",
      note = "select it and type the command: Neovim puts '<,'> in front",
    },
    { wait = [[#_G.watched == 3 or vim.v.errmsg ~= ""]], timeout = 10000 },
    {
      expect = [[_G.eq({ _G.watched[3], vim.v.errmsg }, { "inner(t)", "" })]],
      note = "the command watches the selection too",
    },

    { input = "<Space>dt", note = "terminate" },
    { wait = [[require("dap").session() == nil]], timeout = 15000 },
    { lua = "pcall(vim.fn.jobstop, _G.debuggee)" },
  },
  manual = {
    "the panel looks like nvim-dap-view's single window on a real screen (winbar, sections)",
  },
}
