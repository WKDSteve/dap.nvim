-- The memory view writes into the debuggee: `e` and `<CR>` a byte, `<Space>` a bit, `u` takes the last write back.
-- nvim-dap and the session are stand-ins (TESTS/sheets/_nvim_dap.lua: 512 readable bytes at &buffer, writable, no
-- process behind them); the float, its keys and the prompt are real. `_G.mem` is what the session holds afterwards.
return {
  id = "dap.memory-edit",
  title = "The memory view: e, <CR> and <Space> change one byte of the debuggee, u puts it back",
  feature = "dap.memory-edit",
  sizes = { { rows = 30, cols = 100 } },
  steps = {
    {
      lua = [[
        dofile(vim.fn.getcwd() .. "/TESTS/sheets/_helpers.lua")
        dofile("TESTS/sheets/_nvim_dap.lua")({ session = "memory", mason = { "codelldb" } })
        _G.session = package.loaded.dap.session()
        -- what was written, as "offset=value" from &buffer on
        _G.mem = function()
          local out = {}
          for a = 0x404010, 0x404010 + 511 do
            local v = _G.session.mem[a]
            if v and v ~= (0x41 + a - 0x404010) % 256 then
              out[#out + 1] = ("%d=%02x"):format(a - 0x404010, v)
            end
          end
          return table.concat(out, " ")
        end
        _G.writes = function()
          return #vim.tbl_filter(function(r) return r == "writeMemory" end, _G.session.requests)
        end
        _G.shows = function(text)
          return table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), "\n"):find(text, 1, true) ~= nil
        end
        -- the cursor on the byte at &buffer: a prompt of the kit leaves the cursor below it one column further left
        _G.home = function()
          vim.wait(200)
          require("wkddap.memory.view").focus_byte(require("wkddap.memory").state().view, 65)
        end
        _G.view = function() return vim.bo.filetype == "wkddap-memory" and vim.fn.mode() == "n" end
      ]],
      note = "a debug session is stopped",
    },
    { lua = 'require("wkddap").setup({ languages = { "c" } })', note = "the user's config" },
    { keys = ":Dap memory &buffer<CR>" },
    {
      wait = [[_G.view() and _G.shows("ABCDEFGH")]],
      timeout = 10000,
      note = "the float with the bytes",
    },

    { input = "e" },
    {
      wait = [[_G.asks("Byte at 0x") and _G.prompt_text():find("41", 1, true) ~= nil]],
      timeout = 5000,
      note = "e asks, with the value there is",
    },
    { input = "<Esc>" },
    { wait = [[_G.view()]], timeout = 5000 },
    { expect = [[_G.writes() == 0]], note = "left without an answer: nothing is written" },
    { lua = "_G.home()" },

    { input = "e" },
    { wait = [[_G.asks("Byte at 0x")]], timeout = 5000 },
    { input = "<C-u>xyz<CR>" },
    { wait = [[_G.view() and #_G.notes == 1]], timeout = 5000 },
    { expect = [[_G.writes() == 0]], note = "no byte: it says so and writes nothing" },
    { lua = "_G.home()" },

    { input = "<CR>" },
    { wait = [[_G.asks("Byte at 0x")]], timeout = 5000, note = "<CR> asks as well" },
    { input = "<C-u>5a<CR>" },
    {
      wait = [[_G.view() and _G.mem() == "0=5a" and _G.shows("ZBCDEFGH")]],
      timeout = 5000,
      note = "that byte is written, no other",
    },

    { keys = "b" },
    { wait = [[_G.shows("01011010")]], timeout = 5000, note = "b shows bits" },
    { lua = "_G.home()" },
    { keys = "<Space>" },
    {
      wait = [[_G.mem() == "0=da" and _G.shows("11011010")]],
      timeout = 5000,
      note = "<Space> flips the bit under the cursor",
    },
    { keys = "b" },

    { keys = "u" },
    {
      wait = [[_G.mem() == "0=5a" and _G.shows("ZBCDEFGH")]],
      timeout = 5000,
      note = "u: the write before",
    },
    { lua = [[_G.session.refuse_write = true]], note = "the debuggee refuses the next write" },
    { keys = "u" },
    {
      wait = [[_G.noted("Cannot access memory") and _G.writes() == 4]],
      timeout = 5000,
      note = "that is said",
    },
    {
      wait = [[_G.mem() == "0=5a" and _G.shows("ZBCDEFGH")]],
      timeout = 5000,
      note = "and the view shows what is really there",
    },
    { lua = [[_G.session.refuse_write = false]] },
    { keys = "u" },
    {
      wait = [[_G.mem() == "" and _G.shows("ABCDEFGH")]],
      timeout = 5000,
      note = "u again: all as it was",
    },
    { keys = "u" },
    { wait = [[_G.noted("nothing to undo")]], timeout = 5000 },
    { expect = [[_G.writes() == 5]], note = "nothing left, nothing written" },

    -- not `home` this time: a question left without an answer keeps the cursor on its bit
    { keys = "bl" },
    { wait = [[_G.shows("01000001")]], timeout = 5000 },
    { input = "e" },
    { wait = [[_G.asks("Byte at 0x")]], timeout = 5000 },
    { input = "<Esc>" },
    { wait = [[_G.view()]], timeout = 5000 },
    { keys = "<Space>" },
    { wait = [[_G.writes() == 6]], timeout = 5000 },
    {
      expect = [[_G.mem() == "0=01"]],
      note = "e, <Esc>, <Space>: the second bit is flipped, not the first",
    },
    { keys = "u" },
    { wait = [[_G.mem() == ""]], timeout = 5000 },

    { keys = "q" },
    {
      wait = [[require("wkddap.memory").state() == nil]],
      timeout = 5000,
      note = "q closes the view",
    },
    { expect = [[vim.v.errmsg == ""]], note = "no error" },
  },
}
