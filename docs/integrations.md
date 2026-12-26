# Integrations

## Context menu

`wkddap.integrations.menu` contributes context-aware entries in the context-menu entry shape. dap.nvim has **no**
dependency on `menu` and never opens a context menu itself; a host — typically
your own `<RightMouse>` dispatcher — composes these entries into its own menu:

`integrations.ui_menu = false` keeps ui.nvim's right-click menu (`ui.menu`) from
showing the fly-out while `items()`/`submenu()` keep working for any other host.
The module also answers `enabled()`, which is what `ui.menu` asks first (`false`
when that switch or `menu.enable` is off).

```lua
local dap_menu = require("wkddap.integrations.menu")

local items = dap_menu.items()   -- { { name, cmd, rtxt }, … } (possibly empty)
local sub   = dap_menu.submenu() -- { name = "DAP", items = {…}, icon = … } | nil

-- e.g. in a RightMouse handler:
--   require("ui.contextmenu").open(dap_menu.items())
```

Covers session control (continue, step over/into/out, terminate, restart),
breakpoints (toggle, conditional, log point, list) and the panel UI (toggle,
evaluate expression or selection) — the same actions as the default keymaps.
Opt out entirely with `menu = { enable = false }`.

- **Module:** `lua/wkddap/integrations/menu.lua` (`M.items`, `M.submenu`)
- **Config:** `opts.menu.enable` (default `true`)

Full entry-by-entry reference: [FEATURES/CONTROLS.md](FEATURES/CONTROLS.md#right-click-context-menu).

## terminal.nvim (debuggee in a named terminal)

By default nvim-dap runs the program a debug adapter asks for ("runInTerminal") in a buffer it opens
itself. With

```lua
require("wkddap").setup({ terminal = { enable = true, layout = "split", name = "dap" } })
```

every adapter gets a `reverse_request_handlers.runInTerminal` that starts the program as a `direct`
job of a [terminal.nvim](https://github.com/WKDSteve/terminal.nvim) terminal named
`dap:<configuration name>`. It then follows terminal.nvim's window options, appears in
`:Terminal list`, can be hidden and toggled back, and a new run of the same configuration replaces
the earlier terminal. The terminal stays open after the program ends (exit code visible).

- Off by default; needs terminal.nvim (without it nothing is installed and nvim-dap keeps its handler).
- Applies to every adapter nvim-dap knows when `setup()` runs (its own, the `adapters` overrides and
  ones registered before); an adapter you register yourself afterwards, or one that already has its
  own `runInTerminal` handler, is left alone. `require("wkddap.integrations.terminal").handler(opts)` is the handler, for wiring by hand.
- If the terminal cannot start, the adapter gets an error answer instead of a silent fallback: the
  handler of nvim-dap itself is not reachable from outside.

