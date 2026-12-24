# dap.nvim — Binding Cheatsheet

Every keymap, user command, and autocommand `dap.nvim` defines. Kept in sync
with:

- keymaps  — `lua/wkddap/bindings/keymaps/init.lua`
- commands — `lua/wkddap/bindings/usercmds/init.lua`
- autocmds — `lua/wkddap/bindings/autocmds/init.lua`

## Default Keymaps

Normal/visual-mode keymaps installed by `bindings.setup()`, gated by
`config.keymaps.enable`. The prefix defaults to `<leader>d`
(`config.keymaps.prefix`).

| lhs | mode | desc |
| --- | --- | --- |
| `<leader>dc` | n | Continue |
| `<leader>ds` | n | Step Over |
| `<leader>di` | n | Step Into |
| `<leader>do` | n | Step Out |
| `<leader>dt` | n | Terminate |
| `<leader>dr` | n | Restart |
| `<leader>db` | n | Toggle Breakpoint |
| `<leader>dB` | n | Conditional Breakpoint (prompts, pre-filled — see below) |
| `<leader>dL` | n | Log Point (prompts, pre-filled — see below) |
| `<leader>dl` | n | List Breakpoints |
| `<leader>du` | n | Toggle UI (active panel UI provider) |
| `<leader>de` | n, v | Evaluate Expression / Selection (dap-ui: float, dap-view: watch) |
| `<leader>dR` | n | Open REPL |
| `<leader>dm` | n | Memory View (prompts for an address or expression) |
| `<leader>dM` | n | Memory View in a read-only companion window (second Neovim in its own terminal; prompts) |

`<leader>dB` and `<leader>dL` (and the no-argument `:Dap
conditional-breakpoint` / `:Dap log-point`) open pre-filled: with this line's
existing condition/log message if it has one, otherwise with the last one you
submitted this session. Submitting an empty line clears the value — that is
how you turn a conditional breakpoint back into a plain one — while `<Esc>`
cancels and changes nothing. See
[FEATURES/CONTROLS.md](FEATURES/CONTROLS.md#pre-filled-breakpoint-prompts).

which-key gets a single group label for the prefix
(`config.which_key.enable`); individual keys already carry their own `desc`.

## User Commands

One command, `:Dap <subcommand>` (built via
[`lib.nvim.bindings.usercmd.composer`](https://github.com/WKDSteve/lib.nvim), with
`<Tab>` completion). Always registered, independent of `keymaps.enable`.
Every default keymap has a 1:1 `:Dap` equivalent.

| command | desc |
| --- | --- |
| `:Dap continue` | Continue |
| `:Dap step-over` | Step Over |
| `:Dap step-into` | Step Into |
| `:Dap step-out` | Step Out |
| `:Dap terminate` | Terminate |
| `:Dap restart` | Restart |
| `:Dap toggle-breakpoint` | Toggle Breakpoint |
| `:Dap conditional-breakpoint [condition]` | Conditional Breakpoint (prompts if `condition` omitted) |
| `:Dap log-point [message]` | Log Point (prompts if `message` omitted) |
| `:Dap list-breakpoints` | List Breakpoints |
| `:Dap toggle-ui` | Toggle UI (active panel UI provider) |
| `:Dap eval` | Evaluate Expression (dap-ui: float, dap-view: watch) |
| `:Dap repl` | Open REPL |
| `:Dap memory [address-or-expression]` | Memory View (prompts if the target is omitted) |
| `:Dap memory-window [address-or-expression]` | Memory View in a read-only companion window (prompts if the target is omitted) |

### Memory view keys

Buffer-local in the memory view float (`:Dap memory`, `<leader>dm`). Details,
undo and endianness: [FEATURES/MEMORY.md](FEATURES/MEMORY.md).

| lhs | mode | desc |
| --- | --- | --- |
| `e` / `<CR>` | n | Edit the byte under the cursor (writeMemory, then re-read) |
| `<2-LeftMouse>` | n | Edit that byte; in bits mode flip that bit |
| `<Space>` | n | Flip the bit under the cursor (bits mode) |
| `u` | n | Undo the last write (writes the previous value back) |
| `b` | n | Toggle hex / bits |
| `a` | n | Go to another address or expression |
| `n` / `<PageDown>` | n | Next page |
| `p` / `<PageUp>` | n | Previous page |
| `r` | n | Refresh |
| `q` / `<Esc>` | n | Close |

### Companion window keys

Normal-mode keys in the companion window (`:Dap memory-window`, `<leader>dM`);
each one runs its action in the main instance. The companion is read-only: no
edit, bit or undo keys. See
[FEATURES/MEMORY.md](FEATURES/MEMORY.md#companion-window-second-monitor).

| lhs | mode | desc |
| --- | --- | --- |
| `a` | n | Go to another address or expression (prompts in the companion) |
| `n` | n | Next page |
| `p` | n | Previous page |
| `b` | n | Toggle hex / bits |
| `r` | n | Refresh |
| `q` | n | Close the companion window |

## Autocommands

Registered by `bindings.autocmds.setup()` into the `DapNvimAuto` augroup,
gated by `config.autocmds.enable`.

| event | group | pattern | desc |
| --- | --- | --- | --- |
| `BufWinEnter` | `DapNvimAuto` | `*` | Enable `cursorline` in a window showing a `dapui_*` or `dap-repl` buffer |
