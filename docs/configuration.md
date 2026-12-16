# Configuration

Amber is configured in your Rex config with one `amber.setup` call. For the CLI commands and plugin window, see [Using Amber](window.md); for plugin authoring, see [plugin-authoring.md](plugin-authoring.md).

```lua
local amber = dofile(os.getenv("HOME") .. "/.local/share/rex/amber/amber.lua")

amber.setup({
  plugins = {
    { "rawnly/smart-splits-backend-rex", main = "smart-splits-rex", opts = { resize_amount = 3 } },
  },
})
```

That path is for the install script. With Homebrew, load the `dofile` path from `brew info amber-rex` instead: normally `/opt/homebrew/opt/amber-rex/libexec/amber.lua` on Apple Silicon or `/usr/local/opt/amber-rex/libexec/amber.lua` on Intel.

A plugin is `"owner/repo"` or a table whose first element is that name. Unknown options are rejected.

| Option | Default | Meaning |
| --- | --- | --- |
| `main` | repo name without trailing `.rex` | Lua module to `require`. Dots map to directories. |
| `opts` | `{}` | Table passed to `setup`. |
| `version` | default branch | Tag, commit, branch, `^1.2.3`, or `~1.2.3`. Not allowed with `path`. |
| `path` | none | Absolute path to a local checkout (`~/` expands to `$HOME`). Never installed, updated, or locked. |
| `enabled` | `true` | `false` skips loading and rejects commands for it. |
| `subdir` | none | Repository subdirectory to load from; requires `main`. See [Subdirectory plugins](#subdirectory-plugins). |
| `build` | none | Command, function, or list run after install or update. See [Build steps](#build-steps). Not allowed with `path`. |

Options for `amber.setup` itself:

| Option | Default | Meaning |
| --- | --- | --- |
| `root` | `$XDG_DATA_HOME/rex/plugins`, else `~/.local/share/rex/plugins` | Absolute install directory (`~/` expands to `$HOME`). Plugins go in `<root>/<owner>/<repo>`. |
| `cli` | `<Amber directory>/bin/amber` | Absolute path to the `amber` command the Rex actions open (`~/` expands to `$HOME`). |
| `lockfile` | `amber-lock.json` next to `$REX_CONFIG`, else `$XDG_CONFIG_HOME/rex/amber-lock.json`, else `~/.config/rex/amber-lock.json` | Absolute file path on the server (`~/` expands to `$HOME`). |
| `plugins` | `{}` | Ordered list of specs. Plugins load in this order. An entry `{ import = "plugins" }` loads specs from files; see [Importing from files](#importing-from-files). |
| `actions` | `{}` | List of `{ import = "actions" }` entries that load Rex actions from files, after the plugins. |
| `auto_update` | `true` | On opening the plugin window, check plugins and Amber for updates in the background. Changes nothing. |
| `native_notifications` | `{ enabled = false }` | Send one OSC 9 notification when that check finds updates; Rex shows it while Terminal notifications is on. |

Only `~` and `~/…` expand, using the Rex server's `$HOME`; `~user` does not.

Invalid specs, duplicate plugins, duplicate enabled `main` names, and duplicate install locations are logged and skipped. A duplicate install location is rejected for every non-local spec, even when one of the entries is disabled.

For development, point `path` at a local checkout:

```lua
{ "rawnly/smart-splits-backend-rex", path = "/absolute/path/to/smart-splits-backend-rex", main = "smart-splits-rex" }
```

## Versions and lockfile

```lua
{ "alice/rex-projects", version = "v1.2.0" },    -- exact tag, commit, or branch
{ "bob/rex-workspaces", version = "^1.2.0" },    -- highest stable 1.x.y tag
{ "carol/rex-tools", version = "~1.2.0" },       -- highest stable 1.2.x tag
```

- `^` and `~` need three numeric parts. They match `1.2.3` and `v1.2.3` tags. Prereleases and wildcards are not supported.
- Tags win over branches of the same name. Branches resolve to `origin/<branch>`.
- Changing `version` does not move an existing checkout. Run `amber update`.

The lockfile records exact commits, plus a `built` commit for plugins with a build step. It is authoritative: `amber install` and `amber restore` use it until you run `amber update`.

- Install never replaces an existing entry. Unrelated entries are kept; only `amber clean --lock` prunes entries of undeclared plugins.
- Config load only reads the lockfile to warn about drift.
- A malformed lockfile makes commands fail; Amber never overwrites it.

## Importing from files

Like lazy.nvim's `import`, you can keep plugin specs and Rex actions in their own files instead of listing them in one table:

```lua
amber.setup({
  plugins = {
    "alice/rex-projects",
    { import = "plugins" },          -- every <config dir>/plugins/*.lua
  },
  actions = {
    { import = "actions" },          -- every <config dir>/actions/*.lua
    { import = "actions.commands" }, -- every <config dir>/actions/commands/*.lua
  },
})
```

- An import is a module-style name (dots map to directories) relative to the directory of `$REX_CONFIG`, else `$XDG_CONFIG_HOME/rex`, else `~/.config/rex`, or an absolute directory (`~/` expands to `$HOME`). It is not recursive.
- Files load in filename order, after Amber lists the directory with `ls`. Files whose name starts with `_` are skipped, so you can keep helpers there and `require` them.
- A plugin file returns one spec or a list of specs. Imported specs go where the import entry is and follow the usual rules.
- An action file returns nothing (it called `rex.action` itself), a list of action definitions, or `{ category = "Git", actions = { ... } }`. The category is applied to actions that do not set their own. Actions load after all plugins.
- Each file runs in its own protected call. A broken file is logged as `amber: <path>: <error>` and the other files still load. An import entry takes only the `import` field, and goes inside the list: `plugins = { { import = "plugins" } }`. A `plugins` or `actions` value that is not a list, such as `plugins = { import = "plugins" }`, is logged as an error and ignored.

For example, with this layout next to your Rex config:

```text
plugins/
  git.lua
  workspaces.lua
actions/
  _helpers.lua      -- skipped: names starting with _ are not loaded
  hello.lua
  git.lua
```

`plugins/git.lua` returns a list of specs:

```lua
---@type (string|AmberPluginSpec)[]
local specs = {
  "alice/rex-projects",
  { "carol/rex-tools", version = "~1.2.0" },
}

return specs
```

`plugins/workspaces.lua` returns a single spec:

```lua
---@type AmberPluginSpec
local spec = { "bob/rex-workspaces", version = "^1.2.0", opts = { open_last = true } }

return spec
```

`actions/hello.lua` registers its action itself and returns nothing:

```lua
rex.action({
  name = "hello",
  title = "Hello",
  run = function()
    return { message = "Hello!" }
  end,
})
```

`actions/git.lua` returns a category and a list of action definitions:

```lua
---@type RexAction[]
local actions = {
  {
    name = "git_hello",
    title = "Git: Hello",
    run = function()
      return { message = "Hello from Git" }
    end,
  },
}

return { category = "Git", actions = actions }
```

A plain list (`return actions`) works too, without a category.

## Scaling a config

A small entry list plus imports keeps `amber.lua` readable even when the config has several plugins and dozens of actions. For example, a config with actions split by area and tool:

```text
~/.config/rex/
├── amber.lua
├── keys.lua
├── actions/
│   ├── almost-zoom.lua
│   ├── broadcast.lua
│   ├── edit-scrollback.lua
│   ├── layout-assisted-editing.lua
│   ├── popup.lua
│   ├── quick-open.lua
│   └── commands/
│       ├── _command.lua      -- helper: skipped because of the leading _
│       ├── aws.lua
│       ├── font-size.lua
│       ├── git.lua
│       ├── github.lua
│       ├── mise.lua
│       └── workspace.lua
└── lib/
    └── pane.lua              -- shared Lua helper, require("lib.pane")
```

```lua
---@type AmberConfig
local config = {
  plugins = {
    { "rtuszik/sex", opts = { host = "layer" } },
    { "rawnly/smart-splits-backend-rex", main = "smart-splits-rex", opts = { resize_amount = 3 } },
    { "DeepanshuMishraa/leaf", main = "leaf", build = [[LEAF_VERSION=$(awk -F'"' '/^version/ {print $2; exit}' Cargo.toml) sh site/public/install.sh]] },
    { "xuorig/orbital", build = "cargo install --path .", version = "main" },
  },
  actions = {
    { import = "actions" },          -- ~/.config/rex/actions/*.lua
    { import = "actions.commands" }, -- ~/.config/rex/actions/commands/*.lua
  },
}

amber.setup(config)
```

- Imports are not recursive: `actions` loads only the top level and `actions.commands` loads the nested folder. Adding a file to either folder needs no edit to `amber.lua`; reload Rex to load it.
- An action file can register itself (like `actions/quick-open.lua` calling `rex.action`) or return a category and action list (like `actions/commands/git.lua` below). Categories keep the command palette grouped: Git, GitHub, AWS, Tasks, Workspace, UI.
- Files starting with `_`, such as `commands/_command.lua`, are skipped so they can hold helpers and shared code. Files that need a Lua module can `require` one from `lib/`.
- Each file runs in its own protected call. A broken file is logged and skipped; the rest of the config still loads.
- Actions load after plugins, and the actions view (`A` in the plugin window) lists every source separately, so a large config stays inspectable.

`actions/commands/git.lua` returns an action set:

```lua
---@type config.ActionSet
return {
  category = "Git",
  actions = {
    {
      title = "New Branch",
      name = "git_branch_new",
      args = { name = "string?" },
      run = function(ctx, args)
        local name = args.name or rex.ui.input({ title = "New branch", confirm = "Create branch" })
        if not name then
          return
        end
        rex.block.call("com.superlogical.terminal", "write", { data = "git switch -c " .. name .. "\r" })
      end,
    },
  },
}
```

When the plugin list itself grows, split specs the same way with a `plugins` import. Each file returns one spec or a list:

```lua
-- ~/.config/rex/plugins/git.lua
---@type (string|AmberPluginSpec)[]
return {
  "alice/rex-projects",
  { "bob/rex-workspaces", version = "^1.2.0" },
}
```

```lua
amber.setup({
  plugins = {
    { import = "plugins" }, -- ~/.config/rex/plugins/*.lua
  },
  actions = {
    { import = "actions" },
    { import = "actions.commands" },
  },
})
```

Key bindings stay in `keys.lua` and refer to action names, so adding an action file does not require editing the config entry point.

## Build steps

Some plugins need work after checkout, such as compiling a helper:

```lua
{ "alice/rex-fast", build = "make release" },                 -- shell command
{ "alice/rex-fast", build = { "make deps", "make release" } }, -- steps run in order
{
  "alice/rex-fast",
  build = function(ctx)
    return ctx.exec({ "make", "release" })
  end,
},
```

- **When it runs**: `install`, `update`, and `restore` build when the locked commit differs from the `built` commit in the lockfile. `amber build` forces it.
- **Held back**: until a build has run for the locked commit, Amber does not call the plugin's `setup` and reports `unbuilt`. Adding `build` to an existing plugin therefore needs one `amber build`.
- **Keep output out of Git's way**: `restore` and `update` refuse checkouts with untracked or modified files. List generated files in the plugin's `.gitignore` or write them to `data_dir`.
- **Binaries**: every build gets one shared install prefix, `<root>/.amber` (`$AMBER_PREFIX`), and its `bin/` directory (`$AMBER_BIN_DIR`, created before the build). Install a plugin's program there and add that directory to your `PATH` once, in a file your login shell reads, since Rex starts programs with the login shell's environment:

  ```lua
  { "alice/rex-lens", build = 'cargo install --locked --path . --root "$AMBER_PREFIX"' },
  ```

  ```sh
  eval "$(amber init zsh)"   # in ~/.zprofile (bash: ~/.bash_profile); fish: amber init fish | source in config.fish
  ```

  Plugins share the directory, so a program installed under the same name by two plugins overwrites the other. Amber does not remove binaries when a plugin is removed, and `amber clean` leaves the directory alone.

> [!WARNING]
> Build commands are trusted code with the Rex server's privileges, like plugin Lua. Read them before installing.

<details>
<summary>Build step details</summary>

- A string runs as `sh -c <string>` in the plugin directory (`module_dir` for `subdir` plugins). Its environment has `AMBER_PLUGIN_NAME`, `AMBER_PLUGIN_DIR` (the checkout), `AMBER_PLUGIN_MODULE_DIR`, `AMBER_PLUGIN_DATA_DIR`, `AMBER_PREFIX`, and `AMBER_BIN_DIR`. Its output shows in the plugin window.
- A function receives `{ name, dir, module_dir, data_dir, prefix, bin_dir, commit, exec }`. `exec(argv, opts)` runs a command in `module_dir` within the remaining action time; `opts.env` adds to the variables above instead of replacing them. The step fails if the function raises an error, returns `false`, or returns `nil` and a message.
- Functions can only run inside Rex, so a plugin with any function step builds entirely through the `amber` action's `build` operation, within its roughly 23-second budget. Shell-only builds run in the `amber` command with a 30-minute limit per step.
- `build = false` disables the step. Local `path` plugins cannot have one: Amber never runs anything for them.
- A build always targets the locked commit. If the checkout has moved away from it, the build is refused; run `amber restore` first. `amber build` needs a lock entry, so run `amber install` first if the lockfile was removed.
- A failed build still records the checkout in the lockfile and leaves the plugin unbuilt. Fix the cause and run `amber build`.
- If the lockfile cannot be read, Amber cannot tell whether a build ran and does not hold plugins back.
- The build runs without holding the lockfile guard, so other Amber commands are not blocked by it. If the lock entry changes while it runs, the result is not recorded and `amber build` must run again.

</details>

## Subdirectory plugins

One repository can carry several plugins. Set `subdir` to the path each plugin loads from, relative to the repository root. `main` is required because the repository-name default cannot resolve inside a subdirectory.

```lua
--- The monorepo plugins for this host, each loading from its own directory.
---@type AmberPluginSpec[]
local subdir_plugins = {
  { "me/menu-rex-extensions", subdir = "panes/roadmap", main = "agent-roadmap" },
  { "me/menu-rex-extensions", subdir = "panes/typing", main = "key-strip", version = "^1.2.0" },
}

amber.setup({
  root = "/absolute/path/to/plugins",
  plugins = subdir_plugins,
})
```

<details>
<summary>Subdirectory details</summary>

- Identity: name, lockfile key, status, and per-plugin targets (`amber update me/repo@subdir`) are `me/repo@subdir`.
- Installs: each entry gets its own full clone under `<root>/<owner>/<repo>--<subdir>` (with `/` and other symbols mapped to `-`). Two subdirs of one repo can sit on different commits or versions. If two entries (or one entry and a plain repository) resolve to the same directory, setup reports a duplicate location, whether the entries are enabled or disabled, so a disabled checkout never stands in for an enabled plugin.
- Modules resolve inside the subdirectory's own `rex/lua` (`lua/` fallback), so two subdir plugins are only isolated by the searcher's main-namespace scope, not by anything stronger. A missing subdirectory in an existing checkout reports a `missing` load status naming the subdir; a checkout that was never installed keeps the plain missing-module warning.
- `path` combines with `subdir`: local checkout plus module offset.

</details>

## Editor completion

Unverified: not yet tested in an editor. Add a `.luarc.json` to your Rex config directory, with your home directory in place of `/home/you`:

```json
{
  "runtime.version": "Lua 5.1",
  "workspace.library": ["/home/you/.local/share/rex/amber/types"],
  "diagnostics.globals": ["rex"]
}
```

Annotate the result of `dofile` with `---@type AmberModule`. `types/rex.lua` covers only the Rex API Amber uses. With Homebrew, point `workspace.library` at its libexec directory (`/opt/homebrew/opt/amber-rex/libexec/types` on Apple Silicon) instead.

Plugin authors who want to type the `ctx` argument of `setup` as `AmberPluginContext` should see [Editor types](plugin-authoring.md#editor-types).
