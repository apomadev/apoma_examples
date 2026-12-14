--[[ machine
docker:
  FROM alpine:3.22
docker-cpus: 2
docker-memory: 1g
]]
-- Jukebox: public-domain classical music, streamed from the Internet Archive, its sound drawn
-- on the wall as it plays (each note a bar, the past scrolling down). Click a piece to play it;
-- Pause and Next beside it. Nobody listening: paused.
--
-- What it shows: a picture made from the sound (mpv's showcqt), a list in a file of the
-- machine's own (music.tsv) as buttons, and the app steered through its stdin.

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

machine.name("jukebox")
local W, H = 640, 384
machine.screen(5, 3)                  -- 640 x 384 pixels
-- what players see on the wall from outside its view
machine.poster("poster.png")
machine.fps(20)

place.screen({x = 5.5, y = 1, z = 1})
place.view({x = 3, y = -1, z = -1}, {x = 13, y = 7, z = 9})
holograms.add("title", {x = 8, y = 4.55, z = 1.2}, "JUKEBOX", 0xff88cc, {fixed = true})
holograms.add("credit", {x = 8, y = 0.75, z = 1.4}, "", 0xaaaaaa, {fixed = true, scale = 0.6})

-- The music: one a line, "title <tab> credit <tab> address"
local music = {}
for l in string.gmatch(machine.read("music.tsv"), "[^\n]+") do
  local title, credit, url = string.match(l, "^([^\t]+)\t([^\t]+)\t([^\t]+)$")
  if url then table.insert(music, {title = title, credit = credit, url = url}) end
end

-- A button for each piece, left of the screen; Pause and Next right of it
for i, m in music do
  holograms.add("piece" .. i, {x = 3.6, y = 4.2 - (i - 1) * 0.7, z = 1.6}, m.title, 0xffffff,
    {fixed = true, click = true, width = 3.6, height = 0.5, scale = 0.6})
end
holograms.add("pause", {x = 12.4, y = 2.6, z = 1.6}, "Pause", 0xffffff, {fixed = true, click = true, width = 1.6, height = 0.5})
holograms.add("next", {x = 12.4, y = 1.9, z = 1.6}, "Next >", 0xffffff, {fixed = true, click = true, width = 1.6, height = 0.5})

local listening, paused, playing = 0, false, nil

-- mpv: the list for ever; its picture the sound itself (showcqt: a bar for
-- each note, the sound's history scrolling below). Its stdin a command line
-- (--input-ipc-client=fd://0), and a line as each piece starts (--term-playing-msg).
local function start()
  local argv = {"--no-config", "--quiet", "--ao=pulse", "--vo=wlshm", "--no-border", "--force-window=yes",
    "--geometry=" .. W .. "x" .. H, "--loop-playlist=inf", "--no-input-default-bindings",
    "--lavfi-complex=[aid1]asplit[ao][v];[v]showcqt=s=" .. W .. "x" .. H .. ":fps=20:axis=0:bar_v=12:sono_v=20[vo]",
    "--input-ipc-client=fd://0", "--term-playing-msg=PLAYING ${playlist-pos}",
    "--user-agent=apoma-example-jukebox/1.0", "--pause=" .. (if listening == 0 then "yes" else "no")}
  for _, m in music do table.insert(argv, m.url) end
  mpv(argv)
end

machine.on_line(function(l)
  local pos = string.match(l, "^PLAYING (%d+)")
  if not pos then return end
  playing = tonumber(pos) + 1
  local m = music[playing]
  if m then holograms.text("credit", m.title .. " | " .. m.credit, 0xaaaaaa) end
  for i, p in music do
    holograms.text("piece" .. i, p.title, if i == playing then 0xff88cc else 0xffffff)
  end
end)

machine.on_exit(function(code)
  machine.log("mpv ended (" .. code .. "), again in 10 s")
  timer.after(10, start)
end)

local function set_pause()
  machine.send("set pause " .. (if paused or listening == 0 then "yes" else "no"))
  holograms.text("pause", if paused then "Play" else "Pause", 0xffffff)
end

holograms.on_click(function(id, player)
  local i = tonumber(string.match(id, "^piece(%d+)$"))
  if i then
    paused = false
    machine.send("playlist-play-index " .. (i - 1))
    set_pause()
  elseif id == "next" then
    machine.send("playlist-next")
  elseif id == "pause" then
    paused = not paused
    set_pause()
  end
end)

world.on_watchers(function(n)
  listening = n
  set_pause()
end)

start()
