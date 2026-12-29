# Architecture

```
docs/BINDINGS.md              Cheatsheet: every keymap, user command, autocmd
plugin/dap.lua                 Load guard (vim.g.loaded_wkddap)
lua/wkddap/
  init.lua                     setup() — orchestrates core/adapters/configurations/ui/bindings
  @types/init.lua               LuaLS type definitions (Dap.Config, ...)
  registry.lua                  Language adapter registry with validation
  health.lua                    :checkhealth wkddap
  config/
    DEFAULTS.lua                Immutable defaults
    init.lua                    Merge + access to active config, adapter/binary metadata
  core/
    init.lua / setup.lua         nvim-dap presence check, state init
    state.lua                   Minimal runtime state (the "initialized" marker)
  languages/                     One module per language: dap.adapters.* setup() +
                                 dap.configurations.* load(), kept together since the
                                 two are always in lockstep (assembly, bash,
                                 browser, c, csharp, go, javascript, lua,
                                 python, rust, zig)
  adapters/init.lua              Orchestrates adapter registration via registry.register()
  configurations/init.lua        Orchestrates configuration loading from languages/*
  ui/                           signs, highlights, panel UI provider, nvim-dap-virtual-text
    provider.lua                Resolves + dispatches to the active panel UI
    dapview.lua                 nvim-dap-view wiring (default)
    dapui.lua                   nvim-dap-ui wiring (opt-in)
    listeners.lua               registers the nvim-dap listeners (panel UI, memory view)
  integrations/                 Soft-dependency bridges
    menu.lua                    context-menu entries
    terminal.lua                `runInTerminal` in a terminal.nvim terminal
  memory/                       Memory view (:Dap memory) over DAP readMemory/writeMemory
    init.lua                    session/capability checks, target resolution, requests,
                                undo stack, nvim-dap session-lifetime listeners
    format.lua                  pure: base64, address/byte parsing, hex/bits page layout
    view.lua                    the ui.kit.surface float, its keys, cursor -> byte
    companion.lua               the same view in a read-only companion window
                                (lib.nvim.companion: a second nvim in its own terminal)
  bindings/                     Every user-facing trigger — registration only
    init.lua                    orchestrates usercmds/keymaps/autocmds
    usercmds/init.lua            registers the :Dap user command and its subcommands
    keymaps/init.lua             default keymaps under the configurable prefix;
                                 also hands which-key the prefix group label
    autocmds/init.lua            cursorline in the dap-ui windows
  utils/                        notify, exit code, executable/Mason path + auto-install, path
                                 helpers, validation, adding to dap.configurations
```

lib.nvim provides notify, `cross` (platform detection, Mason `.cmd` fallback
on Windows), and `normalize` (Windows-safe path normalization).

The module namespace is `wkddap`, not `dap` — `dap` belongs to
[nvim-dap](https://github.com/mfussenegger/nvim-dap), and shadowing it would
break every other plugin's `require("dap")`.

## Security notes

No command is ever shell-interpolated: adapter definitions and `vim.system`
calls (e.g. `languages/zig.lua`'s `zig build` step) pass argv as a table, and
`utils/validation.lua`'s process listing (`ps -eo pid,comm`, `tasklist` on
Windows) is a fixed argv, not built from user input. On Windows these programs
and `gdb` are resolved on PATH first (`lib.nvim.cross.executable`), so that a
`rustc.exe` a cloned project brings along is never the one that runs.
Breakpoint conditions, log messages and the `program()` paths are user-supplied by design — this is a
local debugger config layer, not a network-facing surface. Paths are
normalized (`utils/paths.lua`); conditions and log messages go to nvim-dap as
typed. `.gitattributes` pins line endings to LF so `stylua`/`luacheck`
(see CI) behave the same on every contributor's checkout regardless of their
local `core.autocrlf`.
