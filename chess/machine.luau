--[[ machine
docker:
  FROM alpine:3.22
docker-cpus: 1
docker-memory: 256m
]]
-- Chess against Stockfish, on a wall. Click a piece, then where it goes; Stockfish answers. New
-- game beside the board. Anyone in front of it may play.
--
-- What it shows: a program with no window as the machine's app. The script draws the board and
-- hears the clicks; Stockfish gets lines on its stdin (machine.send) and answers on its stdout
-- (machine.on_line). It knows the rules too: which moves there are, when the game has ended.

-- Stockfish comes with this machine: one static program for each processor, beside this script, so
-- there is nothing to install. Unpacking or uploading can take away its mark as a program: set again,
-- or, where this folder can't be written (in Docker), on a copy.
local ENGINE = "chess-" .. system.arch()
machine.check(function(mode)
  if system.exists(system.folder() .. "/" .. ENGINE) then return true end
  return false, ENGINE .. " isn't beside machine.luau"
end)
local RUN = [[
app="$1/$2"
[ -x "$app" ] || chmod +x "$app" 2>/dev/null || { [ -x "$HOME/app" ] || cp "$app" "$HOME/app" && chmod +x "$HOME/app" && app="$HOME/app"; }
exec "$app"
]]
local SKILL = 3                       -- 0 (it blunders) to 20 (nobody beats it)
local THINKS = 500                    -- milliseconds a move

machine.name("chess")
local W = 512
machine.screen(4, 4)                  -- 512 x 512 pixels
-- what players see on the wall from outside its view
machine.poster("poster.png")
machine.fps(10)

place.screen({x = 6, y = 1, z = 1})
place.view({x = 4, y = -1, z = -1}, {x = 12, y = 8, z = 9})
holograms.add("title", {x = 8, y = 5.55, z = 1.2}, "CHESS", 0xffdd88, {fixed = true})
local HINT = "You are white: click a piece, then its square"
holograms.add("hint", {x = 8, y = 0.75, z = 1.4}, HINT, 0xaaaaaa, {fixed = true, scale = 0.6})
holograms.add("new", {x = 11.4, y = 3, z = 1.6}, "New game", 0xffffff,
  {fixed = true, click = true, width = 1.6, height = 0.5})

-- The game: the moves so far ("e2e4"), and what Stockfish says of them
local moves = {}
local board = {}                      -- "e2" -> "P" (white) or "p" (black)
local legal = {}                      -- the moves there are now: "e2e4" -> true
local checked = false                 -- whether the side to move is in check
local seen = {}                       -- how often each position came, for a draw by repetition
local counted = -1                    -- the move the last one counted came after (asked again after a restart)
-- "asking" (what the position is), "you" (your move), "engine" (its move), "over"
local state = "asking"
local again = false                   -- New game was clicked while Stockfish was busy
local picked = nil                    -- the square of the piece you clicked
local promoting = nil                 -- a pawn's move waiting for what it becomes

