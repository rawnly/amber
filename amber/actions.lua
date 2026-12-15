-- Record the Rex actions a plugin or an action file registers, so the plugin
-- window can list them with their description.

---@class AmberActionRow
---@field name string
---@field title? string
---@field description? string
---@field category? string
---@field keywords? string
---@field args? string Argument signature, such as "plugin?"
---@field kind? string "amber", "file", or "plugin"
---@field source? string Action file path, plugin name, or "amber"

local M = {}

-- The signature of a simple args table, such as `{ plugin = "string?" }`.
-- Rex treats a table with a string `type` key as a JSON Schema, and schemas are
-- too detailed to show on one line, so they get nothing.
---@param args? table
---@return string?
local function signature(args)
  if type(args) ~= "table" or type(args.type) == "string" then
    return nil
  end
  local names = {}
  for name, kind in pairs(args) do
    if type(name) ~= "string" or type(kind) ~= "string" then
      return nil
    end
    names[#names + 1] = name .. (kind:sub(-1) == "?" and "?" or "")
  end
  if #names == 0 then
    return nil
  end
  table.sort(names)
  return table.concat(names, ", ")
end

---@param action table
---@return AmberActionRow
local function row(action)
  return {
    name = action.name,
    title = action.title,
    description = action.description,
    category = action.category,
    keywords = action.keywords,
    args = signature(action.args),
  }
end

-- Runs fn with rex.action wrapped so every registration lands in the result.
-- rex.action is restored before this returns, and a registration that arrives
-- later through a saved reference is ignored rather than half recorded.
-- Returns the rows, plus the error when fn raised: an action file keeps the
-- actions it registered before the error, a plugin setup does not.
---@param fn fun()
---@return AmberActionRow[]
---@return string? err
function M.capture(fn)
  local register = rex.action
  local rows, open = {}, true
  rex.action = function(action)
    local ok, err = pcall(register, action)
    if open and ok and type(action) == "table" and type(action.name) == "string" then
      rows[#rows + 1] = row(action)
    end
    if not ok then
      error(err, 0)
    end
  end
  local ok, err = pcall(fn)
  rex.action, open = register, false
  if not ok then
    return rows, tostring(err)
  end
  return rows
end

return M
