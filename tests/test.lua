local root = assert(arg[1], "pass fixture directory")
local original_path = package.path
local original_loaders = {}
for i, loader in ipairs(package.loaders) do
  original_loaders[i] = loader
end

local function test(name, fn)
  local actions, logs, calls = {}, {}, {}
  local lock_path = root .. "/test-lock.json"
  os.remove(lock_path)
  local saved_lock
  ---@type table<string, any>
  local behavior = { tags = "v1.2.0\nv1.4.0\nv2.0.0\n", mismatch = false }
  -- Seeds the lockfile the way the CLI would have written it.
  behavior.seed = function(plugins)
    local file = assert(io.open(lock_path, "w"))
    file:write("seeded")
    file:close()
    saved_lock = { format = 1, plugins = plugins }
    behavior.lock_data = saved_lock
  end
  package.path = root .. "/?.lua;" .. original_path
  for i = #package.loaders, 1, -1 do
    package.loaders[i] = nil
  end
  for i, loader in ipairs(original_loaders) do
    package.loaders[i] = loader
  end
  package.loaded.example, package.loaded.shared, package.loaded.keys, package.loaded.tools =
    nil, nil, nil, nil
  package.loaded.built, package.loaded.plain, package.loaded.scripted = nil, nil, nil
  _G.built_ctx, _G.plain_ctx = nil, nil
  _G.plugin_message = nil
  _G.subdir_message = nil
  rex = {
    json = {
      encode = function(value)
        saved_lock = value
        behavior.lock_data = value
        return "test-lock"
      end,
      decode = function()
        return saved_lock
      end,
    },
    action = function(action)
      actions[action.name] = action
    end,
    layout = {
      block = function(spec)
        return { block = spec }
      end,
    },
    session = {
      new_layer = function(args)
        behavior.layer = args
        return { layer_id = "layer:1", block_ids = { "block:1" } }
      end,
    },
    log = function(level, message)
      logs[#logs + 1] = { level, message }
    end,
    exec = function(argv, opts)
      if argv[1] == "test" and (argv[2] == "-d" or argv[2] == "-e") then
        local file = io.open(argv[3], "r")
        if file then
          file:close()
        end
        return { ok = file ~= nil, stdout = "", stderr = "", code = file and 0 or 1 }
      end
      calls[#calls + 1] = { argv = argv, opts = opts }
      if argv[1] == "ls" then
        local pipe = assert(io.popen("ls -1 '" .. argv[3] .. "' 2>/dev/null"))
        local out = pipe:read("*a")
        pipe:close()
        return { ok = out ~= "", stdout = out, stderr = "No such file", code = out ~= "" and 0 or 1 }
      end
      if argv[1] == "mkdir" or argv[1] == "rm" or argv[1] == "rmdir" then
        return { ok = true, stdout = "", stderr = "", code = 0 }
      end
      if argv[1] == "mktemp" then
        if argv[2] ~= "-d" then
          local path = root .. "/lock-temp"
          local file = assert(io.open(path, "w"))
          file:close()
          return { ok = true, stdout = path .. "\n", stderr = "", code = 0 }
        end
        return {
          ok = true,
          stdout = root .. "/" .. (behavior.temp or "temporary") .. "\n",
          stderr = "",
          code = 0,
        }
      end
      if argv[1] == "sh" and argv[2] == "-c" then
        local failed = behavior.build_fail
        return {
          ok = not failed,
          stdout = "",
          stderr = failed and "build exploded" or "",
          code = failed and 1 or 0,
        }
      end
      if argv[1] == "git" and argv[2] == "clone" then
        if behavior.clone_success then
          return { ok = true, stdout = "", stderr = "", code = 0 }
        end
        return {
          ok = false,
          stdout = "",
          stderr = "clone failed",
          code = 1,
          timed_out = behavior.clone_timeout,
        }
      end
      if argv[1] == "mv" and behavior.clone_success then
        local ok, err = os.rename(argv[4], argv[5])
        return { ok = ok ~= nil, stdout = "", stderr = err or "", code = ok and 0 or 1 }
      end
      if argv[1] == "git" and argv[2] == "for-each-ref" then
        local out = {}
        for tag in behavior.tags:gmatch("[^\n]+") do
          out[#out + 1] = "refs/tags/" .. tag .. "\t" .. string.rep("a", 40) .. "\t"
        end
        out[#out + 1] = "refs/remotes/origin/HEAD\t" .. string.rep("a", 40) .. "\t"
        out[#out + 1] = "refs/remotes/origin/main\t" .. string.rep("a", 40) .. "\t"
        return { ok = true, stdout = table.concat(out, "\n") .. "\n", stderr = "", code = 0 }
      end
      if argv[1] == "git" and argv[2] == "tag" then
        return { ok = true, stdout = behavior.tags, stderr = "", code = 0 }
      end
      if argv[1] == "git" and argv[2] == "checkout" and behavior.checkout_failure then
        return { ok = false, stdout = "", stderr = "checkout failed", code = 1 }
      end
      if argv[1] == "git" and argv[2] == "symbolic-ref" then
        if argv[4] == "HEAD" and behavior.detached then
          return { ok = false, code = 1, stdout = "", stderr = "" }
        end
        return { ok = true, code = 0, stdout = "refs/remotes/origin/main\n", stderr = "" }
      end
      if argv[1] == "git" and argv[2] == "merge-base" then
        return { ok = true, code = 0, stdout = "", stderr = "" }
      end
      if argv[1] == "git" and argv[2] == "status" then
        return { ok = true, stdout = behavior.dirty and " M file\n" or "", stderr = "", code = 0 }
      end
      if argv[1] == "git" and argv[2] == "rev-parse" then
        local is_head = argv[4] == "HEAD^{commit}" or argv[3] == "HEAD"
        local value = behavior.mismatch and is_head and string.rep("b", 40)
          or (is_head and behavior.head_hash or nil)
          or string.rep("a", 40)
        return { ok = true, stdout = value .. "\n", stderr = "", code = 0 }
      end
      if
        argv[1] == "git" and (argv[2] == "pull" or argv[2] == "fetch" or argv[2] == "checkout")
      then
        return { ok = true, stdout = "updated", stderr = "", code = 0 }
      end
      return nil, "unexpected command"
    end,
  }
  local amber = dofile("amber.lua")
  local setup = amber.setup
  ---@diagnostic disable-next-line: duplicate-set-field
  amber.setup = function(config)
    config = config or {}
    config.lockfile = lock_path
    if config.cli == nil then
      config.cli = root .. "/bin-amber"
    end
    return setup(config)
  end
  local ok, err = pcall(fn, amber, actions, logs, calls, behavior)
  if not ok then
    error(name .. ": " .. tostring(err), 0)
  end
  print("ok - " .. name)
end

local function called(calls, command, argument)
  for _, call in ipairs(calls) do
    if call.argv[1] == command and call.argv[2] == argument then
      return call
    end
  end
end

local function count_calls(calls, command)
  local total = 0
  for _, call in ipairs(calls) do
    if call.argv[1] == command then
      total = total + 1
    end
  end
  return total
end

local A, B, C = string.rep("a", 40), string.rep("b", 40), string.rep("c", 40)
local session = { session_id = "session:1" }

local binary = assert(io.open(root .. "/bin-amber", "w"))
binary:close()

test("loads installed plugins without shadowing user modules", function(amber, actions, logs, calls)
  amber.setup({
    root = root,
    plugins = { { "alice/example", opts = { message = "configured" } }, "bob/missing" },
  })
  assert(_G.plugin_message == "configured" and require("example") == package.loaded.example)
  assert(require("keys") == "user")
  assert(logs[1][2]:match("not found") and not called(calls, "git", "clone"))
  local report = actions.amber.run({}, { op = "status" })
  assert(report["alice/example"].loaded == "loaded" and report["bob/missing"].loaded == "missing")
end)

test("configuration loading never clones", function(amber, _, _, calls)
  amber.setup({ root = root, plugins = { "bob/missing" } })
  assert(not called(calls, "git", "clone"))
end)

test("disabled plugins neither load nor open the CLI", function(amber, actions, logs, calls)
  amber.setup({
    root = root,
    plugins = { { "alice/example", enabled = false }, { "bob/missing", enabled = false } },
  })
  assert(_G.plugin_message == nil and #logs == 0 and not called(calls, "git", "clone"))
  local ok, err = pcall(actions.amber_install.run, session, { plugin = "alice/example" })
  assert(not ok and tostring(err):match("disabled"))
  assert(not pcall(actions.amber.run, session, { op = "build", plugin = "alice/example" }))
end)

test("loads a local checkout without a cached module", function(amber, actions)
  amber.setup({
    root = root,
    plugins = { { "alice/example", path = root .. "/alice/example", opts = { message = "local" } } },
  })
  assert(_G.plugin_message == "local")
  local ok, err = pcall(actions.amber_update.run, session, { plugin = "alice/example" })
  assert(not ok and tostring(err):match("managed outside amber"))
end)

test("reports invalid and duplicate specifications", function(amber, _, logs)
  ---@diagnostic disable-next-line: assign-type-mismatch
  amber.setup({
    root = root,
    install = "manual",
    plugins = { "../escape", { "a/b", enabled = "no" } },
  })
  assert(logs[#logs][2]:match("invalid plugin"))
  amber.setup({
    root = root,
    install = "manual",
    plugins = { { "alice/example", version = ">=1.0.0" } },
  })
  assert(logs[#logs][2]:match("invalid version"))
  amber.setup({ root = root, install = "manual", plugins = { "alice/example", "bob/example" } })
  assert(logs[#logs][2]:match("duplicate"))
  amber.setup({ root = root, install = "manual", plugins = { { "alice/example", verison = "v1" } } })
  assert(logs[#logs][2]:match("did you mean version"))
end)

test("prefers Rex modules without falling back for submodules", function(amber)
  amber.setup({ root = root, plugins = { "carol/shared" } })
  ---@diagnostic disable-next-line: undefined-field
  assert(_G.shared_source == "rex")
  assert(not pcall(require, "shared.missing"))
end)

test("loads a module from rex/ that has no setup", function(amber, actions, logs)
  amber.setup({ root = root, plugins = { "fran/scripted" } })
  assert(actions.scripted, "requiring the module must register its action")
  assert(actions.amber.run({}, { op = "info" }).plugins[1].load_status == "loaded")
  for _, entry in ipairs(logs) do
    assert(not entry[2]:match("scripted"), entry[2])
  end
  package.loaded.scripted = nil
  amber.setup({ root = root, plugins = { { "fran/scripted", opts = { a = 1 } } } })
  assert(logs[#logs][1] == "warn" and logs[#logs][2]:match("has no setup; opts ignored"))
end)

test("warns when a checkout does not match its version", function(amber, _, logs, _, behavior)
  behavior.mismatch = true
  amber.setup({ root = root, plugins = { { "alice/example", version = "^1.2.0" } } })
  assert(logs[#logs][2]:match("checkout does not match"))
end)

test("loads a subdir plugin from its own module root", function(amber, actions)
  amber.setup({
    root = root,
    plugins = { { "elly/utility", subdir = "panes/tools", main = "tools" } },
  })
  assert(_G.subdir_message == "installed")
  assert(not pcall(require, "utility"), "the repo-root module must not resolve")
  local report = actions.amber.run({}, { op = "status" })
  local row = report["elly/utility@panes/tools"]
  assert(row and row.subdir == "panes/tools" and row.path == root .. "/elly/utility--panes-tools")
end)

test("requires main for subdir plugins", function(amber, _, logs)
  amber.setup({
    root = root,
    install = "manual",
    plugins = { { "elly/utility", subdir = "panes/tools" } },
  })
  assert(logs[1][2]:match("main is required for subdir plugins"))
end)

test("rejects malformed subdir values", function(amber, _, logs)
  for _, subdir in ipairs({
    "/abs",
    "leaf/",
    ".",
    "..",
    "a/../b",
    "a//b",
    "panes/to ols",
    "a!b/c",
    "",
    7,
    true,
  }) do
    amber.setup({
      root = root,
      install = "manual",
      ---@diagnostic disable-next-line: assign-type-mismatch
      plugins = { { "elly/utility", subdir = subdir, main = "tools" } },
    })
    assert(
      logs[1][2]:match("invalid plugin specification"),
      "expected rejection of " .. tostring(subdir)
    )
  end
end)

test("reports duplicate dirs: sanitized collision and plain repo", function(amber, actions, logs)
  -- A plain repository whose name already carries the sanitized suffix
  -- collides with the sibling that owns `subdir`.
  amber.setup({
    root = root,
    install = "manual",
    plugins = {
      { "elly/utility--panes-tools", main = "chimes" },
      { "elly/utility", subdir = "panes/tools", main = "tools" },
    },
  })
  assert(logs[1][2]:match("duplicate install location"))
  -- The same clash when the plain repository is disabled: the enabled subdir
  -- plugin must not adopt that checkout, so it is skipped as well.
  local first = #logs
  amber.setup({
    root = root,
    install = "manual",
    plugins = {
      { "elly/utility--panes-tools", main = "chimes", enabled = false },
      { "elly/utility", subdir = "panes/tools", main = "tools" },
    },
  })
  assert(logs[first + 1][2]:match("duplicate install location"))
  assert(_G.subdir_message == nil, "a disabled checkout must not satisfy a subdir plugin")
  assert(actions.amber.run({}, { op = "status" })["elly/utility@panes/tools"] == nil)
  -- Different subdirs can sanitize to the same install directory.
  amber.setup({
    root = root,
    install = "manual",
    plugins = {
      { "elly/utility", subdir = "panes/tools", main = "tools" },
      { "elly/utility", subdir = "panes-tools", main = "mirror" },
    },
  })
  assert(logs[#logs][2]:match("duplicate install location"))
  amber.setup({
    root = root,
    install = "manual",
    plugins = {
      { "elly/utility", subdir = "panes/tools", main = "tools" },
      { "elly/utility", subdir = "panes/tools", main = "mirror" },
    },
  })
  assert(logs[#logs][2]:match("duplicate plugin"))
end)

test("suggests subdir for near-miss option names", function(amber, _, logs)
  amber.setup({
    root = root,
    install = "manual",
    plugins = { { "elly/utility", subdirt = "panes/tools", main = "tools" } },
  })
  assert(logs[1][2]:match("did you mean subdir"))
end)

test("marks a missing subdirectory and names it", function(amber, actions)
  amber.setup({
    root = root,
    plugins = { { "alice/example", path = root .. "/bob", subdir = "gone", main = "tools" } },
  })
  local row = actions.amber.run({}, { op = "status" })["alice/example@gone"]
  assert(row and row.loaded == "missing" and row.error:match("subdir gone not found"))
end)

test("warns instead of erroring for an uninstalled subdir checkout", function(amber, actions, logs)
  -- The clone does not exist yet, so setup must not claim the subdirectory is
  -- missing; it reports the module like a plain uninstalled plugin does.
  amber.setup({
    root = root,
    install = "manual",
    plugins = { { "elly/notyet", subdir = "panes/tools", main = "tools" } },
  })
  for _, entry in ipairs(logs) do
    assert(entry[1] ~= "error", "unexpected error log: " .. entry[2])
  end
  local row = actions.amber.run({}, { op = "status" })["elly/notyet@panes/tools"]
  assert(row and row.loaded == "missing")
  assert(row.error:match("module tools not found in"))
  assert(not row.error:match("subdir"))
end)

test("names a missing subdirectory in an existing checkout", function(amber, actions, logs)
  amber.setup({
    root = root,
    install = "manual",
    plugins = { { "elly/claimed", subdir = "gone", main = "tools" } },
  })
  local errors = {}
  for _, entry in ipairs(logs) do
    if entry[1] == "error" then
      errors[#errors + 1] = entry[2]
    end
  end
  assert(#errors == 1 and errors[1]:match("subdir gone not found in"), table.concat(errors, "; "))
  local row = actions.amber.run({}, { op = "status" })["elly/claimed@gone"]
  assert(row and row.loaded == "missing" and row.error:match("subdir gone not found"))
end)

test("resolves path + subdir inside the local checkout", function(amber)
  amber.setup({
    root = root,
    plugins = {
      { "alice/example", path = root .. "/local-mono", subdir = "panes/tools", main = "tools" },
    },
  })
  assert(_G.subdir_message == "local")
end)

test("warns about a changed version spec and reports drift", function(amber, actions, logs, _, b)
  b.seed({ ["alice/example"] = { commit = A } })
  b.head_hash = B
  amber.setup({ root = root, plugins = { { "alice/example", version = "^1.2.0" } } })
  local found = false
  for _, log in ipairs(logs) do
    if log[2]:match("version spec changed") then
      found = true
    end
  end
  assert(found)
  local row = actions.amber.run({}, { op = "status" })["alice/example"]
  assert(row.locked_commit == A and row.lock_matches == false)
end)

test("reports a corrupt lockfile without overwriting it", function(amber, actions)
  local path = root .. "/test-lock.json"
  local file = assert(io.open(path, "w"))
  file:write("not json")
  file:close()
  amber.setup({ root = root, plugins = { { "dave/built", build = "make" } } })
  assert(actions.amber.run({}, { op = "info" }).lock_error)
  assert(not pcall(actions.amber.run, {}, { op = "build", plugin = "dave/built" }))
  file = assert(io.open(path, "r"))
  assert(file:read("*a") == "not json")
  file:close()
end)

test("passes a runtime context to setup", function(amber, _, _, _, behavior)
  amber.setup({ root = root, plugins = { "dave/plain" } })
  local context = assert(_G.plain_ctx, "setup must receive a context")
  assert(context.name == "dave/plain" and context.dir == root .. "/dave/plain")
  assert(context.module_dir == context.dir and context.commit == nil)
  assert(context.data_dir:match("/rex/amber/dave/plain$"))
  behavior.seed({ ["dave/plain"] = { commit = A } })
  amber.setup({ root = root, plugins = { "dave/plain" } })
  assert(_G.plain_ctx.commit == A)
end)

test("gates setup until built and builds in Rex", function(amber, actions, logs, calls, behavior)
  local spec = { "dave/built", build = "make" }
  behavior.seed({ ["dave/built"] = { commit = A } })
  amber.setup({ root = root, plugins = { spec } })
  assert(_G.built_ctx == nil, "setup must wait for the build")
  assert(logs[#logs][2]:match("run amber build"))
  assert(actions.amber.run({}, { op = "status" })["dave/built"].loaded == "unbuilt")
  assert(actions.amber.run({}, { op = "info" }).plugins[1].load_status == "unbuilt")
  assert(actions.amber.run({}, { op = "build", plugin = "dave/built" }).status == "built")
  local build = assert(called(calls, "sh", "-c"))
  assert(build.argv[3] == "make" and build.opts.cwd == root .. "/dave/built")
  assert(build.opts.env.AMBER_PLUGIN_NAME == "dave/built")
  assert(build.opts.timeout and build.opts.timeout <= 23)
  assert(behavior.lock_data.plugins["dave/built"].built == A)
  amber.setup({ root = root, plugins = { spec } })
  assert(_G.built_ctx and _G.built_ctx.commit == A)
  assert(actions.amber.run({}, { op = "status" })["dave/built"].built == true)
end)

test("a failed build is retryable", function(amber, actions, _, calls, behavior)
  behavior.seed({ ["dave/built"] = { commit = A } })
  amber.setup({ root = root, plugins = { { "dave/built", build = { "make", "make install" } } } })
  behavior.build_fail = true
  local ok, err = pcall(actions.amber.run, {}, { op = "build", plugin = "dave/built" })
  assert(not ok and tostring(err):match("build step 1 failed: build exploded"), tostring(err))
  assert(count_calls(calls, "sh") == 1, "later steps must not run after a failure")
  assert(behavior.lock_data.plugins["dave/built"].built == nil)
  behavior.build_fail = false
  assert(actions.amber.run({}, { op = "build", plugin = "dave/built" }).status == "built")
  assert(count_calls(calls, "sh") == 3)
  assert(behavior.lock_data.plugins["dave/built"].built == A)
end)

test("amber_lua_build skips plugins without a build and needs a checkout", function(amber, actions)
  amber.setup({ root = root, plugins = { "dave/plain", { "bob/missing", build = "make" } } })
  assert(actions.amber.run({}, { op = "build", plugin = "dave/plain" }).status == "no build step")
  local ok, err = pcall(actions.amber.run, {}, { op = "build", plugin = "bob/missing" })
  assert(not ok and tostring(err):match("not installed"))
  ok, err = pcall(actions.amber.run, {}, { op = "build", plugin = "nobody/none" })
  assert(not ok and tostring(err):match("unknown plugin"))
end)

test("runs function build steps and reports failures", function(amber, actions, _, calls, behavior)
  local seen
  local mode = "ok"
  behavior.seed({ ["dave/built"] = { commit = A } })
  amber.setup({
    root = root,
    plugins = {
      {
        "dave/built",
        build = function(ctx)
          seen = ctx
          if mode == "false" then
            return false
          elseif mode == "message" then
            return nil, "no compiler"
          elseif mode == "raise" then
            error("boom", 0)
          end
          return ctx.exec({ "sh", "-c", "true" })
        end,
      },
    },
  })
  assert(actions.amber.run({}, { op = "build", plugin = "dave/built" }).status == "built")
  assert(seen.name == "dave/built" and seen.commit == A)
  assert(seen.dir == root .. "/dave/built" and seen.module_dir == seen.dir)
  assert(seen.prefix == root .. "/.amber" and seen.bin_dir == root .. "/.amber/bin")
  local made, step
  for _, call in ipairs(calls) do
    made = made or (call.argv[1] == "mkdir" and call.argv[3] == seen.bin_dir)
    if call.argv[1] == "sh" and call.argv[3] == "true" then
      step = call
    end
  end
  assert(made, "the build must create the shared bin directory")
  assert(step.opts.env.AMBER_PREFIX == seen.prefix and step.opts.env.AMBER_BIN_DIR == seen.bin_dir)
  assert(actions.amber.run({}, { op = "info" }).prefix == seen.prefix)
  assert(behavior.lock_data.plugins["dave/built"].built == A)
  for failure, expected in pairs({
    ["false"] = "returned false",
    message = "no compiler",
    raise = "boom",
  }) do
    mode = failure
    local ok, err = pcall(actions.amber.run, {}, { op = "build", plugin = "dave/built" })
    assert(not ok and tostring(err):match(expected), failure .. ": " .. tostring(err))
  end
end)

test("validates build specifications", function(amber, _, logs)
  for _, build in ipairs({ 7, true, {}, { 1 }, { "" }, { make = "make" }, "   " }) do
    amber.setup({
      root = root,
      install = "manual",
      ---@diagnostic disable-next-line: assign-type-mismatch
      plugins = { { "dave/built", build = build } },
    })
    assert(logs[#logs][2]:match("invalid plugin specification"), "accepted " .. tostring(build))
  end
  amber.setup({
    root = root,
    install = "manual",
    plugins = { { "dave/built", path = root .. "/dave/built", build = "make" } },
  })
  assert(logs[#logs][2]:match("build is not supported for local plugins"))
  local before = #logs
  amber.setup({ root = root, plugins = { { "dave/plain", build = false } } })
  assert(#logs == before and _G.plain_ctx, "build = false must disable the build")
end)

test("rejects malformed built entries in the lockfile", function()
  local path = root .. "/test-lock.json"
  local file = assert(io.open(path, "w"))
  file:write("{}")
  file:close()
  local lock = assert(loadfile("amber/lock.lua"))(dofile("amber/util.lua"))
  for _, built in ipairs({ "xyz", 7 }) do
    ---@diagnostic disable-next-line: duplicate-set-field
    rex.json.decode = function()
      return {
        format = 1,
        plugins = { ["a/b"] = { commit = A, built = built } },
      }
    end
    local data, err = lock.read(path)
    assert(not data and err:match("invalid lockfile entry"), tostring(built))
  end
  ---@diagnostic disable-next-line: duplicate-set-field
  rex.json.decode = function()
    return { format = 1, plugins = { ["a/b"] = { commit = A, built = A } } }
  end
  assert(lock.read(path))
end)

test("amber_lua_build requires a lock entry", function(amber, actions, _, calls)
  amber.setup({ root = root, plugins = { { "dave/built", build = "make" } } })
  local ok, err = pcall(actions.amber.run, {}, { op = "build", plugin = "dave/built" })
  assert(not ok and tostring(err):match("no lockfile entry"), tostring(err))
  assert(count_calls(calls, "sh") == 0, "nothing may be built without a lock entry")
end)

test("does not build a drifted checkout", function(amber, actions, _, calls, behavior)
  behavior.seed({ ["dave/built"] = { commit = A } })
  behavior.head_hash = B
  amber.setup({ root = root, plugins = { { "dave/built", build = "make" } } })
  local ok, err = pcall(actions.amber.run, {}, { op = "build", plugin = "dave/built" })
  assert(not ok and tostring(err):match("checkout differs from lockfile"), tostring(err))
  assert(count_calls(calls, "sh") == 0, "a drifted checkout must not be built")
end)

test("builds outside the lockfile guard", function(amber, actions, _, calls, behavior)
  local guard = root .. "/test-lock.json.lock"
  local function held()
    local depth = 0
    for _, call in ipairs(calls) do
      if call.argv[3] == guard then
        depth = depth + (call.argv[1] == "mkdir" and 1 or -1)
      end
    end
    return depth
  end
  local during
  local move_lock = false
  behavior.seed({ ["dave/built"] = { commit = A } })
  amber.setup({
    root = root,
    plugins = {
      {
        "dave/built",
        build = function(ctx)
          during = held()
          if move_lock then
            behavior.lock_data.plugins["dave/built"].commit = C
          end
          return ctx.exec({ "sh", "-c", "true" }, { env = { EXTRA = "1" } })
        end,
      },
    },
  })
  actions.amber.run({}, { op = "build", plugin = "dave/built" })
  assert(during == 0, "the lockfile guard must be released before building")
  local build = assert(called(calls, "sh", "-c"))
  assert(build.opts.env.EXTRA == "1" and build.opts.env.AMBER_PLUGIN_NAME == "dave/built")
  assert(build.opts.env.AMBER_PLUGIN_DIR == root .. "/dave/built")
  assert(build.opts.env.AMBER_PLUGIN_MODULE_DIR == root .. "/dave/built")
  move_lock = true
  local ok, err = pcall(actions.amber.run, {}, { op = "build", plugin = "dave/built" })
  assert(not ok and tostring(err):match("lockfile changed during the build"), tostring(err))
end)

test("rejects expired build budgets", function()
  local build = assert(loadfile("amber/build.lua"))(dofile("amber/util.lua"))
  local ok, err = build.run({ name = "a/b", build = { "make" } }, A, os.time() - 1)
  assert(not ok and err:match("time budget exhausted"))
end)

test("reports auto_update and native_notifications options", function(amber, actions)
  amber.setup({ root = root, plugins = {} })
  local info = actions.amber.run({}, { op = "info" })
  assert(info.auto_update == true and info.native_notifications == false)
  amber.setup({
    root = root,
    auto_update = false,
    native_notifications = { enabled = true },
    plugins = {},
  })
  info = actions.amber.run({}, { op = "info" })
  assert(info.auto_update == false and info.native_notifications == true)
end)

test("rejects malformed auto_update and native_notifications", function(amber, actions, logs)
  local start = #logs
  amber.setup({ root = root, auto_update = "yes", plugins = {} })
  assert(#logs == start + 1 and logs[#logs][2]:match("auto_update must be a boolean"))
  amber.setup({ root = root, native_notifications = true, plugins = {} })
  assert(#logs == start + 2 and logs[#logs][2]:match("native_notifications must be a table"))
  amber.setup({ root = root, native_notifications = { sound = true }, plugins = {} })
  assert(#logs == start + 3 and logs[#logs][2]:match("unknown native_notifications option: sound"))
  amber.setup({ root = root, native_notifications = { enabled = "yes" }, plugins = {} })
  assert(
    #logs == start + 4 and logs[#logs][2]:match("native_notifications%.enabled must be a boolean")
  )
  assert(actions.amber == nil)
end)

test("amber_info reports every plugin in order", function(amber, actions)
  amber.setup({
    root = root,
    plugins = {
      {
        "elly/utility",
        subdir = "panes/tools",
        main = "tools",
        build = { "make", function() end },
      },
      { "bob/local", path = root .. "/bob" },
      { "old/thing", enabled = false, version = "v1.0.0" },
    },
  })
  local info = actions.amber.run({}, { op = "info" })
  assert(info.version == amber.version and info.root == root and info.dir:sub(-1) ~= "/")
  assert(info.lockfile == root .. "/test-lock.json" and info.lock_error == nil)
  local p = info.plugins
  assert(#p == 3 and p[1].name == "elly/utility@panes/tools" and p[1].subdir == "panes/tools")
  assert(p[1].dir == root .. "/elly/utility--panes-tools" and p[1].parent == root .. "/elly")
  assert(p[1].module_dir == p[1].dir .. "/panes/tools" and p[1].load_status == "unbuilt")
  assert(p[1].url == "https://github.com/elly/utility.git" and p[1].data_dir)
  assert(p[1].build[1].type == "shell" and p[1].build[1].command == "make")
  assert(p[1].build[2].type == "lua" and p[1].build[2].command == nil)
  assert(p[2].local_path == true and p[2].dir == root .. "/bob")
  assert(p[3].enabled == false and p[3].version == "v1.0.0" and p[3].load_status == "disabled")
end)

test("actions open the CLI in a floating pane", function(amber, actions, _, _, behavior)
  amber.setup({
    root = root,
    plugins = { "alice/example", { "elly/utility", subdir = "panes/tools", main = "tools" } },
  })
  local result = actions.amber_update.run(session, { plugin = "elly/utility@panes/tools" })
  assert(result.opened == "layer:1")
  local layer = behavior.layer
  assert(layer.focus == true and layer.bounds[1] == 0.125 and layer.bounds[2] == 0.125)
  assert(layer.bounds[3] == 0.75 and layer.bounds[4] == 0.75)
  local block = layer.layout.block
  assert(block.flavor == "com.superlogical.terminal.shell" and block.options.shell == "none")
  local argv = block.options.command
  assert(argv[1] == root .. "/bin-amber" and argv[2] == "update")
  assert(argv[3] == "elly/utility@panes/tools" and argv[4] == nil)
  for action, subcommand in pairs({
    amber_install = "install",
    amber_restore = "restore",
    amber_build = "build",
    amber_outdated = "outdated",
    amber_clean = "clean",
  }) do
    actions[action].run(session, {})
    local command = behavior.layer.layout.block.options.command
    assert(command[2] == subcommand and command[3] == nil, action)
  end
  actions.amber.run(session, {})
  assert(#behavior.layer.layout.block.options.command == 1)
  local ok, err = pcall(actions.amber_update.run, session, { plugin = "nobody/none" })
  assert(not ok and tostring(err):match("unknown plugin: nobody/none"))
end)

test("explains a missing session or CLI", function(amber, actions, logs)
  amber.setup({ root = root, plugins = { "alice/example" } })
  local ok, err = pcall(actions.amber_update.run, {}, {})
  assert(
    not ok and tostring(err):match("no Rex session") and tostring(err):match("bin%-amber update")
  )
  amber.setup({ root = root, cli = root .. "/nope", plugins = { "alice/example" } })
  ok, err = pcall(actions.amber_update.run, session, {})
  assert(not ok and tostring(err):match("Amber CLI not found at " .. root .. "/nope"))
  local before = #logs
  amber.setup({ root = root, cli = "relative/amber", plugins = { "alice/example" } })
  assert(#logs == before + 1 and logs[#logs][2]:match("cli must be an absolute path"))
  assert(
    actions.amber_info == nil and actions.amber_status == nil and actions.amber_lua_build == nil
  )
  ok, err = pcall(actions.amber.run, {}, { op = "nope" })
  assert(not ok and tostring(err):match("unknown op: nope"))
  assert(type(actions.amber.run({}, { op = "status" })) == "table")
end)

test("imports plugin specs and actions from directories", function(amber, actions, logs)
  -- The stub's rex.action, which every plugin and file must leave in place.
  local original_action = rex.action
  amber.setup({
    root = root,
    plugins = { { import = root .. "/imports/specs" }, { import = "x", main = "y" } },
    actions = { { import = root .. "/imports/actions" }, "bad", { import = root .. "/nope" } },
  })
  local report = actions.amber.run({}, { op = "status" })
  assert(report["alice/example"].loaded == "loaded" and _G.plugin_message == "imported")
  assert(report["carol/shared"] and report["bob/missing"] and not report["never/loaded"])
  assert(report["erin/one"] and report["erin/two"])
  assert(actions.set_one.category == "Git" and actions.set_two.category == "Own")
  assert(actions.list_one and actions.self_one)
  -- A broken file must still leave rex.action as it found it.
  assert(actions.after_error)
  assert(rex.action == original_action, "rex.action was not restored")
  local lines = {}
  for _, log in ipairs(logs) do
    lines[#lines + 1] = log[2]
  end
  local text = table.concat(lines, "\n")
  assert(text:match("specs/c%.lua: .*broken spec file"), text)
  assert(text:match("only the import field"), text)
  assert(text:match("actions/d%.lua: .*must return nothing"), text)
  assert(text:match("actions entries must be"), text)
  assert(text:match("import " .. root:gsub("%p", "%%%0") .. "/nope: "), text)
end)

test("reports amber's, plugins', and action files' actions", function(amber, actions)
  amber.setup({
    root = root,
    plugins = { "frank/actioned", "alice/example" },
    actions = { { import = root .. "/imports/actions" } },
  })
  local info = actions.amber.run({}, { op = "info" })
  local rows, by_name = info.actions, {}
  for _, row in ipairs(rows) do
    by_name[row.name] = row
  end

  -- Amber's own actions come first, tagged as amber's.
  local own_names = {
    "amber",
    "amber_install",
    "amber_update",
    "amber_restore",
    "amber_build",
    "amber_outdated",
    "amber_clean",
  }
  for i, name in ipairs(own_names) do
    assert(rows[i].name == name, "order: row " .. i .. " is " .. tostring(rows[i].name))
    assert(rows[i].kind == "amber" and rows[i].source == "amber")
  end
  assert(by_name.amber.title == "Amber: Open" and by_name.amber.args == "op?, plugin?")
  assert(by_name.amber_install.args == "plugin?" and by_name.amber_clean.args == nil)

  -- Plugin actions follow, tagged with the plugin that registered them.
  assert(rows[8].name == "frank_one" and rows[9].name == "frank_two", "order")
  local one = by_name.frank_one
  assert(one.kind == "plugin" and one.source == "frank/actioned")
  assert(one.title == "Frank: One" and one.description == "Does the first thing.")
  assert(one.args == "force?, plugin?", tostring(one.args))
  assert(by_name.frank_two.kind == "plugin" and by_name.frank_two.description == nil)

  -- Action files follow, tagged with the file that declared them.
  local function source(name)
    return tostring(by_name[name] and by_name[name].source)
  end
  assert(source("set_one"):match("imports/actions/a%.lua$"), source("set_one"))
  assert(by_name.set_one.kind == "file" and by_name.set_one.title == "One")
  assert(by_name.set_one.category == "Git" and by_name.set_two.category == "Own")
  assert(source("list_one"):match("imports/actions/b%.lua$"), source("list_one"))
  assert(source("self_one"):match("imports/actions/c%.lua$"), source("self_one"))
  assert(source("after_error"):match("imports/actions/e%.lua$"), source("after_error"))
  assert(by_name.after_error.description == "Registered after a broken file.")

  -- A file that registers and then raises keeps its action: Rex keeps it too.
  assert(by_name.pre_error and by_name.pre_error.kind == "file", "pre_error missing")
end)

test("lists no actions for a plugin whose setup fails", function(amber, actions)
  amber.setup({
    root = root,
    plugins = { "gina/timid" },
    actions = { { import = root .. "/imports/actions" } },
  })
  local info = actions.amber.run({}, { op = "info" })
  local names = {}
  for _, row in ipairs(info.actions) do
    names[row.name] = true
  end
  -- setup registered one action before raising, and the plugin reports the error.
  assert(not names.timid_one, "an action from a failed setup was listed")
  assert(names.pre_error, "the action files did not load after a failed setup")
  assert(
    info.plugins[1].load_status == "error" and info.plugins[1].load_error:match("setup exploded")
  )
end)

test("expands a leading ~ to $HOME in paths", function(amber, actions, logs)
  local getenv = os.getenv
  ---@diagnostic disable-next-line: duplicate-set-field
  os.getenv = function(name)
    if name == "HOME" then
      return root
    end
    return getenv(name)
  end
  local ok, err = pcall(function()
    amber.setup({
      root = "~",
      lockfile = "~/test-lock.json",
      cli = "~/bin-amber",
      plugins = { { "alice/example", path = "~/alice/example", opts = { message = "tilde" } } },
    })
    assert(_G.plugin_message == "tilde")
    local info = actions.amber.run({}, { op = "info" })
    assert(info.root == root and info.lockfile == root .. "/test-lock.json")
    assert(info.plugins[1].dir == root .. "/alice/example")
    local before = #logs
    amber.setup({ root = root, cli = "~nobody/amber", plugins = {} })
    assert(#logs == before + 1 and logs[#logs][2]:match("cli must be an absolute path"))
    amber.setup({ root = root, plugins = { { "alice/example", path = "~nobody/example" } } })
    assert(logs[#logs][2]:match("plugin path must be absolute"))
  end)
  os.getenv = getenv
  assert(ok, err)
end)

test("ignores empty and relative XDG directories", function(amber, actions)
  local getenv = os.getenv
  local env = {}
  ---@diagnostic disable-next-line: duplicate-set-field
  os.getenv = function(name)
    if env[name] ~= nil then
      return env[name]
    end
    return getenv(name)
  end
  local ok, err = pcall(function()
    env = { HOME = root, XDG_DATA_HOME = "", XDG_STATE_HOME = "state" }
    amber.setup({ plugins = {} })
    local info = actions.amber.run({}, { op = "info" })
    assert(info.root == root .. "/.local/share/rex/plugins", info.root)
    assert(info.state_root == root .. "/.local/state/rex/amber", info.state_root)
  end)
  os.getenv = getenv
  assert(ok, err)
end)

test(
  "reads HEAD from files and skips the version check when the lock matches",
  function(amber, _, _, calls, behavior)
    local A = string.rep("a", 40)
    local function put(path, text)
      local file = assert(io.open(path, "w"))
      file:write(text)
      file:close()
    end
    -- Loose refs, packed refs, and a symbolic HEAD are all read without Git.
    put(root .. "/fast/repo/.git/HEAD", "ref: refs/heads/main\n")
    put(root .. "/fast/repo/.git/refs/heads/main", A .. "\n")
    put(root .. "/fast/packed/.git/HEAD", "ref: refs/heads/main\n")
    put(
      root .. "/fast/packed/.git/packed-refs",
      "# pack-refs with: peeled fully-peeled sorted\n" .. A .. " refs/heads/main\n"
    )
    behavior.seed({
      ["fast/repo"] = { commit = A, version = "^1.2.0" },
      ["fast/packed"] = { commit = A, version = "^1.2.0" },
    })
    amber.setup({
      root = root,
      plugins = { { "fast/repo", version = "^1.2.0" }, { "fast/packed", version = "^1.2.0" } },
    })
    assert(
      count_calls(calls, "git") == 0,
      "expected no Git process, got " .. count_calls(calls, "git")
    )
  end
)

test("a plugins value that is not a list is logged, not raised", function(amber, _, logs)
  local ok, err = pcall(amber.setup, { root = root, install = "manual", plugins = "alice/example" })
  assert(ok, "setup raised out of the Rex config instead of logging: " .. tostring(err))
  assert(logs[#logs] and logs[#logs][1] == "error", "no diagnostic for a non-list plugins value")
end)

test(
  "a plugins table that is not a list is logged, not silently dropped",
  function(amber, actions, logs)
    local before = #logs
    amber.setup({ root = root, install = "manual", plugins = { import = root .. "/imports/specs" } })
    local declared = #actions.amber.run({}, { op = "info" }).plugins
    local errors = 0
    for i = before + 1, #logs do
      if logs[i][1] == "error" then
        errors = errors + 1
      end
    end
    assert(declared > 0 or errors > 0, "a { import = ... } plugins table was silently dropped")
  end
)

test("rex.plugin finds block modules during setup only", function(amber, actions)
  local found
  -- Like Rex, look the module up in package.path and not in package.loaders.
  rex.plugin = function(entry)
    local relative = entry.module:gsub("%.", "/")
    for pattern in package.path:gmatch("[^;]+") do
      local path = pattern:gsub("%?", relative)
      local file = io.open(path, "r")
      if file then
        file:close()
        found = path
        return
      end
    end
  end
  local before = package.path
  local function load(opts)
    found, package.loaded.blocky = nil, nil
    amber.setup({
      root = root,
      plugins = { { "gina/blocky", path = root .. "/gina/blocky", opts = opts } },
    })
    assert(found == root .. "/gina/blocky/lua/blocky/block.lua", tostring(found))
    return actions.amber.run({}, { op = "status" })["gina/blocky"].loaded
  end
  assert(load({}) == "loaded" and package.path == before)
  assert(load({ fail = true }) == "error" and package.path == before, "path leaked after an error")
  assert(load({ extend = ";/own/?.lua" }) == "loaded")
  assert(package.path == before .. ";/own/?.lua", "a plugin's own path change was lost")
end)

print("tests passed")
