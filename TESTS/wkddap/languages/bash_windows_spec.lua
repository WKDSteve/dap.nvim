--- `pathBash` on Windows is Git Bash, never the WSL launcher that answers to
--- `bash` in System32 and WindowsApps. Git is a tree of empty files under a
--- temp directory; the platform, PATH and the install folders are stood in for.

local ENV = {
  "PATH",
  "ProgramFiles",
  "ProgramW6432",
  "ProgramFiles(x86)",
  "LOCALAPPDATA",
  "USERPROFILE",
}

---@param path string|nil
---@return string
local function slashes(path)
  return (tostring(path):gsub("\\", "/"))
end

describe("wkddap.languages.bash load() on Windows: pathBash", function()
  local root, saved, warnings, on_path, abort

  --- Create an empty file below the temp root and answer its path.
  local function file(relative)
    local path = root .. "/" .. relative
    vim.fn.mkdir(vim.fs.dirname(path), "p")
    assert(io.open(path, "w")):close()
    return path
  end

  --- A Git for Windows below `dir`.
  local function git_for_windows(dir)
    file(dir .. "/cmd/git.exe")
    file(dir .. "/usr/bin/bash.exe")
    return file(dir .. "/bin/bash.exe")
  end

  local function path_bash()
    package.loaded["wkddap.languages.bash"] = nil
    require("wkddap.languages.bash").load()
    return package.loaded["dap"].configurations.sh[1].pathBash
  end

  before_each(function()
    root = slashes(vim.fn.tempname())
    vim.fn.mkdir(root, "p")
    saved = {}
    for _, name in ipairs(ENV) do
      saved[name] = vim.env[name]
      vim.env[name] = root .. "/nowhere"
    end
    warnings, on_path, abort = {}, {}, {}
    on_path.bash = file("Windows/System32/bash.exe")
    local apps = file("Local/Microsoft/WindowsApps/bash.exe")
    vim.env.PATH = vim.fs.dirname(on_path.bash) .. ";" .. vim.fs.dirname(apps)

    package.loaded["dap"] = { configurations = {}, ABORT = abort }
    package.loaded["lib.nvim.cross"] = {
      is_windows = function()
        return true
      end,
    }
    package.loaded["wkddap.utils.executable"] = {
      path = function(name)
        return on_path[name]
      end,
    }
    package.loaded["wkddap.utils.notify"] = {
      warn = function(message)
        warnings[#warnings + 1] = message
      end,
    }
  end)

  after_each(function()
    for _, name in ipairs(ENV) do
      vim.env[name] = saved[name]
    end
    for _, name in ipairs({
      "dap",
      "lib.nvim.cross",
      "wkddap.utils.executable",
      "wkddap.utils.notify",
      "wkddap.languages.bash",
    }) do
      package.loaded[name] = nil
    end
    vim.fn.delete(root, "rf")
  end)

  it("is the bash of the Git on PATH, not the first bash there", function()
    local expected = git_for_windows("Tools/Git")
    on_path.git = root .. "/Tools/Git/cmd/git.exe"

    assert.are.equal(expected, slashes(path_bash()))
  end)

  it("finds that Git from mingw64/bin as well", function()
    local expected = git_for_windows("Tools/Git")
    on_path.git = file("Tools/Git/mingw64/bin/git.exe")

    assert.are.equal(expected, slashes(path_bash()))
  end)

  it("finds a Git Bash further down PATH when git is not on it", function()
    local expected = git_for_windows("Portable")
    vim.env.PATH = vim.env.PATH .. ";" .. root .. "/Portable/usr/bin"

    assert.are.equal(expected, slashes(path_bash()))
  end)

  it("finds a Git in its install folder that is not on PATH", function()
    local expected = git_for_windows("Program Files/Git")
    vim.env.ProgramFiles = root .. "/Program Files"

    assert.are.equal(expected, slashes(path_bash()))
  end)

  it("says that Git Bash is missing and starts nothing, without one", function()
    local value = path_bash()

    assert.are.equal("function", type(value))
    assert.are.equal(0, #warnings, "nothing is said before a session is asked for")
    assert.are.equal(abort, value())
    assert.are.equal(1, #warnings)
    assert.is_not_nil(warnings[1]:find("Git Bash", 1, true))
  end)

  it("takes a Git Bash installed since load()", function()
    local value = path_bash()
    local expected = git_for_windows("Program Files/Git")
    vim.env.ProgramFiles = root .. "/Program Files"

    assert.are.equal(expected, slashes(value()))
    assert.are.equal(0, #warnings)
  end)
end)
