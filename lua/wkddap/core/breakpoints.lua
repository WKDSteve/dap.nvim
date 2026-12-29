---@module 'wkddap.core.breakpoints'
--- Prompting for conditional breakpoints and log points.
---
--- The prompt used to open empty every time, from three separate call sites
--- (keymaps, `:Dap conditional-breakpoint`/`log-point`, and the context-menu
--- entries) that each had their own copy of it. Retyping a condition to fix a
--- typo in it, or to put the same one on the next line, meant typing the whole
--- thing again.
---
--- It now opens with something in it, in this order:
---
---   1. **The value already on a breakpoint at this line.** This is the edit
---      case, and it is the one that matters most: `<leader>dB` on a line that
---      already has a conditional breakpoint now shows that condition instead
---      of pretending there is none.
---   2. **The last value submitted this session.** The reuse case -- the same
---      condition on a second line is usually the point of asking twice.
---   3. Empty.
---
--- Submitting an empty line is kept meaningful rather than treated as a
--- cancel: nvim-dap reads an empty condition as "no condition", so clearing
--- the prompt and pressing `<CR>` turns a conditional breakpoint back into a
--- plain one. `<Esc>` still cancels outright and changes nothing.
---
--- nvim-dap replaces a breakpoint as a whole, so what the one on the line has
--- besides the value asked for is handed over again: a condition keeps the log
--- message and the hit condition, a log message keeps the condition.
---
--- The breakpoint goes to the line the prompt was opened on. The prompt stays
--- open while another window is visited, and nvim-dap sets a breakpoint at the
--- cursor of the current one.

local hold = require("lib.nvim.buffer.hold")
local notify = require("wkddap.utils.notify")

local M = {}

---Last non-empty values submitted this session, for the reuse case. Session
---state on purpose: a condition is about the run you are doing now, and
---persisting it across restarts would resurrect a stale one at the worst
---moment.
---@type table<string, string>
local last = {}

---@internal
---@return integer bufnr, integer lnum
local function here()
  return vim.api.nvim_get_current_buf(), vim.api.nvim_win_get_cursor(0)[1]
end

---The breakpoint nvim-dap currently has at `bufnr:lnum`, if any.
---@internal
---@param bufnr integer
---@param lnum integer
---@return table|nil
local function breakpoint_at(bufnr, lnum)
  local ok, bps = pcall(function()
    return require("dap.breakpoints").get(bufnr)
  end)
  if not ok or type(bps) ~= "table" then
    return nil
  end

  for _, bp in ipairs(bps[bufnr] or {}) do
    if bp.line == lnum then
      return bp
    end
  end
  return nil
end

---@internal
---@param field "condition"|"logMessage"
---@param bufnr integer
---@param lnum integer
---@return string
local function prefill(field, bufnr, lnum)
  local bp = breakpoint_at(bufnr, lnum)
  local existing = bp and bp[field]
  if type(existing) == "string" and existing ~= "" then
    return existing
  end
  return last[field] or ""
end

---Remember a line. The returned function answers where the line is now, once: nil
---when the buffer is gone or was read again, or the line was changed or deleted.
---@internal
---@param bufnr integer
---@param lnum integer
---@return fun(): integer|nil
local function remember_line(bufnr, lnum)
  local text = vim.api.nvim_buf_get_lines(bufnr, lnum - 1, lnum, false)[1] or ""
  local release = hold(bufnr, { lnum - 1, 0 }, { lnum - 1, #text })
  return function()
    local at = release()
    -- The range is only the text: what was typed in front of it or behind it is not in there.
    local now = at and vim.api.nvim_buf_get_lines(bufnr, at[1], at[1] + 1, false)[1]
    return at and now == text and at[1] + 1 or nil
  end
end

---Run `fn` with `bufnr` current and the cursor on `lnum`, then put both back.
---@internal
---@param bufnr integer
---@param lnum integer
---@param fn fun()
local function at_line(bufnr, lnum, fn)
  vim.api.nvim_buf_call(bufnr, function()
    local view = vim.fn.winsaveview()
    vim.api.nvim_win_set_cursor(0, { lnum, 0 })
    local ok, err = pcall(fn)
    vim.fn.winrestview(view)
    if not ok then
      error(err, 0)
    end
  end)
end

---`value`, or nil for an empty one. nvim-dap hands a `logMessage` to the adapter
---as it is, so an empty one has to be left out to make the breakpoint stop.
---@internal
---@param value string|nil
---@return string|nil
local function filled(value)
  return value ~= "" and value or nil
end

---Set `value` as the `field` of the breakpoint at the cursor, keeping the rest
---of the one that is there.
---@internal
---@param field "condition"|"logMessage"
---@param value string
local function set(field, value)
  local bp = breakpoint_at(here()) or {}
  local condition, message = filled(bp.condition), filled(bp.logMessage)
  local hit = filled(bp.hitCondition)
  if field == "condition" then
    condition = value
  else
    message = filled(value)
  end
  local dap = require("dap")
  if message ~= nil then
    dap.set_breakpoint(condition, hit, message)
  elseif hit ~= nil then
    dap.set_breakpoint(condition, hit)
  else
    dap.set_breakpoint(condition)
  end
end

---Give the breakpoint on the cursor line this condition, or set one with it.
---@param condition string
---@return nil
function M.set_condition(condition)
  set("condition", condition)
end

---Give the breakpoint on the cursor line this log message, or set one with it.
---@param message string
---@return nil
function M.set_log_message(message)
  set("logMessage", message)
end

---@internal
---@param field "condition"|"logMessage"
---@param title string
local function ask(field, title)
  local bufnr, lnum = here()
  local line_now = remember_line(bufnr, lnum)
  require("ui.kit").input({
    title = title,
    default = prefill(field, bufnr, lnum),
    on_cancel = line_now, -- drops the mark
    on_submit = function(value)
      value = value or ""
      if value ~= "" then
        last[field] = value
      end
      local target = line_now()
      if not target then
        notify.warn(
          "Breakpoint not set: the line it was asked for has changed or is gone."
            .. (value ~= "" and " The next prompt offers the text again." or "")
        )
        return
      end
      at_line(bufnr, target, function()
        set(field, value)
      end)
    end,
  })
end

---Prompt for a breakpoint condition and set it on the line the cursor is on now.
---
--- Pre-filled with this line's existing condition, else the last one used.
---@return nil
function M.prompt_condition()
  ask("condition", "Breakpoint condition: ")
end

---Prompt for a log-point message and set it on the line the cursor is on now.
---
--- Pre-filled with this line's existing log message, else the last one used.
---@return nil
function M.prompt_log_point()
  ask("logMessage", "Log message: ")
end

---Forget the remembered values.
---
--- Nothing calls this in normal operation; it exists so a test (or a user who
--- wants a genuinely blank prompt back) can reset the session state without
--- restarting Neovim.
---@return nil
function M.forget()
  last = {}
end

return M
