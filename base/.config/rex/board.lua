-- ABOUTME: Rex block that lists what every Claude session is waiting on David for.
-- ABOUTME: Reads one JSON file per session; enter jumps to it, right opens a question with its answers.
local DIR = rex.fs.home_dir() .. "/.cache/claude-board"
local JOBS, SESSIONS = rex.fs.home_dir() .. "/.claude/jobs", rex.fs.home_dir() .. "/.claude/sessions"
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

-- Reads every JSON file in a folder. One that is half written or broken is skipped.
local function read_all(dir)
  local found = {}
  for _, entry in ipairs(rex.fs.list(dir) or {}) do
    local name = type(entry) == "table" and entry.name or entry
    if name:match("%.json$") then
      local ok, value = pcall(function() return rex.json.decode(rex.fs.read(dir .. "/" .. name)) end)
      if ok and type(value) == "table" then found[#found + 1] = value end
    end
  end
  return found
end

-- Returns the boards of the sessions that can still be opened, with each session's
-- name and state. Claude Code keeps a file for each session that runs. A background
-- session can also be opened while it is stopped, as long as its job folder exists.
local function read_boards()
  local running, boards = {}, {}
  for _, session in ipairs(read_all(SESSIONS)) do if session.sessionId then running[session.sessionId] = session end end
  for _, board in ipairs(read_all(DIR)) do
    local session = running[board.id]
    if board.items and (session or board.job and pcall(function() assert(rex.fs.read(JOBS .. "/" .. board.job .. "/state.json")) end)) then
      board.name = session and session.name or board.name
      board.working = session ~= nil and session.status == "busy"
      boards[#boards + 1] = board
    end
  end
  return boards
end

local function load(self)
  local boards = read_boards()
  table.sort(boards, function(a, b) return a.updated > b.updated end)
  local rows, waiting = {}, 0
  local sent = self.cache.sent or {}
  for _, board in ipairs(boards) do
    for _, item in ipairs(board.items) do
      local mine = item.line:sub(1, 4) == "🙋"
      local text = plain(item.line)
      local key = board.id .. " " .. (text:match("^%D*(%d+)%.") or text)
      local answered = sent[key] == board.updated
      if mine and not answered then waiting = waiting + 1 end
      if mine or self.state.all then
        rows[#rows + 1] = { board = board, item = item, text = text, key = key, answered = answered }
      end
    end
  end
  local index
  for i, row in ipairs(rows) do if row.key == self.state.key then index = i end end
  local open = self.cache.open
  if open and (not index or rows[index].text ~= open.text) then
    -- The open question changed or went away: never leave an answer selected on another one.
    self.cache.choice = 0
    if index then open.text = rows[index].text else self.cache.open, self.cache.note = nil, "That question is no longer open." end
  end
  index = index or math.max(1, math.min(#rows, self.state.index or 1))
  self.cache.rows, self.cache.waiting, self.cache.sessions = rows, waiting, #boards
  self.state.index, self.state.key = index, rows[index] and rows[index].key
end

local function current(self) return (self.cache.rows or {})[self.state.index or 1] end

local function select(self, index)
  local row = (self.cache.rows or {})[index]
  if not row then return end
  self.state.index, self.state.key = index, row.key
  self.cache.note, self.cache.choice, self.cache.scroll = nil, 0, 0
  if self.cache.open then self.cache.open = { text = row.text } end
end

-- Selects the first line of the next or previous session.
local function select_session(self, by)
  local rows, index = self.cache.rows or {}, self.state.index or 1
  if not rows[index] then return end
  local board = rows[index].board
  while rows[index] and rows[index].board == board do index = index + by end
  if not rows[index] then return end
  while rows[index - 1] and rows[index - 1].board == rows[index].board do index = index - 1 end
  select(self, index)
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

-- Types a message into the terminal of a board's session. compose returns the
-- message, or nil to send nothing. Returns whether it was sent.
local function type_into(self, board, compose)
  local session, _, block = place_of(board)
  if not session then
    self.cache.note = board.job and "This is a background session. Press enter to open it first."
      or "The pane of " .. board.name .. " is closed."
    return false
  end
  local text, sent = compose()
  if not text then return false end
  local done, err = rex.call(TERMINAL .. ".input", { session_id = session, block_id = block,
    args = { parts = { { paste = text }, { key = "enter" } } } })
  self.cache.note = done and (sent or "Sent \"" .. text .. "\"") .. " to " .. board.name or "Not sent: " .. tostring(err)
  return done ~= nil
end

-- Sends a reply about the selected item. compose returns what comes after the
-- item's number, or nil to send nothing.
local function send(self, compose)
  local row = current(self)
  if not row then return end
  local id = row.text:match("^%D*(%d+)%.")
  if not id then self.cache.note = "This item has no number to answer." return end
  local done = type_into(self, row.board, function()
    local reply = compose(row, id)
    return reply and reply ~= "" and id .. " " .. reply or nil
  end)
  if not done then return end
  self.cache.sent = self.cache.sent or {}
  self.cache.sent[row.key], row.answered = row.board.updated, true
  self.cache.open = nil
end

-- Returns the lettered answers in a text such as "Which one? A. short, B. long".
local function inline_letters(text)
  local found, from = {}, 1
  for _, letter in ipairs{ "A", "B", "C", "D", "E", "F" } do
    local first, last = text:find("%f[%w]" .. letter .. "%. ", from)
    if not first then break end
    found[#found + 1] = { reply = letter, first = first, last = last }
    from = last
  end
  if #found < 2 then return {} end
  for i, f in ipairs(found) do
    local body = text:sub(f.last + 1, found[i + 1] and found[i + 1].first - 1 or #text)
    f.text = body:gsub(" *→.*$", ""):gsub("[,;%s]+$", "")
  end
  return found
end

-- Returns the answers to choose from: the item's lettered ones, or its
-- recommendation with yes and no. Each has the reply that is sent.
local function answers(row)
  local list = {}
  for _, line in ipairs(row.item.detail or {}) do
    local letter, text = plain(line):match("^([A-F])%. *(.*)$")
    if letter then list[#list + 1] = { reply = letter, text = text } end
  end
  if #list == 0 then list = inline_letters(row.text) end
  if #list == 0 then
    local advice = row.text:match(".*→ *(.+)$")
    local yes, no = advice == "y", advice == "n"
    if advice and not yes and not no then list[1] = { reply = ".", text = "as recommended: " .. advice } end
    list[#list + 1] = { reply = "y", text = "yes" .. (yes and " ← rec" or "") }
    list[#list + 1] = { reply = "n", text = "no" .. (no and " ← rec" or "") }
  end
  list[#list + 1] = { label = "a", text = "write an answer" }
  list[#list + 1] = { reply = "?", label = "e", text = "ask for an explanation" }
  return list
end

local function answer(self)
  send(self, function(row, id) return self:input{ title = "Answer to " .. row.board.name .. " " .. id } end)
end

local function explain(self) send(self, function() return "?" end) end

-- Asks the selected item's session to bring its board up to date.
local function check(self)
  local row = current(self)
  if not row then return end
  type_into(self, row.board, function()
    return "Check whether each open item on your board is still open, and close the ones that are settled. "
      .. "Only look, don't start or finish any work. Then show the board again.", "Sent a check request"
  end)
end

-- Sends the chosen answer of the open question. With none chosen, it jumps.
local function enter(self, args, ctx)
  local choice = self.cache.open and current(self) and answers(current(self))[self.cache.choice or 0]
  if not choice then return jump(self, args, ctx) end
  if not choice.reply then return answer(self) end
  send(self, function() return choice.reply end)
end

local function wrapped(lines, text, width, indent, hang)
  if text == "" then lines[#lines + 1] = { text = "" } return end
  for i, l in ipairs(rex.text.wrap(text, math.max(10, width - #indent - #(hang or "")))) do
    lines[#lines + 1] = { text = indent .. (i > 1 and hang or "") .. l }
  end
end

-- Draws the question with its answers, and below them what its session wrote
-- above the board, which scrolls on its own.
local function draw_open(self, body, row)
  local width, choice = math.max(20, body.width - 3), self.cache.choice or 0
  local top, shown = {}, 1
  wrapped(top, row.text, width, "", "")
  for _, line in ipairs(top) do line.style = TITLE end
  top[#top + 1] = { text = "" }
  for i, a in ipairs(answers(row)) do
    local from = #top + 1
    wrapped(top, (a.label or a.reply) .. "  " .. a.text, width, "  ", "   ")
    if i == choice then
      for n = from, #top do top[n].style = SELECTED end
      shown = #top
    end
  end
  local height = math.min(#top, math.max(3, body.height - 5))
  local skip = math.max(0, shown - height)
  local head, rest = body:cut_top(height)
  for i = 1, height do
    local line = top[i + skip]
    if line and line.style then head:print(2, i, line.style, line.text) elseif line then head:print(2, i, line.text) end
  end
  rest:print(1, 1, DIM, string.rep("─", rest.width))
  local _, text = rest:cut_top(1)
  local lines, context = {}, row.board.context or ""
  if context == "" then wrapped(lines, "The last reply has no text above its board. Ask for an explanation with e.", width, "") end
  for line in (context .. "\n"):gmatch("(.-)\n") do wrapped(lines, plain((line:gsub("^#+ ", ""))), width, line:match("^ *")) end
  local last = math.max(0, #lines - text.height)
  self.cache.page, self.cache.scroll = math.max(1, text.height - 1), math.min(self.cache.scroll or 0, last)
  for i = 1, text.height do
    local line = lines[i + self.cache.scroll]
    if line then text:print(2, i, line.text) end
  end
  if self.cache.scroll < last then text:print_right(text.height, DIM, " pgdn for more ") end
end

-- Returns the list's lines, one per session with its items under it, and the line
-- of the selected item.
local function tree(rows, index, all)
  local items, selected = {}, 1
  for i, row in ipairs(rows) do
    local board = row.board
    if i == 1 or rows[i - 1].board ~= board then
      items[#items + 1] = MAUVE(board.name .. "  " .. (board.working and "working, " or "") .. age(board.updated) .. " ago")
    end
    local line = "   " .. (row.answered and "✓ " or "") .. (all and row.text or (row.text:gsub("^🙋 *", "")))
    items[#items + 1] = row.answered and DIM(line) or line
    if i == index then selected = #items end
  end
  return items, selected
end

-- Moves through the questions, or through the answers of the open one.
local function step(self, by)
  if not self.cache.open then select(self, (self.state.index or 1) + by) return end
  local row = current(self)
  self.cache.note = nil
  self.cache.choice = math.max(0, math.min(row and #answers(row) or 0, (self.cache.choice or 0) + by))
end

local function stride(self, by)
  if self.cache.open then select(self, (self.state.index or 1) + by) else select_session(self, by) end
end

local function scroll(self, by) self.cache.scroll = math.max(0, (self.cache.scroll or 0) + by * (self.cache.page or 1)) end

local function open(self)
  local row = current(self)
  if not row then return end
  self.cache.open, self.cache.choice, self.cache.scroll, self.cache.note = { text = row.text }, 0, 0, nil
end

local function close(self) self.cache.open, self.cache.note = nil, nil end

-- Returns the keys for the footer. enter names what it does now.
local function hints(self)
  if not self.cache.open then
    return { { key = "↑↓", label = "question" }, { key = "⇧↑↓", label = "session" }, { key = "→", label = "open" }, { key = "c", label = "check" },
      { key = "enter", label = "go to session" }, { key = "tab", label = self.state.all and "only mine" or "show all" } }
  end
  local row = current(self)
  local choice = row and answers(row)[self.cache.choice or 0]
  return { { key = "↑↓", label = "answer" }, { key = "⇧↑↓", label = "question" }, { key = "←", label = "back" },
    { key = "enter", label = not choice and "go to session" or choice.reply and "send " .. choice.reply or "write" } }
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
    foot:hints(hints(self))
    if #rows == 0 then body:print(2, 1, DIM, "Nothing for you.") return end
    local row = rows[self.state.index] or rows[1]
    if self.cache.open then
      if self.cache.note then
        local status
        body, status = body:cut_bottom(1)
        status:print(2, 1, RED, rex.text.truncate(self.cache.note, math.max(10, frame.width - 2)))
      end
      head:print(2, 2, TITLE, row.board.name)
      head:print_right(2, DIM, age(row.board.updated) .. " ago ")
      return draw_open(self, body, row)
    end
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
    local items, selected = tree(rows, self.state.index, self.state.all)
    list:list{ items = items, selected = selected, selected_style = SELECTED }
  end,
  methods = {
    next = { title = "Next", description = "Select the next question, or the next answer of the open one.", keys = { "down", "j" }, repeats = true, run = function(self) step(self, 1) end },
    previous = { title = "Previous", description = "Select the previous question, or the previous answer of the open one.", keys = { "up", "k" }, repeats = true, run = function(self) step(self, -1) end },
    next_group = { title = "Next Session", description = "Select the next session, or the next question while one is open.", keys = { "shift+down", "shift+j" }, repeats = true, run = function(self) stride(self, 1) end },
    previous_group = { title = "Previous Session", description = "Select the previous session, or the previous question while one is open.", keys = { "shift+up", "shift+k" }, repeats = true, run = function(self) stride(self, -1) end },
    open = { title = "Open Question", description = "Show the answers and the context of the selected question.", keys = { "right", "l" }, run = open },
    close = { title = "Close Question", description = "Go back to the list.", keys = { "left", "h", "escape" }, run = close },
    toggle = { title = "Open or Close Question", description = "Switch between the list and the selected question.", keys = "space", run = function(self) (self.cache.open and close or open)(self) end },
    page_down = { title = "Scroll Down", description = "Scroll the open question's context down.", keys = { "pagedown", "ctrl+d" }, repeats = true, run = function(self) scroll(self, 1) end },
    page_up = { title = "Scroll Up", description = "Scroll the open question's context up.", keys = { "pageup", "ctrl+u" }, repeats = true, run = function(self) scroll(self, -1) end },
    enter = { title = "Send Answer or Go to Session", description = "Send the selected answer. With none selected, show the session.", keys = "enter", run = enter },
    jump = { title = "Go to Session", description = "Show the session of the selected question.", keys = "g", run = jump },
    answer = { title = "Write Answer", description = "Type an answer into the session of the selected question.", keys = "a", run = answer },
    explain = { title = "Ask for an Explanation", description = "Ask the session to explain the selected question more.", keys = "e", run = explain },
    check = { title = "Check Open Questions", description = "Ask the session of the selected question whether its questions are still open.", keys = "c", run = check },
    show = { description = "Show this board in the calling app.", args = { session_id = "string", window_id = "string" }, run = show },
    toggle_all = { title = "Show All Items", description = "Switch between your items and all items.", keys = "tab",
      run = function(self) self.state.all = not self.state.all; load(self) end },
  },
}
