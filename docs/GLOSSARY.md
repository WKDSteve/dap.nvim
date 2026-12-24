# Glossary

The words this repository uses, explained as far as they matter here. It is not
a manual: each entry says what the term means in dap.nvim and where to read
more. How to use the commands is in [commands.md](commands.md).

- [Terms of this plugin](#terms-of-this-plugin)
- [Debugging](#debugging)
- [Neovim](#neovim)
- [Tools and libraries](#tools-and-libraries)

## Terms of this plugin

| Term | Meaning here | More |
| --- | --- | --- |
| **Language, alias** | A target that has adapters and launch configurations here, chosen with `languages` (empty means all). An alias such as `typescript` or `cpp` points to one of them. | [LANGUAGES.md](FEATURES/LANGUAGES.md#language-aliases) |
| **Panel UI, provider** | The one debugger window layout that is wired, chosen with `ui.provider`: `dap-view` (default), `dap-ui`, `auto` or `none`. | [panel-ui.md](panel-ui.md) |
| **Override** | Your own entries in `adapters` (by adapter name) or `configurations` (by language), on top of the built-in ones. | [LANGUAGES.md](FEATURES/LANGUAGES.md#custom-adapterconfiguration-overrides) |
| **`auto_install`** | Missing required adapters that Mason offers are installed with `:MasonInstall`. Off by default. | [LANGUAGES.md](FEATURES/LANGUAGES.md#auto_install-install-missing-adapters-via-mason) |
| **Memory view** | `:Dap memory`: the bytes at an address of the program being debugged, as hex or bits, editable. | [MEMORY.md](FEATURES/MEMORY.md) |
| **Companion window** | `:Dap memory-window`: the memory view, read-only, in a second Neovim in its own terminal window. | [MEMORY.md](FEATURES/MEMORY.md#companion-window-second-monitor) |
| **Context rows** | How many rows of 16 bytes the memory view shows above the target (`memory.context_rows`). | [MEMORY.md](FEATURES/MEMORY.md#context-rows-target-not-on-the-first-row) |
| **Stale** | A memory view whose session has ended: it can still be read, but nothing is read or written any more. | [MEMORY.md](FEATURES/MEMORY.md#session-lifetime) |

## Debugging

| Term | Meaning here | More |
| --- | --- | --- |
| **DAP** (Debug Adapter Protocol) | The protocol between an editor and a debugger. The session is run by nvim-dap; dap.nvim configures it. | [Specification](https://microsoft.github.io/debug-adapter-protocol/) |
| **Debug adapter** | The program that speaks DAP for one language, such as `codelldb`. It is looked for on `PATH`, then in Mason's directory. | [LANGUAGES.md](FEATURES/LANGUAGES.md#resolution-order) |
| **Launch configuration** | One entry that says how a session is started: launch or attach, which program, which adapter. | [LANGUAGES.md](FEATURES/LANGUAGES.md#multi-language-debug-adapters--launch-configs) |
| **Conditional breakpoint, log point** | A breakpoint that stops only when a condition holds, or one that writes a message instead of stopping. | [CONTROLS.md](FEATURES/CONTROLS.md#conditional-breakpoints--log-points) |
| **`readMemory` / `writeMemory`** | The DAP requests behind the memory view. An adapter without them cannot show or change memory. | [MEMORY.md](FEATURES/MEMORY.md#adapters) |

## Neovim

| Term | Meaning here | More |
| --- | --- | --- |
| **Virtual text** | Text drawn beside the code without being part of the file; `ui.virtual_text` sets up nvim-dap-virtual-text. | [UI.md](FEATURES/UI.md#nvim-dap-virtual-text-integration) |
| **Sign** | The mark in the sign column for a breakpoint or the stopped line. | [UI.md](FEATURES/UI.md#breakpoint--stopped-line-signs) |
| **Health check** | `:checkhealth wkddap`: dependencies, adapters and ignored options. | [health.md](health.md) |

## Tools and libraries

| Term | Meaning here | More |
| --- | --- | --- |
| **nvim-dap** | The DAP client this plugin is a configuration layer for. Required. | [nvim-dap](https://github.com/mfussenegger/nvim-dap) |
| **Mason** (mason.nvim) | Installer for adapters; its directory is searched and `auto_install` uses it. Installed separately. | [mason.nvim](https://github.com/williamboman/mason.nvim) |
| **terminal.nvim** | Optional; with `terminal.enable` the program being debugged runs in a named terminal of it. | [integrations.md](integrations.md#terminalnvim-debuggee-in-a-named-terminal) |
| **lib.nvim** | Shared base of the plugins of this family: command layer, notifications, file writes, progress. | [lib.nvim](https://github.com/WKDSteve/lib.nvim) |
| **ui.nvim** | Its `ui.kit` draws the input prompts, the process picker and the memory view, and its context menu shows the DAP entries. | [ui.nvim](https://github.com/WKDSteve/ui.nvim) |
| **testing.nvim** | Test runner of this family; runs the specs headless. | [testing.nvim](https://github.com/WKDSteve/testing.nvim) |
