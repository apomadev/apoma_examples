--[[ machine
docker:
  FROM alpine:3.22
docker-cpus: 1
docker-memory: 512m
]]
-- KolibriOS: a whole small operating system (GPL, on one 1.44 MB floppy: KOLIBRIOS.md) on an
-- emulated PC on the wall. Everyone in front of it uses it by clicking its screen (left click: the
-- left button, right click: the right one); its desktop opens a program with one click: games
-- (Tetris, Snake, Pong, Mines, Sudoku ...), a text editor, a paint program, a calculator. Sit down
-- (right-click the cow) to play with keys: WASD are the arrow keys, Space is space, Ctrl (sprint)
-- is Enter, Q (drop) is Escape. Reset, once nobody has touched it for a minute, starts it again.
--
-- What it shows: a PC emulator (QEMU) steered through its monitor on stdin (machine.send), a
-- mouse that only moves by steps (each click walked there, paced, in steps the system's mouse
-- acceleration leaves as they are), clicks on the screen from everyone (screen.on_click), keys
-- from a seat (std.controls), and an app paused by its own command, not frozen.

-- QEMU comes with this machine: one static program for each processor, beside this script with the
-- PC's BIOS, so there is nothing to install. Unpacking or uploading can take away its mark as a
-- program: set again, or, where this folder can't be written (in Docker), on a copy.
local QEMU = "qemu-" .. system.arch()
machine.check(function(mode)
  if system.exists(system.folder() .. "/" .. QEMU) then return true end
  return false, QEMU .. " isn't beside machine.luau"
end)
-- The PC: a Pentium with 128 MB, a standard VGA card, a PS/2 mouse and keyboard, no network card, no
-- sound, booting KolibriOS from its floppy (kolibri.img: KOLIBRIOS.md), a copy of it made again at
-- every start. Its monitor is on stdin: the script's clicks.
local PC = [[
app="$1/$2"
[ -x "$app" ] || chmod +x "$app" 2>/dev/null || { [ -x "$HOME/app" ] || cp "$app" "$HOME/app" && chmod +x "$HOME/app" && app="$HOME/app"; }
cat "$1/kolibri.img" > "$HOME/kolibri.img"
exec "$app" -L "$1" -machine pc -cpu pentium -m 128 -vga std -nic none -audio none \
  -display sdl,gl=off -monitor stdio -name PC -rtc base=localtime \
  -drive file="$HOME/kolibri.img",format=raw,if=floppy,index=0 -boot a
]]

machine.name("kolibri")
-- the PC's screen: 640 x 480 (KOLIBRIOS.md) on 5 x 4 maps, one pixel a map pixel (the last 32 rows
-- of maps stay black)
local W, H = 640, 480
machine.screen(5, 4)
machine.fps(10)
place.screen({x = 6, y = 1, z = 1})
place.seat({x = 8.5, y = 0, z = 5, cow = "cold"})
place.frame("polished_blackstone")
-- what players see on the wall from outside its view
machine.poster("poster.png")
place.view({x = 4, y = -1, z = -1}, {x = 13, y = 7, z = 10})
std.free_seats()
holograms.add("reset", {x = 8.5, y = 0.45, z = 1.1}, "Reset", 0xff5555, {click = true, fixed = true, scale = 1, width = 1.2, height = 0.5})
holograms.add("note", {x = 8.5, y = 5.25, z = 1.1}, "KolibriOS - click the screen, sit to play with keys", 0xaaaaaa, {fixed = true, scale = 0.8})

-- a seated player's keys: the arrows, space, Enter and Escape (its games and dialogs use them)
std.controls({{forward = "up", back = "down", left = "left", right = "right", jump = "space",
  sprint = "enter", drop = "escape"}})

windows.on_open(function(w)
  timer.after(0.2, function() for _, x in windows.list() do if x.id == w.id then x:fit(W, H) end end end)
  return {x = 0, y = 0, w = W, h = H}
end)

local now = 0
timer.every(0.1, function() now += 0.1 end)
local touched = -1000
-- where the PC's pointer is (nil: not known, after a start)
local px, py, since_home = nil, nil, 0
local last_right = nil

local running, reset = false, false
local function start()
  running = true
  px, py = nil, nil
  machine.run({"sh", "-c", PC, "sh", system.folder(), QEMU}, {HOME = system.temp(), TMPDIR = system.temp(),
    SDL_VIDEODRIVER = "wayland", SDL_FRAMEBUFFER_ACCELERATION = "0", SDL_APP_ID = "pc"})
  reset = false
end
machine.on_exit(function(code)
  if not running then return end
  if not reset then machine.log("the PC stopped (" .. code .. "): started again") end
  timer.after(1, function() if running then start() end end)
end)

-- a click: the PC's pointer to the point, then the button down and up. KolibriOS speeds a mouse
-- move up ((d + 3)^2 - 1) / 16 + 1 pixels for a move of d: up to 9 it stays d, so steps of 8,
-- 20 ms apart (a PS/2 mouse loses moves sent all at once). From where it is; to its top left
-- corner first (it stops there) at the start and every tenth click, against any drift. A click
-- where the pointer is goes at once. One at a time
local STEP, GAP = 8, 0.02
local queue, busy = {}, false
local function next_click()
  local c = table.remove(queue, 1)
  if not c then busy = false return end
  busy = true
  local lines = {}
  if px == nil or since_home >= 10 then
    for _ = 1, 8 do table.insert(lines, "mouse_move -100 -100") end
    px, py, since_home = 0, 0, 0
  end
  since_home += 1
  local dx, dy = c.x - px, c.y - py
  while dx ~= 0 or dy ~= 0 do
    local sx = math.clamp(dx, -STEP, STEP)
    local sy = math.clamp(dy, -STEP, STEP)
    dx -= sx
    dy -= sy
    table.insert(lines, "mouse_move " .. sx .. " " .. sy)
  end
  px, py = c.x, c.y
  table.insert(lines, "mouse_button " .. c.b)
  table.insert(lines, "mouse_button 0")
  for i, l in lines do
    timer.after(i * GAP, function() machine.send(l) end)
  end
  timer.after((#lines + 1) * GAP, next_click)
end
screen.on_click(function(player, x, y, button)
  if x < 0 or y < 0 or x >= W or y >= H then return end
  -- a right click comes twice (the world hears it again about 0.6 s later, as the player's
  -- client repeats it): the second, on the same spot, would close the menu the first opened
  local b = if button == "right" then 2 else 1
  local cx, cy = math.floor(x), math.floor(y)
  if b == 2 and last_right and now - last_right.t <= 1 and math.abs(cx - last_right.x) <= 2 and math.abs(cy - last_right.y) <= 2 then return end
  if b == 2 then last_right = {t = now, x = cx, y = cy} end
  touched = now
  if #queue >= 4 then return end
  table.insert(queue, {x = cx, y = cy, b = b})
  if not busy then next_click() end
end)

holograms.on_click(function(id, player)
  if id ~= "reset" then return end
  local idle = now - touched
  if idle < 60 then
    world.tell(player, "Someone used it " .. math.floor(idle) .. " s ago. Reset works after a minute untouched.")
    return
  end
  touched = now
  queue = {}
  px, py = nil, nil
  reset = true
  machine.send("quit")
end)

start()
-- nobody watching: the PC stopped by QEMU itself (its clocks too), not its process frozen
world.on_watchers(function(n)
  machine.send(if n == 0 then "stop" else "cont")
end)
