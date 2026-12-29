--- What dap.nvim starts itself (rustc, zig, tasklist) or names for nvim-dap to start (gdb) is the program of PATH,
--- never a file of the current folder: Windows looks there first, and a cloned project could bring one along.
--- Nothing is started: vim.system only records, and every file is empty.

describe("wkddap: a program of the current folder on Windows", function()
  local uv = vim.uv
  local PROGRAMS = { "rustc.exe", "zig.exe", "tasklist.exe", "gdb.exe" }
  local ENV = { "PATH", "PATHEXT", "NoDefaultCurrentDirectoryInExePath" }
  local MODULES = {
    "dap",
    "ui.kit",
    "wkddap.config",
    "wkddap.languages.assembly",
    "wkddap.languages.rust",
    "wkddap.languages.zig",
    "wkddap.utils.validation",
  }
  local root, saved, started, dap

  before_each(function()
    root = vim.fn.tempname()
    for _, dir in ipairs({ "project", "bin" }) do
      vim.fn.mkdir(root .. "/" .. dir, "p")
      for _, name in ipairs(PROGRAMS) do
        vim.fn.writefile({}, root .. "/" .. dir .. "/" .. name)
      end
    end
    saved = { cwd = uv.cwd(), shell = vim.o.shell, system = vim.system, env = {} }
    for _, name in ipairs(ENV) do
      saved.env[name] = vim.env[name]
    end
    for _, name in ipairs(MODULES) do
      package.loaded[name] = nil
    end
    dap = { adapters = {}, configurations = {}, ABORT = {} }
    package.loaded["dap"] = dap
    package.loaded["ui.kit"] = { input = function() end, select = function() end }
    package.loaded["wkddap.config"] = {
      get_adapter_path = function()
        return "codelldb"
      end,
    }
    started = {}
    ---@diagnostic disable-next-line: duplicate-set-field
    vim.system = function(argv)
      started[#started + 1] = argv
      return {}
    end
  end)

  after_each(function()
    vim.system = saved.system
    vim.cmd.cd({ args = { vim.fn.fnameescape(saved.cwd) } })
    vim.o.shell = saved.shell
    for _, name in ipairs(ENV) do
      vim.env[name] = saved.env[name]
    end
    require("lib.nvim.cross.executable").clear()
    pcall(vim.api.nvim_del_augroup_by_name, "WkdDapRustSysroot")
    for _, name in ipairs(MODULES) do
      package.loaded[name] = nil
    end
    vim.fn.delete(root, "rf")
  end)

  --- The defaults of Windows, with which Neovim's own lookup starts in the current folder.
  ---@return boolean applicable
  local function enter_project()
    if vim.fn.has("win32") == 0 then
      print("n/a  planted_program_spec: only Windows looks into the current folder")
      return false
    end
    vim.o.shell = "cmd.exe"
    vim.env.NoDefaultCurrentDirectoryInExePath = nil
    vim.env.PATHEXT = ".COM;.EXE;.BAT;.CMD"
    vim.env.PATH = (root .. "/bin"):gsub("/", "\\")
    vim.cmd.cd({ args = { vim.fn.fnameescape(root .. "/project") } })
    require("lib.nvim.cross.executable").clear()
    return true
  end

  ---@param program string  what is to be started
  ---@param name string
  local function from_path(program, name)
    local function spelled(path)
      return (path:gsub("\\", "/"):lower())
    end
    assert.are.equal(spelled(root .. "/bin/" .. name), spelled(program))
  end

  it("is not the rustc that a Rust buffer asks for the sysroot", function()
    if not enter_project() then
      return
    end
    assert.is_true(require("wkddap.languages.rust").setup())
    vim.api.nvim_exec_autocmds("FileType", { pattern = "rust", modeline = false })
    from_path(started[1][1], "rustc.exe")
    assert.are.equal("--print", started[1][2])
  end)

  it("is not the zig of 'Launch (build first)'", function()
    if not enter_project() then
      return
    end
    require("wkddap.languages.zig").load()
    coroutine.wrap(dap.configurations.zig[2].program)()
    from_path(started[1][1], "zig.exe")
    assert.are.equal("build", started[1][2])
  end)

  it("is not the tasklist of the process picker", function()
    if not enter_project() then
      return
    end
    coroutine.wrap(function()
      coroutine.resume(require("wkddap.utils.validation").pick_process())
    end)()
    from_path(started[1][1], "tasklist.exe")
  end)

  it("is not the gdb nvim-dap is told to start", function()
    if not enter_project() then
      return
    end
    assert.is_true(require("wkddap.languages.assembly").setup())
    from_path(dap.adapters.gdb.command, "gdb.exe")
  end)
end)
