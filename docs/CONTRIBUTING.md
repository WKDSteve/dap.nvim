# Contributing to dap.nvim

Thank you for your interest! Bugs, ideas and questions are welcome in the
[issue tracker](https://github.com/WKDSteve/dap.nvim/issues); pull requests
very welcome.

## Getting the repository into a session

Clone it and either symlink the checkout into your plugin directory or add it to
the runtime path directly:

```lua
vim.opt.rtp:prepend("/path/to/dap.nvim")
require("wkddap").setup({})
```

The module namespace is `wkddap`, not `dap`. `dap` belongs to
[nvim-dap](https://github.com/mfussenegger/nvim-dap), and shadowing it would
break every other plugin's `require("dap")`. Nothing in this repository may
claim that name.

## Ground rules

- Lua only, idiomatic Neovim Lua. 2-space indentation.
- **This plugin configures nvim-dap, it does not wrap it.** Anything a user
  could reasonably want to reach through `require("dap")` stays reachable. We add
  adapters, configurations and defaults; we do not intercept the protocol.
- **A missing adapter is a health-check finding, not a runtime error.** Detection
  and validation happen up front so `:checkhealth wkddap` can say what is wrong,
  rather than the user discovering it when a session silently fails to start.
- Nothing platform-specific in a module — paths and process handling go through
  `lib.nvim`'s `cross.*` layer. Where a tool insists on native separators
  (netcoredbg), the path is converted at the point it is produced
  (`paths.native`) -- never by flipping an editor option such as `'shellslash'`.
- Commands are registered through `lib.nvim.bindings.usercmd.composer`, never
  with a bare `nvim_create_user_command`.
- Descriptive commit messages.

## Project layout

| Path | Contains |
| --- | --- |
| `lua/wkddap/adapters/` | Orchestrates adapter registration and applies your `adapters` overrides |
| `lua/wkddap/configurations/` | Orchestrates loading of launch configurations and your `configurations` overrides |
| `lua/wkddap/languages/` | One file per language: adapter (`setup()`) and launch configurations (`load()`) |
| `lua/wkddap/ui/` | Signs, highlights, panel UI provider, virtual text |
| `lua/wkddap/bindings/` | The `:Dap` route tree and the default keymaps |
| `lua/wkddap/config/` | Defaults, `setup()` validation, adapter binary table and discovery |
| `lua/wkddap/integrations/` | Soft-dependency bridges (context-menu entries, terminal.nvim) |
| `lua/wkddap/memory/` | The memory view |
| `lua/wkddap/core/`, `utils/` | nvim-dap presence check and state, shared helpers |
| `docs/` | Everything the README links to |
| `TESTS/` | The spec suite, mirroring `lua/wkddap/`'s paths |

## Adding a language

1. Add `lua/wkddap/languages/<lang>.lua` with `setup()` (registers the adapter,
   with a working invocation) and `load()` (the launch configurations). Prefer
   several small named configs over one config with prompts for everything, and
   append rather than replace when a filetype already has configurations — that
   is how the user's own entries survive and the Chrome configs coexist with the
   Node ones. `require("wkddap.utils.configurations").add(dap, filetype, entries)`
   does it; never assign `dap.configurations[filetype]`.
2. Add the binary (and its Mason name, if Mason ships it) to
   `adapter_binaries` in `lua/wkddap/config/init.lua`, plus any aliases to
   `language_aliases`.
3. Add the language to `SUPPORTED_LANGUAGES` in `lua/wkddap/registry.lua`;
   `:checkhealth wkddap` then reports on it by itself.
4. Add the row to [`FEATURES/LANGUAGES.md`](FEATURES/LANGUAGES.md) and the
   installation note to [`installation.md`](installation.md).
5. Add a spec under `TESTS/`.

## Tests

`TESTS/` is a busted-style suite run by
[testing.nvim](https://github.com/WKDSteve/testing.nvim) (`bash scripts/test.sh`,
see [`TESTS/README.md`](../TESTS/README.md)); no debug adapter has to be installed
to run it.
[GitHub Actions](../.github/workflows/ci.yml) runs it on every push and PR to
`main`.

## Workflow

1. Fork the repository.
2. Branch as `feature/<name>`.
3. Make the change, add a spec, update the affected pages under `docs/`.
4. Open a PR with a clear description of what changed and why.
