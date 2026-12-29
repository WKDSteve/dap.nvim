# Languages

Every language lives in its own `lua/wkddap/languages/<lang>.lua` module with
a `setup()` (registers `dap.adapters.*`) and a `load()` (registers
`dap.configurations.*`). Both are called for the requested languages
(`opts.languages`, empty = all), but `setup()` only runs when the adapter is
actually resolvable: an unavailable binary means that language gets no adapter,
silently and without a hard error (see [HEALTH.md](HEALTH.md) for how to see
why). `load()` runs either way, so its configurations are listed even then.

## Multi-language debug adapters & launch configs

Registers nvim-dap adapters and ready-to-use launch configurations for eleven
targets, each isolated in its own module; an adapter is only wired when its
binary/plugin is actually available.

- **Module:** `lua/wkddap/languages/*.lua` (`setup`, `load`)
- **Config:** `opts.languages` (default: empty, meaning all)

| Language | Adapter | Notes |
|---|---|---|
| Lua | OSV (`one-small-step-for-vimkind`) | Neovim-native, attach-only; `M.launch_server(port)` starts the in-process debug server (default port 8086) and answers `false`, with an error, when OSV started none |
| JavaScript/TypeScript | `js-debug-adapter` (`pwa-node`) | Launch + Attach (with a process picker) configs |
| C/C++ | CodeLLDB (also registers plain `lldb`) | Prompts for the executable path |
| Go | Delve (`dlv`) | Debug / Debug Package / Debug Test configs |
| Python | `debugpy` | `pythonPath`: `$VIRTUAL_ENV`, else `.venv`/`venv` of the project (beside the file or above it, then from the working directory up), else `python3`; on Windows the first `python.exe` on PATH that is not the Store stand-in, and no start when there is none. An environment made by the Python of MSYS2 (`bin/python.exe`) counts too; the home directory is never the project |
| Rust | CodeLLDB | Cargo-friendly; bootstraps `rustc`'s own LLDB pretty-printers via `initCommands` |
| Zig | CodeLLDB/`lldb` | Two configs: plain launch, and "build first" which runs `zig build` before launching |
| Assembly | GDB | NASM/GAS/AT&T filetypes, `stopAtBeginningOfMainSubprogram = false` |
| Bash | `bash-debug-adapter` | One config shared by `sh`/`bash`/`zsh`/`ksh`; `pathBashdb` is a `bashdb` found on `PATH`, else empty so the adapter's bundled bashdb is used (`pathBashdbLib` stays empty). On Windows `pathBash` is Git Bash, never the WSL `bash` of System32/WindowsApps; without Git for Windows a session says so and does not start |
| C#/.NET | `netcoredbg` | Prompts for the DLL path, defaulting into `bin/Debug/`; hands netcoredbg native (backslash) paths on Windows without touching `'shellslash'` |
| Browser | `js-debug-adapter` (`pwa-chrome`) | Attach (port 9222) + Launch configs, appended to JS/TS/JSX/TSX/Astro so the node configs are not replaced |

The last three were carried over from the nvim config's `lsp/debug_adapters/`,
which registered them at module load and was never required by anything. Its
`go` and `node` modules were dropped rather than ported: the `go` and
`javascript` modules here already cover them, with more configurations.

Several launch configs prompt interactively for a value (executable path,
host/port) via `ui.kit`, using nvim-dap's own
`coroutine.wrap()`-based config resolution: the config function suspends with
`coroutine.yield()` and the prompt's `on_submit`/`on_cancel` resumes it.

The answer of the executable (or DLL) prompt is taken as it is when a file of
that name exists, `$` and `%` included. Otherwise `~`, `$VAR` and `%VAR%` in it
are expanded, so `$BUILD_DIR/app` still works. On Windows the quotes around a
path from Explorer's "Copy as path" are dropped.

Cancelling the executable (or DLL) prompt, or submitting it blank, starts no
session: the config answers `dap.ABORT` and nvim-dap reports "Run aborted".
Cancelling the Lua attach's Host or Port prompt does the same; an emptied line
there still means the default the title announces.

## Language adapter registry

