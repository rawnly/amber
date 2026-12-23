## amber@0.2.5

### Add `--json` to `amber outdated`

`amber outdated --json` prints each plugin's current and target commit, target ref, whether it is outdated, the incoming commits, and any error, for scripts.

### Support Rex block plugins

Plugins can declare custom block types with `rex.plugin` (Rex 1.1, experimental): the plugin's module tree is on `package.path` while the plugin loads, so Rex can find the block module.

### Add example plugins

Three complete plugins in `examples/` to read, run, and copy: `hello`, `git-branches`, and `countdown`, a custom block that needs Rex 1.1.

## amber@0.2.4

### Expose Amber's own actions in the actions view

The actions view now lists Amber's own actions first, under an Amber group, before plugin and action-file actions.

### Automatic update checks and notifications

Opening the plugin window checks installed plugins and the latest Amber release in the background when `auto_update` is on (default). Outdated plugins appear under Updates available, a newer Amber release shows a banner with its update command, and nothing is installed or moved. With `native_notifications = { enabled = true }`, one OSC 9 notification is sent when the check finds updates.

### Documentation

README and docs were reorganized into configuration, using Amber, troubleshooting, and architecture pages, with examples for scaling plugin and action configs across imported files.

## amber@0.2.3

### Added support for terminal status  protocol OSC 7501
