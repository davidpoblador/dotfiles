-- ABOUTME: Rex server config. Adds the board pane, which lists what every Claude
-- ABOUTME: session waits on David for, and shift+cmd+b to open it or go to it.

local BOARD = "com.poblador.board.waiting"

-- Returns the session, block and window of a board that is open in any session.
local function find_board()
  for _, session in ipairs((rex.call("session.list", {}) or {}).sessions or {}) do
    local held = rex.call("session.list_blocks", { session_id = session.session_id })
    for _, block in ipairs(held and held.blocks or {}) do
      if block.flavor == BOARD then return session.session_id, block.block_id, block.window_id end
    end
  end
end

local function open_board(ctx)
  local session, block, window = find_board()
  if not session then
    local made, err = rex.call("session.new_window", { session_id = ctx.session_id, window_label = "Board", layout = { block = { flavor = BOARD } } })
    return made or error("Could not open the board: " .. tostring(err))
  end
  -- The board asks the app to show it: rex.client.queue from here has no effect
  -- in an app whose own server is another one.
  local _, err = rex.call("com.poblador.board.show", { session_id = session, block_id = block, args = { session_id = session, window_id = window } })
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
