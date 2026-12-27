# Requirements

## Required

| | |
| --- | --- |
| Neovim | **0.11+** |
| [lib.nvim](https://github.com/WKDSteve/lib.nvim) | the `:Dap` command tree, and `lib.nvim.buffer.hold` for the breakpoint prompts (`:checkhealth wkddap` names an older lib.nvim without it) |
| [ui.nvim](https://github.com/WKDSteve/ui.nvim) | `ui.kit` backs the breakpoint condition/log-point prompts, per-language input (e.g. assembly's target prompt) and validation selects |
| [nvim-dap](https://github.com/mfussenegger/nvim-dap) 0.4.0 or newer | this plugin configures it, it does not replace it; counted steps (`5<leader>ds`) are its own since 0.4.0 (`:checkhealth wkddap` warns about an older one) |
| A debug adapter per language | required for that language only; see [installation.md](installation.md) for where each comes from |

## Optional

Each detected at runtime and degrading to nothing when absent:

| | |
| --- | --- |
| [nvim-dap-view](https://github.com/igorlfs/nvim-dap-view) | The default panel UI |
| [nvim-dap-ui](https://github.com/rcarriga/nvim-dap-ui) | The alternative panel UI, selected with `ui.provider` |
| [nvim-dap-virtual-text](https://github.com/theHamsta/nvim-dap-virtual-text) | Inline variable values next to the code |
| [one-small-step-for-vimkind](https://github.com/jbyuki/one-small-step-for-vimkind) | Lua debugging — required for that target specifically |
| [mason.nvim](https://github.com/williamboman/mason.nvim) | Fallback location for adapter binaries |
| [which-key.nvim](https://github.com/folke/which-key.nvim) | The `<leader>d` group label |
| [terminal.nvim](https://github.com/WKDSteve/terminal.nvim) | `terminal.enable`: `runInTerminal` requests open in terminal.nvim |