Tracks which languages are registered vs. enabled, resolves aliases before
validating, and is the gate `setup()` registers adapters through — a language
that fails validation is skipped, without a startup notification, instead of
aborting the rest of setup (`register_all` called directly warns per language).

- **Module:** `lua/wkddap/registry.lua` (`register`, `register_all`,
  `is_enabled`, `validate`, `stats`)

## Adapter auto-detection with Mason fallback

- **Tab:** true
- **Module:** `lua/wkddap/config/init.lua` (`get_adapter_path`,
  `validate_adapter`)

Before an adapter is registered, dap.nvim resolves the underlying binary and
validates it is actually present.

### Resolution order

1. **`vim.fn.exepath(binary)`** — anything already on `$PATH` wins first.
2. **Mason's bin directory** — `stdpath("data")/mason/bin/<binary>`, with a
   `.cmd` suffix appended on Windows (`lib.nvim.cross.is_windows()`). Checked
   with `vim.uv.fs_stat`, not `exepath`, since Mason shims aren't always on
   `$PATH`.
   A `.cmd` in a folder whose name means something to `cmd.exe` (`max(work)`,
   `a,b`, `x @home`) is started through an explicit `cmd.exe /d /s /c` with the
   path escaped (`lua/wkddap/utils/shim.lua`), for `opts.adapters` too. Mason's
   own shims still fail below a folder with `&` or `^` in its name.
3. **Plugin-type adapters** (currently only Lua/OSV) skip binary resolution
   entirely and are validated with `pcall(require, "osv")` instead.

### Required vs. optional

Each entry in `config.adapter_binaries` carries a `required` flag. A missing
*required* adapter (JS, Go, Python, C, Rust, Zig, Assembly, Bash, C#, Browser)
produces a
specific error — naming the Mason package to install, or saying to install it
manually when there is no Mason package (GDB). A missing *optional* one
(currently only Lua/OSV) is reported but does not block setup.

## `auto_install`: install missing adapters via Mason

Scans the requested languages for required, Mason-backed adapters that
`get_adapter_path` cannot currently resolve, and runs a single `:MasonInstall`
for all of them.

- **Module:** `lua/wkddap/utils/mason.lua` (`ensure_installed`)
- **Config:** `opts.auto_install` (default `false`)

`mason.nvim` must be installed separately — if it isn't, this warns and does
nothing (it does not install Mason itself). It also has to be set up
(`require("mason").setup()`) before dap.nvim is: a `:MasonInstall` that fails
is reported as a warning.

## Custom adapter/configuration overrides

`dap.configurations` stays yours. Entries you put there yourself are kept, the
built-ins are added behind them, a built-in whose `name` one of yours already
has is left out, and loading a second time adds nothing.

`opts.configurations` extends or replaces the lists without touching a language
module: an entry with a built-in's name takes its place, any other is added at
the end.

- **Module:** `lua/wkddap/configurations/init.lua` (`load_all`),
  `lua/wkddap/utils/configurations.lua`
- **Config:** `opts.configurations` (keyed by language; set `replace = true`
  alongside the entries to replace that language's whole list, your own
  `dap.configurations` entries included)
- **Module:** `lua/wkddap/adapters/init.lua` (`register_all`)
- **Config:** `opts.adapters` (keyed by nvim-dap adapter name — `codelldb`,
  `pwa-node`, `coreclr`, ... — not by language; a table is deep-merged over
  the definition the language module registered, a function replaces it, and
  a name nothing registered is added as given)

## Language aliases

Filetype/language spellings are folded onto one canonical adapter module so
`typescript`, `cpp`, and `nasm` don't need their own language files.

- **Module:** `lua/wkddap/config/init.lua` (`language_aliases`)

| Alias | Canonical |
|---|---|
| `typescript`, `typescriptreact`, `javascriptreact` | `javascript` |
| `cpp`, `c++` | `c` |
| `asm`, `nasm`, `gas` | `assembly` |
| `sh`, `zsh`, `ksh` | `bash` |
| `cs`, `fsharp`, `dotnet` | `csharp` |

`browser` has no alias on purpose. It is not a filetype but an independently
selectable adapter: someone debugging a Node service does not necessarily want
Chrome attach configurations in the same list, so it has to be asked for by
name.
