# Troubleshooting

Start with `amber doctor`.

| Problem | Fix |
| --- | --- |
| A Rex action fails with "Amber CLI not found" | No release binary was installed. Run `mise run cli:build` in the Amber directory, or point `cli` in `amber.setup` at an `amber` binary. |
| `open .../.local/share/rex/amber/amber.lua: no such file or directory` | Amber was installed with Homebrew, but the config uses the install script path. Change the `dofile` line to the path `brew info amber-rex` prints (`/opt/homebrew/opt/amber-rex/libexec/amber.lua` on Apple Silicon). |
| `amber` cannot read the configuration | Rex has not loaded this version of Amber. Run `rex config reload`, then `amber doctor`. |
| Plugin reports `unbuilt` | The build has not run for the locked commit. Run `amber build` (or fix the failing step). |
| `checkout differs from lockfile` warning | Run `amber restore`. It refuses dirty checkouts. |
| Interrupted install left `.amber-*` directories or `<plugin>.amber-lock` | They are not treated as installed. If no Amber command is running, `amber clean` removes them. |
| Lockfile guard `<lockfile>.lock` left behind | Every command fails with "lockfile is busy". If no Amber command is running, `amber clean` removes it. |
| Lockfile error | The file is corrupt. Fix or remove it. Amber will not overwrite it. |
| Checkout changed but lock write failed | Inspect the checkout and lockfile before retrying. |
| Git fails on auth | Prompts are disabled (`GIT_TERMINAL_PROMPT=0`). Use credentials that work non-interactively. |
| "action time budget exhausted" | Only Lua build functions run inside a Rex action. Make them shorter, or start long work from the plugin itself. |
| A plugin's block type is missing from `rex block types` | Run `rex config check`: it lists the declared block plugins and warns about a module Rex cannot find or a `rex.plugin` name two plugins share. Block plugins need Rex 1.1. |
