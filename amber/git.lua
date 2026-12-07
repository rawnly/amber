---@type AmberUtil
local util = ...
local run, exists = util.run, util.exists

local function timed_run(argv, opts, deadline)
  opts = opts or {}
  if deadline then
    local remaining = deadline - os.time()
    if remaining <= 0 then
      return nil, "action time budget exhausted; retry remaining plugins"
    end
    opts.timeout = math.min(opts.timeout or 20, remaining)
  end
  return run(argv, opts)
end

-- Reads the first line of a file, or nil.
local function read_line(path)
  local file = io.open(path, "r")
  if not file then
    return nil
  end
  local line = file:read("*l")
  file:close()
  return line
end

-- A commit is a full SHA-1 or SHA-256.
local function is_commit(value)
  return type(value) == "string" and value:match("^%x+$") and (#value == 40 or #value == 64)
end

-- The commit HEAD resolves to, read from the checkout's files: no Git
-- process. Handles a .git file (worktrees and submodules), a worktree's
-- shared refs, and packed refs. Returns nil when anything is unexpected, so
-- callers fall back to Git.
---@param dir string
---@return string?
local function read_head(dir)
  local gitdir = dir .. "/.git"
  local pointer = read_line(gitdir)
  if pointer and pointer:match("^gitdir:") then
    gitdir = pointer:gsub("^gitdir:%s*", "")
    if gitdir:sub(1, 1) ~= "/" then
      gitdir = dir .. "/" .. gitdir
    end
  end
  -- A linked worktree keeps HEAD in its own directory and refs in the
  -- repository it belongs to, named by `commondir`.
  local refdir = gitdir
  local common = read_line(gitdir .. "/commondir")
  if common then
    if common:sub(1, 1) ~= "/" then
      common = gitdir .. "/" .. common
    end
    refdir = common:gsub("/+$", "")
  end
  local head = read_line(gitdir .. "/HEAD")
  if not head then
    return nil
  end
  if not head:match("^ref:") then
    return is_commit(head) and head or nil
  end
  local ref = head:gsub("^ref:%s*", "")
  local hash = read_line(refdir .. "/" .. ref)
  if hash then
    return is_commit(hash) and hash or nil
  end
  local packed = io.open(refdir .. "/packed-refs", "r")
  if not packed then
    return nil
  end
  local found
  for line in packed:lines() do
    local value, name = line:match("^(%x+) (.+)$")
    if name == ref and is_commit(value) then
      found = value
      break
    end
  end
  packed:close()
  return found
end

-- One listing of the refs version resolution looks at: tags and remote
-- branches, with the commit each points at. Reads them in a single Git call.
---@param dir string
---@param deadline? number
---@return { tags: table<string, string>, branches: table<string, string> }? refs
---@return string? err
local function list_refs(dir, deadline)
  local result, err = timed_run({
    "git",
    "for-each-ref",
    "--format=%(refname)%09%(objectname)%09%(*objectname)",
    "refs/tags",
    "refs/remotes/origin",
  }, { cwd = dir }, deadline)
  if not result then
    return nil, err
  end
  local refs = { tags = {}, branches = {} }
  for line in result.stdout:gmatch("[^\r\n]+") do
    local ref, oid, peeled = line:match("^(.-)\t(.-)\t(.*)$")
    if not ref then
      ref, oid = line:match("^(.-)\t(.-)$")
    end
    if ref then
      -- An annotated tag points at a tag object; its peeled line is the commit.
      if peeled and peeled ~= "" then
        oid = peeled
      end
      local tag = ref:match("^refs/tags/(.+)$")
      local branch = ref:match("^refs/remotes/origin/(.+)$")
      if tag then
        refs.tags[tag] = oid
      elseif branch and branch ~= "HEAD" then
        refs.branches[branch] = oid
      end
    end
  end
  return refs
end

-- The ref for a version, and its commit when the listing already knows it.
---@param plugin AmberPlugin
---@param dir string
---@param deadline? number
---@return string? ref
---@return string? err
---@return string? commit
local function resolve_version(plugin, dir, deadline)
  local version = assert(plugin.version)
  local refs, err = list_refs(dir, deadline)
  if not refs then
    return nil, err
  end
  local operator = version:sub(1, 1)
  if operator == "^" or operator == "~" then
    local major, minor, patch = version:match("^[%^~](%d+)%.(%d+)%.(%d+)$")
    major, minor, patch = tonumber(major), tonumber(minor), tonumber(patch)
    local best, best_a, best_b, best_c
    for tag in pairs(refs.tags) do
      local a, b, c = tag:match("^v?(%d+)%.(%d+)%.(%d+)$")
      if a then
        a, b, c = tonumber(a), tonumber(b), tonumber(c)
        local above = a > major or (a == major and (b > minor or (b == minor and c >= patch)))
        local within = operator == "~" and a == major and b == minor
          or operator == "^"
            and a == major
            and (major > 0 or (b == minor and (minor > 0 or c == patch)))
        if
          above
          and within
          and (
            not best
            or a > best_a
            or (a == best_a and (b > best_b or (b == best_b and c > best_c)))
          )
        then
          best, best_a, best_b, best_c = tag, a, b, c
        end
      end
    end
    if not best then
      return nil, "no stable tag matches " .. version
    end
    return best, nil, refs.tags[best]
  end
  if refs.tags[version] then
    return version, nil, refs.tags[version]
  end
  if refs.branches[version] then
    return "origin/" .. version, nil, refs.branches[version]
  end
  return version
end

---@param plugin AmberPlugin
---@param deadline? number
---@param head? string The checked-out commit, when already read
---@return boolean? matches
---@return string? err
local function version_status(plugin, deadline, head)
  if not plugin.version then
    return nil, nil
  end
  local ref, err, commit = resolve_version(plugin, plugin.dir, deadline)
  if not ref then
    return nil, err
  end
  local target = commit
  if not target then
    local target_result, target_err = timed_run(
      { "git", "rev-parse", "--verify", ref .. "^{commit}" },
      { cwd = plugin.dir, timeout = 2 },
      deadline
    )
    if not target_result then
      return nil, target_err
    end
    target = target_result.stdout:gsub("%s+$", "")
  end
  local head_hash = head
  if not head_hash then
    local head_result, head_err = timed_run(
      { "git", "rev-parse", "--verify", "HEAD^{commit}" },
      { cwd = plugin.dir, timeout = 2 },
      deadline
    )
    if not head_result then
      return nil, head_err
    end
    head_hash = head_result.stdout:gsub("%s+$", "")
  end
  return head_hash == target
end

---@param plugin AmberPlugin
---@param deadline? number
---@return string? commit
---@return string? err
local function commit(plugin, deadline)
  -- The common case needs no process: HEAD is a file.
  local fast = read_head(plugin.dir)
  if fast then
    return fast
  end
  local result, err = timed_run(
    { "git", "rev-parse", "--verify", "HEAD^{commit}" },
    { cwd = plugin.dir, timeout = 2 },
    deadline
  )
  if not result then
    return nil, err
  end
  local hash = result.stdout:gsub("%s+$", "")
  if not hash:match("^[0-9a-f]+$") or (#hash ~= 40 and #hash ~= 64) then
    return nil, "invalid Git commit"
  end
  return hash
end

return { commit = commit, version_status = version_status }
