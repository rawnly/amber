-- Load plugin specs and actions from every *.lua file of a directory, each
-- file in its own protected call so one broken file does not stop the rest.

---@type AmberUtil
local util = ...

-- `import` is a module-style name relative to `base` ("actions.commands")
-- or an absolute directory (`~/` expands to $HOME).
---@return string[]? files
---@return string? err
local function files(import, base)
  if type(import) ~= "string" or not import:match("%S") then
    return nil, "import must be a non-empty string"
  end
  import = util.expand_home(import)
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
-- of action definitions or { category = ..., actions = { ... } }. Returns one
-- row per registered action, tagged with the file that declared it. The file
-- runs inside capture, so actions it registers itself are recorded too.
---@param import string
---@param base? string
---@param capture fun(fn: fun()): AmberActionRow[]
---@return AmberActionRow[]
local function actions(import, base, capture)
  local list, err = files(import, base)
  if not list then
    rex.log("error", "amber: " .. err)
    return {}
  end
  local rows = {}
  for _, path in ipairs(list) do
    -- A file that registers an action and then raises still gets listed, with
    -- its error logged: Rex keeps the action, so hiding it would lie.
    local registered, load_err = capture(function()
      local value = assert(loadfile(path))()
      if value == nil then
        return
      end
      assert(
        type(value) == "table",
        "must return nothing, a list of actions, or { category, actions }"
      )
      local definitions, category = value, nil
      if value.actions ~= nil then
        definitions, category = value.actions, value.category
        assert(type(definitions) == "table", "actions must be a list")
      end
      for _, action in ipairs(definitions) do
        if category and action.category == nil then
          action.category = category
        end
        rex.action(action)
      end
    end)
    if load_err then
      rex.log("error", "amber: " .. path .. ": " .. load_err)
    end
    for _, row in ipairs(registered) do
      row.kind, row.source = "file", path
      rows[#rows + 1] = row
    end
  end
  return rows
end

return { specs = specs, actions = actions }
