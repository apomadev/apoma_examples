--[[ machine
docker:
  FROM alpine:3.22
docker-cpus: 2
docker-memory: 1g
]]
-- Movies: the Blender Foundation's open movies on a big wall, streamed from Wikimedia Commons.
-- Buttons beside the screen: the next film, pause. Nobody watching: paused. Each film's title and
-- licence on a label under it (their licence, Creative Commons Attribution, asks for the credit).
--
-- What it shows: a list in a file of the machine's own (films.tsv), steering an app through its
-- stdin (machine.send) and hearing what it prints (machine.on_line), holograms as buttons,
-- pausing when nobody watches (world.on_watchers), and drawing over a film.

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

machine.name("movies")
machine.screen(5, 3)          -- 640 x 384 pixels: a film's 16:9 with a little room around it
-- what players see on the wall from outside its view
machine.poster("poster.png")
machine.fps(24)

place.screen({x = 5.5, y = 1, z = 1})
place.view({x = 3, y = -1, z = -1}, {x = 13, y = 7, z = 9})   -- who sees and hears it: those just in front
holograms.add("title", {x = 8, y = 4.55, z = 1.2}, "MOVIES", 0xffcc55, {fixed = true})
holograms.add("credit", {x = 8, y = 0.75, z = 1.4}, "", 0xaaaaaa, {fixed = true})
holograms.add("next", {x = 11.4, y = 2.4, z = 1.6}, "Next film >", 0xffffff,
  {fixed = true, click = true, width = 1.6, height = 0.5})
holograms.add("pause", {x = 11.4, y = 1.6, z = 1.6}, "Pause", 0xffffff,
  {fixed = true, click = true, width = 1.6, height = 0.5})

-- The films: one a line, "title <tab> credit <tab> address"
local films = {}
for line in string.gmatch(machine.read("films.tsv"), "[^\n]+") do
  local title, credit, url = string.match(line, "^([^\t]+)\t([^\t]+)\t([^\t]+)$")
  if url then table.insert(films, {title = title, credit = credit, url = url}) end
end

local watching, paused, now_playing = 0, false, nil

-- mpv: all the films as one playlist, for ever. --input-ipc-client=fd://0 makes its stdin a
-- command line (machine.send("playlist-next")), --term-playing-msg prints a line as each film
-- starts (machine.on_line). Started paused if nobody is there yet.
local function start()
  local argv = {"--no-config", "--quiet", "--vo=wlshm", "--ao=pulse", "--no-border",
    "--geometry=640x384", "--keepaspect=yes", "--loop-playlist=inf", "--no-input-default-bindings",
    "--input-ipc-client=fd://0", "--term-playing-msg=PLAYING ${playlist-pos}",
    "--user-agent=arcade-example-movies/1.0", "--pause=" .. (if watching == 0 then "yes" else "no")}
  for _, f in films do table.insert(argv, f.url) end
  mpv(argv)
end

machine.on_line(function(line)
  local pos = string.match(line, "^PLAYING (%d+)")
  if not pos then return end
  now_playing = films[tonumber(pos) + 1]
  if now_playing then
    holograms.text("title", now_playing.title, 0xffcc55)
    holograms.text("credit", now_playing.credit, 0xaaaaaa)
  end
end)

-- mpv ended (the network went away ...): again in 10 seconds
machine.on_exit(function(code)
  machine.log("mpv ended (" .. code .. "), again in 10 s")
  timer.after(10, start)
end)

local function set_pause()
  machine.send("set pause " .. (if paused or watching == 0 then "yes" else "no"))
  holograms.text("pause", if paused then "Play" else "Pause", 0xffffff)
end

holograms.on_click(function(id, player)
  if id == "next" then
    machine.send("playlist-next")
  elseif id == "pause" then
    paused = not paused
    set_pause()
  end
end)

world.on_watchers(function(n)
  watching = n
  set_pause()
end)

-- Over the film: "Paused", when it is
screen.on_draw(function(d)
  if paused then
    d:rect(0, 0, 640, 28, 0x000000)
    d:text(8, 8, "Paused: click Play beside the screen", 0xffffff)
  end
end)

start()
