-- ABOUTME: Rex block that lists what every Claude session is waiting on David for.
-- ABOUTME: Reads one JSON file per session; Enter jumps to the session, a answers it.
local DIR = rex.fs.home_dir() .. "/.cache/claude-board"
local JOBS = rex.fs.home_dir() .. "/.claude/jobs"
local TERMINAL = "com.superlogical.terminal"
local style = rex.tui.style
local MAUVE, RED, DIM = style{ fg = "#c6a0f6", bold = true }, style{ fg = "#ed8796", bold = true }, style{ dim = true }
local TITLE, SELECTED = style{ bold = true }, style{ bg = "#494d64", bold = true }

-- Turns a board line into plain terminal text: no links, padding, bold marks or escapes.
local function plain(s)
  s = s:gsub("\\(%p)", "%1"):gsub("&nbsp;", " "):gsub("%[([^%]]*)%]%(https?://[^%)]*%)", "%1"):gsub("%*%*", ""):gsub("`", "")
  return (s:gsub("%s+", " "):gsub("^ ", ""):gsub(" $", ""))
end

local function age(updated)
  local ok, t = pcall(rex.time.parse, updated)
  local s = ok and type(t) == "number" and rex.time.now() - t or nil
  if not s then return "" end
  if s < 3600 then return math.floor(s / 60) .. "m" elseif s < 86400 then return math.floor(s / 3600) .. "h" end
  return math.floor(s / 86400) .. "d"
end

-- Says whether a board's session can still be opened. A background session ends
-- without removing its board, and its job folder goes away with it.
local function exists(board)
  return not board.job or (pcall(function() assert(rex.fs.read(JOBS .. "/" .. board.job .. "/state.json")) end))
end

