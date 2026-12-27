--- Covers bindings.usercmds.setup(): all 14 :Dap routes register and show
--- up in completion. setup() only closes over require("dap")/
--- require("wkddap.ui.provider") inside route `run` callbacks, so this
--- never needs nvim-dap or the UI providers installed.

describe("wkddap.bindings.usercmds", function()
  local EXPECTED_SUBCOMMANDS = {
    "continue",
    "step-over",
    "step-into",
    "step-out",
    "terminate",
    "restart",
    "toggle-breakpoint",
    "conditional-breakpoint",
    "log-point",
    "list-breakpoints",
    "toggle-ui",
    "eval",
    "repl",
    "memory",
    "memory-window",
  }

  local function reload()
    package.loaded["wkddap.bindings.usercmds"] = nil
    return require("wkddap.bindings.usercmds")
  end

  it("registers the :Dap user command", function()
    reload().setup()
    assert.is_not_nil(vim.api.nvim_get_commands({})["Dap"])
  end)

  it("completes every expected subcommand", function()
    reload().setup()
    local completions = vim.fn.getcompletion("Dap ", "cmdline")

    for _, sub in ipairs(EXPECTED_SUBCOMMANDS) do
      assert.is_true(
        vim.tbl_contains(completions, sub),
        string.format(
          "expected :Dap completion to contain %q, got: %s",
          sub,
          vim.inspect(completions)
        )
      )
    end
  end)

  it(":Dap memory hands its argument (or nothing) to wkddap.memory.open()", function()
    reload().setup()
    local targets = {}
    package.loaded["wkddap.memory"] = {
      open = function(target)
        targets[#targets + 1] = target
      end,
    }
    vim.cmd("Dap memory &buffer[4]")
    vim.cmd("Dap memory")
    package.loaded["wkddap.memory"] = nil

    assert.are.same({ "&buffer[4]", "" }, targets)
  end)

  it(":Dap memory-window opens the view in a companion window", function()
    reload().setup()
    local calls = {}
    package.loaded["wkddap.memory"] = {
      open = function(target, opts)
        calls[#calls + 1] = { target = target, opts = opts }
      end,
    }
    vim.cmd("Dap memory-window &buffer")
    vim.cmd("Dap memory-window")
    package.loaded["wkddap.memory"] = nil

    assert.are.same({
      { target = "&buffer", opts = { companion = true } },
      { target = "", opts = { companion = true } },
    }, calls)
  end)

  -- Source text of the debuggee's language: runs of blanks and backslashes
  -- must arrive as typed (Neovim's argument split loses both).
  it("hands a condition, a log message and an expression over as typed", function()
    reload().setup()
    local got = {}
    package.loaded["dap"] = {
      set_breakpoint = function(condition, _, message)
        got[#got + 1] = condition or message
      end,
    }
    package.loaded["wkddap.memory"] = {
      open = function(target)
        got[#got + 1] = target
      end,
    }
    local condition = [[name == "a  b" and dir == "C:\\tmp"]]
    vim.cmd("Dap conditional-breakpoint " .. condition)
    vim.cmd("Dap log-point " .. condition)
    vim.cmd("Dap memory " .. condition)
    vim.cmd("Dap memory-window " .. condition)
    package.loaded["dap"], package.loaded["wkddap.memory"] = nil, nil

    assert.are.same({ condition, condition, condition, condition }, got)
  end)

  it("keeps the log message of the line's breakpoint when a condition is given", function()
    reload().setup()
    vim.cmd("enew!")
    local got
    package.loaded["dap"] = {
      set_breakpoint = function(...)
        got = { ... }
      end,
    }
    package.loaded["dap.breakpoints"] = {
      get = function(bufnr)
        return { [bufnr] = { { line = 1, logMessage = "i={i}" } } }
      end,
    }
    vim.cmd("Dap conditional-breakpoint i > 1")
    package.loaded["dap"], package.loaded["dap.breakpoints"] = nil, nil

    assert.are.same({ "i > 1", nil, "i={i}" }, got)
  end)

  it("does not register any subcommand outside the expected set", function()
    reload().setup()
    local completions = vim.fn.getcompletion("Dap ", "cmdline")

    for _, sub in ipairs(completions) do
      assert.is_true(
        vim.tbl_contains(EXPECTED_SUBCOMMANDS, sub),
        string.format("unexpected :Dap subcommand: %q", sub)
      )
    end
  end)
end)
