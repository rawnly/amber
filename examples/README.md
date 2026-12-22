# Example plugins

Small, complete Amber plugins to read, run, and copy.

| Example | Shows | Try it |
| --- | --- | --- |
| [hello](hello/lua/example_hello.lua) | One action with an argument and an option | `rex do example_hello name=Ada` |
| [git-branches](git-branches/lua/example_git_branches.lua) | Running commands in the current pane's directory, asking with a picker, and reporting errors | "Example: Switch Git Branch" in the command palette |
| [countdown](countdown/lua/example_countdown) | A custom block with keys, methods, a timer, and state that survives a reload | "Example: Open Countdown" in the command palette |

`countdown` needs Rex 1.1, whose block API is experimental.

## Run them

Declare the ones you want in your Rex config:

```lua
amber.setup({
  plugins = {
    { "rawnly/amber", subdir = "examples/hello", main = "example_hello", opts = { greeting = "Ciao" } },
    { "rawnly/amber", subdir = "examples/git-branches", main = "example_git_branches" },
    { "rawnly/amber", subdir = "examples/countdown", main = "example_countdown", opts = { minutes = 25 } },
  },
})
```

Then run `rex config reload` and `amber install`. To edit them, add `path = "/absolute/path/to/amber"` to each entry and skip the install.

## Start your own

Copy an example's `lua/` directory to the root of a new repository. Then rename the module and every `example_` or `rawnly.example-` name, since plugins share those names, and drop `subdir` from the declaration. [Writing an Amber plugin](../docs/plugin-authoring.md) covers the rest.
