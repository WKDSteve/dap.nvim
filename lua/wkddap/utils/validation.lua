---@module 'wkddap.utils.validation'
--- What the prompts of the launch configurations hand back to nvim-dap: the
--- process picker behind the JS/TS "Attach" config, and the answer of a
--- "Path to executable" prompt. A cancelled one answers `dap.ABORT`, so
--- nvim-dap starts no session.

local cross = require("lib.nvim.cross")
local executable = require("wkddap.utils.executable")
local exit_code = require("wkddap.utils.exit_code")
local notify = require("wkddap.utils.notify")
local paths = require("wkddap.utils.paths")

local M = {}

--- The `program` value for the answer of a path prompt: the normalized path,
--- or `dap.ABORT` for a cancelled (nil) or blank one.
---
--- The prompt is pre-filled with the working directory and completes file names,
--- so a `$NAME` or `%NAME%` in the answer can be part of a real name. A name that
--- is on disk is taken as it is; only otherwise is it read as typed text, with
--- `~`, `$VAR` and `%VAR%` expanded. On Windows the quotes around a path from
--- Explorer's "Copy as path" are dropped: no file name can hold one there.
---@param input string|nil
---@return string|table program  the path, or nvim-dap's ABORT marker
function M.program_path(input)
  if not input or vim.trim(input) == "" then
    return require("dap").ABORT
  end
  if cross.is_windows() then
    input = input:match('^%s*"([^"]+)"%s*$') or input
  end
  local literal = paths.literal(input)
  if vim.uv.fs_stat(literal) then
    return literal
  end
  return paths.normalize(input)
end

---@internal
---The process-listing command for this platform. `ps` does not exist on
---Windows -- spawning it there throws ENOENT -- and `tasklist` is always
---present; its CSV form is the one with a stable shape to parse.
---@return string[] argv
local function listing_argv()
  if cross.is_windows() then
    return { "tasklist", "/FO", "CSV", "/NH" }
  end
  return { "ps", "-eo", "pid,comm" }
end

--- Turn process-listing output into picker items that start with the pid.
--- `ps -eo pid,comm` lines already do; tasklist's CSV rows
--- (`"name","pid",...`) are rewritten to `pid name` so the same pid match in
--- on_select works for both. Every other line is dropped: blank ones and
--- ps's `PID COMMAND` header, which as a picker item resumed nvim-dap with a
--- nil pid (the attach ended without a word).
---@param stdout string|nil
---@return string[] items
function M.parse_process_list(stdout)
  local items = {}
  for line in (stdout or ""):gmatch("[^\r\n]+") do
    local name, pid = line:match('^"([^"]*)","(%d+)"')
    if name then
      items[#items + 1] = pid .. " " .. name
    elseif line:match("^%s*%d+") then
      items[#items + 1] = line
    end
  end
  return items
end

--- Pick a process ID for attach-mode debugging (used by JS/TS "Attach"). The
--- returned thread answers the pid, or `dap.ABORT` when nothing was picked.
---@return thread|nil pid
function M.pick_process()
  local co = coroutine.running()
  if not co then
    return nil
  end

  return coroutine.create(function()
    -- nvim-dap resumes `co` and blocks waiting for it, so a cancelled pick
    -- must still resume (with ABORT) or the DAP launch hangs forever --
    -- hence on_cancel, which kit.select guarantees fires exactly once for
    -- a dismissal, an empty list, or a float that could not open. The same
    -- applies to the process listing failing: resume, never fall
    -- through without resuming.
    local function open_picker(items)
      require("ui.kit").select({
        items = items,
        title = "Select process:",
        on_select = function(choice)
          coroutine.resume(co, tonumber(choice:match("^%s*(%d+)")) or require("dap").ABORT)
        end,
        on_cancel = function()
          coroutine.resume(co, require("dap").ABORT)
        end,
      })
    end

    -- Process listing used to run through vim.fn.systemlist(), which blocked
    -- the UI thread for the duration of the spawn. vim.system() delivers the
    -- output via callback instead; the picker opens once it arrives.
    local argv = listing_argv()
    local start = executable.argv(argv)

    if not vim.system then
      open_picker(M.parse_process_list(table.concat(vim.fn.systemlist(start), "\n")))
      return
    end

    -- vim.system throws (ENOENT) when the command does not exist at all, it
    -- does not report that through res.code -- and a throw here would leave
    -- nvim-dap waiting on `co` forever. Same outcome as a failed listing:
    -- an empty picker, which cancels and resumes with ABORT.
    local ok, err = pcall(vim.system, start, { text = true }, function(res)
      local items = {}
      local code = exit_code(res)
      if code == 0 then
        items = M.parse_process_list(res.stdout)
      end
      -- vim.system callbacks run off the main loop; the picker touches
      -- Neovim state and must be scheduled.
      vim.schedule(function()
        if code ~= 0 then
          notify.warn(("process listing (%s) exited %d"):format(argv[1], code))
        end
        open_picker(items)
      end)
    end)
    if not ok then
      notify.warn(string.format("process listing (%s) failed: %s", argv[1], tostring(err)))
      -- Scheduled, not inline: `co` is still running at this point (it just
      -- resumed this thread), so it cannot be resumed synchronously.
      vim.schedule(function()
        open_picker({})
      end)
    end
  end)
end

return M
