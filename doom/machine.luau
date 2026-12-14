--[[ machine
docker:
  FROM alpine:3.22
docker-cpus: 1
docker-memory: 256m
]]
-- Doom: Freedoom (free game data, BSD licence) in Chocolate Doom (GPL), one seat, Minecraft's
-- keys as the game's. Sit down (right-click the cow), press F to start, Q for the menu, hold Shift to get up.
--
-- What it shows: an app carried in the machine's own folder, one static program with nothing to
-- install, so it runs in an empty image and on hosts with neither Docker nor apt; Minecraft keys
-- turned into the game's keys (std.controls), the player's view held on the screen while they play
-- (seats.look), or the game over their whole window (fullscreen, with the server's pack), the game
-- started over for the next player (std.reset_when_empty), and a help text beside it.

-- The game for this processor, and its data (README.md: where they are from)
local DOOM = system.folder() .. "/doom-" .. system.arch()
local WAD = system.folder() .. "/freedoom1.wad"
machine.check(function(mode)
  if not system.exists(DOOM) then return false, "doom-" .. system.arch() .. " isn't beside machine.luau" end
  if not system.exists(WAD) then return false, "freedoom1.wad isn't beside machine.luau" end
  return true
end)

machine.name("doom")
machine.screen(5, 4)                  -- 640 x 512 pixels: the game's window fills it
-- what players see on the wall from outside its view
machine.poster("poster.png")
machine.fps(30)

-- fullscreen: over the player's whole window while seated, if they took the server's pack
screens.add("main", {at = {x = 5.5, y = 1, z = 1}, maps = {5, 4}, fullscreen = true})
place.view({x = 3, y = -1, z = -1}, {x = 13, y = 8, z = 9})   -- who sees and hears it: those just in front
holograms.add("title", {x = 8, y = 5.55, z = 1.2}, "FREEDOOM", 0xff5533, {fixed = true})
place.seat({x = 8, y = 0, z = 5, cow = "warm"})
place.frame("polished_blackstone")

holograms.add("help", {x = 11.6, y = 1.2, z = 1.4},
  "Sit: right-click the cow\nW S: walk   A D: turn\nSpace: fire   E: use, doors\nCtrl: run   1-7: weapons\nL: map   F: OK   Q: menu\nGet up: hold Shift",
  0xffffff, {fixed = true, left = true, scale = 0.6})

-- Minecraft's keys (as the player has them set) to Doom's (its own defaults). Held keys are
-- held in the game as long as the player holds them; Q, F, E, L and the hotbar are taps.
local keys_of = {
  forward = "up", back = "down", left = "left", right = "right",
  jump = "lctrl",        -- fire
  sprint = "lshift",     -- run
  inventory = "space",   -- E: use (doors, switches)
  drop = "escape",       -- Q: the menu
  swap = "enter",        -- F: OK in the menu
  advancements = "tab",  -- L: the map
}
for i = 1, 7 do keys_of["slot" .. i] = "num" .. i end
std.controls({keys_of})

-- The seat: sit down with a right click, get up with a left click on your own cow
seats.on_cow(function(seat, player)
  if player.button == "right" and not player.seated then seats.sit(seat, player) end
end)

-- Get up: hold Shift (sneak) a second. (The view is held on the screen, so the cow can't be
-- clicked from the seat.)
local held = {}
seats.on_key(function(seat, key, down)
  if key == "sneak" then held[seat.index] = if down then 0 else nil end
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

-- While seated the player's view stays on the screen, wherever their mouse goes
seats.on_join(function(seat)
  seats.look(seat, true, {screen = "main"})
  holograms.text("title", "FREEDOOM: " .. seat.name, 0xff5533)
  seats.say(seat, "F to start, Q for the menu. Hold Shift to get up.")
end)

-- Who is playing, on the title
seats.on_leave(function() holograms.text("title", "FREEDOOM", 0xff5533) end)

-- The game: its window 640 x 480, sound through PulseAudio's protocol (the compositor's). Uploading
-- or unpacking can take away its mark as a program: set again, or, where this folder can't be
-- written (in Docker), on a copy.
local START = [[
game="$1/$2"
[ -x "$game" ] || chmod +x "$game" 2>/dev/null || { cp "$game" doom && chmod +x doom && game=./doom; }
cp "$1/chocolate-doom.cfg" . && exec "$game" -iwad "$1/freedoom1.wad" -window -extraconfig chocolate-doom.cfg
]]
local function start()
  local home = system.temp()
  machine.run({"sh", "-c", 'cd "$HOME" && ' .. START, "sh", system.folder(), "doom-" .. system.arch()},
    {HOME = home, SDL_VIDEODRIVER = "wayland", SDL_AUDIODRIVER = "pulseaudio", SDL_FRAMEBUFFER_ACCELERATION = "0"})
end

-- Nobody seated any more: a fresh game for the next player. The game quit: again.
std.reset_when_empty(start)
machine.on_exit(function(code)
  machine.log("the game ended (" .. code .. "), starting it again")
  timer.after(2, start)
end)

start()