-- Reads every board file. A file that is half written or broken is skipped.
local function load(self)
  local boards = {}
  for _, entry in ipairs(rex.fs.list(DIR) or {}) do
    local name = type(entry) == "table" and entry.name or entry
    if name:match("%.json$") then
      local ok, board = pcall(function() return rex.json.decode(rex.fs.read(DIR .. "/" .. name)) end)
      if ok and type(board) == "table" and board.items and exists(board) then boards[#boards + 1] = board end
    end
  end
  table.sort(boards, function(a, b) return a.updated > b.updated end)
  local rows, waiting = {}, 0
  for _, board in ipairs(boards) do
    local first = true
    for _, item in ipairs(board.items) do
      local mine = item.line:sub(1, 4) == "🙋"
      if mine then waiting = waiting + 1 end
      if mine or self.state.all then
        rows[#rows + 1] = { board = board, item = item, mine = mine, first = first, text = plain(item.line), key = board.id .. plain(item.line) }
        first = false
      end
    end
  end
  local index = 1
  for i, row in ipairs(rows) do if row.key == self.state.key then index = i end end
  self.cache.rows, self.cache.waiting, self.cache.sessions = rows, waiting, #boards
  self.state.index = index
end

local function current(self) return (self.cache.rows or {})[self.state.index or 1] end

local function move(self, by)
  local n = #(self.cache.rows or {})
  self.state.index = math.max(1, math.min(n, (self.state.index or 1) + by))
  local row = current(self); self.state.key = row and row.key
  self.cache.note = nil
end

-- Finds the session and window of the first block that matches. rex.block only
-- looks in the pane's own session.
local function find(matches)
  local list = rex.call("session.list", {})
  for _, session in ipairs(list and list.sessions or {}) do
    local held = rex.call("session.list_blocks", { session_id = session.session_id })
    for _, block in ipairs(held and held.blocks or {}) do
      block.session_id = session.session_id
      if matches(block) then return session.session_id, block.window_id, block.block_id end
    end
  end
end

-- Returns the session, window and block where a board's session runs. A background
-- session has no pane, so its place is a tab that is attached to it, if one is open.
local function place_of(board)
  local label = board.job and "claude " .. board.job
  return find(function(block)
    if label then return block.label == label end
    return block.block_id == board.block
  end)
end

-- Opens a tab that is attached to a background session, in the Rex session it was
-- started from. If that pane is closed, it takes the first one without the board.
local function attach(self, board)
  local session = find(function(block) return block.block_id == board.block end)
  if not session then
    local own = find(function(block) return block.block_id == self.id end)
    session = find(function(block) return block.session_id ~= own end)
  end
  local made, err = rex.call("session.new_window", { session_id = session, window_label = board.name, layout = { block = {
    flavor = TERMINAL .. ".shell", label = "claude " .. board.job,
    options = { command = { "claude", "attach", board.job }, interactive = true } } } })
  if not made then return nil, err end
  rex.sleep(0.3) -- lets the app learn about the tab first
  return session, made.window_id, made.block_ids[1]
end

-- Shows the session in the app that pressed the key: several can be connected.
local function jump(self, _, ctx)
  local row = current(self)
  if not row then return end
  local session, window, block = place_of(row.board)
  if not session and row.board.job then
    session, window, block = attach(self, row.board)
    if not session then self.cache.note = "Could not open " .. row.board.name .. ": " .. tostring(window) return end
  end
  if not session then self.cache.note = "The pane of " .. row.board.name .. " is closed." return end
  local done, err = rex.call("session.focus_block", { session_id = session, block_id = block })
  if not done then self.cache.note = "Could not jump: " .. tostring(err) return end
  local shown, why = rex.call("client.perform", { client_id = ctx.client_id, action = "session.select",
    args = { session_id = session, window_id = window } })
  self.cache.note = shown and "Showing " .. row.board.name or "Focused " .. row.board.name .. ", but the app did not show it: " .. tostring(why)
end

-- Shows this board in the app that called. It answers the call first, because
-- the app may not act on a request while it waits for the answer.
local function show(self, args, ctx)
  rex.after(0, function()
    rex.call("session.focus_block", { session_id = args.session_id, block_id = self.id })
    local shown, why = rex.call("client.perform", { client_id = ctx.client_id, action = "session.select", args = args })
    self.cache.note = not shown and "The app did not show the board: " .. tostring(why) or nil
  end)
end

-- Types the answer into the session's terminal, after the item's number.
local function answer(self)
  local row = current(self)
  if not row then return end
  local session, _, block = place_of(row.board)
  if not session then
    self.cache.note = row.board.job and "This is a background session. Press enter to open it, then answer there."
      or "The pane of " .. row.board.name .. " is closed."
    return
  end
  local id = row.text:match("^%D*(%d+)%.")
  if not id then self.cache.note = "This item has no number to answer." return end
  local reply = self:input{ title = row.board.name .. ", item " .. id }
  if not reply or reply == "" then return end
  local text = id .. " " .. reply
  local done, err = rex.call(TERMINAL .. ".input", { session_id = session, block_id = block,
    args = { parts = { { paste = text }, { key = "enter" } } } })
  self.cache.note = done and "Sent \"" .. text .. "\" to " .. row.board.name or "Not sent: " .. tostring(err)
end

rex.block_type{
  name = "com.poblador.board.waiting", title = "Board",
  description = "What every Claude session is waiting on you for.",
  create = function(self) load(self); self:every(2, function() load(self) end) end,
  draw = function(self, frame)
    local rows = self.cache.rows or {}
    local head, body = frame:cut_top(2)
    head:print(2, 1, MAUVE, "🙋 " .. (self.cache.waiting or 0) .. " waiting")
    head:print_right(1, DIM, (self.cache.sessions or 0) .. " sessions ")
    local foot
    body, foot = body:cut_bottom(1)
    foot:hints{ { key = "enter", label = "jump" }, { key = "a", label = "answer" }, { key = "tab", label = self.state.all and "only mine" or "show all" } }
    if #rows == 0 then body:print(2, 1, DIM, "Nothing for you.") return end
    local row = rows[self.state.index] or rows[1]
    local width = math.max(10, frame.width - 2)
    local lines = {}
    for _, l in ipairs(rex.text.wrap(row.text, width)) do lines[#lines + 1] = l end
    for _, d in ipairs(row.item.detail or {}) do for _, l in ipairs(rex.text.wrap("  " .. plain(d), width)) do lines[#lines + 1] = l end end
    local list, detail = body:cut_bottom(math.min(#lines + 3, math.floor(body.height / 2)))
    detail:print(1, 1, DIM, string.rep("─", detail.width))
    detail:print(2, 2, TITLE, row.board.name)
    detail:print_right(2, DIM, age(row.board.updated) .. " ago ")
    for i, l in ipairs(lines) do if i + 2 <= detail.height then detail:print(2, i + 2, l) end end
    if self.cache.note then detail:print(2, detail.height, RED, rex.text.truncate(self.cache.note, width)) end
    local items = {}
    for i, r in ipairs(rows) do items[i] = { r.first and r.board.name or "", r.text } end
    list:list{ items = items, selected = self.state.index, selected_style = SELECTED,
      columns = { { width = 16 }, { min_width = 10 } } }
  end,
  methods = {
    next = { title = "Next Line", description = "Select the next line.", keys = { "j", "down" }, repeats = true, run = function(self) move(self, 1) end },
    previous = { title = "Previous Line", description = "Select the previous line.", keys = { "k", "up" }, repeats = true, run = function(self) move(self, -1) end },
    jump = { title = "Jump to Session", description = "Show the session of the selected line.", keys = "enter", run = jump },
    answer = { title = "Answer Item", description = "Type an answer into the session of the selected line.", keys = "a", run = answer },
    show = { description = "Show this board in the calling app.", args = { session_id = "string", window_id = "string" }, run = show },
    toggle_all = { title = "Show All Items", description = "Switch between your items and all items.", keys = "tab",
      run = function(self) self.state.all = not self.state.all; load(self) end },
  },
}
