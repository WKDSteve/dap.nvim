---@module 'wkddap.utils.configurations'
--- How entries get into `dap.configurations`, which belongs to the user: nothing
--- there is dropped, and nothing gets in twice.

local M = {}

--- Put `entries` behind what `dap.configurations[filetype]` already holds. An
--- entry whose `name` is taken is left out: the one that is there wins (the
--- user's own, or this one from an earlier load).
---@param dap table  the loaded nvim-dap module
---@param filetype string
---@param entries table[]
---@return nil
function M.add(dap, filetype, entries)
  local list = dap.configurations[filetype] or {}
  local taken = {}
  for _, entry in ipairs(list) do
    if entry.name then
      taken[entry.name] = true
    end
  end
  for _, entry in ipairs(entries) do
    if not taken[entry.name] then
      list[#list + 1] = vim.deepcopy(entry)
    end
  end
  dap.configurations[filetype] = list
end

--- Merge `entries` into `list` in place: one takes the place of the entry with
--- its name, any other goes to the end. Every entry of `list` is taken over at
--- most once, so two of `entries` with one name both stay.
---@param list table[]
---@param entries table[]
---@return nil
function M.override(list, entries)
  local count, used = #list, {}
  for _, entry in ipairs(entries) do
    local at
    for i = 1, count do
      if not used[i] and entry.name and list[i].name == entry.name then
        at = i
        break
      end
    end
    if at then
      used[at] = true
      list[at] = entry
    else
      list[#list + 1] = entry
    end
  end
end

return M
