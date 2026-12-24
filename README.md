![dap-nvim](assets/icons/dap-nvim/png/dap-nvim-128.png)

> **Beta stage — active development.** This repository is past its first shape and in
> active use, but the surface is not frozen: breaking changes are still possible. Pin a
> commit or tag if you depend on it.

# dap.nvim

```
       __
  ____/ /___ _____
 / __  / __ `/ __ \
/ /_/ / /_/ / /_/ /
\__,_/\__,_/ .___/
          /_/
    adapters & launch configs for nvim-dap
```

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
[![Neovim](https://img.shields.io/badge/Neovim-0.11%2B-57A143?logo=neovim&logoColor=white)](https://neovim.io)
[![Lua](https://img.shields.io/badge/Lua-5.1%2FLuaJIT-2C2D72?logo=lua&logoColor=white)](https://www.lua.org)
![Status](https://img.shields.io/badge/status-beta-orange)
![Platform](https://img.shields.io/badge/platform-Linux%20%7C%20macOS%20%7C%20Windows-lightgrey)
[![wkd](https://img.shields.io/badge/wkd-family-c6ff3d)](https://wkdsteve.github.io/wkd/p/dap/)

> Part of the [wkd](https://wkdsteve.github.io/wkd/) family — see this plugin's [page](https://wkdsteve.github.io/wkd/p/dap/) on the site.

A config layer on top of [nvim-dap](https://github.com/mfussenegger/nvim-dap): it
registers adapters and launch configurations for eleven targets, so `opts = {}`
already gives a working debugger.

---

> **[debugging.nvim](https://github.com/WKDSteve/debugging.nvim)** — the other
> half of the same question. dap.nvim runs a Debug Adapter Protocol session over
> your program; debugging.nvim inspects the live editor state around it (buffers,
> autocmds, messages) with no adapter involved.
>
> **[runtime-analysis.nvim](https://github.com/WKDSteve/runtime-analysis.nvim)** —
> when the question is not "what is this variable now" but "was this ever called,
> and how often".
>
> Both are soft: without them everything else works unchanged.
> [lib.nvim](https://github.com/WKDSteve/lib.nvim),
> [ui.nvim](https://github.com/WKDSteve/ui.nvim), and
> [nvim-dap](https://github.com/mfussenegger/nvim-dap) are the real
> dependencies — see [Requirements](docs/requirements.md).

---

## Documentation

Start at [docs/README.md](docs/README.md), which says what is where and which
question each page answers.

### The Basics

- [Requirements](docs/requirements.md) — Neovim version, required plugins and adapter binaries.
- [Installation](docs/installation.md) — every plugin manager, and per-language adapter installation.
- [Quickstart](docs/quickstart.md) — the first thing to run after installing.

### Configuration

- [Configuration](docs/configuration.md) — every `setup()` option and its default.
- [Commands and keymaps](docs/commands.md) — the default keys and the `:Dap` subcommands.
- [Bindings cheatsheet](docs/BINDINGS.md) — every keymap, user command and autocommand at a glance.

### The Rest

- [Features](docs/FEATURES/README.md) — languages, adapters, panel UI, controls, health checks.
- [Memory view](docs/FEATURES/MEMORY.md) — `:Dap memory &var`: a hex/bits view of the
  debuggee's memory over `readMemory`/`writeMemory`, with byte editing and undo; like Visual
  Studio's memory window it opens with a few rows above the target and the cursor on it.
  `:Dap memory-window &var` shows the same view read-only in a companion window — a second
  Neovim in its own terminal, for a second monitor — navigated from there.
- [Panel UI](docs/panel-ui.md) — choosing between nvim-dap-view and nvim-dap-ui via `ui.provider`.
- [Workflow](docs/WORKFLOW.md) — how the pieces combine in daily debugging use, with the gotchas.
- [Integrations](docs/integrations.md) — the context-menu bridge.
- [Health check](docs/health.md) — what `:checkhealth wkddap` verifies.
- [Architecture](docs/architecture.md) — module layout and file responsibilities.
- [Contributing](docs/CONTRIBUTING.md) — ground rules, project layout, and how to add a language.
- [Glossary](docs/GLOSSARY.md) — the words this plugin uses, with references.
- [Feedback](https://github.com/WKDSteve/dap.nvim/issues)

`:help wkddap` is the same reference inside the editor.

---

## License

MIT — see [LICENSE](LICENSE).

<!-- connections:begin (written by the app-icons tool of the workshop; change integrations.json there, not this block) -->
## Connections

![dap.nvim: what it uses and what uses it](assets/graphs/dap.nvim.png)

**Uses**

- [terminal.nvim](https://github.com/WKDSteve/terminal.nvim): With `terminal.enable`, dap.nvim starts the program of the debug adapter (`runInTerminal`) as a job of a named terminal.nvim terminal (`dap:<configuration name>`). ([picture](assets/graphs/pair/dap.nvim--terminal.nvim.png))
- [ui.nvim](https://github.com/WKDSteve/ui.nvim): dap.nvim asks for the values of a breakpoint with `ui.kit.input` and builds its menu with `ui.contextmenu` of ui.nvim. ([picture](assets/graphs/pair/dap.nvim--ui.nvim.png))
- [lib.nvim](https://github.com/WKDSteve/lib.nvim): the shared base of the plugins.

**Used by**

- [ui.nvim](https://github.com/WKDSteve/ui.nvim): The right-click menu of ui.nvim shows a Debug row that loads dap.nvim and opens its menu only when picked with the entries of dap.nvim (`wkddap.integrations.menu`) when it is installed. ([picture](assets/graphs/pair/ui.nvim--dap.nvim.png))
<!-- connections:end -->
