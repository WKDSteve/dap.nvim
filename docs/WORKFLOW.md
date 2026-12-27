# Workflow — getting real use out of dap.nvim day to day

Every feature here is documented on its own elsewhere
([FEATURES/](FEATURES/README.md), [BINDINGS.md](BINDINGS.md)). This page
shows how the pieces are used together once a debug session is running, and
which behaviours of this config layer are easy to miss.

## Before the first session: `:checkhealth wkddap`, not trial and error

Run `:checkhealth wkddap` once per machine/project, before you ever try
`<leader>dc`. It tells you, in order: whether nvim-dap itself is installed
(the one truly required dependency — dap.nvim configures it, it does not
replace it), which panel UI is configured vs. actually active (a mismatch
here means your `ui.provider` preference silently fell back — see below),
per-language adapter availability resolved through the same alias table
registration uses, and any `registry.validate()` errors for languages you
already enabled. Chasing "why didn't my breakpoint fire" without checking
this first usually means chasing the wrong thing — a missing adapter binary
looks identical to a broken breakpoint from the editor's side.

## The debugging loop: continue, step, evaluate

`<leader>dc` (`:Dap continue`) starts or resumes. `<leader>db` toggles a
plain breakpoint at the cursor line; `<leader>dB` / `<leader>dL` prompt for a
condition or log message (or take one directly: `:Dap conditional-breakpoint
i > 10`). `<leader>ds`/`di`/`do` step over/into/out — and take a count:
`5<leader>ds` steps over five times, safely, by waiting for the adapter to
confirm each step landed before firing the next one (see "Counted steps" in
[FEATURES/CONTROLS.md](FEATURES/CONTROLS.md) for why a naive loop would be
wrong here). `<leader>de` evaluates the expression under the cursor (normal
mode) or the visual selection — what actually happens next depends on which
panel UI is active, which is the first real gotcha below.

Every one of these has a `:Dap <subcommand>` equivalent, always registered
regardless of `keymaps.enable` — useful for scripting a debug session from a
command, or when you've turned keymaps off but still want `:Dap continue`
from the command line.

## The breakpoint prompt remembers — editing one is no longer retyping it

`<leader>dB` on a line that already carries a conditional breakpoint used to
open an empty prompt, so fixing a typo in a condition meant typing the whole
thing again. It now pre-fills, in that order: this line's existing
condition/log message, else the last value submitted this session, else empty.

Conditions and log-point messages are remembered separately, so the two prompts
do not offer each other's text. The session-level fallback is the part worth
using deliberately: setting the same condition on several lines is now one
prompt each, confirmed rather than retyped.

## `ui.provider`: pick one, and know what changes when you switch

dap.nvim wires **exactly one** panel UI. The comparison that actually matters
day to day:

| | `dap-view` (default) | `dap-ui` |
|---|---|---|
| Window layout | Single window | Multi-panel (`config.dapui_layout`) |
| `<leader>de` / `:Dap eval` | Adds expression to the watch list | Opens a floating window |
| Cursorline autocmd | Only for the `dap-repl` buffer | In every panel window |
| Extra dependency | None | `nvim-neotest/nvim-nio` |

Switching is one option: `opts = { ui = { provider = "dap-ui" } }`. If the
plugin for your preference isn't installed but the other one is, dap.nvim
falls back silently at the config level but **warns once** and
`:checkhealth wkddap` will show the mismatch persistently — worth checking
after a `provider` change, not just after install.

**Note: the cursorline autocmd is for `dap-ui`.** `bindings/autocmds/init.lua`
sets `cursorline` in a window that shows a `dapui_*` or `dap-repl` buffer. With
the default `dap-view` provider only its REPL section is such a buffer; if you
want the cursorline in every panel window, set `ui.provider = "dap-ui"`.

## Setting up a new language: don't fight the module, override it

Each language module (`lua/wkddap/languages/<lang>.lua`) ships a small,
opinionated set of launch configs. Don't edit the plugin's files to add your
own. Entries you already have in `dap.configurations` stay, the built-ins come
behind them, and on the same `name` yours wins. `opts.configurations` adds to
the built-ins per language; an entry with a built-in's name takes its place:

```lua
opts = {
  configurations = {
    go = {
      { type = "go", name = "Debug with args", request = "launch",
        program = "${fileDirname}", args = { "--verbose" } },
    },
  },
}
```

Add `replace = true` alongside the entries in that language's table to
replace the whole list instead of adding to it — useful for Python,
where the single built-in "Launch file" config rarely matches a real
project's entry point.

## Node and browser are two targets, not one

`javascript` and `browser` install from the same Mason package and answer
different questions: one debugs a Node process, the other attaches to or
launches Chrome (`pwa-chrome`, attach on port 9222). So `browser` is its own
selectable target rather than a mode of the JS module — pick the one that
matches what is actually running.

