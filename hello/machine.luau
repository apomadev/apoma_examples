--[[ machine
docker:
  FROM alpine:3.22
docker-cpus: 1
docker-memory: 512m
]]
-- Hello: the first machine to read. A moving test picture on a wall of 3 x 2 maps, a seat with
-- its cow, a title over the screen, and a button that asks your name.
--
-- Try it: right-click the cow to sit down, press keys (W A S D, Space, Q, 1..9) and watch them on
-- the screen; left-click your cow to get up. Click "Say hello" and answer.

-- mpv comes with this machine: one static program for each processor, beside this script, so there
-- is nothing to install. Unpacking or uploading can take away its mark as a program: set again,
-- or, where this folder can't be written (in Docker), on a copy.
local MPV = "mpv-" .. system.arch()
machine.check(function(mode)
  if system.exists(system.folder() .. "/" .. MPV) then return true end
  return false, MPV .. " isn't beside machine.luau"
end)
local RUN = [[
app="$1/$2"; shift 2
[ -x "$app" ] || chmod +x "$app" 2>/dev/null || { [ -x "$HOME/app" ] || cp "$app" "$HOME/app" && chmod +x "$HOME/app" && app="$HOME/app"; }
exec "$app" "$@"]]
local function mpv(args)
  machine.run({"sh", "-c", RUN, "sh", system.folder(), MPV, table.unpack(args)}, {HOME = system.temp()})
end

-- The machine's name in the server's log
machine.name("hello")

-- The wall: 3 maps wide and 2 high (a map is 128 x 128 pixels: 384 x 256), 20 pictures a second
machine.screen(3, 2)
-- what players see on the wall from outside its view
machine.poster("poster.png")
machine.fps(20)

-- Where things go, in blocks, in the machine's plot (16 x 8 x 16 unless it asks for another
-- size): x to the right as players see the screen, y up, z toward the players, from the plot's
-- back bottom left corner. The server places the plot when the operator places the machine.
place.screen({x = 6.5, y = 1, z = 1})               -- the wall's bottom left corner
place.view({x = 4, y = -1, z = -1}, {x = 12, y = 6, z = 9})   -- who sees and hears it: those just in front
holograms.add("title", {x = 8, y = 3.55, z = 1.2}, "HELLO", 0xffaa00, {fixed = true})
place.seat({x = 8, y = 0, z = 4})                   -- a seat, with a glowing cow to click

-- A clickable floating button beside the screen
holograms.add("hello", {x = 10.5, y = 1.2, z = 1.6}, "Say hello", 0xffffff,
  {fixed = true, click = true, width = 1.4, height = 0.5})

-- The seat: the world tells the script about every click on the cow; sitting down is ours to
-- allow (a right click here). std is the standard library every machine has.
seats.on_cow(function(seat, player)
  if player.button == "right" and not player.seated then seats.sit(seat, player) end
end)
std.get_up_on_left_click()

-- What the seated player presses, drawn over the picture
local last = "Sit down and press keys"
seats.on_join(function(seat) machine.log(seat.name .. " sat down") end)
seats.on_key(function(seat, key, down)
  last = seat.name .. ": " .. key .. (if down then " down" else " up")
end)
screen.on_draw(function(d)
  d:rect(0, 224, 384, 32, 0x000000)
  d:text(8, 232, last, 0xffffff)
end)

-- The button: a dialog asks the player's name, the answer goes to their
-- chat and onto the title
holograms.on_click(function(id, player)
  if id ~= "hello" then return end
  world.ask(player, "What is your name?", function(text)
    world.tell(player, "Hello, " .. text .. "!")
    holograms.text("title", "HELLO " .. string.upper(string.sub(text, 1, 16)), 0x55ff55)
  end)
end)

-- Who comes and goes (into the machine's view: where it can be seen from)
world.on_enter(function(player) machine.log(player.name .. " came to look") end)
world.on_exit(function(player) machine.log(player.name .. " left") end)

-- The app: mpv playing its own test pattern, as a Wayland window filling the screen. Started
-- last, after everything is placed.
mpv({"--no-config", "--really-quiet", "--vo=wlshm", "--loop=inf",
  "av://lavfi:testsrc2=size=384x256:rate=20"})
