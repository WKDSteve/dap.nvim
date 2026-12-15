--- Covers wkddap.bindings.keymaps.setup(): it requires nvim-dap eagerly (so
--- it's stubbed here, per TESTS/README.md), then registers through the real
--- lib.nvim.bindings.keymap registry -- exercised for real, not mocked,
--- since it's a genuine dap.nvim dependency and its own logic (prefixing,
--- per-action override/disable) is exactly what's worth covering here.

local keymaps = require("wkddap.bindings.keymaps")

--- A minimal but complete nvim-dap stand-in: every field keymaps.setup()
--- references as an rhs.
local function fake_dap()
  return {
    continue = function() end,
    step_over = function() end,
    step_into = function() end,
    step_out = function() end,
    terminate = function() end,
    restart = function() end,
    toggle_breakpoint = function() end,
    list_breakpoints = function() end,
    repl = { open = function() end },
    listeners = { after = {}, before = {} },
  }
end

describe("wkddap.bindings.keymaps.setup()", function()
  before_each(function()
    package.loaded["dap"] = fake_dap()
  end)

  after_each(function()
    package.loaded["dap"] = nil
  end)

  it(
    "registers one entry per action, with eval's n/v binds counted separately (16 total)",
    function()
      local bound = keymaps.setup({ prefix = "<leader>d" }, false)
      assert.are.equal(16, #bound)
    end
  )

  it("binds every enabled action under the configured prefix", function()
    local bound = keymaps.setup({ prefix = "<leader>z" }, false)

    local by_name = {}
    for _, entry in ipairs(bound) do
      by_name[entry.name] = by_name[entry.name] or {}
      table.insert(by_name[entry.name], entry)
    end

    assert.are.equal("<leader>zc", by_name.continue[1].lhs)
    assert.is_true(by_name.continue[1].bound)
    assert.are.equal("<leader>zb", by_name.toggle_breakpoint[1].lhs)
    assert.are.equal("<leader>zm", by_name.memory_view[1].lhs)
    assert.are.equal("DAP: Memory View", by_name.memory_view[1].desc)
    assert.are.equal("<leader>zM", by_name.memory_window[1].lhs)
    assert.are.equal("DAP: Memory View in a companion window", by_name.memory_window[1].desc)
  end)

  it("memory_view opens the memory view (prompting, no target)", function()
    local bound = keymaps.setup({ prefix = "<leader>d" }, false)
    local entry
    for _, e in ipairs(bound) do
      if e.name == "memory_view" then
        entry = e
      end
    end
    assert.are.equal("<leader>dm", entry.lhs)

    local opened = {}
    package.loaded["wkddap.memory"] = {
      open = function(target)
        opened[#opened + 1] = { target = target }
      end,
    }
    entry.rhs()
    package.loaded["wkddap.memory"] = nil
    assert.are.equal(1, #opened)
    assert.is_nil(opened[1].target)
  end)

  it("memory_window opens the memory view in a companion window (prompting)", function()
    local bound = keymaps.setup({ prefix = "<leader>d" }, false)
    local entry
    for _, e in ipairs(bound) do
      if e.name == "memory_window" then
        entry = e
      end
    end
    assert.are.equal("<leader>dM", entry.lhs)

    local opened = {}
    package.loaded["wkddap.memory"] = {
      open = function(target, opts)
        opened[#opened + 1] = { target = target, opts = opts }
      end,
    }
    entry.rhs()
    package.loaded["wkddap.memory"] = nil
    assert.are.equal(1, #opened)
    assert.is_nil(opened[1].target)
    assert.are.same({ companion = true }, opened[1].opts)
  end)

  it("eval binds the same key in both normal and visual mode", function()
    local bound = keymaps.setup({ prefix = "<leader>d" }, false)

    local eval_entries = {}
    for _, entry in ipairs(bound) do
      if entry.name == "eval" then
        table.insert(eval_entries, entry)
      end
    end

    assert.are.equal(2, #eval_entries)
    local modes = { eval_entries[1].mode, eval_entries[2].mode }
    table.sort(modes)
    assert.are.same({ "n", "v" }, modes)
    assert.are.equal("<leader>de", eval_entries[1].lhs)
    assert.are.equal("<leader>de", eval_entries[2].lhs)
  end)

  it("an action overridden to false is recorded but not bound", function()
    local bound = keymaps.setup({ prefix = "<leader>d", conditional_breakpoint = false }, false)

    local found
    for _, entry in ipairs(bound) do
      if entry.name == "conditional_breakpoint" then
        found = entry
      end
    end

    assert.is_not_nil(found)
    assert.is_nil(found.lhs)
    assert.is_false(found.bound)
  end)

  it("an action remapped to a custom lhs binds there instead of its default", function()
    local bound = keymaps.setup({ prefix = "<leader>d", restart = "<leader>zr" }, false)

    local found
    for _, entry in ipairs(bound) do
      if entry.name == "restart" then
        found = entry
      end
    end

    assert.are.equal("<leader>zr", found.lhs)
    assert.is_true(found.bound)
  end)

  -- nvim-dap counts a step itself (`Session:_step` reads `vim.v.count1`, nvim-dap dc69846): the keymap has to reach
  -- it once, with the count still set, and must not chain steps of its own beside nvim-dap's.
  it("a counted step reaches nvim-dap once, with the count, and no chain of its own", function()
    local dap = package.loaded["dap"]
    local seen = {}
    for _, name in ipairs({ "step_over", "step_into", "step_out" }) do
      dap[name] = function()
        seen[#seen + 1] = { name = name, count1 = vim.v.count1 }
      end
    end
    keymaps.setup({ prefix = "gz" }, false)
    local ok, err = pcall(function()
      vim.api.nvim_feedkeys(vim.keycode("5gzs3gzi2gzo"), "x", false)
    end)
    for _, lhs in ipairs({ "gzs", "gzi", "gzo" }) do
      pcall(vim.keymap.del, "n", lhs)
    end
    assert.is_true(ok, tostring(err))
    assert.are.same({
      { name = "step_over", count1 = 5 },
      { name = "step_into", count1 = 3 },
      { name = "step_out", count1 = 2 },
    }, seen)
    for event, listeners in pairs(dap.listeners.after) do
      assert.are.same({}, vim.tbl_keys(listeners), "no listener of dap.nvim on " .. event)
    end
  end)
end)
