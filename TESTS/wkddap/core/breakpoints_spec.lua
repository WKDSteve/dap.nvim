--- Covers wkddap.core.breakpoints' prompt pre-fill/reuse logic: the value
--- shown by default is the breakpoint already on the current line, else the
--- last value submitted this session, else empty -- and an empty submit is
--- still applied (clears the condition) rather than treated as a cancel.
---
--- `require("dap.breakpoints").get(bufnr)` is pcall'd by the module under
--- test itself and fails in this environment (no real nvim-dap), so every
--- case here exercises the "no existing breakpoint at this line" path; the
--- "prefilled from an existing breakpoint" branch would need a real
--- `dap.breakpoints` module and is out of scope per TESTS/README.md.

local breakpoints = require("wkddap.core.breakpoints")

describe("wkddap.core.breakpoints", function()
  before_each(function()
    breakpoints.forget()
    _G.__set_breakpoint_calls = {}
    package.loaded["dap"] = {
      -- `{ n = select("#", ...), ... }` (not a bare `{ ... }` literal, and
      -- not table.pack -- unavailable under LuaJIT) so a call passing `nil`
      -- in a leading position -- prompt_log_point's `set_breakpoint(nil,
      -- nil, message)` -- still records its true argument count instead of
      -- silently truncating at the first hole.
      set_breakpoint = function(...)
        table.insert(_G.__set_breakpoint_calls, { n = select("#", ...), ... })
      end,
    }
    package.loaded["ui.kit"] = {
      input = function(opts)
        _G.__captured_input_opts = opts
      end,
    }
  end)

  after_each(function()
    breakpoints.forget()
    package.loaded["dap"] = nil
    package.loaded["ui.kit"] = nil
    _G.__set_breakpoint_calls = nil
    _G.__captured_input_opts = nil
  end)

  it("prompt_condition() defaults to empty with no prior state", function()
    breakpoints.prompt_condition()
    assert.are.equal("Breakpoint condition: ", _G.__captured_input_opts.title)
    assert.are.equal("", _G.__captured_input_opts.default)
  end)

  it("prompt_condition() submit calls dap.set_breakpoint(condition)", function()
    breakpoints.prompt_condition()
    _G.__captured_input_opts.on_submit("x == 1")

    assert.are.equal(1, #_G.__set_breakpoint_calls)
    local call = _G.__set_breakpoint_calls[1]
    assert.are.equal(1, call.n)
    assert.are.equal("x == 1", call[1])
  end)

  it("reuses the last submitted, non-empty condition as the next prompt's default", function()
    breakpoints.prompt_condition()
    _G.__captured_input_opts.on_submit("x == 1")

    breakpoints.prompt_condition()
    assert.are.equal("x == 1", _G.__captured_input_opts.default)
  end)

  it("submitting an empty condition does not overwrite the remembered last value", function()
    breakpoints.prompt_condition()
    _G.__captured_input_opts.on_submit("x == 1")

    breakpoints.prompt_condition()
    _G.__captured_input_opts.on_submit("")

    breakpoints.prompt_condition()
    assert.are.equal("x == 1", _G.__captured_input_opts.default)
  end)

  it("on_submit(nil) is treated as an empty value, not an error", function()
    breakpoints.prompt_condition()
    assert.has_no.errors(function()
      _G.__captured_input_opts.on_submit(nil)
    end)
    assert.are.equal("", _G.__set_breakpoint_calls[1][1])
  end)

  it("forget() clears the remembered condition back to empty", function()
    breakpoints.prompt_condition()
    _G.__captured_input_opts.on_submit("x == 1")
    breakpoints.forget()

    breakpoints.prompt_condition()
    assert.are.equal("", _G.__captured_input_opts.default)
  end)

  it("prompt_log_point() defaults to empty and calls set_breakpoint(nil, nil, message)", function()
    breakpoints.prompt_log_point()
    assert.are.equal("Log message: ", _G.__captured_input_opts.title)
    assert.are.equal("", _G.__captured_input_opts.default)

    _G.__captured_input_opts.on_submit("hit here")
    local call = _G.__set_breakpoint_calls[1]
    assert.are.equal(3, call.n)
    assert.is_nil(call[1])
    assert.is_nil(call[2])
    assert.are.equal("hit here", call[3])
  end)

  it("condition and log-point history are tracked independently", function()
    breakpoints.prompt_condition()
    _G.__captured_input_opts.on_submit("x == 1")

    breakpoints.prompt_log_point()
    assert.are.equal("", _G.__captured_input_opts.default, "log point history starts empty")

    _G.__captured_input_opts.on_submit("hit here")

    breakpoints.prompt_condition()
    assert.are.equal(
      "x == 1",
      _G.__captured_input_opts.default,
      "condition history untouched by log point"
    )
  end)

  -- The prompt stays open while another window is visited; nvim-dap sets a
  -- breakpoint at the cursor of the current window.
  for _, case in ipairs({
    { name = "prompt_condition()", ask = breakpoints.prompt_condition },
    { name = "prompt_log_point()", ask = breakpoints.prompt_log_point },
  }) do
    describe(case.name .. " answered from another window", function()
      local asked_buf, asked_win, other_buf, other_win
      local set_at, notes, real_notify

      before_each(function()
        vim.cmd("silent! only")
        asked_buf = vim.api.nvim_create_buf(true, false)
        vim.api.nvim_buf_set_lines(asked_buf, 0, -1, false, { "one", "two", "three", "two" })
        other_buf = vim.api.nvim_create_buf(true, false)
        vim.api.nvim_buf_set_lines(other_buf, 0, -1, false, { "a", "b", "c", "d", "e" })
        asked_win = vim.api.nvim_get_current_win()
        vim.api.nvim_win_set_buf(asked_win, asked_buf)
        vim.api.nvim_win_set_cursor(asked_win, { 2, 1 })
        vim.cmd("split")
        other_win = vim.api.nvim_get_current_win()
        vim.api.nvim_win_set_buf(other_win, other_buf)
        vim.api.nvim_win_set_cursor(other_win, { 4, 0 })
        vim.api.nvim_set_current_win(asked_win)

        set_at = {}
        package.loaded["dap"].set_breakpoint = function()
          set_at[#set_at + 1] = ("%d:%d"):format(
            vim.api.nvim_get_current_buf(),
            vim.api.nvim_win_get_cursor(0)[1]
          )
        end
        notes, real_notify = {}, vim.notify
        vim.notify = function(msg)
          notes[#notes + 1] = tostring(msg)
        end

        case.ask()
        vim.api.nvim_set_current_win(other_win)
      end)

      after_each(function()
        vim.notify = real_notify
        vim.cmd("silent! only")
        for _, buf in ipairs({ asked_buf, other_buf }) do
          if vim.api.nvim_buf_is_valid(buf) then
            vim.api.nvim_buf_delete(buf, { force = true })
          end
        end
      end)

      local function assert_undisturbed()
        assert.are.equal(other_win, vim.api.nvim_get_current_win())
        assert.are.equal(other_buf, vim.api.nvim_win_get_buf(other_win))
        assert.are.same({ 4, 0 }, vim.api.nvim_win_get_cursor(other_win))
      end

      it("sets it on the line it was asked for and leaves the focus alone", function()
        _G.__captured_input_opts.on_submit("x")
        assert.are.same({ asked_buf .. ":2" }, set_at)
        assert.are.same({ 2, 1 }, vim.api.nvim_win_get_cursor(asked_win))
        assert_undisturbed()
      end)

      it("follows the line when lines were added above it", function()
        vim.api.nvim_buf_set_lines(asked_buf, 0, 0, false, { "new", "new" })
        _G.__captured_input_opts.on_submit("x")
        assert.are.same({ asked_buf .. ":4" }, set_at)
        assert_undisturbed()
      end)

      it("reaches the buffer when its window was closed", function()
        vim.api.nvim_win_close(asked_win, true)
        _G.__captured_input_opts.on_submit("x")
        assert.are.same({ asked_buf .. ":2" }, set_at)
        assert_undisturbed()
      end)

      it("sets nothing and says so when the line was changed", function()
        vim.api.nvim_buf_set_lines(asked_buf, 1, 2, false, { "other" })
        _G.__captured_input_opts.on_submit("x")
        assert.are.same({}, set_at)
        assert.is_truthy(table.concat(notes, "\n"):find("Breakpoint not set", 1, true))
        case.ask()
        assert.are.equal("x", _G.__captured_input_opts.default, "the text is offered again")
      end)

      it("sets nothing when the line was deleted, also when an equal one follows", function()
        vim.api.nvim_buf_set_lines(asked_buf, 1, 3, false, {})
        _G.__captured_input_opts.on_submit("x")
        assert.are.same({}, set_at)
        assert.is_truthy(table.concat(notes, "\n"):find("Breakpoint not set", 1, true))
      end)

      it(
        "sets nothing when the file was read again, also when an equal line stands there",
        function()
          local file = vim.fn.tempname()
          vim.fn.writefile({ "new", "two", "one", "two" }, file)
          vim.api.nvim_buf_set_name(asked_buf, file)
          vim.api.nvim_buf_call(asked_buf, function()
            vim.cmd("silent edit!")
          end)
          vim.fn.delete(file)
          _G.__captured_input_opts.on_submit("x")
          assert.are.same({}, set_at)
          assert.is_truthy(table.concat(notes, "\n"):find("Breakpoint not set", 1, true))
        end
      )

      it("sets nothing when the line was deleted and undo brought it back", function()
        vim.api.nvim_buf_call(asked_buf, function()
          vim.api.nvim_win_set_cursor(0, { 2, 0 })
          vim.cmd("silent normal! dd")
          vim.cmd("silent undo")
        end)
        assert.are.same(
          { "one", "two", "three", "two" },
          vim.api.nvim_buf_get_lines(asked_buf, 0, -1, false)
        )
        _G.__captured_input_opts.on_submit("x")
        assert.are.same({}, set_at)
        assert.is_truthy(table.concat(notes, "\n"):find("Breakpoint not set", 1, true))
        case.ask()
        assert.are.equal("x", _G.__captured_input_opts.default, "the text is offered again")
      end)

      it("leaves no mark behind, cancelled or answered", function()
        local ns = vim.api.nvim_create_namespace("lib.nvim.buffer.hold")
        _G.__captured_input_opts.on_cancel()
        assert.are.same({}, vim.api.nvim_buf_get_extmarks(asked_buf, ns, 0, -1, {}))
        case.ask()
        _G.__captured_input_opts.on_submit("x")
        assert.are.same({}, vim.api.nvim_buf_get_extmarks(asked_buf, ns, 0, -1, {}))
      end)

      it("sets nothing and says so when the buffer is gone", function()
        vim.api.nvim_buf_delete(asked_buf, { force = true })
        _G.__captured_input_opts.on_submit("x")
        assert.are.same({}, set_at)
        assert.is_truthy(table.concat(notes, "\n"):find("Breakpoint not set", 1, true))
      end)
    end)
  end
end)

--- nvim-dap replaces a breakpoint as a whole: setting one field dropped the others.
describe("wkddap.core.breakpoints keeps the rest of a breakpoint", function()
  local calls, inputs, there

  before_each(function()
    breakpoints.forget()
    calls, inputs, there = {}, {}, {}
    vim.cmd("enew!")
    package.loaded["dap"] = {
      set_breakpoint = function(...)
        table.insert(calls, { ... })
      end,
    }
    package.loaded["dap.breakpoints"] = {
      get = function(bufnr)
        return { [bufnr] = { vim.tbl_extend("force", { line = 1 }, there) } }
      end,
    }
    package.loaded["ui.kit"] = {
      input = function(opts)
        table.insert(inputs, opts)
      end,
    }
  end)

  after_each(function()
    breakpoints.forget()
    package.loaded["dap"] = nil
    package.loaded["dap.breakpoints"] = nil
    package.loaded["ui.kit"] = nil
  end)

  it("a condition keeps the log message and the hit condition", function()
    there = { logMessage = "i={i}", hitCondition = "3" }
    breakpoints.prompt_condition()
    inputs[1].on_submit("i > 1")
    assert.are.same({ "i > 1", "3", "i={i}" }, calls[1])
  end)

  it("a log message keeps the condition", function()
    there = { condition = "i > 1" }
    breakpoints.prompt_log_point()
    inputs[1].on_submit("i={i}")
    assert.are.same({ "i > 1", nil, "i={i}" }, calls[1])
  end)

  it("an empty log message is left out, so the breakpoint stops again", function()
    there = { condition = "i > 1", logMessage = "i={i}" }
    breakpoints.prompt_log_point()
    inputs[1].on_submit("")
    assert.are.same({ "i > 1" }, calls[1])

    there = { condition = "i > 1", logMessage = "" }
    breakpoints.set_condition("i > 2")
    assert.are.same({ "i > 2" }, calls[2])
  end)

  it("the value given to the command keeps them too", function()
    there = { condition = "i > 1", hitCondition = "3" }
    breakpoints.set_log_message("hit")
    assert.are.same({ "i > 1", "3", "hit" }, calls[1])
    there = { logMessage = "hit" }
    breakpoints.set_condition("x")
    assert.are.same({ "x", nil, "hit" }, calls[2])
  end)
end)
