#!/bin/sh
set -eu

root=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
cd "$root"
fixture=$(mktemp -d)
trap 'rm -rf "$fixture"' EXIT HUP INT TERM
mkdir -p "$fixture/alice/example/.git" "$fixture/alice/example/lua/example" "$fixture/carol/shared/.git" "$fixture/carol/shared/rex/lua/shared" "$fixture/carol/shared/lua/shared" "$fixture/bob" "$fixture/temporary/.git" "$fixture/temporary/lua/new" "$fixture/locked/.git" "$fixture/locked/lua/pinned" \
  "$fixture/elly/utility--panes-tools/.git" "$fixture/elly/utility--panes-tools/panes/tools/lua/tools" \
  "$fixture/elly/utility--panes-bells/.git" "$fixture/elly/utility--panes-bells/panes/bells/lua/bells" \
  "$fixture/local-mono/panes/tools/lua/tools" \
  "$fixture/temporary2/.git" "$fixture/temporary2/panes/bells/lua/bells" \
  "$fixture/temporary3/.git" "$fixture/temporary4/.git" "$fixture/elly/claimed--gone/.git" \
  "$fixture/dave/built/.git" "$fixture/dave/built/lua/built" "$fixture/dave/plain/.git" "$fixture/dave/plain/lua/plain" \
  "$fixture/frank/actioned/.git" "$fixture/frank/actioned/lua/actioned" \
  "$fixture/gina/timid/.git" "$fixture/gina/timid/lua/timid" \
  "$fixture/fast/repo/.git/refs/heads" "$fixture/fast/repo/lua/repo" \
  "$fixture/fast/packed/.git" "$fixture/fast/packed/lua/packed"
printf 'ref: refs/heads/main\n' >"$fixture/alice/example/.git/HEAD"
printf 'ref: refs/heads/main\n' >"$fixture/carol/shared/.git/HEAD"
printf 'ref: refs/heads/main\n' >"$fixture/temporary/.git/HEAD"
printf 'ref: refs/heads/main\n' >"$fixture/elly/utility--panes-tools/.git/HEAD"
printf 'ref: refs/heads/main\n' >"$fixture/elly/utility--panes-bells/.git/HEAD"
printf 'ref: refs/heads/main\n' >"$fixture/temporary2/.git/HEAD"
printf 'ref: refs/heads/main\n' >"$fixture/temporary3/.git/HEAD"
printf 'ref: refs/heads/main\n' >"$fixture/temporary4/.git/HEAD"
printf 'ref: refs/heads/main\n' >"$fixture/locked/.git/HEAD"
printf 'ref: refs/heads/main\n' >"$fixture/elly/claimed--gone/.git/HEAD"
printf '%s\n' 'return { setup = function() end }' >"$fixture/locked/lua/pinned/init.lua"
printf '%s\n' 'return { setup = function() end }' >"$fixture/temporary/lua/new/init.lua"
printf '%s\n' 'return { setup = function(opts) _G.plugin_message = opts.message end }' >"$fixture/alice/example/lua/example/init.lua"
printf '%s\n' 'return "user"' >"$fixture/keys.lua"
printf '%s\n' 'return "plugin"' >"$fixture/alice/example/lua/keys.lua"
mkdir -p "$fixture/gina/blocky/lua/blocky"
printf '%s\n' 'return { setup = function(opts) if opts.extend then package.path = package.path .. opts.extend end rex.plugin({ name = "blocky", module = "blocky.block" }) if opts.fail then error("setup failed") end end }' >"$fixture/gina/blocky/lua/blocky/init.lua"
printf '%s\n' 'return {}' >"$fixture/gina/blocky/lua/blocky/block.lua"
printf '%s\n' 'return { setup = function() _G.shared_source = "rex" end }' >"$fixture/carol/shared/rex/lua/shared/init.lua"
printf '%s\n' 'return { setup = function() _G.subdir_message = "installed" end }' >"$fixture/elly/utility--panes-tools/panes/tools/lua/tools/init.lua"
printf '%s\n' 'return { setup = function() _G.subdir_message = "bells" end }' >"$fixture/elly/utility--panes-bells/panes/bells/lua/bells/init.lua"
printf '%s\n' 'return { setup = function() _G.subdir_message = "local" end }' >"$fixture/local-mono/panes/tools/lua/tools/init.lua"
printf '%s\n' 'return { setup = function() end }' >"$fixture/temporary2/panes/bells/lua/bells/init.lua"
printf '%s\n' 'return { setup = function() _G.shared_source = "nvim" end }' >"$fixture/carol/shared/lua/shared/init.lua"
printf 'ref: refs/heads/main\n' >"$fixture/dave/built/.git/HEAD"
printf 'ref: refs/heads/main\n' >"$fixture/dave/plain/.git/HEAD"
printf '%s\n' 'return { setup = function(_, ctx) _G.built_ctx = ctx end }' >"$fixture/dave/built/lua/built/init.lua"
printf '%s\n' 'return { setup = function(_, ctx) _G.plain_ctx = ctx end }' >"$fixture/dave/plain/lua/plain/init.lua"
printf 'ref: refs/heads/main\n' >"$fixture/frank/actioned/.git/HEAD"
printf '%s\n' 'return { setup = function()
  rex.action({ name = "frank_one", title = "Frank: One", description = "Does the first thing.", args = { plugin = "string?", force = "boolean?" } })
  rex.action({ name = "frank_two" })
end }' >"$fixture/frank/actioned/lua/actioned/init.lua"
printf 'ref: refs/heads/main\n' >"$fixture/gina/timid/.git/HEAD"
printf '%s\n' 'return { setup = function()
  rex.action({ name = "timid_one", title = "Timid: One" })
  error("setup exploded")
end }' >"$fixture/gina/timid/lua/timid/init.lua"
mkdir -p "$fixture/fran/scripted/.git" "$fixture/fran/scripted/rex"
printf 'ref: refs/heads/main\n' >"$fixture/fran/scripted/.git/HEAD"
printf '%s\n' 'rex.action({ name = "scripted" })' >"$fixture/fran/scripted/rex/scripted.lua"
mkdir -p "$fixture/imports/specs" "$fixture/imports/actions"
printf '%s\n' 'return { "alice/example", opts = { message = "imported" } }' >"$fixture/imports/specs/a.lua"
printf '%s\n' 'return { { "carol/shared" }, "bob/missing" }' >"$fixture/imports/specs/b.lua"
printf '%s\n' 'error("broken spec file")' >"$fixture/imports/specs/c.lua"
printf '%s\n' 'return { "never/loaded" }' >"$fixture/imports/specs/_helper.lua"
printf '%s\n' 'return { "erin/one", { "erin/two" } }' >"$fixture/imports/specs/d.lua"
printf '%s\n' 'return { category = "Git", actions = { { name = "set_one", title = "One" }, { name = "set_two", category = "Own" } } }' >"$fixture/imports/actions/a.lua"
printf '%s\n' 'return { { name = "list_one" } }' >"$fixture/imports/actions/b.lua"
printf '%s\n' 'rex.action({ name = "self_one" })' >"$fixture/imports/actions/c.lua"
printf '%s\n' 'return 42' >"$fixture/imports/actions/d.lua"
printf '%s\n' 'rex.action({ name = "after_error", description = "Registered after a broken file." })' >"$fixture/imports/actions/e.lua"
printf '%s\n' 'rex.action({ name = "pre_error" })
error("file exploded")' >"$fixture/imports/actions/f.lua"
lua tests/test.lua "$fixture"
