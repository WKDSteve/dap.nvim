-- Conditional breakpoints and log points with the real nvim-dap, section 2 (task dap.nvim/manual-checklist-run;
-- ALL/manual-test-checklists/dap.md): <leader>dB opens empty on a line without a breakpoint, shows the line's own
-- condition when there is one, the last condition on another line; an empty submit clears the condition, <Esc>
-- changes nothing; <leader>dL keeps its own text; `:Dap conditional-breakpoint <expr>` sets it without a prompt.
-- nvim-dap comes from this machine (TESTS/sheets/_helpers.lua `add_live`): no `feature`.
return {
  id = "dap.breakpoint-prompts",
  title = "dap.nvim (real nvim-dap): the condition and log point prompts are prefilled the documented way",
  task = "dap.nvim/manual-checklist-run",
  sizes = { { rows = 30, cols = 120 } },
  requires = {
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
      require("wkddap").setup({ languages = { "lua" }, ui = { enable = false }, which_key = { enable = false } })
      _G.open_file({ "local i = 0", "for n = 1, 20 do", "  i = i + n", "  print(i)", "end", "return i" })]],
      note = "a Lua file, dap.nvim with keymaps under <leader>d",
    },
    { lua = "_G.line(3)" },
    { input = "<Space>dB", note = "a line without a breakpoint" },
    { wait = [[_G.asks("Breakpoint condition")]] },
    { expect = [[_G.eq(_G.prompt_text(), "")]], note = "opens empty" },
    { input = "i > 10<CR>" },
    { wait = [[_G.bp(3) ~= nil]] },
    { expect = [[_G.eq(_G.bp(3).condition, "i > 10")]] },
    { lua = "_G.line(3)" },
    { input = "<Space>dB", note = "the same line again" },
    { wait = [[_G.asks("Breakpoint condition")]] },
    {
      expect = [[_G.eq(_G.prompt_text(), "i > 10")]],
      note = "prefilled with this line's condition",
    },
    { input = "<Esc>", note = "cancel" },
    { wait = [[vim.api.nvim_win_get_config(0).relative == ""]] },
    { expect = [[_G.eq(_G.bp(3).condition, "i > 10")]], note = "<Esc> changed nothing" },
    { lua = "_G.line(4)" },
    { input = "<Space>dB", note = "another line without a breakpoint" },
    { wait = [[_G.asks("Breakpoint condition")]] },
    {
      expect = [[_G.eq(_G.prompt_text(), "i > 10")]],
      note = "prefilled with the last condition of this session",
    },
    { input = "<C-u>", note = "clear it" },
    { wait = [[_G.prompt_text() == ""]] },
    { input = "n == 2<CR>" },
    { wait = [[_G.bp(4) ~= nil]] },
    { expect = [[_G.eq(_G.bp(4).condition, "n == 2") and _G.eq(_G.bp(3).condition, "i > 10")]] },
    { lua = "_G.line(3)" },
    { input = "<Space>dB" },
    { wait = [[_G.asks("Breakpoint condition") and _G.prompt_text() == "i > 10"]] },
    { input = "<C-u>", note = "an empty line" },
    { wait = [[_G.prompt_text() == ""]] },
    { input = "<CR>", note = "submit it: no condition, not a cancel" },
    { wait = [[vim.api.nvim_win_get_config(0).relative == ""]] },
    {
      expect = [[_G.bp(3) ~= nil and (_G.bp(3).condition == nil or _G.bp(3).condition == "")]],
      note = "a plain breakpoint again",
    },
    { lua = "_G.line(5)" },
    { input = "<Space>dL", note = "a log point" },
    { wait = [[_G.asks("Log message")]] },
    { expect = [[_G.eq(_G.prompt_text(), "")]], note = "not the condition prompt's text" },
    { input = "sum={i}<CR>" },
    { wait = [[_G.bp(5) ~= nil]] },
    { expect = [[_G.eq(_G.bp(5).logMessage, "sum={i}")]] },
    { lua = "_G.line(6)" },
    { keys = ":Dap conditional-breakpoint i > 5<CR>", note = "the value inline" },
    { wait = [[_G.bp(6) ~= nil]] },
    {
      expect = [[_G.eq(_G.bp(6).condition, "i > 5") and vim.api.nvim_win_get_config(0).relative == ""]],
      note = "set at once, no prompt",
    },
  },
}
