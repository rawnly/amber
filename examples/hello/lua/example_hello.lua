-- The smallest useful plugin: one action, one option.
local M = {}

---@param opts { greeting?: string }
function M.setup(opts)
  local greeting = opts.greeting or "Hello"

  rex.action({
    name = "example_hello",
    title = "Example: Hello",
    description = "Returns a greeting, for a name if you give one.",
    args = { name = "string?" },
    run = function(_, args)
      return { message = greeting .. ", " .. (args.name or "world") .. "!" }
    end,
  })
end

return M
