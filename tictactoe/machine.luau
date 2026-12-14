--[[ machine
docker:
  FROM alpine:3.22
docker-cpus: 0.5
docker-memory: 256m
]]
-- Tic-tac-toe: a whole game in the script, no app. Two seats: whoever sits on the left plays X,
-- on the right O. Look at the board and click a square on your turn. Three in a row wins; a new
-- game starts by itself a few seconds later.
--
-- What it shows: drawing (screen.on_draw), clicks on the screen (screen.on_click), seats and
-- turns, timers, and labels that change.

machine.name("tictactoe")
machine.screen(2, 2)          -- 256 x 256 pixels
-- what players see on the wall from outside its view
machine.poster("poster.png")
machine.fps(10)               -- a board doesn't need more

place.screen({x = 7, y = 1, z = 1})
place.view({x = 5, y = -1, z = -1}, {x = 11, y = 6, z = 9})   -- who sees and hears it: those just in front
holograms.add("title", {x = 8, y = 3.55, z = 1.2}, "TIC-TAC-TOE", 0xffffff, {fixed = true})
place.seat({x = 6, y = 0, z = 4, cow = "warm"})     -- seat 1: X
place.seat({x = 10, y = 0, z = 4, cow = "cold"})    -- seat 2: O
holograms.add("seat1", {x = 6, y = 1.4, z = 4}, "X: right-click the cow", 0xff5555, {fixed = true, scale = 0.7})
holograms.add("seat2", {x = 10, y = 1.4, z = 4}, "O: right-click the cow", 0x5599ff, {fixed = true, scale = 0.7})

local SIZE, CELL, LINE = 256, 76, 4       -- the board: 3 cells of 76 pixels, lines between
local TOP = 24                            -- the board's top: the status line above it
local MARKS = {"X", "O"}
local COLOURS = {0xff5555, 0x5599ff}

local board, turn, winner, status

local function new_game()
  board = {0, 0, 0, 0, 0, 0, 0, 0, 0}     -- 0 empty, 1 X, 2 O
  turn = 1
  winner = nil
  status = "X to play"
end
new_game()

local LINES = {{1, 2, 3}, {4, 5, 6}, {7, 8, 9}, {1, 4, 7}, {2, 5, 8}, {3, 6, 9}, {1, 5, 9}, {3, 5, 7}}

local function check()
  for _, l in LINES do
    local a = board[l[1]]
    if a ~= 0 and a == board[l[2]] and a == board[l[3]] then return a end
  end
  for _, v in board do
    if v == 0 then return nil end
  end
  return 0                                -- a full board: a draw
end

-- the cell under a pixel of the screen, 1..9, or nil
local function cell_at(x, y)
  local left = (SIZE - 3 * CELL) // 2
  local cx, cy = (x - left) // CELL, (y - TOP) // CELL
  if cx < 0 or cx > 2 or cy < 0 or cy > 2 then return nil end
  return cy * 3 + cx + 1
end

screen.on_click(function(player, x, y)
  if winner then return end
  if player.seat ~= turn then
    if player.seat then world.tell(player, "It's " .. MARKS[turn] .. "'s turn.") end
    return
  end
  local c = cell_at(x, y)
  if not c or board[c] ~= 0 then return end
  board[c] = turn
  winner = check()
  if winner == nil then
    turn = 3 - turn
    status = MARKS[turn] .. " to play"
  else
    status = if winner == 0 then "A draw!" else MARKS[winner] .. " wins!"
    holograms.text("title", status, if winner == 0 then 0xffffff else COLOURS[winner])
    timer.after(4, function()
      new_game()
      holograms.text("title", "TIC-TAC-TOE", 0xffffff)
    end)
  end
end)

-- Drawing: called for every picture; the whole screen is the script's (no app)
local function thick_line(d, x1, y1, x2, y2, colour)
  local steps = math.max(math.abs(x2 - x1), math.abs(y2 - y1))
  for i = 0, steps do
    local x = x1 + (x2 - x1) * i / steps
    local y = y1 + (y2 - y1) * i / steps
    d:rect(x - 3, y - 3, 7, 7, colour)
  end
end

local function ring(d, cx, cy, r, colour)
  for a = 0, 359, 3 do
    local t = math.rad(a)
    d:rect(cx + r * math.cos(t) - 3, cy + r * math.sin(t) - 3, 7, 7, colour)
  end
end

screen.on_draw(function(d)
  d:clear(0x101018)
  local left, top = (SIZE - 3 * CELL) // 2, TOP
  d:text(left, 6, status, 0xffffff)
  for i = 1, 2 do
    d:rect(left + i * CELL - LINE // 2, top, LINE, 3 * CELL, 0x888899)
    d:rect(left, top + i * CELL - LINE // 2, 3 * CELL, LINE, 0x888899)
  end
  for i, v in board do
    local cx = left + ((i - 1) % 3) * CELL + CELL // 2
    local cy = top + ((i - 1) // 3) * CELL + CELL // 2
    if v == 1 then
      thick_line(d, cx - 20, cy - 20, cx + 20, cy + 20, COLOURS[1])
      thick_line(d, cx - 20, cy + 20, cx + 20, cy - 20, COLOURS[1])
    elseif v == 2 then
      ring(d, cx, cy, 22, COLOURS[2])
    end
  end
end)

-- Seats: a right click on a free seat's cow sits you down; left-click your own to get up
seats.on_cow(function(seat, player)
  if player.button == "right" and not player.seated then seats.sit(seat, player) end
end)
std.get_up_on_left_click()
seats.on_join(function(seat)
  holograms.text("seat" .. seat.index, MARKS[seat.index] .. ": " .. seat.name, COLOURS[seat.index])
  seats.say(seat, "You play " .. MARKS[seat.index] .. ". Click a square on your turn.")
end)
seats.on_leave(function(seat)
  holograms.text("seat" .. seat.index, MARKS[seat.index] .. ": right-click the cow", COLOURS[seat.index])
  if std.empty() then new_game() end
end)

-- no app: the script's drawing is the whole screen
machine.run(nil)
