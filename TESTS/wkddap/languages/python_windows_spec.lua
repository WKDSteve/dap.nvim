--- `pythonPath` on Windows: where the interpreter lies in a virtual environment, and which folders count as the
--- project. The interpreters are empty files below a temp directory; none is started, the platform is stood in for.

describe("wkddap.languages.python pythonPath on Windows", function()
  local root, saved, abort, errors

  ---@param relative string
  ---@return string
  local function file(relative)
    local path = root .. "/" .. relative
    vim.fn.mkdir(vim.fs.dirname(path), "p")
    assert(io.open(path, "w")):close()
    return path
  end

  ---@return any
  local function python_path()
    package.loaded["wkddap.languages.python"] = nil
    require("wkddap.languages.python").load()
    local value = package.loaded["dap"].configurations.python[1].pythonPath()
    return type(value) == "string" and vim.fs.normalize(value) or value
  end

  before_each(function()
    root = vim.fs.normalize(vim.uv.fs_realpath(vim.fn.fnamemodify(vim.fn.tempname(), ":h")))
      .. "/python-windows"
    vim.fn.mkdir(root .. "/project", "p")
    saved = {
      cwd = vim.uv.cwd(),
      path = vim.env.PATH,
      venv = vim.env.VIRTUAL_ENV,
      home = vim.uv.os_homedir,
      notify = vim.notify,
    }
    vim.env.VIRTUAL_ENV = nil
    vim.env.PATH = root .. "/nowhere"
    abort, errors = {}, {}
    ---@diagnostic disable-next-line: duplicate-set-field
    vim.uv.os_homedir = function()
      return root .. "/Home"
    end
    vim.notify = function(message)
      errors[#errors + 1] = message
    end
    package.loaded["lib.nvim.notify"] = nil
    package.loaded["dap"] = { adapters = {}, configurations = {}, ABORT = abort }
    package.loaded["lib.nvim.cross"] = {
      is_windows = function()
        return true
      end,
    }
    vim.cmd.cd({ args = { vim.fn.fnameescape(root .. "/project") } })
    vim.cmd.enew()
  end)

  after_each(function()
    vim.cmd("silent! %bwipeout!")
    vim.cmd.cd({ args = { vim.fn.fnameescape(saved.cwd) } })
    vim.env.PATH, vim.env.VIRTUAL_ENV = saved.path, saved.venv
    vim.uv.os_homedir, vim.notify = saved.home, saved.notify
    for _, name in ipairs({ "dap", "lib.nvim.cross", "wkddap.languages.python" }) do
      package.loaded[name] = nil
    end
    vim.fn.delete(root, "rf")
  end)

  it("is Scripts/python.exe of the project's environment", function()
    local expected = file("project/.venv/Scripts/python.exe")
    file("project/.venv/bin/python.exe")
    assert.are.equal(expected, python_path())
  end)

  it("is bin/python.exe in an environment made by the Python of MSYS2", function()
    local expected = file("project/.venv/bin/python.exe")
    assert.are.equal(expected, python_path())

    vim.env.VIRTUAL_ENV = root .. "/project/.venv"
    assert.are.equal(expected, python_path(), "also as the activated one")
  end)

  it("is not an environment of the home directory, however the file's path is spelled", function()
    if vim.fn.has("win32") == 0 then
      print("n/a  python_windows_spec: file names have one spelling here")
      return
    end
    file("Home/.venv/Scripts/python.exe")
    file("Home/work/x.py")
    vim.cmd.edit({ args = { vim.fn.fnameescape(root .. "/home/work/x.py") } })
    assert.are.equal(abort, python_path())
    assert.are.equal(1, #errors, "and it is said that there is none")
  end)
end)
