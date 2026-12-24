--- Covers the Host and Port prompts of the Lua "Attach to running Neovim instance"
--- configuration (wkddap.languages.lua). nvim-dap and ui.kit are stand-ins: no
--- adapter is started and nothing is connected to.

describe("wkddap.languages.lua: the Host prompt", function()
  local function host_for(answer)
    local dap = { configurations = {} }
    package.loaded["dap"] = dap
    local prompt
    package.loaded["ui.kit"] = {
      input = function(opts)
        prompt = opts
      end,
    }
    package.loaded["wkddap.languages.lua"] = nil
    require("wkddap.languages.lua").load()

    local result
    local co = coroutine.create(function()
      result = dap.configurations.lua[1].host()
    end)
    coroutine.resume(co)
    prompt.on_submit(answer)

    package.loaded["dap"], package.loaded["ui.kit"] = nil, nil
    return result
  end

  it("takes what was typed", function()
    assert.are.equal("192.168.0.7", host_for("192.168.0.7"))
  end)

  -- "Host [127.0.0.1]: " announces the default; an emptied line is not nil, so
  -- the adapter's `config.host or "127.0.0.1"` would pass "" on.
  it("falls back to the announced default for an empty or blank answer", function()
    assert.are.equal("127.0.0.1", host_for(""))
    assert.are.equal("127.0.0.1", host_for("   "))
  end)

  for _, field in ipairs({ "host", "port" }) do
    it(("starts nothing when the %s prompt is cancelled"):format(field), function()
      local dap = { configurations = {}, ABORT = {} }
      package.loaded["dap"] = dap
      local prompt
      package.loaded["ui.kit"] = {
        input = function(opts)
          prompt = opts
        end,
      }
      package.loaded["wkddap.languages.lua"] = nil
      require("wkddap.languages.lua").load()

      local result
      local co = coroutine.create(function()
        result = dap.configurations.lua[1][field]()
      end)
      coroutine.resume(co)
      prompt.on_cancel()

      package.loaded["dap"], package.loaded["ui.kit"] = nil, nil
      assert.are.equal(dap.ABORT, result)
    end)
  end
end)
