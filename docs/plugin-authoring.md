# Writing an Amber plugin

An Amber plugin is a GitHub repository containing a Lua 5.1 module that registers Rex actions and bindings. This guide covers what Amber expects from that repository. For the user-side spec options, see [configuration.md](configuration.md); for how loading works internally, see [architecture.md](architecture.md).

Amber's tests stub Rex. Check Rex APIs beyond `rex.action`, `rex.exec`, and `rex.log` against the current [Rex Lua reference](https://www.superlogical.com/rex/docs/reference/lua); `types/rex.lua` declares only the parts Amber and its examples use.

The [examples](../examples/README.md) are small, complete plugins to start from.

## Layout

```text
example-rex/
├── lua/
│   └── example_rex/
│       ├── init.lua      -- entry point: require("example_rex")
│       └── helper.lua    -- require("example_rex.helper")
└── README.md
```

- **Module tree.** Amber loads from `rex/lua/` if that directory exists, otherwise `lua/`. It never falls back to `lua/` when `rex/lua/` exists, so a repository that also ships code for another host (for example a Neovim plugin in `lua/`) puts its Rex code under `rex/lua/`. When neither `rex/lua/` nor `lua/` exists, Amber loads from `rex/`, so a single `rex/<main>.lua` file works as a plugin.
- **Entry point.** `main` names the module Amber requires. It defaults to the repository name with a trailing `.rex` removed. Dots map to directories, and Amber looks for `<main>.lua`, then `<main>/init.lua`. If your module name differs from the default, tell users to set `main`.
- **Submodules.** Put them under the `main` namespace. Amber's searcher only resolves `main` and its dotted descendants (`example_rex.helper`) from your module tree; your directory is on `package.path` only while your plugin loads (see [Block plugins](#block-plugins)), so do not rely on it for other names; they are left to the regular Lua searchers.
- **Unique names.** `package.loaded` and the module namespace are shared by every plugin and the user's config. Pick a distinctive `main`. Amber rejects two enabled plugins with the same `main`, and refuses to load a module that is already loaded from another source.
- **Subdirectories.** A monorepo can hold several plugins, each with its own `rex/lua/` or `lua/` tree inside a subdirectory. Users then declare `subdir` and must set `main`. See [Subdirectory plugins](configuration.md#subdirectory-plugins).

## The `setup` contract

The entry module returns a table with a `setup` function:

```lua
local M = {}

---@param opts table
---@param ctx? AmberPluginContext
function M.setup(opts, ctx)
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

- `opts` is the spec's `opts` table, `{}` when the user sets none. Handle missing fields and document defaults.
- `setup` runs on **every** config load, reload, and `rex config check`. Do not assume it runs once, and avoid side effects beyond registering configuration: no network, no installs, no writes the user did not ask for.
- Register actions and bindings in `setup`. Work that needs a live session or client belongs in action callbacks.
- Give every action a `title` and, when it does more than the title says, a `description`: `amber`'s actions view (`A` in the plugin window) lists what your plugin registered, with the description under the name. Give arguments types (`args = { plugin = "string?" }`) so the window can show their signature.
- `setup` is optional. A module that registers its actions at the top level and returns nothing (or a table without `setup`) is loaded by `require` alone, which also runs on every config load. Such a plugin cannot receive `opts` or `ctx`; Amber warns when a user sets `opts` for it. Actions it registers at the top level are not listed in the window's actions view, which records what `setup` registers.

- Errors raised by `require` or `setup` are caught and logged. That plugin's status becomes `error`, and Amber moves on to the next plugin.
- `setup` is skipped while a declared `build` has not succeeded for the locked commit (status `unbuilt`).

### Context

`setup` receives a second argument, `ctx`, so a plugin can find its own files without paths substituted at install time:

| Field | Meaning |
| --- | --- |
| `ctx.name` | Plugin identity, `owner/repo` or `owner/repo@subdir`. |
| `ctx.dir` | Checkout directory. |
| `ctx.module_dir` | Directory the module tree resolves from; differs from `dir` for `subdir` plugins. |
| `ctx.commit` | Commit recorded in the lockfile, or `nil` (for example a local `path` plugin). |
| `ctx.data_dir` | State directory `$XDG_STATE_HOME/rex/amber/<owner>/<repo>` (default `~/.local/state`). Amber names it but never creates it. |

Plugins that ignore `ctx` keep working. Treat `ctx` as optional in your own tests. Amber does not tell a plugin where the `rex` binary is.

### Editor types

`AmberPluginContext` is declared in Amber's `types/amber.lua`, not in your repository, so the Lua Language Server reports `Undefined type or alias` until you point it at Amber's types. Add a `.luarc.json` to the plugin repository:

```json
{
  "runtime.version": "Lua 5.1",
  "workspace.library": ["~/.local/share/rex/amber/types"],
  "diagnostics.globals": ["rex"]
}
```

Use the directory Amber was installed to plus `/types`: `~/.local/share/rex/amber` with the install script, or `$(brew --prefix)/opt/amber-rex/libexec` with Homebrew. Then annotate `setup`; the type is not inferred without the annotation:

```lua
---@param opts table
---@param ctx? AmberPluginContext
function M.setup(opts, ctx)
  if ctx then
    local state = ctx.data_dir -- string?
  end
end
```

The same library also declares `AmberPluginSpec` and `AmberBuildContext`, and `types/rex.lua` covers the part of the `rex` global that Amber uses. Mark `ctx` optional (`ctx?`) and check it before use: it is `nil` when your tests call `setup` directly, and `commit` and `data_dir` are optional fields.

This was checked with `lua-language-server` 3.19.2 in `--check` mode, where both an absolute path and a `~/` path resolved the type. Completion inside a particular editor was not tested.

The library path is machine-specific, so contributors or CI without Amber installed still get `Undefined type or alias`. Either install Amber there, or copy the `AmberPluginContext` class into a `---@meta` file in your repository and keep it in sync with Amber yourself.

## Running on the Rex server

- Plugin code runs in the Rex server process, not on the client. Do not assume client-side files or Neovim APIs.
- `os.execute` and `io.popen` are unavailable. Run subprocesses with `rex.exec` and an argument array, and check both the start error and the exit status.
- Rex actions have a short deadline. Keep callbacks fast.
- Plugins are trusted code with the server's privileges. Amber does not sandbox them.

## Block plugins

Rex 1.1 can run custom block types written in Lua. The API (`rex.plugin`, `rex.block_type`, `rex.tui`) is experimental and not in the Rex reference yet, so expect it to change. Declare the block's module from `setup`:

```lua
function M.setup(opts)
  if rex.plugin then -- missing before Rex 1.1
    rex.plugin({
      name = "alice.example-rex",
      module = "example_rex.block",
      settings = { greeting = opts.greeting or "Hello!" },
    })
  end
end
```

`lua/example_rex/block.lua`:

```lua
local settings = rex.settings

rex.block_type({
  name = "alice.example-rex.main",
  title = "Example",
  draw = function(self, frame)
    frame:print(1, 1, settings.greeting)
  end,
})
```

- Rex looks `module` up in `package.path`, so Amber appends your module tree to it while your plugin loads and removes it afterwards. Call `rex.plugin` from `setup` or at the top level of `main`, not from a callback. The user's config directory is searched first, which is one more reason for a distinctive `main`.
- The block runs in its own process, without Amber: no `opts`, no `ctx`, no variables shared with `setup`. Pass what it needs in `settings`, which takes tables, strings, finite numbers, and booleans. It can `require` other modules from your module tree.
- Rex gives every block some methods of its own, such as `reset` and `resize`, and does not declare a block type that reuses one of those names. `rex config check` does not run the block, so check `rex block types` and the server log too.
- `name` is shared by every plugin. Rex ignores a second entry with the same name and `rex config check` warns about it, so use `owner.repo`.

The [countdown example](../examples/README.md) is a full block with keys, methods, a timer, and saved state.

## Build steps

If the plugin needs work after checkout, such as compiling a helper, document a `build` value for users to put in their spec instead of shipping an install script:

```lua
{ "alice/example-rex", main = "example_rex", build = "make release" }
```

A build can be a shell command, a list of commands, or a function; [configuration.md](configuration.md#build-steps) has the full rules. For authors, the important ones:

- It runs on install and on update when the locked commit changed. Shell steps run in the `amber` command, up to 30 minutes each; a build with a Lua function step runs entirely inside a Rex action, within a roughly 23-second budget. Prefer shell steps for anything slow.
- Shell steps run in `module_dir` with `AMBER_PLUGIN_NAME`, `AMBER_PLUGIN_DIR`, `AMBER_PLUGIN_MODULE_DIR`, `AMBER_PLUGIN_DATA_DIR`, `AMBER_PREFIX`, and `AMBER_BIN_DIR` set. Install programs into the shared prefix (for example `cargo install --path . --root "$AMBER_PREFIX"`); users put `$AMBER_BIN_DIR` on PATH once.
- Keep output out of Git's way: list generated files in `.gitignore` or write them to the data directory. `amber update` and `amber restore` refuse checkouts with untracked or modified files.
- `setup` is not called until the build has succeeded for the locked commit.

## Background processes

Amber manages files, not processes: it has no service support and does not write launchd or systemd units. A plugin that needs a long-running watcher starts it itself. Amber's tests do not exercise this, so verify against the Rex reference and a live Rex:

- `rex.on` and `rex.every` are documented as script-only, so the watcher is a Lua script run with `rex do`, not code in `setup`.
- `rex.exec.start` with `detach = true` starts a process that outlives the config load. Resolve the script path from `ctx.dir` and keep state in `ctx.data_dir`.
- `setup` runs on every config load, reload, and check. Make the script exit when another instance is already running (for example by labeling its client connection and checking for the label), and decide whether a config check should start it at all.
- Amber does not stop the process on update or removal; handle restarts in the plugin.

## Documenting installation

Give users a declaration that matches the published repository and module name:

```lua
amber.setup({
  plugins = {
    { "alice/example-rex", main = "example_rex", opts = { message = "Hello!" } },
  },
})
```

Then tell them to install explicitly, since config load never installs:

```sh
amber install alice/example-rex
```

`amber install` reloads the Rex config when it is done, so the plugin loads right away.

Document your options and defaults, the actions you register, and any key bindings users must add themselves. Do not promise features Amber lacks, such as dependency resolution or lazy loading. If you tag releases as `vX.Y.Z` or `X.Y.Z`, users can pin with `version = "^1.2.0"`.

## Developing and testing

Point a spec at a local checkout while developing:

```lua
{ "alice/example-rex", main = "example_rex", path = "/absolute/path/to/example-rex" }
```

Local `path` plugins are never installed, updated, locked, or built; run any build step yourself. Edit, then `rex config reload`.

- Unit-test the entry point, submodule resolution, option defaults and overrides, and repeated `setup` calls with stubbed Rex APIs. Stubs cannot prove live Rex behavior.
- When Rex is available, run `rex config check` against a temporary configuration that uses the absolute local path, so your real config is not touched.
- Use `amber ls` or `amber doctor` to see load status and errors; failures also go to the Rex log.

## Agent skill

The same guidance is packaged as an agent skill:

```sh
npx skills add rawnly/amber --skill rex-plugin-authoring
```
