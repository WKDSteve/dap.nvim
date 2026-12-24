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
end)
