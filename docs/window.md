# Using Amber

The `amber` command opens the plugin window, and the same operations are available as subcommands, key bindings, and Rex actions. Configuration options live in [configuration.md](configuration.md).

```sh
amber                          # open the plugin window
amber install                  # clone missing plugins
amber update owner/repo        # update one plugin
amber outdated                 # see what an update would change
amber list --json              # plugin state for scripts
amber doctor                   # check that everything is wired up
```

| Command | What it does |
| --- | --- |
| `install [plugin]` | Clones missing plugins. Uses the locked commit when there is one; otherwise records the new commit. |
| `update [plugin]`, `up` | Moves plugins to the newest commit or version and rewrites their lock entries. Never resets local changes. |
| `restore [plugin]` | Checks out the locked commits, installing missing ones. Refuses dirty checkouts. |
| `build [plugin]` | Runs build steps, even if they already ran for the locked commit. |
| `outdated [plugin]`, `check` | Fetches and shows what an update would change. Changes nothing. `--json` prints JSON for scripts. Reports a plugin as busy while another Amber command works on it. |
| `list`, `ls` | Lists plugins with load status, commit, and version. Reads local state only. |
| `doctor` | Checks Git, the Rex connection, the library version, the lockfile, leftover directories, and every plugin. |
| `clean` | Removes undeclared checkouts and leftovers after asking. `--dry-run`, `--yes`, and `--lock` (also drop their lock entries). |
| `init <shell>` | Prints code that puts the shared plugin bin directory on `PATH`: `eval "$(amber init zsh)"` (also `bash`, `sh`) or `amber init fish \| source`. Uses the default plugin root; pass `--root` if `amber.setup` sets another. |
| `self-update` | Updates the command and the library. See [Updating Amber](../README.md#-updating-amber). |

```
  -j, --jobs int        how many plugins to work on at once (default: one per CPU)
      --no-reload       don't reload the Rex config after plugins change
      --plain           print plain lines instead of opening the plugin window
      --server string   Rex server address: socket path, unix:// URL, or host:port
                        (default $REX_SERVER or the local socket)
```

On a terminal, `install`, `update`, `restore`, `build`, and `outdated` open the plugin window and start right away. Piped, or with `--plain`, they print one line per plugin and exit nonzero if any plugin failed. After anything changes, Amber reloads the Rex config. Reloading only works over the local socket, so run `amber` on the Rex server machine.

On a terminal, Amber also reports what it is doing with the [Program Status Protocol](https://www.superlogical.com/rex/docs/build/program-status) (OSC 7501): working with progress, waiting for the clean confirmation, then done or failed with a one-line summary. Rex shows this on the tab and in the session picker while you are elsewhere. Piped output gets no status sequences.

Unversioned plugins update with `git pull --ff-only`. Versioned ones fetch tags and check out detached.

## Plugin window

With `auto_update` on (the default), opening the window checks plugins and the latest Amber release in the background. Outdated plugins land under Updates available, and a newer release shows a banner with its update command; nothing is installed or moved. With `native_notifications = { enabled = true }`, one OSC 9 notification is sent when that check finds updates.


Plugins are grouped like in lazy.nvim: Working, Failed, Updated, Updates available, Needs attention, Not installed, Installed, Local, and Disabled. Each row shows the commit and version, and progress while Git or a build runs.

| Key | Action |
| --- | --- |
| `I` `U` `R` `B` `C` | Install, update, restore, build, or check every plugin |
| `i` `u` `r` `b` `c` | The same for the plugin under the cursor |
| `X` | Clean, after showing what would be removed |
| `enter` | Details: paths, commits, new commits, recent output |
| `j` `k`, `g` `G` | Move; first and last |
| `ctrl+d` `ctrl+u` | Page down, page up |
| `L` | Git, build, and Rex reload output |
| `A` | Actions Amber, your plugins, and your action files registered |
| `?` | Help |
| `q` | Quit. While plugins run, press it twice; that cancels them |

The actions view shows what Rex gained from your config: Amber's own actions first, then the actions each plugin registered in `setup`, then the actions from the files under `actions = { { import = "actions" } }`, grouped by source. Each row shows the palette title, the name a key binding uses, the argument signature, and the action's `description` when it has one. A source shows its first five actions; `enter` on its heading shows the rest, like a plugin row. The list reflects the last config load, so reload after adding a plugin or an action file.


## Rex actions

Use these in the command palette or a key binding. Each opens `amber` in a centered floating pane at 75% of the window, which closes when you quit.

| Action | Opens |
| --- | --- |
| `amber` | The plugin window |
| `amber_install`, `amber_update`, `amber_restore`, `amber_build` | The window, running that operation. Optional `plugin=owner/repo`. |
| `amber_outdated` | The window, checking for updates |
| `amber_clean` | The clean view |
| `amber` with `op=status` | Nothing: returns load status, errors, path, commit, lock match, build state, and version match. Does not fetch. |

The pane actions need a Rex session, so `rex do amber_update` from a plain shell fails and suggests the `amber` command instead. `amber op=info` and `amber op=build plugin=…` are what the command calls; `rex do amber op=status` replaces the old `amber_status` action. Load failures also go to `rex.log`; see [Rex logs](https://www.superlogical.com/rex/docs/linux/shared-server#logs).