Its configurations are **appended** to JS/TS/JSX/TSX/Astro rather than
assigned, which is what keeps whichever of the two modules loads second from
dropping the other's entries. In practice that means both sets show up in the
configuration picker for a `.ts` file, and reading the name is how you choose.

`bash` covers `sh`/`bash`/`zsh`/`ksh` through one configuration. `pathBashdb`
is a `bashdb` found on `PATH`, else empty, so the adapter's bundled bashdb is
used — which is what works on a machine with no separate bashdb installed,
Windows in particular. On Windows the script runs in Git Bash (found through
`git`, `PATH` or Git's install folder), never in the WSL `bash`; for another
one, such as MSYS2's, give your own configuration of the same name a
`pathBash`. An entry in `opts.configurations` takes the place of the built-in
one as a whole, so it carries all its fields:

```lua
opts = {
  configurations = {
    sh = {
      {
        type = "bashdb",
        request = "launch",
        name = "Debug current shell script",
        program = "${file}",
        cwd = "${workspaceFolder}",
        pathBash = [[C:\msys64\usr\bin\bash.exe]], -- or C:\cygwin64\bin\bash.exe
        pathBashdb = "",
        pathBashdbLib = "",
        args = {},
        env = {},
        terminalKind = "integrated",
      },
    },
  },
}
```

`sh`, `bash`, `zsh` and `ksh` each have their own list: repeat it for the
filetypes you debug.
`csharp` prompts for the DLL path and resolves its adapter through Mason or
`$PATH` rather than a fixed location.

## Gotchas worth knowing before you hit them

**Rust pretty-printers can be missing without much noise.** The Rust launch
config's `initCommands` takes the sysroot from `rustc --print sysroot` (looked
up in the background) and then reads
`<sysroot>/lib/rustlib/etc/lldb_commands` with a plain `io.open`. Without a
sysroot (no `rustc` on `$PATH`, or the lookup failed) you get a warning and a
session without the pretty-printers. If the sysroot is there but that file is
not, `io.open` returns `nil`: you get `command script import` but none of the
file's commands, and no message. If Rust structs display as raw memory instead
of readable values, check `rustc --print sysroot` from a shell first.

**Zig's "build first" config waits for `zig build`.** The second Zig launch
config (`Launch (build first)`) runs `zig build` in the background and opens
the executable prompt only when the build has finished. The editor stays
usable; a failed build is reported and the prompt still opens.

**The JS/TS and browser adapters launch whatever `js-debug-adapter`
resolved to.** `config.get_adapter_path` (PATH, then Mason bin) decides both
whether `pwa-node`/`pwa-chrome` register at all and which binary runs as the
DAP server, with `${port}` as its only argument — Mason's wrapper is
`node .../dapDebugServer.js "$@"`, and a PATH install has to provide the same
entry point. There is no longer a hardcoded Mason script path behind the
presence check.

**`auto_install` needs `mason.nvim` present already.** `opts.auto_install =
true` does not install Mason itself — if `mason.nvim` isn't installed, it
warns and does nothing. It's an accelerator for "these are already-known
Mason packages," not a bootstrapper.

**`setup()` only runs once.** Calling `require("wkddap").setup()` a second
time in the same session is a no-op with a warning
(`M._initialized`) — there's no supported way to hot-reload configuration
changes short of restarting Neovim. Worth remembering while iterating on
`opts` in a config file: `:source %` on the config won't re-apply anything.

**Cancelling a prompt must always resume, or the launch hangs.** The launch
configurations that prompt (executable or DLL path, Lua host and port) and the
JS/TS process picker suspend the launch-config coroutine with
`coroutine.yield()` while `ui.kit` shows a prompt. The breakpoint prompts use
plain callbacks instead. This is transparent in normal use (`<Esc>` cancels cleanly),
but it's why every prompt in this codebase wires `on_cancel` as carefully as
`on_submit` — a picker that could dismiss without resuming the coroutine
would leave the debug session launch hanging indefinitely instead of just
failing. In a launch configuration, resume a cancelled prompt with `dap.ABORT`:
an empty string or `nil` is a value to nvim-dap, and the session starts anyway.

## Windows note: Mason binaries need the `.cmd` suffix, and dap.nvim handles it — once

`get_adapter_path`'s Mason-fallback branch appends `.cmd` to the binary name
on Windows before checking `mason/bin/`. This only matters if you're
troubleshooting adapter resolution manually (e.g. checking
`stdpath("data") .. "/mason/bin/dlv"` by hand on Windows and wondering why it
doesn't exist) — the real file is `dlv.cmd`, and dap.nvim already accounts
for that; you don't need to.
