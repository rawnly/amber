-- Declares a block type and an action that opens it. The block itself is in
-- block.lua, which Rex runs in its own process.
local M = {}

---@param opts { minutes?: number }
function M.setup(opts)
  if not rex.plugin then
    rex.log("warn", "example_countdown needs Rex 1.1 or later")
    return
  end

  rex.plugin({
    name = "rawnly.example-countdown",
    module = "example_countdown.block",
    -- The block cannot see opts, so pass it what it needs.
    settings = { minutes = opts.minutes or 25 },
  })

  rex.action({
    name = "example_countdown",
    title = "Example: Open Countdown",
    run = function(ctx)
      local split, err = rex.session.new_split({
        anchor_id = ctx.block_id,
        direction = "horizontal",
        side = "after",
        focus = true,
        layout = rex.layout.block({ flavor = "rawnly.example-countdown.timer" }),
      })
      if not split then
        error(err, 0)
      end
    end,
  })
end

return M
