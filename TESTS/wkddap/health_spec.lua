--- Smoke test for wkddap.health.check(): every soft dependency it probes is
--- absent in this environment (per TESTS/README.md), so this only asserts
--- that :checkhealth wkddap runs to completion without erroring -- the
--- individual vim.health.ok/warn/info reports it produces are exercised
--- indirectly through wkddap.config/wkddap.registry, which have their own
--- specs.

describe("wkddap.health.check()", function()
  it("runs to completion without error when no companion plugin is installed", function()
    local health = require("wkddap.health")
    assert.has_no.errors(function()
      health.check()
    end)
  end)

  -- `require("dap")` is nvim-dap, which has no setup(): the hint must name this
  -- plugin's own module.
  it("names this plugin's setup() when it has not run", function()
    local orig, infos = vim.health.info, {}
    vim.health.info = function(msg)
      infos[#infos + 1] = msg
    end
    local ok, err = pcall(require("wkddap.health").check)
    vim.health.info = orig
    assert.is_true(ok, tostring(err))

    local hint
    for _, msg in ipairs(infos) do
      hint = hint or msg:match("plugin not yet initialized.*")
    end
    assert.are.equal("plugin not yet initialized — call require('wkddap').setup()", hint)
  end)

  it("says whether terminal.nvim is there", function()
    local orig_info, orig_ok, lines = vim.health.info, vim.health.ok, {}
    vim.health.info = function(msg)
      lines[#lines + 1] = "info: " .. msg
    end
    vim.health.ok = function(msg)
      lines[#lines + 1] = "ok: " .. msg
    end
    local loaded, preload = package.loaded["terminal"], package.preload["terminal"]
    local function report(present)
      package.loaded["terminal"] = nil
      package.preload["terminal"] = function()
        assert(present, "terminal.nvim is not installed in this spec")
        return {}
      end
      lines = {}
      pcall(require("wkddap.health").check)
      return table.concat(lines, "\n")
    end
    local absent, present = report(false), report(true)
    package.loaded["terminal"], package.preload["terminal"] = loaded, preload
    vim.health.info, vim.health.ok = orig_info, orig_ok

    assert.is_truthy(absent:find("info: terminal.nvim not installed (optional)", 1, true))
    assert.is_truthy(present:find("ok: terminal.nvim present", 1, true))
  end)

  it("does not load a terminal.nvim that lazy.nvim has not loaded yet", function()
    local orig_ok, oks = vim.health.ok, {}
    vim.health.ok = function(msg)
      oks[#oks + 1] = msg
    end
    local loaded, preload = package.loaded["terminal"], package.preload["terminal"]
    local lazy, asked = package.loaded["lazy.core.config"], false
    package.loaded["terminal"] = nil
    package.preload["terminal"] = function()
      asked = true
      return {}
    end
    package.loaded["lazy.core.config"] =
      { plugins = { ["terminal.nvim"] = { dir = vim.uv.cwd() } } }
    local ran, err = pcall(require("wkddap.health").check)
    package.loaded["terminal"], package.preload["terminal"] = loaded, preload
    package.loaded["lazy.core.config"] = lazy
    vim.health.ok = orig_ok

    assert.is_true(ran, tostring(err))
    assert.is_false(asked)
    assert.is_truthy(table.concat(oks, "\n"):find("terminal.nvim present", 1, true))
  end)

  -- nvim-dap has no version number; `focus_frame` is what 0.4.0 brought.
  it("warns about an nvim-dap older than 0.4.0", function()
    local orig_ok, orig_warn, lines = vim.health.ok, vim.health.warn, {}
    vim.health.ok = function(msg)
      lines[#lines + 1] = "ok: " .. msg
    end
    vim.health.warn = function(msg)
      lines[#lines + 1] = "warn: " .. msg
    end
    local loaded = package.loaded["dap"]
    local function report(dap)
      package.loaded["dap"] = dap
      lines = {}
      pcall(require("wkddap.health").check)
      return table.concat(lines, "\n")
    end
    local old = report({ adapters = {}, configurations = {} })
    local current = report({ adapters = {}, configurations = {}, focus_frame = function() end })
    package.loaded["dap"] = loaded
    vim.health.ok, vim.health.warn = orig_ok, orig_warn

    assert.is_truthy(old:find("warn: nvim-dap is older than 0.4.0", 1, true))
    assert.is_truthy(current:find("ok: nvim-dap 0.4.0 or newer", 1, true))
    assert.is_falsy(current:find("older than 0.4.0", 1, true))
  end)
end)
