--- wkddap.utils.shim: a Mason `.cmd` adapter below a folder like `max(work)`. The rewriting is checked on every
--- system with the platform stood in for; on Windows a script in such folders is really started (it only echoes its
--- arguments), the way nvim-dap starts an adapter: `uv.spawn`, detached. That runs in a child editor.

local SHELL = "C:\\Windows\\System32\\cmd.exe"

describe("wkddap.utils.shim", function()
  local comspec, windows

  local function shim()
    package.loaded["wkddap.utils.shim"] = nil
    return require("wkddap.utils.shim")
  end

  before_each(function()
    comspec, windows = vim.env.ComSpec, true
    vim.env.ComSpec = SHELL
    package.loaded["lib.nvim.cross"] = {
      is_windows = function()
        return windows
      end,
    }
  end)

  after_each(function()
    vim.env.ComSpec = comspec
    package.loaded["lib.nvim.cross"] = nil
    package.loaded["wkddap.utils.shim"] = nil
  end)

  it("starts a script whose path cmd.exe would cut through an escaped command line", function()
    local command, args =
      shim().resolve("C:\\max(work)\\data/mason/bin/codelldb.cmd", { "--port", "${port}" })

    assert.are.equal(SHELL, command)
    assert.are.same({
      "/d",
      "/s",
      "/c",
      "C:\\max^(work^)\\data\\mason\\bin\\codelldb.cmd",
      "--port",
      "${port}",
    }, args)
  end)

  it("leaves alone what starts as it is", function()
    for _, command in ipairs({
      "C:\\Users\\max\\mason\\bin\\codelldb.cmd",
      "C:\\Users\\Max M\\mason\\bin\\codelldb.cmd",
      "C:\\Program Files (x86)\\x\\codelldb.cmd",
      "C:\\max(work)\\codelldb.exe",
      "gdb",
    }) do
      local args = { "--port", "1" }
      local same, same_args = shim().resolve(command, args)
      assert.are.equal(command, same)
      assert.are.equal(args, same_args)
    end
    windows = false
    assert.are.equal("/opt/a(b)/x.cmd", (shim().resolve("/opt/a(b)/x.cmd", {})))
  end)

  it("leaves a script alone whose arguments need quotes of their own", function()
    assert.are.equal("C:\\a(b)\\x.cmd", (shim().resolve("C:\\a(b)\\x.cmd", { "two words" })))
  end)

  it("is applied by register_all to every adapter given as a table, overrides included", function()
    local fn = function() end
    local dap = {
      adapters = {
        coreclr = { type = "executable", command = "C:\\a(b)\\netcoredbg.cmd", args = { "-i" } },
        codelldb = { type = "server", port = 1, executable = { command = "C:\\codelldb.cmd" } },
        remote = { type = "server", port = 1 },
        nlua = fn,
      },
    }
    package.loaded["dap"] = dap
    package.loaded["wkddap.registry"] = {
      register = function()
        return true
      end,
    }
    shim()
    package.loaded["wkddap.adapters"] = nil
    require("wkddap.adapters").register_all({ "c" }, {
      codelldb = { executable = { command = "C:\\c(d)\\codelldb.cmd" } },
    })
    for _, name in ipairs({ "dap", "wkddap.registry", "wkddap.adapters" }) do
      package.loaded[name] = nil
    end

    assert.are.equal(SHELL, dap.adapters.coreclr.command)
    assert.are.same(
      { "/d", "/s", "/c", "C:\\a^(b^)\\netcoredbg.cmd", "-i" },
      dap.adapters.coreclr.args
    )
    assert.are.equal(SHELL, dap.adapters.codelldb.executable.command)
    assert.are.equal(fn, dap.adapters.nlua)
  end)
end)

describe("wkddap.utils.shim on Windows: the script really runs", function()
  it("in folders with every character cmd.exe reads as its own", function()
    if vim.fn.has("win32") == 0 then
      print("n/a  shim_spec: only Windows starts scripts through cmd.exe")
      return
    end
    local root = vim.fn.tempname()
    vim.fn.mkdir(root, "p")
    local folders = { "plain", "a b", "p(x)", "s p (x)", "a&b", "a & b", "a,b", "a;b", "a=b" }
    vim.list_extend(folders, { "a^b", "s a^b", "s @b", "a%TEMP%b", "s %TEMP%", "ü(ä)" })
    for _, name in ipairs(folders) do
      vim.fn.mkdir(root .. "/" .. name, "p")
      vim.fn.writefile(
        { "@echo off\r", "echo ran %*\r" },
        root .. "/" .. name .. "/adapter.cmd",
        "b"
      )
    end
    local child = root .. "/child.lua"
    vim.fn.writefile(
      vim.split(
        [[
local root, rtp, folders = _G.arg[1], _G.arg[2], vim.json.decode(_G.arg[3])
vim.o.runtimepath = rtp
local shim = require("wkddap.utils.shim")
-- All at once: one after the other they pass the ten seconds of a case on a busy machine.
local runs, bad = {}, {}
for _, name in ipairs(folders) do
  local command, args = shim.resolve(root .. "/" .. name .. "/adapter.cmd", { "--port", "123" })
  local out, run = vim.uv.new_pipe(false), { name = name, text = "" }
  runs[#runs + 1] = run
  local handle = vim.uv.spawn(command, { args = args, stdio = { nil, out, nil }, detached = true }, function(c)
    run.code = c
  end)
  run.eof = handle == nil
  if handle then
    out:read_start(function(_, data)
      run.text = run.text .. (data or "")
      run.eof = data == nil
    end)
  end
end
vim.wait(9000, function()
  return vim.iter(runs):all(function(run) return run.eof and run.code ~= nil end)
end, 5)
for _, run in ipairs(runs) do
  if run.code ~= 0 or run.text ~= "ran --port 123\r\n" then
    bad[#bad + 1] = run.name
  end
end
io.stdout:write("bad=" .. vim.json.encode(bad))
]],
        "\n"
      ),
      child
    )
    local res = vim
      .system({
        vim.v.progpath,
        "-n",
        "-i",
        "NONE",
        "--headless",
        "-u",
        "NONE",
        "-l",
        child,
        root,
        vim.o.runtimepath,
        vim.json.encode(folders),
      }, { text = true })
      :wait(60000)
    vim.fn.delete(root, "rf")

    assert.are.equal("bad=[]", res.stdout, res.stderr)
  end)
end)
