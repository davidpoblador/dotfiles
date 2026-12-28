-- ABOUTME: Rex server config. Adds the board pane, which lists what every Claude
-- ABOUTME: session waits on David for: `rex block new com.poblador.board.waiting`.

-- Servers before 1.1 have rex.plugin.restart but can't declare a plugin.
pcall(function() rex.plugin{ name = "com.poblador.board", module = "board" } end)
