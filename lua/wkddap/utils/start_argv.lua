---@module 'wkddap.utils.start_argv'
--- The argv to start a program with. Windows looks for a bare name in the current folder, and in the folder the
--- program is to run in, before $PATH: a rustc.exe in the project that is debugged would be started in place of the
--- installed one. `lib.nvim.cross.executable.argv` puts the full path of the program on $PATH there; with an older
--- lib.nvim the argv is unchanged.

---@param argv string[]
---@return string[]
return function(argv)
  local ok, executable = pcall(require, "lib.nvim.cross.executable")
  if ok and type(executable.argv) == "function" then
    return executable.argv(argv)
  end
  return argv
end
