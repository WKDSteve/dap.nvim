-- `:Dap memory-window` on a real process: gdb (its own debug adapter, GDB 14+) stops scripts/fixtures/memory_target.c,
-- and the command opens the second Neovim in a terminal. That terminal is $TERMINAL, here a small script that gives
-- the command a screen in a private tmux server: no window on the desktop, and the keys are typed into the companion
-- itself. `dap.memory-companion` checks the same view against a stand-in, on every system.
-- nvim-dap comes from this machine (TESTS/sheets/_helpers.lua `add_live`): no `feature`.
return {
  id = "dap.memory-window-live",
  title = "dap.nvim (real nvim-dap and gdb): :Dap memory-window shows a C program's buffer, n, p and q typed there",
  task = "dap.nvim/manual-checklist-run",
  sizes = { { rows = 30, cols = 120 } },
  limits = { wait = 30000, lua = 60000, expect = 30000 },
  requires = {
    {
      lua = [[vim.fn.has("win32") == 0]],
      reason = "tmux does not run on Windows (the WSL and Linux runs check this)",
    },
    {
      lua = [[vim.fn.executable("tmux") == 1 and vim.fn.executable("gcc") == 1]],
      reason = "tmux or gcc is not installed",
    },
    {
      lua = [[vim.fn.executable("gdb") == 1
        and (tonumber(vim.fn.system({ "gdb", "--version" }):match("(%d+)%.%d+[^\n]*\n")) or 0) >= 14]],
      reason = "gdb 14 or newer is not installed (older ones are no debug adapter)",
    },
    {
      lua = [[(function()
        dofile(vim.fn.getcwd() .. "/TESTS/sheets/_helpers.lua")
        local rtp = vim.o.runtimepath
        local ok = _G.add_live("nvim-dap")
        vim.o.runtimepath = rtp
        return ok
      end)()]],
      reason = "nvim-dap is not installed here",
    },
  },
  steps = {
    {
      lua = [[dofile(vim.fn.getcwd() .. "/TESTS/sheets/_helpers.lua")
      assert(_G.add_live("nvim-dap"))
      _G.work = vim.fn.tempname()
      vim.fn.mkdir(_G.work, "p")
      _G.exe = _G.work .. "/memory_target"
      _G.source = _G.root .. "/scripts/fixtures/memory_target.c"
      local built = vim.system({ "gcc", "-g", "-O0", "-o", _G.exe, _G.source }, { text = true }):wait()
      assert(built.code == 0, built.stderr)

      -- the terminal: `term -e <command>` runs the command in a tmux session of its own. The socket has a short path,
      -- a Unix one holds 108 bytes
      _G.sock = "/tmp/dapmem-" .. vim.uv.os_getpid()
      _G.tmux = function(...)
        local got = vim.system({ "tmux", "-S", _G.sock, "-f", "/dev/null", ... }, { text = true }):wait(5000)
        return got.code == 0 and got.stdout or ""
      end
      local term = _G.work .. "/term"
      vim.fn.writefile({
        "#!/bin/sh",
        "shift",
        ("exec tmux -S %s -f /dev/null new-session -d -s memory -x 100 -y 30 \"$@\""):format(_G.sock),
      }, term)
      assert(vim.uv.fs_chmod(term, 493))
      vim.env.TERMINAL = term
      vim.env.TMUX = nil

      _G.screen = function()
        return _G.tmux("capture-pane", "-p", "-t", "memory")
      end
      -- the header says from where the page is: "&buffer  @ 0x...  (-0x40)  [hex]"
      _G.offset = function()
        return _G.screen():match("&buffer  @ %x+x%x+  %((.-)%)")
      end
      _G.alive = function(pid)
        return vim.uv.kill(pid, 0) == 0
      end

      -- gdb as dap.nvim sets it up (the assembly module has it)
      require("wkddap").setup({ languages = { "assembly" }, ui = { enable = false }, which_key = { enable = false } })
      vim.cmd.edit(vim.fn.fnameescape(_G.source))
      _G.stop_at = vim.fn.search("BREAK HERE", "cw")
      assert(_G.stop_at > 0)]],
      note = "a C program with a 32 byte buffer, compiled here",
    },
    { input = "<Space>db", note = "a breakpoint" },
    {
      lua = [[require("dap").run({ type = "gdb", request = "launch", name = "memory", program = _G.exe, cwd = _G.work })]],
      note = "the program runs under gdb",
    },
    {
      wait = [[(function()
        local s = require("dap").session()
        return s ~= nil and s.stopped_thread_id ~= nil and s.current_frame ~= nil and s.current_frame.line == _G.stop_at
      end)()]],
      note = "it stops at the breakpoint",
    },
    {
      -- gdb 15 refuses nvim-dap's request for exception breakpoints while the program starts ("notStopped"): theirs
      lua = [[_G.notes = {}
      vim.cmd("Dap memory &buffer")]],
      note = "the page in the float, to compare with",
    },
    {
      wait = [[(function()
        local s = require("wkddap.memory").state()
        return s ~= nil and s.pending == nil and #s.bytes > 0
      end)()]],
    },
    {
      lua = [[
        _G.rows = vim.tbl_filter(function(l) return l:match("^0x%x+  ") ~= nil end,
          vim.deepcopy(require("wkddap.memory").state().view.render.lines))
        assert(#_G.rows > 4, "rows: " .. #_G.rows)
        require("wkddap.memory").close()
        vim.cmd("Dap memory-window &buffer")]],
      note = "the user opens the window",
    },
    { wait = [[_G.screen():find("|ABCDEFGHIJKLMNOP|", 1, true) ~= nil]], note = "the program's bytes are on its screen" },
    {
      expect = [[(function()
        local shown = _G.screen()
        for _, row in ipairs(_G.rows) do
          if not shown:find(vim.trim(row), 1, true) then return false end
        end
        return shown:find("n/p page", 1, true) ~= nil
      end)()]],
      note = "the same page as in the float, with the keys under it",
    },
    {
      lua = [[_G.first = assert(_G.offset(), _G.screen())
      _G.pid = assert(tonumber(_G.tmux("display-message", "-p", "-t", "memory", "#{pane_pid}")))
      assert(_G.alive(_G.pid))
      _G.tmux("send-keys", "-t", "memory", "n")]],
      note = "n, typed in the window",
    },
    {
      wait = [[_G.offset() ~= nil and _G.offset() ~= _G.first and not _G.screen():find("ABCDEFGH", 1, true)]],
      note = "the next page",
    },
    { lua = [[_G.tmux("send-keys", "-t", "memory", "p")]], note = "p" },
    {
      wait = [[_G.offset() == _G.first and _G.screen():find("ABCDEFGH", 1, true) ~= nil]],
      note = "and back",
    },
    { lua = [[_G.tmux("send-keys", "-t", "memory", "q")]], note = "q" },
    {
      wait = [[not _G.alive(_G.pid) and _G.tmux("list-sessions") == "" and require("wkddap.memory").state() == nil]],
      note = "the window, the second Neovim and the view are gone",
    },
    {
      lua = [[assert(require("dap").session() ~= nil, "no session")
      assert(#_G.notes == 0, table.concat(_G.notes, " | "))]],
      note = "the debug session goes on, and dap.nvim had nothing to report",
    },
    { lua = [[require("dap").terminate()]] },
    { wait = [[require("dap").session() == nil]], note = "the program ends with the session" },
    {
      lua = [[_G.tmux("kill-server")
      vim.fn.delete(_G.sock)
      vim.fn.delete(_G.work, "rf")]],
    },
  },
}
