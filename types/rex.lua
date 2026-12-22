---@meta

---@class RexExecOptions
---@field cwd? string
---@field env? table<string, string|boolean>
---@field timeout? number

---@class RexExecResult
---@field ok boolean
---@field code integer
---@field stdout string
---@field stderr string
---@field signal? string
---@field timed_out? boolean

---@class RexActionArgs
---@field plugin? string
---@field op? string
---@field [string] any

---@class RexAction
---@field name string
---@field title string
---@field description? string A longer explanation for the command palette
---@field category? string
---@field args? table<string, string>|table Argument types, or a JSON Schema
---@field keywords? string
---@field run fun(ctx: table, args: RexActionArgs): table?

---@class RexJson
---@field encode fun(value: any, opts?: table): string?, string?
---@field decode fun(text: string): any, string?

---@class RexLayer
---@field layer_id string?
---@field block_ids string[]?

---@class RexSession
---@field new_layer fun(args: table): RexLayer
---@field new_split fun(args: table): table?, string?

---@class RexLayout
---@field block fun(args: table): table

---@class RexActionContext
---@field session_id? string
---@field block_id? string
---@field client_id? string
---@field origin? string
---@field server? table

---@class RexExec
---@overload fun(argv: string[], opts?: RexExecOptions): RexExecResult?, string?
---@field session fun(argv: string[], opts?: table): RexSessionExecResult?, string?

---@class RexSessionExecResult
---@field ok boolean
---@field code integer
---@field output string

---@class RexUi
---@field pick fun(args: table): any, string?

---@class RexTui
---@field style fun(args: table): fun(text: string): any

---@class RexApi
---@field exec RexExec
---@field action fun(action: RexAction)
---@field log fun(level: string, message: string)
---@field json RexJson
---@field session RexSession
---@field layout RexLayout
---@field plugin? fun(plugin: table) Declares a block plugin (Rex 1.1, experimental)
---@field ui RexUi
---@field settings table What `rex.plugin` was given; only in a block plugin's process
---@field block_type fun(block: table) Only in a block plugin's process
---@field tui RexTui Only in a block plugin's process

---@type RexApi
---@diagnostic disable-next-line: missing-fields
rex = {}
