---@module 'wkddap.health'
--- :checkhealth wkddap — environment, lib.nvim deps, adapters, externals.

local check_require = require("lib.nvim.health").check_require

local M = {}

---@internal
--- Whether an optional plugin is installed, asked without loading it: a `require` under lazy.nvim runs its
--- `config`, and a report must not start plugins.
---@param mod string
---@param repo string  the name lazy.nvim lists the plugin under
---@return boolean
local function installed(mod, repo)
  local ok, req = pcall(require, "lib.nvim.require")
  if ok and type(req.installed) == "function" then
    return req.installed(mod, { repo = repo })
  end
  return (pcall(require, mod))
end

function M.check()
  -- ── Core ────────────────────────────────────────────────────────────────
  vim.health.start("dap.nvim: core")
  if vim.fn.has("nvim-0.11") == 1 then
    vim.health.ok("Neovim >= 0.11")
  else
    vim.health.warn("Neovim 0.11+ recommended", { "Upgrade Neovim to 0.11+" })
  end

  local has_dap, dap = pcall(require, "dap")
  if has_dap then
    vim.health.ok("nvim-dap installed")
    -- nvim-dap carries no version number. `focus_frame` came with 0.4.0, after
    -- the counted steps (`5<leader>ds`) this plugin relies on it for.
    if type(dap.focus_frame) == "function" then
      vim.health.ok("nvim-dap 0.4.0 or newer (dap.focus_frame)")
    else
      vim.health.warn(
        "nvim-dap is older than 0.4.0 (no dap.focus_frame): counted steps (5<leader>ds) step once",
        { 'Update "mfussenegger/nvim-dap"' }
      )
    end
  else
    vim.health.error(
      "nvim-dap (mfussenegger/nvim-dap) not found — required dependency",
      { 'Install "mfussenegger/nvim-dap"' }
    )
  end

  if vim.g.loaded_wkddap then
    vim.health.ok("plugin loaded (vim.g.loaded_wkddap = " .. tostring(vim.g.loaded_wkddap) .. ")")
  else
    vim.health.info("plugin not yet initialized — call require('wkddap').setup()")
  end

  -- ── lib.nvim dependency ───────────────────────────────────────────────────
  vim.health.start("dap.nvim: lib.nvim")
  -- All of them are required unconditionally, with no pcall anywhere they are
  -- actually used (wkddap.core and friends) -- including inside the error
  -- path itself (wkddap.utils.notify wraps lib.nvim.notify), so lib.nvim
  -- absent means setup() fails outright, not a graceful per-feature
  -- degradation. "warn" was under-reporting a hard dependency.
  local advice = { 'Install "WKDSteve/lib.nvim"' }
  check_require("lib.nvim.notify", "notify", "error", advice)
  check_require("lib.nvim.cross", "cross (platform detection)", "error", advice)
  check_require("lib.nvim.normalize", "normalize (path helpers)", "error", advice)
  check_require(
    "lib.nvim.buffer.hold",
    "buffer.hold (breakpoint prompts)",
    "error",
    { 'Update "WKDSteve/lib.nvim"' }
  )
  -- Also hard: bindings/keymaps requires these bare. There is no
  -- vim.keymap.set fallback -- without them setup() installs no keymap at all
  -- and says so once, in a warning that has long scrolled by when the user
  -- gets here.
  check_require("lib.nvim.bindings.keymap", "bindings.keymap (default keymaps)", "error", advice)

  -- ── ui.nvim dependency ────────────────────────────────────────────────────
  vim.health.start("dap.nvim: ui.nvim")
  -- Required bare wherever a prompt or picker opens: the breakpoint
  -- condition/log-point prompts, the per-language executable prompts, the JS
  -- attach process picker, and the context-menu entries at module load.
  local ui_advice = { 'Install "WKDSteve/ui.nvim"' }
  check_require("ui.kit", "kit (prompts and pickers)", "error", ui_advice)
  check_require("ui.contextmenu", "contextmenu (menu entries)", "error", ui_advice)

  -- ── UI companions ─────────────────────────────────────────────────────────
  vim.health.start("dap.nvim: UI companions")
  local ui_opts = require("wkddap.config").get().ui or {}
  local provider_mod = require("wkddap.ui.provider")
  local preference = ui_opts.provider == nil and "dap-view" or ui_opts.provider
  local preference_ok = provider_mod.is_preference(preference)
  local has_view = pcall(require, "dap-view")
  local has_dapui = pcall(require, "dapui")

  if preference_ok then
    vim.health.info("ui.provider = " .. tostring(preference))
  else
    vim.health.warn(
      string.format(
        "ui.provider = %s is not a known value — 'dap-view' was used instead",
        vim.inspect(preference)
      ),
      { "Set ui.provider to 'dap-view', 'dap-ui', 'auto' or 'none'" }
    )
  end

  if has_view then
    vim.health.ok("nvim-dap-view installed (default panel UI)")
  else
    vim.health.info("nvim-dap-view not found (optional)")
  end

  if has_dapui then
    vim.health.ok("nvim-dap-ui installed (opt-in via ui.provider = 'dap-ui')")
  else
    vim.health.info("nvim-dap-ui not found (optional)")
  end

  local active = provider_mod.active()
  if active then
    vim.health.ok("active panel UI: " .. active)
    -- An unknown preference already degraded to the default above; only a
    -- valid one can have "fallen back" in the sense this warning describes.
    if preference_ok and preference ~= "auto" and preference ~= active then
      vim.health.warn(
        string.format("'%s' is not installed — fell back to '%s'", preference, active),
        { string.format("Install '%s', or set ui.provider = '%s'", preference, active) }
      )
    end
  elseif preference == "none" or not ui_opts.enable then
    vim.health.info("panel UI disabled by configuration")
  else
    vim.health.warn("no panel UI active", { "Install nvim-dap-view or nvim-dap-ui" })
  end

  if pcall(require, "nvim-dap-virtual-text") then
    vim.health.ok("nvim-dap-virtual-text installed")
  else
    vim.health.info("nvim-dap-virtual-text not found (optional)")
  end

  if pcall(require, "which-key") then
    vim.health.ok("which-key present (keymap group label)")
  else
    vim.health.info("which-key not installed (optional)")
  end

  if installed("terminal", "terminal.nvim") then
    vim.health.ok("terminal.nvim present (runInTerminal with terminal.enable)")
  else
    vim.health.info(
      "terminal.nvim not installed (optional): terminal.enable = true has no effect, runInTerminal requests are not opened in terminal.nvim"
    )
  end

  -- ── Language adapters ─────────────────────────────────────────────────────
  vim.health.start("dap.nvim: language adapters")
  local config = require("wkddap.config")
  local registry = require("wkddap.registry")

  for _, lang in ipairs(registry.available_languages()) do
    -- Resolve aliases (typescript -> javascript, cpp -> c, ...) before
    -- validating; adapter_binaries is keyed by the canonical name only.
    local actual_lang = config.language_aliases[lang] or lang
    local valid, err = config.validate_adapter(actual_lang)
    if valid then
      vim.health.ok(string.format("%s: adapter available", lang))
    else
      vim.health.info(string.format("%s: %s", lang, err))
    end
  end

  -- ── Enabled languages ──────────────────────────────────────────────────────
  vim.health.start("dap.nvim: configuration")
  local issues = config.issues()
  if #issues == 0 then
    vim.health.ok("every setup() option was recognised")
  end
  for _, issue in ipairs(issues) do
    vim.health.warn(issue, { "Fix the key in require('wkddap').setup({ ... })" })
  end

  local enabled = registry.enabled_languages()
  if #enabled > 0 then
    vim.health.ok(string.format("Enabled languages: %s", table.concat(enabled, ", ")))
  else
    vim.health.info("No languages enabled yet")
  end

  -- ── Registry ───────────────────────────────────────────────────────────────
  vim.health.start("dap.nvim: registry")
  local stats = registry.stats()
  vim.health.info(
    string.format(
      "available: %d, registered: %d, enabled: %d",
      stats.available,
      stats.registered,
      stats.enabled
    )
  )

  local valid, errors = registry.validate()
  if valid then
    vim.health.ok("all enabled adapters still valid")
  else
    for _, err in ipairs(errors) do
      vim.health.warn(err)
    end
  end

  -- ── composer route pre-flight ─────────────────────────────────────────────
  require("lib.nvim.bindings.usercmd.composer").checkhealth("Dap")
end

return M
