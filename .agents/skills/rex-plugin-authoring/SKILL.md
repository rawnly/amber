---
name: rex-plugin-authoring
description: Build, adapt, test, or review Lua plugins for Amber. Use when creating a Rex plugin, adding Rex support to an existing repository, or diagnosing Amber plugin loading and setup.
---

# Authoring Amber plugins

Build for Lua 5.1 and the Rex server environment. Check the target repository's instructions and current Rex API documentation before using APIs beyond the example below; Amber's bundled `types/rex.lua` is only a partial API declaration. Do not assume Neovim APIs or that client-side files are available on the Rex server.

## Module layout and contract

1. Choose a unique Lua module namespace. Amber defaults `main` to the repository name, with a trailing `.rex` removed; tell users to set `main` explicitly when the entry point differs.
2. Place the entry point at `lua/<main>.lua` or `lua/<main>/init.lua`, replacing dots in `main` with directory separators. For a repository with separate Rex code, use the equivalent path under `rex/lua/`. If `rex/lua/` exists, Amber exclusively uses it and never falls back to `lua/`. When neither exists, Amber loads from `rex/` (for example a single `rex/<main>.lua`).
3. Return a table with a `setup(opts, ctx)` function. Amber calls it with the plugin spec's `opts` table (empty by default) and a context table on every config load, reload, and config check. `ctx` has `name`, `dir`, `module_dir`, `commit` (the locked commit, possibly `nil`), and `data_dir` (a state directory Amber names but does not create). Resolve paths from `ctx` rather than substituting them at install time, and tolerate `ctx` being absent in tests. Metadata is optional. Handle missing option fields, document defaults, and do not rely on setup running only once.
4. Put plugin-owned submodules beneath the main namespace, e.g. `require("example_rex.helper")` at `lua/example_rex/helper.lua`. Amber's searcher is scoped to `main` and its dotted descendants; the module tree is on `package.path` only while the plugin loads, so that `rex.plugin` can find block modules. Amber does not resolve dependencies. Lua's `package.loaded` and module names are shared, so avoid collisions.

Minimal `lua/example_rex/init.lua`:

```lua
local M = {}

function M.setup(opts)
  local message = opts.message or "Hello!"
  rex.action({
    name = "example_hello",
    title = "Example: Hello",
    run = function()
      return { message = message }
    end,
  })
end

return M
```

Register actions and bindings during setup; defer operations that require a live session or client to callbacks. Config checks execute setup too, so avoid runtime, network, and filesystem side effects during setup beyond configuration. Plugins are trusted code, not sandboxed. For subprocesses use `rex.exec` with an argument array, check startup errors and nonzero exit status, and respect action deadlines; `os.execute` and `io.popen` are unavailable in Rex.

## Block plugins

For a custom block type (Rex 1.1, experimental), call `rex.plugin({ name = "owner.repo", module = "example_rex.block", settings = {...} })` from `setup`, guarded by `if rex.plugin then`, and declare the block in that module with `rex.block_type`. It runs in a separate process without `opts` or `ctx`; pass plain data through `settings` and read it as `rex.settings`. See `docs/plugin-authoring.md` and `examples/countdown` in the Amber repository.

## Build steps and background processes

If the plugin needs work after checkout, document a `build` option for the Amber spec (a shell command, a function, or a list; see the README) rather than an install script. It runs on install and update; shell steps run in the `amber` command, while a build with any Lua function step runs inside a Rex action with a roughly 23-second budget, so prefer shell steps for slow work. Amber holds back `setup` until it has succeeded. Put build output in `.gitignore` or under `data_dir` (`AMBER_PLUGIN_DATA_DIR` for shell steps): untracked files make `amber restore` and `amber update` refuse the checkout. A plugin that ships a program installs it into the shared `$AMBER_PREFIX` (binaries in `$AMBER_BIN_DIR`, which users put on PATH), for example `cargo install --locked --path . --root "$AMBER_PREFIX"`; pick a distinctive program name, since every plugin shares that directory.

Amber has no service management and does not know where the `rex` binary is. For a long-running watcher, check the current Rex Lua reference, start it from `setup` with a detached `rex.exec.start`, resolve its script path from `ctx.dir`, keep state in `ctx.data_dir`, and make it exit when another instance is already running, because `setup` runs on every config load and check. State what you verified against a live Rex.

## Document installation

Give users an Amber declaration matching the actual published repository and module name, for example:

```lua
amber.setup({
  plugins = {
    { "alice/example-rex", main = "example_rex", opts = { message = "Hello!" } },
  },
})
```

For development, add `path = "/absolute/path/to/example-rex"` to that spec. Local paths are server-side and externally managed; Amber does not install or update them, and `version` cannot be combined with `path`. Managed repositories must be published to GitHub before a fresh install can fetch them. Amber never installs during config load or `rex config check`: after loading the config, run `amber install` (it reloads the Rex config when done). Installs record exact commits in `amber-lock.json` and honor existing lock entries; `amber update` advances them and `amber restore` restores them. The `amber_*` Rex actions open the same command in a floating pane. Do not promise dependency resolution, lazy loading, or other features Amber does not provide.

## Verify

- Test the entry point and nested module resolution, option defaults and overrides, and registration on repeated setup/config loads. Stub Rex APIs for unit tests, and state what stubs cannot prove.
- When Rex is available, run `rex config check` with a temporary configuration using an absolute local plugin path; test live-session behavior separately where feasible. Avoid modifying the user's active config or triggering network installs unintentionally.
- Check the plugin's documented module name and layout against the actual files. Explain how to call any public API with `require(main)` and document options, actions, and limitations. Report checks performed and any live Rex behavior not verified.
