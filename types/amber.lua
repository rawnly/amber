---@meta

---@class AmberPluginSpec
---@field [1] string GitHub owner/repository identity.
---@field subdir? string Repository subdirectory the plugin loads from; requires main.
---@field opts? table Options passed to the plugin's setup function.
---@field enabled? boolean Defaults to true.
---@field path? string Absolute path to an externally managed checkout; a leading `~/` expands to $HOME.
---@field main? string Lua module name; defaults to the repository name.
---@field version? string Git ref or supported semver constraint.
---@field build? string|(string|fun(ctx: AmberBuildContext): any)[]|fun(ctx: AmberBuildContext): any|false Command, function, or list run after install or update; see the README.

---@class AmberPluginContext Second argument of a plugin's setup function.
---@field name string Plugin identity, `owner/repo` or `owner/repo@subdir`.
---@field dir string Checkout directory.
---@field module_dir string Directory the module tree resolves from; differs from dir for subdir plugins.
---@field commit? string Commit recorded in the lockfile, if any.
---@field data_dir? string Per-plugin state directory under `$XDG_STATE_HOME/rex/amber`; Amber does not create it.

---@class AmberBuildContext
---@field name string
---@field dir string
---@field module_dir string
---@field data_dir? string Per-plugin state directory; Amber does not create it.
---@field prefix? string Install prefix shared by all plugins, `<root>/.amber`.
---@field bin_dir? string `<prefix>/bin`, created before the build; put it on PATH to run installed binaries.
---@field commit string Locked commit being built; the checkout is verified to match it.
---@field exec fun(argv: string[], opts?: RexExecOptions): RexExecResult?, string? Runs a command in module_dir within the remaining action budget; opts.env extends the AMBER_* build variables.

---@class AmberNativeNotifications
---@field enabled? boolean Defaults to false. Sends a native terminal notification (OSC 9) when opening the window checks for updates and finds some.

---@class AmberConfig
---@field root? string Absolute directory for managed checkouts; a leading `~/` expands to $HOME.
---@field install? "manual" Installation is always manual.
---@field auto_update? boolean Defaults to true. When the window opens, check plugins and Amber for updates in the background. Never changes anything.
---@field native_notifications? AmberNativeNotifications Send a native terminal notification when the automatic update check finds updates.
---@field lockfile? string Absolute lockfile path (a leading `~/` expands to $HOME); defaults to amber-lock.json in the Rex config directory.
---@field cli? string Absolute path to the Amber CLI (a leading `~/` expands to $HOME); defaults to <Amber directory>/bin/amber.
---@field plugins? (string|AmberPluginSpec|AmberImport)[] Plugins in load order.
---@field actions? AmberImport[] Directories of Rex action files, loaded after the plugins.

---@class AmberImport
---@field import string Module-style directory name relative to the Rex config directory, or an absolute directory.

---@class AmberPlugin
---@field name string
---@field slug string Relative install path: `owner/repo`, plus `--subdir` for subdir plugins.
---@field url string
---@field dir string
---@field subdir? string
---@field module_dir string Directory the plugin's Lua module tree resolves from.
---@field parent string
---@field opts table
---@field main string
---@field local_path boolean
---@field enabled boolean
---@field version? string
---@field build? (string|fun(ctx: AmberBuildContext): any)[]
---@field data_dir? string Per-plugin state directory, set by setup.
---@field prefix? string Shared install prefix for builds, set by setup.
---@field load_status? string
---@field load_error? string
---@field actions? AmberActionRow[] Actions this plugin registered in setup.

---@class AmberModule
---@field version string
---@field setup fun(config?: AmberConfig)
