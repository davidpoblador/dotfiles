-- ABOUTME: Rex server config. Adds the board pane, which lists what every Claude
-- ABOUTME: session waits on David for, and shift+cmd+b to open it or go to it.

local BOARD, LABEL = "com.poblador.board.waiting", "🙋 Board"

-- Calls a method on a session. An app is attached to all its sessions, while
-- `rex do` is attached to one and has to attach to the others first.
local function call_in(session, method, args)
  args.session_id = session
  local result, err = rex.call(method, args)
  if err and rex.call("session.attach", { session_id = session }) then result, err = rex.call(method, args) end
  return result, err
end

-- Returns the session, block and window of a board that is open in any session.
local function find_board()
  for _, session in ipairs((rex.call("session.list", {}) or {}).sessions or {}) do
    local held = call_in(session.session_id, "session.list_blocks", {})
    for _, block in ipairs(held and held.blocks or {}) do
      if block.flavor == BOARD then return session.session_id, block.block_id, block.window_id end
    end
  end
end

-- The board gets a session of its own, apart from the work. That session can
-- stay behind, empty, when its pane is closed.
local function create_board()
  local window = { window_label = "📥 Questions for me", layout = { block = { flavor = BOARD } } }
  local made, err
  for _, session in ipairs((rex.call("session.list", {}) or {}).sessions or {}) do
    if session.label == LABEL then made, err = call_in(session.session_id, "session.new_window", window) end
  end
  if not made then made, err = rex.call("session.create", { label = LABEL, initial_windows = { window } }) end
  if not made then error("Could not open the board: " .. tostring(err)) end
  rex.sleep(0.3) -- lets the app attach to the session first
  return find_board()
end

local function open_board()
  local session, block, window = find_board()
  if not session then session, block, window = create_board() end
  if not session then error("The board opened, but Rex does not list it.") end
  -- The board's session stays first in the list.
  local first = rex.call("session.list", {}).sessions[1]
  if first.label ~= LABEL then call_in(session, "session.move", { before_session_id = first.session_id }) end
  -- The board asks the app to show it: rex.client.queue from here has no effect
  -- in an app whose own server is another one.
  local _, err = call_in(session, "com.poblador.board.show", { block_id = block, args = { session_id = session, window_id = window } })
  if err then error("Could not go to the board: " .. tostring(err)) end
end

-- Servers before 1.1 have rex.plugin.restart but can't declare a plugin.
pcall(function() rex.plugin{ name = "com.poblador.board", module = "board" } end)

-- The Mac app reads keys from the config of its own machine, but runs the calls
-- on the server of the focused session. So the key has to be set even where the
-- board can't run.
rex.action{ name = "open_board", title = "Open Board", keywords = "waiting claude sessions",
  description = "Show what every Claude session is waiting on you for.", run = open_board }
rex.bind("shift+cmd+b", "open_board")
