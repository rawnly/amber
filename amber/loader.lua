---@type AmberUtil
local util = ...
local exists = util.exists
local module_roots = {}

-- The module root of the longest registered name that owns `name`, found by
-- walking its dotted prefixes. Cost depends on the name's depth, not on how
-- many plugins are loaded.
local function owner_root(name)
  local candidate = name
  while true do
    local root = module_roots[candidate]
    if root then
      return root
    end
    candidate = candidate:match("^(.*)%.[^%.]+$")
    if not candidate then
      return nil
    end
  end
end

local function plugin_searcher(name)
  local root = owner_root(name)
  if not root then
    return "\n\tamber: no plugin owns " .. name
  end
  local relative = name:gsub("%.", "/")
  for _, path in ipairs({
    root .. "/" .. relative .. ".lua",
    root .. "/" .. relative .. "/init.lua",
  }) do
    if exists(path) then
      return assert(loadfile(path))
    end
  end
  return function()
    error("amber: module " .. name .. " not found in " .. root, 0)
  end
end

table.insert(package.loaders, 2, plugin_searcher)

---@param plugin AmberPlugin
---@param context? AmberPluginContext
---@param capture? fun(fn: fun()): AmberActionRow[] Records the actions setup registers
local function load_plugin(plugin, context, capture)
  if not plugin.enabled then
    plugin.load_status = "disabled"
    return
  end

  -- A subdir plugin resolves its module tree inside the subdirectory of the
  -- checkout; plain plugins keep the checkout root.
  local source_dir = plugin.dir
  if plugin.subdir and plugin.subdir ~= "" then
    source_dir = plugin.dir .. "/" .. plugin.subdir
  end
  local relative = plugin.main:gsub("%.", "/")
  if plugin.subdir and plugin.subdir ~= "" and exists(plugin.dir) and not exists(source_dir) then
    -- A missing subdirectory deserves its own message only when the checkout
    -- itself exists. Before install the checkout is absent, so the generic
    -- missing-module warning below applies like it does for plain plugins.
    plugin.load_status, plugin.load_error =
      "missing", "subdir " .. plugin.subdir .. " not found in " .. plugin.dir
    rex.log("error", "amber: " .. plugin.name .. ": " .. plugin.load_error)
    return
  end
  -- Prefer rex/lua, then lua. Only when neither exists, a module placed
  -- directly in rex/ (a single-file Rex integration) is used.
  local lua_dir = source_dir .. "/rex/lua"
  if not exists(lua_dir) then
    lua_dir = source_dir .. "/lua"
    if not exists(lua_dir) and exists(source_dir .. "/rex") then
      lua_dir = source_dir .. "/rex"
    end
  end
  if
    not exists(lua_dir .. "/" .. relative .. ".lua")
    and not exists(lua_dir .. "/" .. relative .. "/init.lua")
  then
    plugin.load_status, plugin.load_error =
      "missing", "module " .. plugin.main .. " not found in " .. lua_dir
    rex.log("warn", "amber: " .. plugin.name .. ": " .. plugin.load_error)
    return
  end

  -- rex.plugin finds a block module through package.path, not package.loaders.
  -- Appended, so names that already resolve keep resolving to the same file.
  local original_path = package.path
  local block_path = ";" .. lua_dir .. "/?.lua;" .. lua_dir .. "/?/init.lua"
  package.path = original_path .. block_path
  local ok, load_err = pcall(function()
    if package.loaded[plugin.main] and module_roots[plugin.main] ~= lua_dir then
      error("module " .. plugin.main .. " is already loaded from another source", 0)
    end
    module_roots[plugin.main] = lua_dir
    local module = require(plugin.main)
    -- A module without setup did its work when required, such as registering
    -- actions; it cannot receive opts. Actions it registered at require time
    -- are not recorded, because that already happened before capture.
    if type(module) == "table" and type(module.setup) == "function" then
      local setup = function()
        module.setup(plugin.opts, context)
      end
      if capture then
        -- A failed setup records nothing: the plugin shows the error instead.
        local rows, err = capture(setup)
        if err then
          error(err, 0)
        end
        plugin.actions = rows
      else
        setup()
      end
    elseif next(plugin.opts) ~= nil then
      rex.log(
        "warn",
        "amber: " .. plugin.name .. ": " .. plugin.main .. " has no setup; opts ignored"
      )
    end
  end)
  -- Remove only what was added: a plugin may have extended the path itself.
  local first, last = package.path:find(block_path, 1, true)
  if first then
    package.path = package.path:sub(1, first - 1) .. package.path:sub(last + 1)
  end
  if not ok then
    plugin.load_status, plugin.load_error = "error", tostring(load_err)
    rex.log("error", "amber: " .. plugin.name .. ": " .. plugin.load_error)
  else
    plugin.load_status, plugin.load_error = "loaded", nil
  end
end

return { load_plugin = load_plugin }
