--[[ machine
docker:
  FROM alpine:3.22
docker-cpus: 0.5
docker-memory: 256m
]]
-- Whiteboard: a page to draw on together, on the wall and again on a table in front of it.
-- Hold right-click on either and move to draw; everyone at once, each stroke its own colour.
-- Clear wipes it.
--
-- What it shows: one picture on two screens (screens.add: a wall, and the floor facing up), held
-- clicks from several players at once (screen.on_hold), and a drawing that stays, all in the
-- script, with no app.

machine.name("whiteboard")
local W, H = 512, 384
machine.screen(4, 3)                  -- the page: 512 x 384 pixels
-- what players see on the wall from outside its view
machine.poster("poster.png")
machine.fps(15)

place.view({x = 4, y = -1, z = -1}, {x = 12, y = 7, z = 9})
-- the page twice: on the wall, and lying on the floor in front of it (its top toward the wall)
screens.add("wall", {at = {x = 6, y = 1, z = 1}, facing = "south", maps = {4, 3}, back = "white_concrete"})
screens.add("table", {at = {x = 6, y = 0, z = 3}, facing = "up", maps = {4, 3}, back = "white_concrete"})
holograms.add("title", {x = 8, y = 4.55, z = 1.2}, "WHITEBOARD", 0xffffff, {fixed = true})
holograms.add("hint", {x = 8, y = 0.6, z = 6.6}, "Hold right-click on the board and move to draw", 0xaaaaaa,
  {fixed = true, scale = 0.6})
holograms.add("clear", {x = 11.2, y = 2, z = 1.6}, "Clear", 0xffffff,
  {fixed = true, click = true, width = 1.4, height = 0.5})

-- The page: dots of 2 x 2 pixels, a colour's number in each (0: white). Each row is drawn as runs of
-- one colour, worked out again only when something was drawn in it.
local COLOURS = {0xd81a1a, 0x1a59d8, 0x1a9933, 0xe68c00, 0x8c26b3, 0x1a1a1a}
local DOT = 2
local ACROSS, DOWN = W // DOT, H // DOT
local page, runs = {}, {}
local function wipe()
  for y = 1, DOWN do
    page[y] = table.create(ACROSS, 0)
    runs[y] = {}
  end
end
wipe()

local function runs_of(row)
  local out, x = {}, 1
  while x <= ACROSS do
    local c, from = row[x], x
    while x <= ACROSS and row[x] == c do x += 1 end
    if c ~= 0 then table.insert(out, {(from - 1) * DOT, (x - from) * DOT, COLOURS[c]}) end
  end
  return out
end

-- a round pen, 7 dots wide
local PEN = {{-3, 1}, {-2, 2}, {-1, 3}, {0, 3}, {1, 3}, {2, 2}, {3, 1}}
local function stamp(x, y, c)
  for _, p in PEN do
    local row = page[y + p[1]]
    if row then
      for i = math.max(1, x - p[2]), math.min(ACROSS, x + p[2]) do row[i] = c end
      runs[y + p[1]] = nil
    end
  end
end
local function line(x1, y1, x2, y2, c)
  local steps = math.max(1, math.ceil(math.max(math.abs(x2 - x1), math.abs(y2 - y1)) / DOT))
  for i = 0, steps do
    stamp((x1 + (x2 - x1) * i / steps) // DOT + 1, (y1 + (y2 - y1) * i / steps) // DOT + 1, c)
  end
end

screen.on_draw(function(d)
  d:clear(0xffffff)
  for y = 1, DOWN do
    local r = runs[y]
    if not r then
      r = runs_of(page[y])
      runs[y] = r
    end
    for _, run in r do d:rect(run[1], (y - 1) * DOT, run[2], DOT, run[3]) end
  end
end)

-- Each player drawing: where their stroke is and its colour, for as long as they hold
local strokes, next_colour = {}, 1
screen.on_hold(function(player, phase, x, y, button, name)
  local s = strokes[player.name]
  if phase == "press" then
    strokes[player.name] = {x = x, y = y, c = next_colour}
    line(x, y, x, y, next_colour)
    next_colour = next_colour % #COLOURS + 1
  elseif phase == "move" and s then
    line(s.x, s.y, x, y, s.c)
    s.x, s.y = x, y
  elseif phase == "release" then
    strokes[player.name] = nil
  end
end)

holograms.on_click(function(id, player)
  if id == "clear" then wipe() end
end)

-- no app: the script's drawing is the whole screen
machine.run(nil)
