--- Generic contract for `setup()` across `wkddap.languages.*`: with `dap`
--- available, most modules gate adapter registration on
--- `wkddap.config.get_adapter_path(<name>)` and skip it when the binary
--- can't be resolved. `wkddap.config` is stubbed here (never a real Mason
--- install/binary on PATH) so both branches are deterministic regardless of
--- what happens to be installed on the machine running the suite.
---
--- Two modules deviate from that gate and get their own spot checks instead
--- of being folded into the shared table below:
---   - assembly.lua never calls `get_adapter_path` at all -- it registers
---     `gdb` by literal command name unconditionally once `dap` is present.
---   - lua.lua gates on the `osv` plugin being requireable, not on
---     `config.get_adapter_path` -- it doesn't require `wkddap.config` at all.

--- Modules following the common `config.get_adapter_path(<adapter_name>)`
--- gate, the name each passes, and the adapter key(s) `setup()` registers.
---@type { mod: string, adapter_name: string, adapter_keys: string[] }[]
local GATED_LANGUAGES = {
  { mod = "python", adapter_name = "python", adapter_keys = { "python" } },
  { mod = "go", adapter_name = "go", adapter_keys = { "go" } },
  { mod = "javascript", adapter_name = "javascript", adapter_keys = { "pwa-node" } },
  { mod = "bash", adapter_name = "bash", adapter_keys = { "bashdb" } },
  { mod = "c", adapter_name = "c", adapter_keys = { "lldb", "codelldb" } },
  { mod = "csharp", adapter_name = "csharp", adapter_keys = { "coreclr" } },
  { mod = "browser", adapter_name = "browser", adapter_keys = { "pwa-chrome" } },
  { mod = "zig", adapter_name = "zig", adapter_keys = { "lldb" } },
  { mod = "rust", adapter_name = "rust", adapter_keys = { "codelldb" } },
}

local function reload(mod)
  package.loaded["wkddap.languages." .. mod] = nil
  return require("wkddap.languages." .. mod)
end

describe("wkddap.languages setup(): common config.get_adapter_path gate", function()
  before_each(function()
    package.loaded["dap"] = { adapters = {} }
  end)

  after_each(function()
    package.loaded["dap"] = nil
    package.loaded["wkddap.config"] = nil
  end)

  for _, lang in ipairs(GATED_LANGUAGES) do
    it(
      ("%s.setup() returns false when the adapter binary can't be resolved"):format(lang.mod),
      function()
        package.loaded["wkddap.config"] = {
          get_adapter_path = function(_)
            return nil
          end,
        }
        local m = reload(lang.mod)
        assert.is_false((m.setup()))
        assert.are.same({}, package.loaded["dap"].adapters)
      end
    )

    it(
      ("%s.setup() registers dap.adapters.%s once the binary resolves"):format(
        lang.mod,
        lang.adapter_keys[1]
      ),
      function()
        package.loaded["wkddap.config"] = {
          get_adapter_path = function(name)
            if name == lang.adapter_name then
              return "/fake/path/to/" .. name
            end
            return nil
          end,
        }
        local m = reload(lang.mod)
        assert.is_true((m.setup()))

        for _, key in ipairs(lang.adapter_keys) do
          assert.is_table(package.loaded["dap"].adapters[key], ("dap.adapters.%s"):format(key))
        end
      end
    )
  end
end)

describe(
  "wkddap.languages javascript/browser setup(): the resolved binary is the server",
  function()
    before_each(function()
      package.loaded["dap"] = { adapters = {} }
    end)

    after_each(function()
      package.loaded["dap"] = nil
      package.loaded["wkddap.config"] = nil
    end)

    -- Both used to launch `node <hardcoded Mason script path>` after gating on
    -- get_adapter_path(), so a PATH install passed the gate and then failed to
    -- start. What resolved must be what runs.
    for _, case in ipairs({
      { mod = "javascript", adapter_name = "javascript", key = "pwa-node" },
      { mod = "browser", adapter_name = "browser", key = "pwa-chrome" },
    }) do
      it(("%s.setup() launches the path get_adapter_path() resolved"):format(case.mod), function()
        package.loaded["wkddap.config"] = {
          get_adapter_path = function(name)
            return name == case.adapter_name and "/opt/js-debug/js-debug-adapter" or nil
          end,
        }
        local m = reload(case.mod)
        assert.is_true((m.setup()))

        local executable = package.loaded["dap"].adapters[case.key].executable
        assert.are.equal("/opt/js-debug/js-debug-adapter", executable.command)
        assert.are.same({ "${port}" }, executable.args)
      end)
    end
  end
)

