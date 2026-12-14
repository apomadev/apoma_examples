--[[ machine
docker:
  FROM alpine:3.22
docker-cpus: 3
docker-memory: 1g
]]
-- Glaciers: a 360 video all round you. NASA Goddard's flight over Alaska's glaciers (public
-- domain), streamed from Wikimedia Commons. The room is a box of six screens, 2 x 2 blocks each;
-- you sit at its middle, hidden, and look around with your own mouse: nothing to wait for.
--
-- What it shows: one picture cut into six screens (screens.add, each seen only from inside the
-- box), the app's window made the size the script wants (windows.on_open), seats nobody sees,
-- free looking (seats.look "free"), a held key to get up, and an ffmpeg filter doing the maths:
-- mpv turns the round picture into the cube's six faces as it plays (v360).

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

machine.name("glaciers")
local FACE = 256                      -- each face: 256 x 256 pixels, 2 x 2 maps
machine.screen(6, 4)                  -- the six faces side by side: 768 x 512
-- what players see on the faces from outside their view (the picture once a face)
machine.poster("poster.png")
machine.fps(30)

-- The room: a box 4 x 4 x 4 from the machine's place, hollow inside (x, y, z 1 to 2). Servers
-- that build blocks (Minestom) make it black; on the others the screens hang in the air.
local SIGN_Z = 4
place.plot({x = 6, y = 5, z = 5})
place.view({x = -1, y = -1, z = -1}, {x = 5.5, y = 5, z = 8})   -- who sees the sign and hears it
place.fill({x = 0, y = 0, z = 0}, {x = 3, y = 3, z = 3}, "black_concrete")
place.fill({x = 1, y = 1, z = 1}, {x = 2, y = 2, z = 2}, "air")

-- The faces, as mpv cuts them below (front, right, back over left, up, down) and where each
-- hangs: a seated player faces south, so the front is the south wall. view: only players inside
-- the box get these maps.
local FACES = {
  {tile = {0, 0}, at = {x = 1, y = 1, z = 2}, facing = "north", yaw = 0, pitch = 0},     -- front
  {tile = {1, 0}, at = {x = 1, y = 1, z = 1}, facing = "east", yaw = 90, pitch = 0},     -- right
  {tile = {2, 0}, at = {x = 1, y = 1, z = 1}, facing = "south", yaw = 180, pitch = 0},   -- back
  {tile = {0, 1}, at = {x = 2, y = 1, z = 1}, facing = "west", yaw = -90, pitch = 0},    -- left
  {tile = {1, 1}, at = {x = 1, y = 2, z = 1}, facing = "down", yaw = 180, pitch = 90},   -- up
  {tile = {2, 1}, at = {x = 1, y = 1, z = 1}, facing = "up", yaw = 180, pitch = -90},    -- down
}
for i, f in FACES do
  screens.add("face" .. i, {from = {x = f.tile[1] * FACE, y = f.tile[2] * FACE, w = FACE, h = FACE},
    at = f.at, facing = f.facing, maps = {2, 2}, view = {{x = 0, y = 0, z = 0}, {x = 4, y = 4, z = 4}}})
end

-- mpv's window: always the whole 768 x 512, whatever size mpv asks for
windows.on_open(function(w)
  return {x = 0, y = 0, w = 3 * FACE, h = 2 * FACE}
end)

-- Eight seats, all at the box's middle at eye height, hidden from each other; no cow: the sign
-- seats you, and getting up puts you back by it (cow_at)
local SEATS = 8
for _ = 1, SEATS do
  place.seat({x = 2, y = 2, z = 2, eyes = true, hidden = true, cow = "none", cow_at = {x = 3, y = 0, z = 4.5}})
end

-- The sign outside the box: a right click on it seats you (seats.sit takes a right click's player)
holograms.add("title", {x = 3, y = 1.9, z = SIGN_Z + 0.1}, "GLACIERS 360\u{B0}", 0x55ffff,
  {click = true, scale = 2, width = 2.4, height = 0.6, facing = "south"})
holograms.add("sign", {x = 3, y = 1.45, z = SIGN_Z + 0.1}, "Right-click to fly over Alaska", 0xffffff,
  {click = true, scale = 0.8, width = 2.4, height = 0.4, facing = "south"})
holograms.add("credit", {x = 3, y = 1.15, z = SIGN_Z + 0.1}, "Video: NASA Goddard (public domain)", 0xaaaaaa,
  {scale = 0.6, facing = "south"})
holograms.on_click(function(id, player)
  -- a right click brings the token seats.sit needs; a left one, or a box clicked too fast, none
  if player.button ~= "right" or not player.click then return end
  for i = 1, SEATS do
    if not std.taken(i) then
      seats.sit(i, player)
      return
    end
  end
  world.tell(player, "All " .. SEATS .. " seats are taken. Come back soon.")
end)

-- The video: equirectangular (the usual 360 layout), turned into the six 90-degree faces by
-- ffmpeg's v360 filter inside mpv (--lavfi-complex), stacked three over three. The sound passes
-- through as it is.
local function graph()
  local g = {"[vid1]fps=30,split=6[s1][s2][s3][s4][s5][s6]"}
  for i, f in FACES do
    table.insert(g, string.format("[s%d]v360=input=e:output=flat:h_fov=90:v_fov=90:w=%d:h=%d:yaw=%d:pitch=%d[f%d]",
      i, FACE, FACE, f.yaw, f.pitch, i))
  end
  table.insert(g, "[f1][f2][f3]hstack=3[top]")
  table.insert(g, "[f4][f5][f6]hstack=3[bottom]")
  table.insert(g, "[top][bottom]vstack[vo]")
  table.insert(g, "[aid1]anull[ao]")
  return table.concat(g, ";")
end

local VIDEO = "https://upload.wikimedia.org/wikipedia/commons/transcoded/9/95/"
  .. "Fly_Above_Alaskan_Glaciers_in_360_Y2eysSmn9VU.webm/Fly_Above_Alaskan_Glaciers_in_360_Y2eysSmn9VU.webm.1080p.vp9.webm"
local watching = 0

-- mpv, the video for ever; paused while nobody is in the room (through its stdin: machine.send)
local function play()
  mpv({"--no-config", "--quiet", "--vo=wlshm", "--ao=pulse", "--no-border",
    "--no-input-default-bindings", "--loop-file=inf", "--input-ipc-client=fd://0",
    "--user-agent=arcade-example-glaciers/1.0", "--lavfi-complex=" .. graph(),
    "--pause=" .. (if watching == 0 then "yes" else "no"), VIDEO})
end
machine.on_exit(function(code)
  machine.log("mpv ended (" .. code .. "), again in 10 s")
  timer.after(10, play)
end)
local function pause()
  machine.send("set pause " .. (if watching == 0 then "yes" else "no"))
end

-- Getting up: hold Shift (sneak) 3 seconds
local held = {}
seats.on_key(function(seat, key, down)
  if key == "sneak" then held[seat.index] = if down then 0 else nil end
end)
timer.every(0.5, function()
  for i, t in held do
    held[i] = t + 0.5
    if held[i] >= 3 then
      held[i] = nil
      seats.unseat(i)
    else
      seats.say(i, "Keep holding Shift to get up (" .. math.ceil(3 - held[i]) .. ")")
    end
  end
end)

seats.on_join(function(seat)
  seats.look(seat, "free")               -- their own view, no hand or hotbar in it
  watching += 1
  pause()
  seats.say(seat, "Look around! Hold Shift 3 s to get up")
end)
seats.on_leave(function(seat)
  watching = math.max(0, watching - 1)
  held[seat.index] = nil
  pause()
end)

play()
