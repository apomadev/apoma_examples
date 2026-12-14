--[[ machine
docker:
  FROM alpine:3.22
docker-cpus: 1
docker-memory: 512m
]]
-- Sega: a Mega Drive (and Master System, Game Gear) for two, running your own games in Mednafen.
-- No games come with it: put yours in roms/ (roms/README.md). With nobody
-- playing, the list (W and S choose, E starts); two seats, WASD the pad, Shift Ctrl Space its
-- buttons, E Start. Reset (under the screen) brings the list back once both seats are free.
--
-- What it shows: an emulator as the app, two players on one app (each seat its own keys,
-- std.console), the machine's own files as a list (machine.files), a poster for those outside,
-- and a button that checks before it acts.

-- The emulator comes with this machine: one static program for each processor, beside this script, so
-- there is nothing to install. Unpacking or uploading can take away its mark as a program: set again,
-- or, where this folder can't be written (in Docker), on a copy.
local EMULATOR = "sega-" .. system.arch()
machine.check(function(mode)
  if system.exists(system.folder() .. "/" .. EMULATOR) then return true end
  return false, EMULATOR .. " isn't beside machine.luau"
end)
local RUN = [[
app="$1/$2"
[ -x "$app" ] || chmod +x "$app" 2>/dev/null || { [ -x "$HOME/app" ] || cp "$app" "$HOME/app" && chmod +x "$HOME/app" && app="$HOME/app"; }
cat "$1/mednafen.cfg" > "$HOME/mednafen.cfg"
exec "$app" "$3"
]]

machine.name("sega")
machine.screen(3, 2)
machine.fps(60)

local wall = {x = 6, y = 1, z = 1, w = 3, h = 2}
place.screen({x = 6, y = 1, z = 1})
place.seat({x = 6.75, y = 0, z = 2.5, cow = "warm"})
place.seat({x = 8.25, y = 0, z = 2.5, cow = "cold"})
place.near({x = 4, y = -1, z = 0}, {x = 11, y = 5, z = 6})
place.frame("polished_blackstone")
place.view({x = 4, y = -1, z = -1}, {x = 11, y = 6, z = 9})

std.free_seats()
std.get_up_on_left_click()
std.small_near_screen(0.4)

-- the game's picture, whatever size the console draws, as wide as a television showed it (4:3), in the middle
windows.on_open(function(w) return true end)
windows.on_change(function(w)
  if w.kind == "toplevel" and w.w > 0 then
    w:move(21, 0)
    w:fit(342, 256)
  end
end)

-- the games: every ROM in roms/, by its file name
local ROM = {md = true, gen = true, bin = true, smd = true, sms = true, gg = true, zip = true}
local games = {}
for _, f in machine.files("roms") do
  local name, ext = f:match("^(.+)%.([^.]+)$")
  if name and ROM[ext:lower()] and f ~= "README.md" then -- .md is also a Mega Drive game
    table.insert(games, {name = name, rom = system.folder() .. "/roms/" .. f})
  end
end
table.sort(games, function(a, b) return a.name:lower() < b.name:lower() end)
machine.log(#games .. " games")

if #games == 0 then
  -- nothing to play: say where the games go
  machine.poster("poster.png")
  screen.on_draw(function(d)
    d:rect(0, 0, 384, 256, 0x000000)
    d:text(16, 40, "SEGA", 0x5577ff, 4)
    d:text(16, 110, "No games yet.", 0xffffff, 2)
    d:text(16, 140, "Put your own in this", 0xcccccc, 2)
    d:text(16, 166, "machine's roms/ folder", 0xcccccc, 2)
    d:text(16, 192, "(roms/README.md).", 0xcccccc, 2)
  end)
  return
end

-- the keys: WASD the pad, Shift A, Ctrl (sprint) B, Space C, E (inventory) Start; each seat its own
local console = std.console({
  title = "SEGA",
  poster = "poster.png",
  help = {at = {x = wall.x + wall.w / 2, y = wall.y + wall.h + 1.15, z = wall.z + 0.05}, centre = true, scale = 0.5,
    text = "W A S D: pad   Shift: A   Ctrl: B   Space: C   E: Start\nLook down at your cow and hit it to get up"},
  games = games,
  controls = {
    {forward = "up", back = "down", left = "left", right = "right",
     sneak = "z", sprint = "x", jump = "c", inventory = "enter"},
    {forward = "i", back = "k", left = "j", right = "l",
     sneak = "r", sprint = "t", jump = "y", inventory = "u"},
  },
  run = function(game)
    machine.run({"sh", "-c", RUN, "sh", system.folder(), EMULATOR, game.rom},
      {HOME = system.temp(), MEDNAFEN_HOME = system.temp(), SDL_VIDEODRIVER = "wayland", SDL_AUDIODRIVER = "pulseaudio",
       SDL_FRAMEBUFFER_ACCELERATION = "0"})
  end,
})

-- Reset, on the wall under the screen: the game stopped, the list back; only with both seats
-- free, so nobody stops a game someone is playing
holograms.add("reset", {x = wall.x + wall.w / 2, y = 0.1, z = wall.z + 0.05}, "Reset", 0xff5555, {click = true, width = 1.2, height = 0.6, fixed = true})
holograms.on_click(function(id, player)
  if id ~= "reset" then return end
  if not std.empty() then
    world.tell(player, "Reset works when both seats are free.")
    return
  end
  console.list()
end)

seats.on_join(function(seat)
  timer.after(2, function()
    seats.say(seat, "WASD: pad  Shift: A  Ctrl: B  Space: C  E: start")
  end)
end)

world.on_watchers(function(n)
  if n == 0 then machine.pause() else machine.resume() end
end)
