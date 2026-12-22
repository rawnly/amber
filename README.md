<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/brand/readme-header-dark.png">
    <source media="(prefers-color-scheme: light)" srcset="assets/brand/readme-header-light.png">
    <img src="assets/brand/readme-header-light.png" alt="Amber">
  </picture>
</p>

<p align="center">
  A plugin manager for <a href="https://www.superlogical.com/rex">Rex</a>, in the style of lazy.nvim.<br>
  <em>Plugins and versions stay locked, like insects in amber.</em>
</p>

<h4 align="center">
  <a href="#-install">Install</a>
  ·
  <a href="#-quick-start">Quick start</a>
  ·
  <a href="#-configuration">Configure</a>
  ·
  <a href="docs/plugin-authoring.md">Write a plugin</a>
</h4>

<p align="center">
  <a href="https://github.com/rawnly/amber/actions/workflows/ci.yml"><img alt="CI" src="https://img.shields.io/github/actions/workflow/status/rawnly/amber/ci.yml?style=for-the-badge&label=CI&color=a6da95&labelColor=302D41"></a>
  <a href="https://github.com/rawnly/amber/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/rawnly/amber?style=for-the-badge&include_prerelease&sort=semver&color=C9CBFF&labelColor=302D41"></a>
  <a href="https://github.com/rawnly/amber/pulse"><img alt="Last commit" src="https://img.shields.io/github/last-commit/rawnly/amber?style=for-the-badge&color=8bd5ca&labelColor=302D41"></a>
  <a href="LICENSE"><img alt="License" src="https://img.shields.io/github/license/rawnly/amber?style=for-the-badge&color=ee999f&labelColor=302D41"></a>
</p>

<p align="center">
  <img src="assets/plugin-window.png" alt="The Amber plugin window in a Rex floating pane, listing installed and local plugins with their commits and branches">
</p>

**Amber** installs GitHub Lua plugins on the machine running the Rex server and loads them from your Rex config. Nothing installs behind your back: config load only loads, `amber install` installs.

## ✨ Features

- 📝 **Lua specs**: declare plugins in your Rex config, like lazy.nvim.
- 🔒 **Reproducible**: semver versions and a lockfile, `amber-lock.json`, that is safe to commit.
- 🛠 **Build steps**: run a shell command or a Lua function after install or update.
- 💻 **Plugin window**: the `amber` command shows a lazy.nvim-style window, which Rex actions open in a floating pane.
- 📁 **Monorepos**: load several plugins from subdirectories of one repository.
- 🤖 **Agent skill** for writing Amber plugins.

## 📋 Requirements

- macOS or Linux, on the machine running the Rex server
- Git and a POSIX shell

## 📦 Install

#### Via [Homebrew](https://brew.sh)

```sh
brew tap rawnly/amber https://github.com/rawnly/amber
brew trust rawnly/amber
brew install amber-rex
```

#### Via the installer

```sh
curl -fsSL https://raw.githubusercontent.com/rawnly/amber/main/install.sh | sh
```

<details>
<summary>Homebrew notes</summary>

- Recent Homebrew versions refuse formulae from a tap you have not trusted, hence `brew trust`.
- The formula is named `amber-rex` because Homebrew's own `amber` formula (a Crystal framework) also installs an `amber` command, and the two conflict.
- The install prints the line to put in your Rex config (also shown by `brew info amber-rex`). Use the absolute path it prints, usually `/opt/homebrew/opt/amber-rex/libexec/amber.lua` on Apple Silicon or `/usr/local/opt/amber-rex/libexec/amber.lua` on Intel with Homebrew. It does not change when you upgrade.
- Homebrew puts `amber` on your `PATH`. Update with `brew upgrade amber-rex`.

</details>

<details>
<summary>Installer notes</summary>

- It clones Amber to `~/.local/share/rex/amber` and downloads the `amber` command for your platform from the latest release into its `bin/`. It checks the SHA-256 checksum and moves the checkout to the matching release tag.
- Without a release for your platform, it says so; build the command with `mise run cli:build` in that directory.
- From a terminal, it asks you to confirm the directory. Answer `n` (or start with a directory that already exists) to type another absolute path; `~/` is expanded. Without a terminal (output redirected or no `/dev/tty`), it installs to the default without asking.
- Set `AMBER_INSTALL_DIR=/absolute/path` to change the default.
- It does not touch your Rex config and refuses to overwrite an existing directory.
- To inspect it first, download `install.sh` and run `sh install.sh`.

</details>

> [!TIP]
> The installer puts the command at `~/.local/share/rex/amber/bin/amber`. Add that directory to your `PATH` to type just `amber`.

## 🚀 Quick start

Add Amber to your Rex config (`~/.config/rex/init.lua` by default). With Homebrew, copy the `dofile` line `brew info amber-rex` prints; on Apple Silicon it is:

```lua
local amber = dofile("/opt/homebrew/opt/amber-rex/libexec/amber.lua")
```

With the installer it is:

```lua
local amber = dofile(os.getenv("HOME") .. "/.local/share/rex/amber/amber.lua")
```

Then add your plugins:

```lua
amber.setup({
  plugins = {
    { "rawnly/smart-splits-backend-rex", main = "smart-splits-rex", opts = { resize_amount = 3 } },
  },
})
```

Then reload once so Rex loads Amber, and install:

```sh
rex config reload
amber install
```

`amber install` clones the plugins, records them in the lockfile, and reloads Rex so they load.

> [!NOTE]
> Config load and `rex config check` never install anything. Run `amber install` after adding a plugin.

This example registers the Rex actions of [smart-splits-backend-rex](https://github.com/rawnly/smart-splits-backend-rex). It adds no key bindings. For Neovim you also need its Neovim plugin; see its README.

## 💻 Usage

```sh
amber                          # open the plugin window
amber install                  # clone missing plugins
amber update owner/repo        # update one plugin
amber outdated                 # see what an update would change
amber list --json              # plugin state for scripts
amber doctor                   # check that everything is wired up
```

On a terminal, `install`, `update`, `restore`, `build`, and `outdated` open the plugin window and start right away; piped or with `--plain`, they print one line per plugin and exit nonzero if any plugin failed. Commands reload Rex after changing anything.

See [Using Amber](docs/window.md) for every command and flag, the plugin window and its key bindings, Rex actions, Program Status, and the automatic update check.

## 🔧 Configuration

A plugin is `"owner/repo"` or a table whose first element is that name; unknown options are rejected. `amber.setup` accepts `root`, `cli`, `lockfile`, `auto_update`, `native_notifications`, `plugins`, and `actions`.

```lua
amber.setup({
  auto_update = true,
  native_notifications = { enabled = false },
  plugins = {
    { "alice/rex-projects", version = "^1.2.0", opts = { open_last = true } },
  },
})
```

See [Configuration](docs/configuration.md) for all spec and setup options, versions and the lockfile, imports, build steps, subdirectory plugins, and editor completion. For an example of splitting a config across action and plugin directories, see [Scaling a config](docs/configuration.md#scaling-a-config).

## 🔄 Updating Amber

With Homebrew, run `brew upgrade amber-rex`; `amber self-update` refuses to run on a Homebrew install. Otherwise:

```sh
amber self-update            # or --check to only look
```

This downloads the latest release of the `amber` command, verifies its checksum, replaces the binary, checks out the matching release tag in the library directory (the parent of `bin/`, or `--dir`), and reloads Rex. The command and the library are released together and must match; `amber doctor` warns when they differ.

It only moves to a newer release. It refuses a command built from source (version `dev`) and a library checkout with local changes or on a branch other than `main`, so a development clone is never moved.

Opening the plugin window also checks for a newer Amber release when it has a release version and `auto_update` is on, and shows the update command in a banner.


## 🧩 Writing a plugin

A plugin is a GitHub repository with a Lua module in `rex/lua/` (or `lua/` when `rex/lua/` does not exist, or `rex/` when neither does) that returns a table with `setup(opts, ctx)`. `setup` runs on every config load, reload, and config check, so register actions and bindings there.

A module that registers its actions when required and returns no `setup`, such as a single `rex/<main>.lua` file, loads too; it cannot take `opts`.

`lua/example/init.lua`:

```lua
local M = {}

function M.setup(opts)
  rex.action({
    name = "example_hello",
    title = "Example: Hello",
    run = function()
      return { message = opts.message or "Hello!" }
    end,
  })
end

return M
```

For complete plugins to read, run, and copy, see [examples](examples/README.md). See [docs/plugin-authoring.md](docs/plugin-authoring.md) for module layout and naming, the `ctx` fields, custom block types, build steps, background processes, and local development.

> [!CAUTION]
> Plugins are trusted Lua code with the Rex server's privileges. They are not sandboxed.

Install the [authoring skill](.agents/skills/rex-plugin-authoring/SKILL.md) for your agent:

```sh
npx skills add rawnly/amber --skill rex-plugin-authoring
```

## 🩺 Troubleshooting

Start with `amber doctor`. The [troubleshooting guide](docs/troubleshooting.md) covers CLI, lockfile, build, and Git failures and their fixes.

## 🚧 Limitations

- Alpha. Expect changes.
- macOS and Linux only. Needs `git`; the library also uses `mkdir`, `mktemp`, `mv`, and `rm`.
- GitHub `owner/repo` only. No other Git URLs.
- No dependency resolution and no lazy loading.
- No separate uninstall: remove the declaration, then `amber clean` deletes the checkout. Files a build created outside the plugin directory stay.
- No service or daemon management.

## 🤝 Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) for development setup, tests, and the release process, and [docs/brand.md](docs/brand.md) for the logo, colours, and tone.

## 💡 Inspiration

[lazy.nvim](https://github.com/folke/lazy.nvim) for specs, [TPM](https://github.com/tmux-plugins/tpm) for Git-based installs.

## 📄 License

[Apache License 2.0](LICENSE).
