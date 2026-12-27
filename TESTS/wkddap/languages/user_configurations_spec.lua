--- The user's own `dap.configurations` survive the language modules: they stay,
--- the plugin's entries come behind them, an entry of the same name is the
--- user's, and loading a second time adds nothing. `opts.configurations` is the
--- user's too: a name it shares with a built-in entry takes that entry's place.

---@type { mod: string, keys: string[] }[]
local LANGUAGES = {
  { mod = "assembly", keys = { "asm", "nasm", "gas" } },
  { mod = "bash", keys = { "sh", "bash", "zsh", "ksh" } },
  {
    mod = "browser",
    keys = { "javascript", "typescript", "javascriptreact", "typescriptreact", "astro" },
  },
  { mod = "c", keys = { "c", "cpp" } },
  { mod = "csharp", keys = { "cs", "fsharp" } },
  { mod = "go", keys = { "go" } },
  { mod = "javascript", keys = { "javascript", "typescript" } },
  { mod = "lua", keys = { "lua" } },
  { mod = "python", keys = { "python" } },
  { mod = "rust", keys = { "rust" } },
  { mod = "zig", keys = { "zig" } },
}

local function load_module(mod)
  package.loaded["wkddap.languages." .. mod] = nil
  require("wkddap.languages." .. mod).load()
end

---@param entries table[]
---@return string[]
local function names(entries)
  local out = {}
  for _, entry in ipairs(entries) do
    out[#out + 1] = entry.name
  end
  return out
end

--- What `mod` puts under `key` when nothing is there yet.
local function built_in(mod, key)
  package.loaded["dap"] = { configurations = {} }
  load_module(mod)
  return names(package.loaded["dap"].configurations[key])
end

describe("wkddap.languages: the user's dap.configurations", function()
  after_each(function()
    package.loaded["dap"] = nil
  end)

  for _, lang in ipairs(LANGUAGES) do
    it(("%s.load() keeps them and puts its own behind, once"):format(lang.mod), function()
      for _, key in ipairs(lang.keys) do
        local expected = built_in(lang.mod, key)
        table.insert(expected, 1, "Mine")

        local mine = { name = "Mine", type = "x", request = "launch" }
        package.loaded["dap"] = { configurations = { [key] = { mine } } }
        load_module(lang.mod)
        load_module(lang.mod)

        local entries = package.loaded["dap"].configurations[key]
        assert.are.equal(mine, entries[1], key)
        assert.are.same(expected, names(entries), key)
      end
    end)

    it(("%s.load() leaves a name the user has to the user"):format(lang.mod), function()
      for _, key in ipairs(lang.keys) do
        local expected = built_in(lang.mod, key)

        local mine = { name = expected[1], type = "x", request = "launch", mine = true }
        package.loaded["dap"] = { configurations = { [key] = { mine } } }
        load_module(lang.mod)

        local entries = package.loaded["dap"].configurations[key]
        assert.are.equal(mine, entries[1], key)
        assert.are.same(expected, names(entries), key)
      end
    end)
  end
end)

describe("wkddap.configurations.load_all(): opts.configurations", function()
  before_each(function()
    package.loaded["dap"] = { configurations = {} }
    package.loaded["wkddap.configurations"] = nil
    package.loaded["wkddap.languages.go"] = nil
  end)

  after_each(function()
    package.loaded["dap"] = nil
    package.loaded["wkddap.configurations"] = nil
  end)

  local function load_all(custom)
    require("wkddap.configurations").load_all({ "go" }, custom)
    return package.loaded["dap"].configurations.go
  end

  it("takes the built-in entry's place when it has its name", function()
    local mine = { name = "Debug Package", type = "go", request = "launch", mine = true }

    local entries = load_all({ go = { mine } })

    assert.are.same({ "Debug", "Debug Package", "Debug Test" }, names(entries))
    assert.are.equal(mine, entries[2])
  end)

  it("adds nothing a second time", function()
    local custom = {
      go = {
        { name = "With args", type = "go", request = "launch" },
        { name = "With args", type = "go", request = "launch", args = { "-v" } },
      },
    }

    load_all(custom)
    local entries = load_all(custom)

    assert.are.same(
      { "Debug", "Debug Package", "Debug Test", "With args", "With args" },
      names(entries)
    )
    assert.are.same({ "-v" }, entries[5].args)
  end)
end)
