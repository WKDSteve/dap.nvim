--- What dap.nvim starts itself -- `rustc --print sysroot`, `zig build`, the process listing -- is the program on $PATH,
--- never a file of the project that is debugged: Windows looks there first for a bare name. Every start goes through
--- `wkddap.utils.start_argv`. Nothing is started: vim.system is a stand-in.

local LIB = "lib.nvim.cross.executable"

describe("wkddap.utils.start_argv", function()
  local real = {}
  local started, dir, picker

  --- A lib.nvim that puts a folder in front, which shows that a start went through it; without `argv` an older one.
  ---@param has_argv boolean
  local function lib_with(has_argv)
    package.loaded[LIB] = setmetatable({}, {
      __index = function(_, key)
        if key == "exists" then
          return function()
            return true
          end
        elseif key ~= "argv" then
          return real.lib[key]
        elseif has_argv then
          return function(argv)
            return vim.list_extend({ "X:/of-path/" .. argv[1] }, argv, 2)
          end
        end
      end,
    })
  end

  local function forget()
    for _, name in ipairs({ "languages.rust", "languages.zig", "utils.executable" }) do
      package.loaded["wkddap." .. name] = nil
    end
  end

  before_each(function()
    real = {
      lib = require(LIB),
      system = vim.system,
      dap = package.loaded["dap"],
      cwd = vim.fn.getcwd(),
    }
    dir = vim.fn.tempname()
    vim.fn.mkdir(dir, "p")
    started, picker = {}, false
    ---@diagnostic disable-next-line: duplicate-set-field
    vim.system = function(argv)
      started[#started + 1] = table.concat(argv, " ")
      error("ENOENT: stand-in")
    end
    package.loaded["dap"] = { adapters = {}, configurations = {}, ABORT = {} }
    package.loaded["ui.kit"] = {
      input = function() end,
      select = function()
        picker = true
      end,
    }
    forget()
  end)

  after_each(function()
    vim.system = real.system
    package.loaded[LIB], package.loaded["dap"], package.loaded["ui.kit"] = real.lib, real.dap, nil
    vim.fn.chdir(real.cwd)
    vim.fn.delete(dir, "rf")
    forget()
  end)

  local function start_all()
    require("wkddap.languages.rust").load()
    require("wkddap.languages.zig").load()
    local configurations = package.loaded["dap"].configurations
    coroutine.wrap(configurations.rust[1].initCommands)()
    coroutine.wrap(configurations.zig[2].program)()
    coroutine.wrap(function()
      coroutine.resume(require("wkddap.utils.validation").pick_process())
    end)()
    vim.wait(2000, function() -- the listing that could not start opens an empty picker, scheduled
      return picker
    end, 1)
  end

  local listing = vim.fn.has("win32") == 1 and "tasklist /FO CSV /NH" or "ps -eo pid,comm"

  it("starts rustc, zig and the process listing by the path lib.nvim found", function()
    lib_with(true)
    start_all()
    assert.are.same({
      "X:/of-path/rustc --print sysroot",
      "X:/of-path/zig build",
      "X:/of-path/" .. listing,
    }, started)
  end)

  it("starts them by name with a lib.nvim that has no argv()", function()
    lib_with(false)
    start_all()
    assert.are.same({ "rustc --print sysroot", "zig build", listing }, started)
  end)

  it("does not take a program of the current folder", function()
    if vim.fn.has("win32") ~= 1 then
      print("n/a  start_argv_spec: only Windows looks for a program in the current folder")
      return
    end
    if type(real.lib.argv) ~= "function" then
      print("n/a  start_argv_spec: this lib.nvim has no argv()")
      return
    end
    vim.fn.writefile({}, dir .. "/dap-planted.exe") -- empty: nothing that could run
    vim.fn.chdir(dir)
    local argv = require("wkddap.utils.start_argv")({ "dap-planted", "x" })
    assert.are_not.equal("dap-planted", argv[1])
    assert.are.equal("x", argv[2])
    assert.is_nil(vim.uv.fs_stat(argv[1]))
  end)
end)
