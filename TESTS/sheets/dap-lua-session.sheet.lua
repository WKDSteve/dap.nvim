-- A real Lua debug session, sections 1 and 5 (task dap.nvim/manual-checklist-run; ALL/manual-test-checklists/dap.md):
-- the debuggee is a second, embedded Neovim running one-small-step-for-vimkind's server (osv picks a free port), the
-- child attaches through dap.nvim's "Attach to running Neovim instance" (its host and port prompts, in either
-- order, prefilled with their defaults), <leader>db sets a breakpoint with its sign, and continue, step
-- over/into/out, a counted step over (5<leader>ds lands five lines further, waiting for each stop), `:Dap step-over`,
-- `:Dap list-breakpoints` and terminate act on the real session. After each stop the arrow and the highlight are read
-- from the screen: on the stopped line, on no other. nvim-dap and osv come from this machine
-- (TESTS/sheets/_helpers.lua `add_live`): no `feature`. Since nvim-dap counts steps itself (`vim.v.count1` in
-- Session:_step), the counted step passes even without dap.nvim's own chain; a chain that oversteps fails it.
return {
  id = "dap.lua-session",
  title = "dap.nvim (real nvim-dap and osv): breakpoint, continue, steps, a counted step, terminate in a Lua session",
  task = "dap.nvim/manual-checklist-run",
  sizes = { { rows = 30, cols = 120 } },
  requires = {
    {
      lua = [[(function()
        dofile(vim.fn.getcwd() .. "/TESTS/sheets/_helpers.lua")
        local rtp = vim.o.runtimepath
        local ok = _G.add_live("nvim-dap", "one-small-step-for-vimkind")
        vim.o.runtimepath = rtp
        return ok
      end)()]],
      reason = "nvim-dap or one-small-step-for-vimkind (osv) is not installed here",
    },
  },
  steps = {
    {
      lua = [[dofile(vim.fn.getcwd() .. "/TESTS/sheets/_helpers.lua")
      assert(_G.add_live("nvim-dap", "one-small-step-for-vimkind"))
      require("wkddap").setup({ languages = { "lua" }, ui = { enable = false }, which_key = { enable = false } })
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
      -- the screen row of line `l` in the window of the debugged file: what its sign column shows, and how its empty
      -- end is drawn (the stopped line is highlighted over its whole width)
      vim.o.cursorline = false
      _G.row_of = function(l)
        local win = vim.fn.bufwinid(_G.target)
        local row = vim.fn.screenpos(win, l, 1).row
        return vim.trim(vim.fn.screenstring(row, 1) .. vim.fn.screenstring(row, 2)), vim.fn.screenattr(row, 60)
      end
      -- the arrow and the highlight are on line `l` and on no other
      _G.drawn_at = function(l)
        vim.cmd("redraw")
        local _, plain = _G.row_of(17)
        for i = 1, 16 do
          local sign, attr = _G.row_of(i)
          if (sign:find("→", 1, true) ~= nil) ~= (i == l) or (attr ~= plain) ~= (i == l) then
            return false
          end
        end
        return true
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
    {
      wait = [[_G.drawn_at(6)]],
      timeout = 5000,
      note = "the arrow and the highlight are on that line alone",
    },
    { lua = "vim.cmd('stopinsert')" },
    { input = "<Space>ds", note = "step over" },
    { wait = [[_G.frame_line() == 7]], timeout = 15000 },
    { wait = [[_G.drawn_at(7)]], timeout = 5000, note = "both moved, line 6 is plain again" },
    { input = "<Space>di", note = "step into inner()" },
    { wait = [[_G.frame_line() == 2]], timeout = 15000 },
    { wait = [[_G.drawn_at(2)]], timeout = 5000, note = "both are in inner()" },
    { input = "<Space>do", note = "step out" },
    {
      wait = [[_G.frame_line() == 7 or _G.frame_line() == 8]],
      timeout = 15000,
      note = "back in the caller",
    },
    { lua = "_G.from = _G.frame_line()" },
    { input = "5<Space>ds", note = "a counted step over" },
    { lua = "vim.wait(1500)", note = "time for a desynced loop to overshoot or error" },
    {
      wait = [[_G.frame_line() == _G.from + 5]],
      timeout = 15000,
      note = "five lines further, not fewer",
    },
    { lua = "vim.wait(500)" },
    { expect = [[_G.eq(_G.frame_line(), _G.from + 5)]], note = "and not more" },
    { wait = [[_G.drawn_at(_G.from + 5)]], timeout = 5000, note = "drawn on the new line alone" },
    { keys = ":Dap step-over<CR>", note = "the command does what the key does" },
    { wait = [[_G.frame_line() == _G.from + 6]], timeout = 15000 },
    { keys = ":Dap list-breakpoints<CR>" },
    {
      wait = [[(function()
        for _, item in ipairs(vim.fn.getqflist()) do
          if item.lnum == 6 then return true end
        end
        return false
      end)()]],
      note = "the breakpoint in the quickfix list",
    },
    { keys = ":cclose<CR>" },
    { input = "<Space>dt", note = "terminate" },
    { wait = [[require("dap").session() == nil]], timeout = 15000 },
    { wait = [[_G.drawn_at(nil)]], timeout = 5000, note = "no line is marked any more" },
    { lua = "pcall(vim.fn.jobstop, _G.debuggee)" },
  },
  manual = {
    "<leader>dr restarts a stopped session (an attach to osv cannot be restarted the same way)",
  },
}
