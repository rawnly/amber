-- Runs commands in the current pane's directory and asks with a picker.
local M = {}

-- rex.exec.session runs where the session is, even on a remote host.
local function git(ctx, ...)
  local result, err = rex.exec.session({ "git", ... }, { block = ctx.block_id })
  if not result then
    error(err, 0)
  end
  if not result.ok then
    error(result.output, 0)
  end
  return result.output
end

---@param opts { limit?: integer }
function M.setup(opts)
  local limit = opts.limit or 50

  rex.action({
    name = "example_git_switch",
    title = "Example: Switch Git Branch",
    description = "Lists local branches, most recent first, and switches to the one you pick.",
    args = { branch = "string?" },
    run = function(ctx, args)
      local branch = args.branch
      if not branch then
        local output = git(
          ctx,
          "for-each-ref",
          "refs/heads",
          "--sort=-committerdate",
          "--count=" .. limit,
          "--format=%(refname:short)"
        )
        local branches = {}
        for name in output:gmatch("[^\r\n]+") do
          branches[#branches + 1] = name
        end
        branch = rex.ui.pick({ title = "Switch branch", items = branches })
        if not branch then
          return -- the picker was closed
        end
      end
      git(ctx, "switch", branch)
      return { branch = branch }
    end,
  })
end

return M
