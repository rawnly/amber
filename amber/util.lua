---@param argv string[]
---@param opts? RexExecOptions
---@return RexExecResult? result
---@return string? err
local function run(argv, opts)
  local result, err = rex.exec(argv, opts)
  if not result then
    return nil, err
  end
  if not result.ok then
    if result.timed_out then
      return nil, "command timed out"
    end
    if result.signal then
      return nil, "command terminated by " .. result.signal
    end
    local stderr = (result.stderr or ""):gsub("%s+$", "")
    return nil, stderr ~= "" and stderr or ("exit status " .. tostring(result.code))
  end
  return result
end

---@param path string
---@return boolean
local function exists(path)
  local file = io.open(path, "r")
  if file then
    file:close()
    return true
  end
  return false
end

-- An environment variable that holds an absolute path. Empty or relative
-- values count as unset, as the XDG Base Directory spec requires.
---@param name string
---@return string?
local function env_path(name)
  local value = os.getenv(name)
  if value and value:sub(1, 1) == "/" then
    return value
  end
  return nil
end

-- Expands a leading `~` or `~/` to $HOME. Anything else, `~user` included, is
-- returned unchanged, so absolute-path checks still reject it.
---@generic T
---@param path T
---@return T
local function expand_home(path)
  if type(path) ~= "string" or (path ~= "~" and path:sub(1, 2) ~= "~/") then
    return path
  end
  local home = env_path("HOME")
  if not home then
    return path
  end
  return home .. path:sub(2)
end

---@class AmberUtil
---@field run fun(argv: string[], opts?: RexExecOptions): RexExecResult?, string?
---@field exists fun(path: string): boolean
---@field env_path fun(name: string): string?
---@field expand_home fun(path: any): any
return { run = run, exists = exists, env_path = env_path, expand_home = expand_home }