local function ask()
  state, legal, picked, promoting = "asking", {}, nil, nil
  machine.send("position startpos" .. (if #moves > 0 then " moves " .. table.concat(moves, " ") else ""))
  machine.send("d")                   -- the position, as a FEN, and the pieces giving check
  machine.send("go perft 1")          -- every move there is
end

local function new_game()
  moves, seen, counted, again = {}, {}, -1, false
  holograms.text("hint", HINT, 0xaaaaaa)
  machine.send("ucinewgame")
  ask()
end

local function ended(text)
  state = "over"
  holograms.text("hint", text, 0xffdd88)
end

local FILES = "abcdefgh"
local side, quiet = "w", 0            -- whose move it is; half moves since a pawn moved or a piece was taken
local function read_fen(fen)
  local rows, who, castling, passing, halves = fen:match("^(%S+) (%S+) (%S+) (%S+) (%d+)")
  if not rows then return end
  board, side, quiet = {}, who, tonumber(halves)
  local file, rank = 1, 8
  for c in rows:gmatch(".") do
    if c == "/" then
      file, rank = 1, rank - 1
    elseif tonumber(c) then
      file += tonumber(c)
    else
      board[FILES:sub(file, file) .. rank] = c
      file += 1
    end
  end
  local key = rows .. who .. castling .. passing
  if counted ~= #moves then seen[key] = (seen[key] or 0) + 1 end
  counted = #moves
  if seen[key] >= 3 then quiet = 100 end
end

-- All known of the position: the game's end, your move, or Stockfish's
local function known()
  if again then return new_game() end
  local pieces = 0
  for _ in board do pieces += 1 end
  if next(legal) == nil then
    if not checked then return ended("Stalemate: a draw") end
    return ended(if side == "w" then "Checkmate: Stockfish wins" else "Checkmate: you win!")
  elseif quiet >= 100 or pieces == 2 then
    return ended("A draw")
  end
  if side == "w" then
    state = "you"
    holograms.text("hint", if checked then "Check! Your move" elseif #moves == 0 then HINT else "Your move", 0xaaaaaa)
  else
    state = "engine"
    holograms.text("hint", "Stockfish thinks...", 0xaaaaaa)
    machine.send("go movetime " .. THINKS)
  end
end

machine.on_line(function(line)
  if state == "asking" then
    local fen = line:match("^Fen: (.+)")
    local checkers = line:match("^Checkers:(.*)")
    local move = line:match("^(%l%d%l%d%l?): ")
    if fen then read_fen(fen)
    elseif checkers then checked = checkers:find("%S") ~= nil
    elseif move then legal[move] = true
    elseif line:find("^Nodes searched") then known() end
  elseif state == "engine" then
    local move = line:match("^bestmove (%l%d%l%d%l?)")
    if move then
      if again then return new_game() end
      table.insert(moves, move)
      ask()
    end
  end
end)

-- The board on the screen: 8 squares of 60 pixels, white at the bottom
local CELL, EDGE = 60, 16
local function square_at(x, y)
  local f, r = (x - EDGE) // CELL + 1, 8 - (y - EDGE) // CELL
  if f < 1 or f > 8 or r < 1 or r > 8 then return nil end
  return FILES:sub(f, f) .. r
end
local BECOMES = {"q", "r", "b", "n"}

local function play(move)
  table.insert(moves, move)
  ask()
end

screen.on_click(function(player, x, y)
  if state ~= "you" then return end
  if promoting then
    -- the four choices across the middle
    local i = (x - (W - 4 * CELL) // 2) // CELL + 1
    if y >= W // 2 - CELL // 2 and y < W // 2 + CELL // 2 and BECOMES[i] then
      play(promoting .. BECOMES[i])
    else
      promoting, picked = nil, nil
    end
    return
  end
  local at = square_at(x, y)
  if not at then return end
  if picked and legal[picked .. at] then
    play(picked .. at)
  elseif picked and legal[picked .. at .. "q"] then
    promoting = picked .. at
  elseif board[at] and board[at]:match("%u") and at ~= picked then
    picked = at
  else
    picked = nil
  end
end)

-- Drawing: the pieces are the font's own, the filled ones for both sides, with an edge around them
local PIECES = {k = "♚", q = "♛", r = "♜", b = "♝", n = "♞", p = "♟"}
local function piece(d, x, y, p)
  local glyph = PIECES[p:lower()]
  local fill, edge = 0xffffff, 0x202020
  if p:match("%l") then fill, edge = 0x202020, 0xb0a090 end
  local gx, gy = x + (CELL - screen.text_width(glyph, 6)) // 2, y + (CELL - 48) // 2
  for _, o in {{-2, 0}, {2, 0}, {0, -2}, {0, 2}} do d:text(gx + o[1], gy + o[2], glyph, edge, 6) end
  d:text(gx, gy, glyph, fill, 6)
end

screen.on_draw(function(d)
  d:clear(0x3a2a1e)
  local last = moves[#moves]
  for r = 1, 8 do
    for f = 1, 8 do
      local at = FILES:sub(f, f) .. r
      local x, y = EDGE + (f - 1) * CELL, EDGE + (8 - r) * CELL
      local colour = if (f + r) % 2 == 0 then 0x8a6242 else 0xc8a878
      if at == picked then colour = 0x5f9950
      elseif last and (last:sub(1, 2) == at or last:sub(3, 4) == at) then colour = 0xb8a040 end
      d:rect(x, y, CELL, CELL, colour)
      if board[at] then piece(d, x, y, board[at]) end
      -- where the piece you clicked may go
      if picked and not promoting and (legal[picked .. at] or legal[picked .. at .. "q"]) then
        d:rect(x + CELL // 2 - 6, y + CELL // 2 - 6, 12, 12, 0x5f9950)
      end
    end
  end
  for i = 1, 8 do
    d:text(EDGE + (i - 1) * CELL + CELL // 2 - 4, W - 12, FILES:sub(i, i), 0xc8a878, 1)
    d:text(4, EDGE + (8 - i) * CELL + CELL // 2 - 4, tostring(i), 0xc8a878, 1)
  end
  if promoting then
    local x, y = (W - 4 * CELL) // 2, (W - CELL) // 2
    d:rect(x - 6, y - 6, 4 * CELL + 12, CELL + 12, 0x5f9950)
    d:rect(x, y, 4 * CELL, CELL, 0xc8a878)
    for i, p in BECOMES do piece(d, x + (i - 1) * CELL, y, p:upper()) end
  end
end)

holograms.on_click(function(id, player)
  if id ~= "new" then return end
  if state == "you" or state == "over" then new_game() else again = true end
end)

local function start()
  machine.run({"sh", "-c", RUN, "sh", system.folder(), ENGINE}, {HOME = system.temp()})
  machine.send("setoption name Skill Level value " .. SKILL)
  ask()                               -- the game goes on where it was
end
machine.on_exit(function(code)
  machine.log("Stockfish ended (" .. code .. "), again in 3 s")
  timer.after(3, start)
end)

start()
