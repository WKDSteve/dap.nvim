# Controls

Every user-facing trigger — keymaps, the `:Dap` user command, which-key
integration, and the cursorline autocmd dap.nvim registers itself. Full
reference table: [../BINDINGS.md](../BINDINGS.md).

## Default keymaps under a configurable prefix

All keymaps live under a single prefix (default `<leader>d`) and are only
installed when `keymaps.enable` is true. Every mapping carries its own
`desc`, so which-key needs nothing beyond a group label.

- **Module:** `lua/wkddap/bindings/keymaps/init.lua` (`setup`)
- **Config:** `opts.keymaps.enable` (default `true`), `opts.keymaps.prefix`
  (default `<leader>d`)
- **Keymaps:** [../BINDINGS.md#default-keymaps](../BINDINGS.md#default-keymaps)

Registers through `lib.nvim.bindings.keymap`. (This used to be a `pcall` fallback to
`vim.keymap.set` with a note that `lib.nvim.bindings.keymap` "doesn't ship yet" — it
does, so the fallback and the note are gone.)
`keymaps.setup()` requires `nvim-dap` eagerly to bind its functions directly;
that call is wrapped in `pcall` so a missing nvim-dap only skips keymaps
instead of aborting the rest of `setup()`.

## Counted steps

- **Tab:** true
- **Module:** `lua/wkddap/bindings/keymaps/init.lua`
- **Keymaps:** `<leader>ds` / `<leader>di` / `<leader>do`

Step Over/Into/Out take a count: `5<leader>ds` steps over five times. The
counting is nvim-dap's own (since nvim-dap 0.4.0): its `step_over`/`step_into`/
`step_out` read `vim.v.count1` and send each further step only after the
adapter reported the previous one as `stopped`, as the DAP spec requires. The
keymaps bind these functions as they are.

(Until 2026-12 dap.nvim chained the steps itself on top of
`lib.nvim.count.chain`. Beside nvim-dap's own counting that sent its steps
while nvim-dap's were still running; nvim-dap rejected them with "No stopped
threads", so the chain was dead weight at best.)

## Pre-filled breakpoint prompts

- **Tab:** true
- **Module:** `lua/wkddap/core/breakpoints.lua` (`prompt_condition`,
  `prompt_log_point`, `forget`)
- **Keymaps:** `<leader>dB` (condition), `<leader>dL` (log point)
- **Usercmds:** `:Dap conditional-breakpoint`, `:Dap log-point` (the
  no-argument form; passing the value inline skips the prompt entirely)
- **Also:** the context-menu entries in `integrations/menu.lua`

The prompt used to open empty every time, so fixing a typo in a condition — or
putting the same condition on the next line — meant retyping the whole thing.
It now opens pre-filled, in this order of preference:

1. **The value already on a breakpoint at this line.** The edit case, and the
   one that matters most: `<leader>dB` on a line that already has a
   conditional breakpoint now shows that condition instead of pretending
   there is none. Read from `dap.breakpoints.get(bufnr)`.
2. **The last value submitted this session.** The reuse case.
3. Empty.

Conditions and log messages are remembered separately, so the two prompts
never pre-fill each other. The memory is session state on purpose: a
condition is about the run you are doing now, and persisting it across
restarts would resurrect a stale one at the worst moment. `M.forget()` clears
it without a restart.

Submitting an **empty** line stays meaningful rather than being treated as a
cancel — nvim-dap reads an empty condition as "no condition", so clearing the
prompt and pressing `<CR>` turns a conditional breakpoint back into a plain
one. `<Esc>` cancels outright and changes nothing.

nvim-dap replaces a breakpoint as a whole, so the rest of the one on the line
is handed over again (prompts and `:Dap` arguments alike): a condition keeps
the log message and the hit condition, a log message keeps the condition. A
log point given a condition therefore stays a log point that logs only when it
holds; submit an empty log message to make it stop.

Added 2026-08-24, closing the flag/option audit's entry ("no way to reuse or
edit a previous breakpoint condition/log point message — the prompt is always
empty"). The three call sites that each had their own copy of the empty
prompt now share this module.

## `:Dap` user command

One command with `<Tab>`-completed subcommands, built via
`lib.nvim.bindings.usercmd.composer`. Every default keymap has a 1:1 `:Dap`
equivalent, and the command is always registered — independent of
`keymaps.enable`, so it works even with keymaps disabled.

- **Module:** `lua/wkddap/bindings/usercmds/init.lua` (`setup`)
- **Usercmds:** [../BINDINGS.md#user-commands](../BINDINGS.md#user-commands)

## Conditional breakpoints & log points

`:Dap conditional-breakpoint [condition]` and `:Dap log-point [message]`
(and their `<leader>dB` / `<leader>dL` keymap equivalents) take the value
directly as an argument, or prompt for it interactively via `ui.kit`
when omitted.

- **Module:** `lua/wkddap/bindings/usercmds/init.lua`,
  `lua/wkddap/bindings/keymaps/init.lua`

The JS/TS "Attach" launch config's process picker
(`lua/wkddap/utils/validation.lua`'s `pick_process`) uses the same
coroutine-based prompt pattern, listing `ps -eo pid,comm` output (`tasklist` on
Windows). Closing the picker without a choice starts no session (`dap.ABORT`).

## which-key group label

Registers a single group label (`"DAP"`) for the keymap prefix. It is passed
through the keymap spec (`lib.nvim.bindings.keymap`) as the `which_key` field
rather than a separate which-key call, and is a no-op when which-key is not
installed. Individual keys already carry their own `desc`.

- **Module:** `lua/wkddap/bindings/keymaps/init.lua` (the `which_key` field of
  the keymap spec)
- **Config:** `opts.which_key.enable` (default `true`) — `false` skips the
  group label only

## Cursorline autocmd

Sets `cursorline` in the panel windows of nvim-dap-ui; your other windows are left alone.

- **Module:** `lua/wkddap/bindings/autocmds/init.lua` (`setup`)
- **Config:** `opts.autocmds.enable` (default `true`)
- **Autocmds:** [../BINDINGS.md#autocommands](../BINDINGS.md#autocommands)

Runs on `BufWinEnter` for `dapui_*` and `dap-repl` buffers (nvim-dap-ui sends no
event of its own when it opens or closes its windows) — see [UI.md](UI.md)'s
panel UI provider entry. With the default `dap-view` provider only the REPL
buffer matches.

## Right-click context menu

`wkddap.integrations.menu` contributes entries for session control
(Continue/Step Over/Step Into/Step Out/Terminate/Restart), breakpoints
(Toggle/Conditional/Log Point/List), and the panel UI (Toggle DAP UI,
Evaluate Expression/Selection) — the same actions the default keymaps
expose, in the context-menu entry shape.
dap.nvim has no dependency on `menu` and never opens a context menu itself
— a host (typically your own `<RightMouse>` dispatcher) composes the
entries into its own menu. `items()` degrades to an empty list when
nvim-dap isn't installed, same as every other entry point here.

- **Module:** `lua/wkddap/integrations/menu.lua` (`M.items`, `M.submenu`)
- **Config:** `opts.menu.enable` (default `true`)