describe("wkddap.languages.assembly setup(): deviates from the common gate", function()
  before_each(function()
    package.loaded["dap"] = { adapters = {} }
    -- Even with the adapter unresolvable everywhere else, assembly.lua never
    -- looks at config.get_adapter_path -- so this stub, which resolves
    -- nothing, is here to prove the point rather than to set up the success
    -- case.
    package.loaded["wkddap.config"] = {
      get_adapter_path = function(_)
        return nil
      end,
    }
  end)

  after_each(function()
    package.loaded["dap"] = nil
    package.loaded["wkddap.config"] = nil
  end)

  it(
    "registers gdb unconditionally once dap is present, regardless of adapter resolution",
    function()
      package.loaded["wkddap.languages.assembly"] = nil
      local assembly = require("wkddap.languages.assembly")

      assert.is_true((assembly.setup()))
      -- On Windows the full path, so that no gdb.exe of the current folder is meant.
      local gdb = require("wkddap.utils.executable").argv({ "gdb" })[1]
      assert.are.equal(gdb, package.loaded["dap"].adapters.gdb.command)
    end
  )
end)

describe("wkddap.languages.lua setup(): gates on the osv plugin, not an adapter binary", function()
  after_each(function()
    package.loaded["dap"] = nil
    package.loaded["osv"] = nil
  end)

  it("returns false when osv isn't installed, even with dap present", function()
    package.loaded["dap"] = { adapters = {} }
    package.loaded["osv"] = nil
    package.loaded["wkddap.languages.lua"] = nil
    local lua_lang = require("wkddap.languages.lua")

    assert.is_false((lua_lang.setup()))
  end)

  it("registers the nlua adapter once osv is present", function()
    package.loaded["dap"] = { adapters = {} }
    package.loaded["osv"] = {}
    package.loaded["wkddap.languages.lua"] = nil
    local lua_lang = require("wkddap.languages.lua")

    assert.is_true((lua_lang.setup()))
    assert.are.equal("function", type(package.loaded["dap"].adapters.nlua))
  end)
end)

--- M.launch_server(): documented in docs/FEATURES/LANGUAGES.md as the entry
--- point a user calls (from the *target* Neovim being attached to, not the
--- one running dap.nvim) to start OSV's in-process debug server. No other
--- module in this repo calls it -- it has no caller to exercise it
--- transitively, unlike setup()/load(), which run through wkddap.setup().
describe("wkddap.languages.lua launch_server()", function()
  after_each(function()
    package.loaded["osv"] = nil
    package.loaded["wkddap.languages.lua"] = nil
  end)

  it("returns false without calling osv.launch() when osv isn't installed", function()
    package.loaded["osv"] = nil
    local lua_lang = require("wkddap.languages.lua")

    assert.is_false((lua_lang.launch_server()))
  end)

  it("launches on the given port and reports success", function()
    local received_opts
    package.loaded["osv"] = {
      launch = function(opts)
        received_opts = opts
        return { host = "127.0.0.1", port = opts.port }
      end,
    }
    local lua_lang = require("wkddap.languages.lua")

    assert.is_true((lua_lang.launch_server(9999)))
    assert.are.same({ port = 9999 }, received_opts)
  end)

  it("defaults to port 8086 when called without one", function()
    local received_opts
    package.loaded["osv"] = {
      launch = function(opts)
        received_opts = opts
        return { host = "127.0.0.1", port = opts.port }
      end,
    }
    local lua_lang = require("wkddap.languages.lua")

    assert.is_true((lua_lang.launch_server()))
    assert.are.same({ port = 8086 }, received_opts)
  end)

  it("reports failure when osv started no server", function()
    -- OSV shows the reason itself (port taken, already running) and answers nothing.
    package.loaded["osv"] = { launch = function() end }
    assert.is_false((require("wkddap.languages.lua").launch_server()))
  end)

  it("reports failure instead of raising when osv.launch() raises", function()
    package.loaded["osv"] = {
      launch = function()
        error("no server")
      end,
    }
    assert.is_false((require("wkddap.languages.lua").launch_server()))
  end)
end)

