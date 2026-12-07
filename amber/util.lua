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

-- Expands a leading `~` or `~/` to $HOME. Anything else, `~user` included, is
-- returned unchanged, so absolute-path checks still reject it.
---@generic T
---@param path T
---@return T
local function expand_home(path)
  if type(path) ~= "string" or (path ~= "~" and path:sub(1, 2) ~= "~/") then
    return path
  end
  local home = os.getenv("HOME")
  if not home or home == "" then
    return path
  end
  return home .. path:sub(2)
end

---@class AmberUtil
---@field run fun(argv: string[], opts?: RexExecOptions): RexExecResult?, string?
---@field exists fun(path: string): boolean
---@field expand_home fun(path: any): any
return { run = run, exists = exists, expand_home = expand_home }
