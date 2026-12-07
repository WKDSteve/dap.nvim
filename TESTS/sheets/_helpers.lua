-- TESTS/sheets/_helpers.lua -- what the sheets of the manual checklist (ALL/manual-test-checklists/dap.md) need in
-- their child editor. Not a sheet (`testing.sheet` only reads *.sheet.lua); a sheet's first step runs it with
-- `dofile`, the child's cwd is the project root. The directory is in the spec's @cache-inputs.
--
-- Unlike _nvim_dap.lua (a stand-in for nvim-dap), these sheets load the REAL nvim-dap and, for a debug session,
-- one-small-step-for-vimkind (osv): `_G.add_live` finds them in $<NAME>_DIR, .deps/<name>, a sibling of the project
-- root or where lazy.nvim installed them on this machine. A sheet that needs them says so in `requires` and names no
-- `feature`: they are not dependencies of the suite, so the hosted CI reports a skip.

vim.opt.shortmess:append("I")
vim.o.swapfile = false
vim.o.hidden = true
vim.g.mapleader = " "

---The project root (the child's cwd when the first step runs).
_G.root = vim.fs.normalize(vim.fn.getcwd())

---Put plugins of this machine on the runtimepath; false when one is missing. Free of side effects but the
---runtimepath, so a sheet's `requires` may call it.
---@param ... string
---@return boolean
function _G.add_live(...)
  local root = vim.env.DAP_SHEET_ROOT or vim.fn.getcwd()
  vim.env.DAP_SHEET_ROOT = root
  local data = vim.env.LOCALAPPDATA and (vim.env.LOCALAPPDATA .. "/nvim-data")
    or "~/.local/share/nvim"
  for _, name in ipairs({ ... }) do
    local env = vim.env[(name:upper():gsub("[^%w]", "_")) .. "_DIR"]
    local hit
    for _, dir in ipairs({
      env or "",
      root .. "/.deps/" .. name,
      vim.fs.dirname(root) .. "/" .. name,
      vim.fn.expand(data) .. "/lazy/" .. name,
    }) do
      if dir ~= "" and vim.fn.isdirectory(dir .. "/lua") == 1 then
        hit = vim.fs.normalize(vim.fn.fnamemodify(dir, ":p")):gsub("/$", "")
        break
      end
    end
    if not hit then
      return false
    end
    _G.live_dirs = _G.live_dirs or {}
    _G.live_dirs[name] = hit
    vim.opt.rtp:append(hit)
  end
  return true
end

---Messages of vim.notify, in order (a notification plugin would show them; the command line would hold the editor
---at a hit-enter prompt for a long one).
---@type string[]
_G.notes = {}
vim.notify = function(msg)
  _G.notes[#_G.notes + 1] = tostring(msg)
end

---Whether a message so far holds `part` (plain).
---@param part string
---@return boolean
function _G.noted(part)
  for _, n in ipairs(_G.notes) do
    if n:find(part, 1, true) then
      return true
    end
  end
  return false
end

---`a == b`, or an error that shows both.
---@param a any
---@param b any
---@return boolean
function _G.eq(a, b)
  if not vim.deep_equal(a, b) then
    error(("expected %s, got %s"):format(vim.inspect(b), vim.inspect(a)), 0)
  end
  return true
end

---A scratch Lua file of `lines` in a folder of this run, opened in the current window.
---@param lines string[]
---@return string path
function _G.open_file(lines)
  local dir = vim.fs.normalize(vim.fn.tempname())
  vim.fn.mkdir(dir, "p")
  local path = dir .. "/target.lua"
  vim.fn.writefile(lines, path)
  vim.cmd.edit(vim.fn.fnameescape(path))
  return path
end

---The breakpoint nvim-dap has on line `lnum` of the current buffer, nil when none.
---@param lnum integer
---@return table|nil
function _G.bp(lnum)
  local buf = vim.api.nvim_get_current_buf()
  for _, b in ipairs(require("dap.breakpoints").get(buf)[buf] or {}) do
    if b.line == lnum then
      return b
    end
  end
  return nil
end

---The focused float is a prompt titled with `part`, waiting in insert mode; its text is `_G.prompt_text()`.
---@param part string
---@return boolean
function _G.asks(part)
  local cfg = vim.api.nvim_win_get_config(0)
  if cfg.relative == "" or vim.fn.mode() ~= "i" then
    return false
  end
  local title = cfg.title
  if type(title) == "table" then
    local chunks = {}
    for i, c in ipairs(title) do
      chunks[i] = type(c) == "table" and c[1] or tostring(c)
    end
    title = table.concat(chunks)
  end
  return tostring(title or ""):find(part, 1, true) ~= nil
end

---The text in the focused prompt.
---@return string
function _G.prompt_text()
  return vim.api.nvim_get_current_line()
end

---Move the cursor to line `lnum` of the window that shows the target file.
---@param lnum integer
function _G.line(lnum)
  vim.cmd("stopinsert")
  vim.api.nvim_win_set_cursor(0, { lnum, 0 })
end
