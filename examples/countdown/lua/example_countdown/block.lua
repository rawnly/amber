local TOTAL = rex.settings.minutes * 60

local bold = rex.tui.style({ bold = true })
local dim = rex.tui.style({ dim = true })

-- state is saved with the block and survives a reload. Changing it redraws.
local function restart(self)
  self.state.left = TOTAL
  self.state.ends_at = nil -- set only while running
end

local function toggle(self)
  if self.state.ends_at then
    self.state.ends_at = nil
  elseif self.state.left > 0 then
    self.state.ends_at = os.time() + self.state.left
  end
end

rex.block_type({
  name = "rawnly.example-countdown.timer",
  title = "Countdown",
  description = "A countdown timer.",

  -- Also runs when the block comes back after a reload, so keep saved state.
  create = function(self)
    if not self.state.left then
      restart(self)
    end
    self:every(1, function()
      if self.state.ends_at then
        self.state.left = math.max(0, self.state.ends_at - os.time())
        if self.state.left == 0 then
          self.state.ends_at = nil
        end
      end
    end)
  end,

  keys = { space = toggle, r = restart },

  -- Methods let scripts and agents do what the keys do:
  --   rex block call -b <block> toggle
  -- Rex keeps some names, such as reset and resize, for itself.
  methods = {
    toggle = { description = "Start or pause the countdown.", run = toggle },
    restart = { description = "Stop and go back to the full time.", run = restart },
  },

  -- draw only reads state; slow work belongs in a timer or a key.
  draw = function(self, frame)
    local left = self.state.left
    local status = self.state.ends_at and "running" or left == 0 and "done" or "paused"
    local filled = math.floor(frame.width * (TOTAL - left) / TOTAL)

    frame:print(
      1,
      1,
      bold(string.format("%02d:%02d", math.floor(left / 60), left % 60)),
      " ",
      status
    )
    frame:print(1, 2, string.rep("█", filled), dim(string.rep("░", frame.width - filled)))
    frame:print(1, 4, dim("space start/pause  r reset"))
  end,
})