--- Which interpreter a Python program is started with: the activated environment, one of the project, then PATH
--- (on Windows never the Store's stand-in under WindowsApps).
describe("wkddap.languages.python pythonPath", function()
  local saved = {}
  local root

  before_each(function()
    saved = {
      venv = vim.env.VIRTUAL_ENV,
      path = vim.env.PATH,
      cwd = vim.fn.getcwd(),
      system = vim.system,
      cross = package.loaded["lib.nvim.cross"],
    }
    vim.env.VIRTUAL_ENV = nil
    root = vim.fs.normalize(vim.fn.tempname())
    vim.fn.mkdir(root .. "/project/src", "p")
    -- The working directory is read back resolved (macOS: /tmp is a link to /private/tmp).
    root = vim.fs.normalize(vim.uv.fs_realpath(root))
    vim.fn.chdir(root .. "/project/src")
    vim.cmd("enew!")
  end)

  after_each(function()
    vim.fn.chdir(saved.cwd)
    vim.env.VIRTUAL_ENV = saved.venv
    vim.env.PATH = saved.path
    vim.system = saved.system
    package.loaded["lib.nvim.cross"] = saved.cross
    package.loaded["dap"] = nil
    package.loaded["wkddap.languages.python"] = nil
    vim.fn.delete(root, "rf")
  end)

  local function file(path)
    vim.fn.mkdir(vim.fs.dirname(path), "p")
    vim.fn.writefile({}, path)
    return path
  end

  local ABORT = {}

  local function interpreter(windows)
    package.loaded["lib.nvim.cross"] = {
      is_windows = function()
        return windows
      end,
    }
    package.loaded["wkddap.languages.python"] = nil
    package.loaded["dap"] = { adapters = {}, configurations = {}, ABORT = ABORT }
    require("wkddap.languages.python").load()
    return package.loaded["dap"].configurations.python[1].pythonPath()
  end

  local function same(expected, got)
    assert.are.equal(vim.fs.normalize(expected), vim.fs.normalize(got))
  end

  it("is python3 elsewhere without any virtual environment", function()
    assert.are.equal("python3", interpreter(false))
  end)

  it("takes the python on PATH on Windows, not the stand-in before it", function()
    file(root .. "/Microsoft/WindowsApps/python.exe")
    local real = file(root .. "/Python313/python.exe")
    vim.env.PATH = root .. "/Microsoft/WindowsApps;" .. root .. "/Python313"
    same(real, interpreter(true))
  end)

  it("starts nothing when only the stand-in is there", function()
    file(root .. "/Microsoft/WindowsApps/python.exe")
    vim.env.PATH = root .. "/Microsoft/WindowsApps"
    vim.system = function()
      return {
        wait = function()
          return { code = 9009 }
        end,
      }
    end
    assert.are.equal(ABORT, interpreter(true))
  end)

  it("takes a Python of the Store, which answers", function()
    local store = file(root .. "/Microsoft/WindowsApps/python.exe")
    vim.env.PATH = root .. "/Microsoft/WindowsApps"
    vim.system = function()
      return {
        wait = function()
          return { code = 0 }
        end,
      }
    end
    same(store, interpreter(true))
  end)

  it("prefers a venv of the project to the one on PATH", function()
    vim.env.PATH = vim.fs.dirname(file(root .. "/Python313/python.exe"))
    same(file(root .. "/project/.venv/Scripts/python.exe"), interpreter(true))
    same(file(root .. "/project/venv/bin/python"), interpreter(false))
  end)

  it("finds the venv from the file when the working directory is elsewhere", function()
    local python = file(root .. "/project/.venv/bin/python")
    vim.fn.chdir(root)
    -- Named, not edited: a python buffer would load the ftplugin, which wants a provider.
    vim.api.nvim_buf_set_name(0, root .. "/project/src/main.py")
    same(python, interpreter(false))
  end)

  it("lets the activated environment win", function()
    file(root .. "/project/.venv/bin/python")
    vim.env.VIRTUAL_ENV = root .. "/active"
    same(root .. "/active/bin/python", interpreter(false))
  end)
end)
