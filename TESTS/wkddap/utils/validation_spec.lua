--- Covers wkddap.utils.validation.pick_process(), the process picker behind
--- the JS/TS "Attach" config's `processId`.
---
--- nvim-dap calls `processId` from inside its own coroutine.wrap()'d config
--- resolution and expects a thread back when async resolution is needed (the
--- same contract the language `program()` prompts use, per
--- languages/program_prompt_spec.lua) -- so pick_process() only does
--- anything once called from inside a coroutine, and its real work happens
--- on the *returned* coroutine, not before returning.

local validation = require("wkddap.utils.validation")

describe("wkddap.utils.validation.pick_process()", function()
  -- plenary's busted-style runner executed every test inside a coroutine, so
  -- this guard was unreachable from an `it()` there. testing.nvim's busted
  -- dialect runs the `it()` body on the main thread (xpcall, no coroutine), so
  -- `coroutine.running()` is nil here and the guard is exercised directly.
  it("returns nil when called outside a coroutine", function()
    if coroutine.running() then
      print("n/a  validation_spec: this runner executes it() inside a coroutine")
      return
    end
    assert.is_nil(validation.pick_process())
  end)

  it("returns a not-yet-started coroutine when called from inside one", function()
    local inner
    local outer = coroutine.create(function()
      inner = validation.pick_process()
    end)
    coroutine.resume(outer)

    assert.are.equal("thread", type(inner))
    assert.are.equal("suspended", coroutine.status(inner))
  end)

  describe("the returned coroutine's picker flow", function()
    before_each(function()
      package.loaded["dap"] = { ABORT = {} }
      package.loaded["ui.kit"] = {
        select = function(opts)
          _G.__captured_select_opts = opts
        end,
      }
    end)

    after_each(function()
      package.loaded["dap"] = nil
      package.loaded["ui.kit"] = nil
      _G.__captured_select_opts = nil
    end)

    --- Mirrors how nvim-dap actually drives a `processId` field that returns
    --- a thread: call pick_process() from inside the resolving coroutine,
    --- resume the inner picker thread it hands back to kick off the async
    --- work, then yield the *resolving* coroutine itself -- pick_process()
    --- resumes that same coroutine (the `co` it captured via
    --- coroutine.running()) with the final pid once the picker's on_select/
    --- on_cancel fires. vim.wait pumps the event loop so the vim.schedule'd
    --- open_picker() actually runs before this returns.
    ---@return thread outer
    ---@return fun(): any get_result
    local function start()
      local result
      local outer = coroutine.create(function()
        local inner = validation.pick_process()
        coroutine.resume(inner)
        result = coroutine.yield()
      end)
      coroutine.resume(outer)
      vim.wait(500, function()
        return _G.__captured_select_opts ~= nil
      end, 1)
      return outer, function()
        return result
      end
    end

    it("parses ps output into items and resolves the selected pid", function()
      local orig_system = vim.system
      ---@diagnostic disable-next-line: duplicate-set-field
      vim.system = function(_argv, _opts, on_exit)
        on_exit({ code = 0, stdout = "  123 nvim\n  456 zsh\n", stderr = "" })
      end

      local outer, get_result = start()
      vim.system = orig_system

      assert.is_not_nil(_G.__captured_select_opts, "ui.kit.select was called")
      assert.are.same({ "  123 nvim", "  456 zsh" }, _G.__captured_select_opts.items)

      _G.__captured_select_opts.on_select("  123 nvim")
      assert.are.equal("dead", coroutine.status(outer))
      assert.are.equal(123, get_result())
    end)

    it("resolves to dap.ABORT when the picker is cancelled", function()
      local orig_system = vim.system
      ---@diagnostic disable-next-line: duplicate-set-field
      vim.system = function(_argv, _opts, on_exit)
        on_exit({ code = 0, stdout = "123 nvim\n", stderr = "" })
      end

      local outer, get_result = start()
      vim.system = orig_system

      _G.__captured_select_opts.on_cancel()
      assert.are.equal("dead", coroutine.status(outer))
      assert.are.equal(package.loaded["dap"].ABORT, get_result())
    end)

    it("resolves to dap.ABORT for a chosen line without a pid", function()
      local orig_system = vim.system
      ---@diagnostic disable-next-line: duplicate-set-field
      vim.system = function(_argv, _opts, on_exit)
        on_exit({ code = 0, stdout = "123 nvim\n", stderr = "" })
      end

      local _, get_result = start()
      vim.system = orig_system

      _G.__captured_select_opts.on_select("no pid here")
      assert.are.equal(package.loaded["dap"].ABORT, get_result())
    end)

    it("opens the picker with an empty list when the process listing fails", function()
      local orig_system = vim.system
      ---@diagnostic disable-next-line: duplicate-set-field
      vim.system = function(_argv, _opts, on_exit)
        on_exit({ code = 1, stdout = "", stderr = "ps: not found" })
      end

      start()
      vim.system = orig_system

      assert.are.same({}, _G.__captured_select_opts.items)
    end)

    it("does not offer half a process list when the listing was killed", function()
      -- libuv: a process that a signal ended has code 0, the signal, and the output so far.
      local orig_system, orig_notify = vim.system, vim.notify
      local said = {}
      ---@diagnostic disable-next-line: duplicate-set-field
      vim.notify = function(msg)
        said[#said + 1] = msg
      end
      ---@diagnostic disable-next-line: duplicate-set-field
      vim.system = function(_argv, _opts, on_exit)
        on_exit({ code = 0, signal = 9, stdout = "  PID COMMAND\n  123 nvim\n  45", stderr = "" })
      end

      start()
      vim.system, vim.notify = orig_system, orig_notify

      assert.are.same({}, _G.__captured_select_opts.items)
      assert.is_truthy(table.concat(said, "\n"):find("exited 137", 1, true))
    end)

    it("opens the picker with an empty list when the listing tool cannot be spawned", function()
      -- vim.system throws ENOENT for a command that does not exist (`ps` on
      -- a Windows box without one); the picker must still open (and cancel)
      -- so nvim-dap's waiting coroutine is resumed instead of hanging.
      local orig_system, orig_notify = vim.system, vim.notify
      ---@diagnostic disable-next-line: duplicate-set-field
      vim.notify = function() end
      ---@diagnostic disable-next-line: duplicate-set-field
      vim.system = function(_argv, _opts, _on_exit)
        error("ENOENT: no such file or directory (cmd)")
      end

      local outer, get_result = start()
      vim.system, vim.notify = orig_system, orig_notify

      assert.is_not_nil(_G.__captured_select_opts, "ui.kit.select was called")
      assert.are.same({}, _G.__captured_select_opts.items)

      _G.__captured_select_opts.on_cancel()
      assert.are.equal("dead", coroutine.status(outer))
      assert.are.equal(package.loaded["dap"].ABORT, get_result())
    end)
  end)
end)

describe("wkddap.utils.validation.parse_process_list()", function()
  it(
    "passes `ps -eo pid,comm` lines through as they are, dropping blank ones and the header",
    function()
      -- The header as an item would resume nvim-dap with a nil pid when picked.
      assert.are.same(
        { "  123 nvim", "  456 zsh" },
        validation.parse_process_list("  PID COMMAND\n  123 nvim\n\n  456 zsh\n")
      )
    end
  )

  it("rewrites tasklist CSV rows to `pid name` so the pid match works on Windows", function()
    local out =
      '"System Idle Process","0","Services","0","8 K"\r\n"nvim.exe","4321","Console","1","120,000 K"\r\n'
    assert.are.same(
      { "0 System Idle Process", "4321 nvim.exe" },
      validation.parse_process_list(out)
    )
  end)

  it("returns an empty list for nil or empty output", function()
    assert.are.same({}, validation.parse_process_list(nil))
    assert.are.same({}, validation.parse_process_list(""))
  end)
end)

--- The prompt is pre-filled with the working directory and completes file names, so what comes back
--- can be a real name with `$` or `%` in it. Expanding it started another program than the chosen one.
describe("wkddap.utils.validation.program_path()", function()
  local dir

  before_each(function()
    dir = vim.fs.normalize(vim.fn.tempname(), { expand_env = false })
    vim.fn.mkdir(dir, "p")
    vim.env.DAPNVIM_SPEC_VAR = "expanded"
  end)

  after_each(function()
    vim.env.DAPNVIM_SPEC_VAR = nil
    vim.fn.delete(dir, "rf")
  end)

  local function touch(name)
    local file = assert(io.open(dir .. "/" .. name, "w"))
    file:close()
    return dir .. "/" .. name
  end

  it("takes a file that exists under its own name, $ and % included", function()
    for _, name in ipairs({ "a$DAPNVIM_SPEC_VAR.exe", "b%DAPNVIM_SPEC_VAR%.exe", "c d.exe" }) do
      local path = touch(name)
      assert.are.equal(path, validation.program_path(path))
    end
  end)

  it("still expands a variable in a name that is not on disk as typed", function()
    local path = dir .. "/$DAPNVIM_SPEC_VAR/app"
    assert.are.equal(dir .. "/expanded/app", validation.program_path(path))
  end)

  -- Explorer's "Copy as path" puts the path in quotes, with and without a blank in it.
  it("drops the quotes of a pasted Windows path", function()
    if vim.fn.has("win32") == 0 then
      print("n/a  validation_spec: a quote can be part of a file name here")
      return
    end
    local path = touch("my app.exe")
    assert.are.equal(path, validation.program_path('"' .. path:gsub("/", "\\") .. '"'))
    assert.are.equal(path, validation.program_path(' "' .. path .. '" '))
  end)
end)
