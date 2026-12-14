--[[ machine
docker:
  FROM alpine:3.22
docker-cpus: 0.5
docker-memory: 256m
]]
-- 2048, after Gabriele Cirulli's puzzle: a whole game in the script, no app. Sit down (right-click
-- the cow), slide the tiles with W A S D; two alike become one. Hold Shift to get up.
--
-- What it shows: the walking keys (seats.on_key), drawing with movement (screen.on_draw and a
-- timer), and a fresh game for the next player (std.reset_when_empty).

machine.name("2048")
local W = 512
machine.screen(4, 4)                  -- 512 x 512 pixels
-- what players see on the wall from outside its view
machine.poster("poster.png")
machine.fps(20)

place.screen({x = 6, y = 1, z = 1})
place.view({x = 4, y = -1, z = -1}, {x = 12, y = 8, z = 9})   -- who sees and hears it: those just in front
holograms.add("title", {x = 8, y = 5.55, z = 1.2}, "2048", 0xedc22e, {fixed = true})
place.seat({x = 8, y = 0, z = 5, cow = "warm"})
holograms.add("credit", {x = 8, y = 0.6, z = 1.4}, "After 2048 by Gabriele Cirulli", 0xaaaaaa,
  {fixed = true, scale = 0.6})

-- The game: 16 cells, row by row, 0 for an empty one
local cells, score, over = {}, 0, false
local best = 0                        -- since the machine started
-- the last slide, while it is drawn: each tile's {from, to, value}; how far it is, 0 to 1
local moving, along = {}, 1
local fresh = nil                     -- the cell the newest tile is in

local function add_tile()
  local free = {}
  for i = 1, 16 do
    if cells[i] == 0 then table.insert(free, i) end
  end
  if #free == 0 then return end
  fresh = free[math.random(#free)]
  cells[fresh] = if math.random(10) == 1 then 4 else 2
end

local function new_game()
  for i = 1, 16 do cells[i] = 0 end
  score, over, moving, along = 0, false, {}, 1
  add_tile()
  add_tile()
end

local function stuck()
  for i = 1, 16 do
    if cells[i] == 0 then return false end
    if i % 4 ~= 0 and cells[i] == cells[i + 1] then return false end
    if i <= 12 and cells[i] == cells[i + 4] then return false end
  end
  return true
end

-- The four lines of a slide, each from the side the tiles go to: its first cell and the step inward
local function slide(key)
  local first, step, across
  if key == "left" then first, step, across = 1, 1, 4
  elseif key == "right" then first, step, across = 4, -1, 4
  elseif key == "forward" then first, step, across = 1, 4, 1
  elseif key == "back" then first, step, across = 13, -4, 1
  else return end
  local after, moves, gained, changed = table.create(16, 0), {}, 0, false
  for line = 0, 3 do
    local start = first + line * across
    local to, merged = 0, true          -- the last place filled, and whether it can't take another
    for n = 0, 3 do
      local from = start + n * step
      local v = cells[from]
      if v ~= 0 then
        local last = start + (to - 1) * step
        if not merged and after[last] == v then
          after[last] = v * 2
          gained += v * 2
          merged = true
        else
          last = start + to * step
          after[last] = v
          to += 1
          merged = false
        end
        if last ~= from then changed = true end
        table.insert(moves, {from = from, to = last, value = v})
      end
    end
  end
  if not changed then return end
  cells, moving, along = after, moves, 0
  score += gained
  best = math.max(best, score)
  add_tile()
  over = stuck()
end

timer.every(0.05, function()
  if along < 1 then along = math.min(1, along + 0.4) end
end)

-- Drawing: Cirulli's colours
local COLOURS = {[0] = 0xcdc1b4, [2] = 0xeee4da, [4] = 0xede0c8, [8] = 0xf2b179, [16] = 0xf59563,
  [32] = 0xf67c5f, [64] = 0xf65e3b, [128] = 0xedcf72, [256] = 0xedcc61, [512] = 0xedc850,
  [1024] = 0xedc53f, [2048] = 0xedc22e}
local GAP, CELL, TOP = 10, 98, 62
local LEFT = (W - 4 * CELL - 3 * GAP) // 2

local function centred(d, x, y, text, colour, scale)
  d:text(x - screen.text_width(text, scale) // 2, y - 4 * scale, text, colour, scale)
end
local function place_of(i)
  return LEFT + ((i - 1) % 4) * (CELL + GAP), TOP + ((i - 1) // 4) * (CELL + GAP)
end
local function tile(d, x, y, v)
  d:rect(x, y, CELL, CELL, COLOURS[v] or 0x3c3a32)
  if v == 0 then return end
  local text = tostring(v)
  centred(d, x + CELL // 2, y + CELL // 2, text, if v <= 4 then 0x776e65 else 0xf9f6f2,
    if #text <= 2 then 7 elseif #text == 3 then 6 elseif #text == 4 then 5 else 4)
end

screen.on_draw(function(d)
  d:clear(0xbbada0)
  d:text(LEFT, 16, "Score " .. score, 0xffffff, 4)
  local b = "Best " .. best
  d:text(W - LEFT - screen.text_width(b, 4), 16, b, 0xeee4da, 4)
  for i = 1, 16 do
    local x, y = place_of(i)
    tile(d, x, y, if along < 1 then 0 else cells[i])
  end
  if along < 1 then
    for _, m in moving do
      local x1, y1 = place_of(m.from)
      local x2, y2 = place_of(m.to)
      tile(d, x1 + (x2 - x1) * along, y1 + (y2 - y1) * along, m.value)
    end
  elseif fresh and cells[fresh] ~= 0 and not over then
    local x, y = place_of(fresh)         -- a thin frame around the newest
    d:rect(x, y, CELL, 3, 0xffffff)
    d:rect(x, y + CELL - 3, CELL, 3, 0xffffff)
    d:rect(x, y, 3, CELL, 0xffffff)
    d:rect(x + CELL - 3, y, 3, CELL, 0xffffff)
  end
  if over and along >= 1 then
    d:rect(0, 200, W, 112, 0x776e65)
    centred(d, W // 2, 236, "Game over", 0xffffff, 6)
    centred(d, W // 2, 284, "Jump: a new game", 0xeee4da, 4)
  end
end)

seats.on_cow(function(seat, player)
  if player.button == "right" and not player.seated then seats.sit(seat, player) end
end)

-- Get up: hold Shift (sneak) a second. (The view is held on the screen, so the cow can't be
-- clicked from the seat.)
local held = {}
seats.on_key(function(seat, key, down)
  if key == "sneak" then held[seat.index] = if down then 0 else nil end
  if not down then return end
  if over then
    if key == "jump" then new_game() end
  else
    slide(key)
  end
end)
timer.every(0.25, function()
  for i, t in held do
    held[i] = t + 0.25
    if held[i] >= 1 then
      held[i] = nil
      seats.unseat(i)
    end
  end
end)
seats.on_join(function(seat)
  seats.look(seat, true)
  seats.say(seat, "W A S D slide the tiles. Hold Shift to get up.")
  holograms.text("title", "2048: " .. seat.name, 0xedc22e)
end)
seats.on_leave(function() holograms.text("title", "2048", 0xedc22e) end)

new_game()
std.reset_when_empty(new_game)
-- no app: the script's drawing is the whole screen
machine.run(nil)
