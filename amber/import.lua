-- Load plugin specs and actions from every *.lua file of a directory, each
-- file in its own protected call so one broken file does not stop the rest.

---@type AmberUtil
local util = ...

-- `import` is a module-style name relative to `base` ("actions.commands")
-- or an absolute directory.
---@return string[]? files
---@return string? err
local function files(import, base)
  if type(import) ~= "string" or not import:match("%S") then
    return nil, "import must be a non-empty string"
  end
  local dir = import:sub(1, 1) == "/" and import or (base and base .. "/" .. import:gsub("%.", "/"))
  if not dir then
    return nil, "cannot resolve import " .. import .. ": no Rex config directory"
  end
  local result, err = util.run({ "ls", "-1", dir }, { timeout = 2 })
  if not result then
    return nil, "import " .. import .. ": " .. tostring(err)
  end
  local list = {}
  -- Files starting with _ are helpers the directory's files can require.
  for name in result.stdout:gmatch("[^\n]+") do
    if name:match("^[^_].*%.lua$") then
      list[#list + 1] = dir .. "/" .. name
    end
  end
  table.sort(list)
  return list
end

local function each(import, base, fn)
  local list, err = files(import, base)
  if not list then
    rex.log("error", "amber: " .. err)
    return
  end
  for _, path in ipairs(list) do
    local ok, load_err = pcall(function()
      fn(assert(loadfile(path))())
    end)
    if not ok then
      rex.log("error", "amber: " .. path .. ": " .. tostring(load_err))
    end
  end
end

-- A file returns one spec or a list of specs.
---@return (string|AmberPluginSpec)[]
local function specs(import, base)
  local out = {}
  each(import, base, function(value)
    if
      type(value) == "string"
      or (type(value) == "table" and type(value[1]) == "string" and value[2] == nil)
    then
      out[#out + 1] = value
    else
      assert(type(value) == "table", "must return a plugin spec or a list of specs")
      for _, spec in ipairs(value) do
        out[#out + 1] = spec
      end
    end
  end)
  return out
end

-- A file registers its own actions and returns nothing, or returns a list
-- of action definitions or { category = ..., actions = { ... } }.
local function actions(import, base)
  each(import, base, function(value)
    if value == nil then
      return
    end
    assert(
      type(value) == "table",
      "must return nothing, a list of actions, or { category, actions }"
    )
    local list, category = value, nil
    if value.actions ~= nil then
      list, category = value.actions, value.category
      assert(type(list) == "table", "actions must be a list")
    end
    for _, action in ipairs(list) do
      if category and action.category == nil then
        action.category = category
      end
      rex.action(action)
    end
  end)
end

return { specs = specs, actions = actions }
