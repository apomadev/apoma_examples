--[[ machine
docker:
  # The game, fetched and checked: Mojang's client, libraries and assets against the SHA-1 Mojang's
  # metadata gives (that pinned by its own SHA-1), Fabric's and Modrinth's against SHA-1s pinned
  # here, and on ARM, LWJGL's ARM natives (Mojang's are x86_64 only) against Maven Central's.
  # Directly, start.sh runs this same script once, into this computer's cache.
  FROM python:3.13-slim AS fetch
  ARG TARGETARCH
  RUN python3 -I - "$TARGETARCH" /out <<'PY'
  import hashlib, json, os, sys, time, urllib.request, zipfile
  from concurrent.futures import ThreadPoolExecutor
  ARM = sys.argv[1] in ("arm64", "aarch64")
  OUT = sys.argv[2]
  VERSION_JSON = ("https://piston-meta.mojang.com/v1/packages/daeed026145a189ff7234dcd8ed5b916dc18fa9b/26.3.json", "daeed026145a189ff7234dcd8ed5b916dc18fa9b")
  FABRIC = "https://maven.fabricmc.net/"
  FABRIC_LIBS = [
      ("org.ow2.asm:asm:9.10.1", "ada2141c0cc52ee8f5c48cd5fa4ce0e794f22236"),
      ("org.ow2.asm:asm-analysis:9.10.1", "8d49f14d51f632cb1d87c88d1ceaf50db0d8af1b"),
      ("org.ow2.asm:asm-commons:9.10.1", "4229e4c55fd8e01c23f9fe9884075cc628aacc50"),
      ("org.ow2.asm:asm-tree:9.10.1", "e244332a17564c1d1572449399a842de35881be2"),
      ("org.ow2.asm:asm-util:9.10.1", "7bb9d450e8d4cbf9f9e04096c44bbfe7fba80b15"),
      ("net.fabricmc:sponge-mixin:0.17.4+mixin.0.8.7", "5f66cc9f59b8efaa942155a3d5a30599bf6640dd"),
      ("net.fabricmc:fabric-loader:0.19.5", "ff9e65cffca4a67f31523e1807fe0855940fcbfa"),
  ]
  MODS = [
      ("fabric-api.jar", "https://cdn.modrinth.com/data/P7dR8mSH/versions/998R2rNP/fabric-api-0.166.0%2B26.3.jar", "7f16cfcd4ef3d225a21417907634957787b31a5f"),
      ("potato3d.jar", "https://cdn.modrinth.com/data/y1eEc7Vn/versions/5HK8LlMf/potato3d-1.2.0%2B26.3.jar", "b6e4e820ff5a848fc1722a834b3c52981b7187a3"),
  ]
  MAVEN = "https://repo1.maven.org/maven2/"

  def get(url, sha1=None):
      for attempt in range(10):
          try:
              data = urllib.request.urlopen(url, timeout=120).read()
              break
          except OSError:
              if attempt == 9:
                  raise
              time.sleep(min(2 ** attempt, 30))
      if sha1 is not None and hashlib.sha1(data).hexdigest() != sha1:
          raise SystemExit(url + ": SHA-1 differs")
      return data

  def put(path, data):
      os.makedirs(os.path.dirname(path), exist_ok=True)
      with open(path + ".part", "wb") as f:
          f.write(data)
      os.replace(path + ".part", path)

  def fetch(path, url, sha1):
      # a file already there and right is kept: a fetch cut short goes on where it stopped
      if os.path.isfile(path):
          with open(path, "rb") as f:
              if hashlib.sha1(f.read()).hexdigest() == sha1:
                  return
      put(path, get(url, sha1))

  def maven_path(name, classifier=None):
      group, artifact, version = name.split(":")[:3]
      file = artifact + "-" + version + ("-" + classifier if classifier else "") + ".jar"
      return group.replace(".", "/") + "/" + artifact + "/" + version + "/" + file

  def allowed(lib):
      ok = not lib.get("rules")
      for r in lib.get("rules", []):
          name = r.get("os", {}).get("name")
          if name is None or name == "linux":
              ok = r["action"] == "allow"
      return ok

  version = json.loads(get(*VERSION_JSON))
  jobs = []
  client = version["downloads"]["client"]
  jobs.append((OUT + "/client.jar", client["url"], client["sha1"]))
  for lib in version["libraries"]:
      if not allowed(lib):
          continue
      parts = lib["name"].split(":")
      art = lib["downloads"]["artifact"]
      if len(parts) == 4 and parts[3] == "natives-linux" and ARM:
          if parts[0] != "org.lwjgl":
              continue
          release = parts[2].split("-mojang")[0]
          path = maven_path("org.lwjgl:" + parts[1] + ":" + release, "natives-linux-arm64")
          jobs.append((OUT + "/libraries/" + path, MAVEN + path, get(MAVEN + path + ".sha1").decode().split()[0]))
          continue
      jobs.append((OUT + "/libraries/" + art["path"], art["url"], art["sha1"]))
  for name, sha1 in FABRIC_LIBS:
      path = maven_path(name)
      jobs.append((OUT + "/libraries/" + path, FABRIC + path, sha1))
  for file, url, sha1 in MODS:
      jobs.append((OUT + "/mods/" + file, url, sha1))
  index_ref = version["assetIndex"]
  index_bytes = get(index_ref["url"], index_ref["sha1"])
  put(OUT + "/assets/indexes/" + index_ref["id"] + ".json", index_bytes)
  for obj in json.loads(index_bytes)["objects"].values():
      h = obj["hash"]
      jobs.append((OUT + "/assets/objects/" + h[:2] + "/" + h, "https://resources.download.minecraft.net/" + h[:2] + "/" + h, h))
  with ThreadPoolExecutor(8) as pool:
      list(pool.map(lambda j: fetch(*j), jobs))
  libs = [OUT + "/libraries/" + maven_path(n) for n, _ in FABRIC_LIBS]
  libs += sorted({j[0] for j in jobs if j[0].startswith(OUT + "/libraries/")} - set(libs))
  with open(OUT + "/classpath", "w") as f:
      f.write(":".join(os.path.relpath(p, OUT) for p in libs) + "\n")
  natives = OUT + "/natives"
  os.makedirs(natives, exist_ok=True)
  suffix = "-natives-linux-arm64.jar" if ARM else "-natives-linux.jar"
  jna = "linux-aarch64" if ARM else "linux-x86-64"
  for path in sorted(j[0] for j in jobs):
      name = os.path.basename(path)
      if name.endswith(suffix):
          with zipfile.ZipFile(path) as z:
              for m in z.namelist():
                  if m.endswith(".so"):
                      put(natives + "/" + os.path.basename(m), z.read(m))
      elif name.startswith("jna-") and name[4:5].isdigit():
          with zipfile.ZipFile(path) as z:
              put(natives + "/libjnidispatch.so", z.read("com/sun/jna/" + jna + "/libjnidispatch.so"))
  with open(OUT + "/asset-index", "w") as f:
      f.write(index_ref["id"] + "\n")
  print(len(jobs), "files fetched and checked")
  PY
  FROM eclipse-temurin:25.0.5_8-jre
  RUN apt-get update -qq && apt-get install -y -qq --no-install-recommends \
        libwayland-client0 libwayland-cursor0 libwayland-egl1 libxkbcommon0 libdecor-0-0 libegl1 libgl1 libgl1-mesa-dri \
        libopenal1 libpulse0 libfreetype6 fonts-dejavu-core \
     && rm -rf /var/lib/apt/lists/*
  COPY --from=fetch /out /opt/minecraft
docker-cpus: 2
docker-memory: 4g
]]
-- Minecraft: a real Minecraft 26.3 client on the wall, drawn by Potato3D (Patbox's renderer in
-- Java, on the processor: no graphics card), joined as a player. Sit down (right-click the cow) to
-- play it: your head is its mouse, WASD Space Shift Ctrl 1-9 Q E its keys, F types into its chat,
-- L is F5; hold Shift 3 seconds to get up. It starts at the main menu: Singleplayer, or
-- Multiplayer with client.txt's server listed (or joined at once: join: yes). Offline mode only
-- (a server needs online-mode=false: demo.py --offline). The game is downloaded from Mojang,
-- Fabric and Modrinth and checked: in Docker as its image is built; directly, by the same script
-- at the first start, once, into this computer's cache (~/.cache/apoma/minecraft-26.3, about
-- 600 MB; the screen stays dark meanwhile). Nobody watching for 30 s: it stops, and starts again
-- when someone comes.
--
-- What it shows: a game that wants a mouse (mouse.relative from the seated player's head:
-- seats.on_look, seats.look), keys held as long as the player holds them (seats.on_key), typing
-- through a dialog (world.ask, text.type), and an app that comes and goes with its watchers.

-- Directly: Java 25 (start.sh checks the version), Python 3 to fetch the game, and the libraries
-- a desktop has (the Docker image's apt-get line)
local function lib(name)
  for _, dir in {"/usr/lib/" .. system.arch() .. "-linux-gnu", "/usr/lib64", "/usr/lib"} do
    if system.exists(dir .. "/" .. name) then return true end
  end
  return false
end
machine.check(function(mode)
  if mode == "docker" then return true end
  for _, p in {"java", "python3"} do
    if not system.has(p) then return false, "needs " .. p .. " (Java 25 or newer; Python 3)" end
  end
  for _, l in {"libwayland-client.so.0", "libxkbcommon.so.0", "libGL.so.1", "libopenal.so.1", "libpulse.so.0"} do
    if not lib(l) then
      return false, "needs " .. l .. " (Debian, Ubuntu: apt install libwayland-client0 libxkbcommon0 libgl1 libopenal1 libpulse0)"
    end
  end
  return true
end)

-- client.txt: server, name, join
local SERVER, NAME, JOIN = "localhost:25565", "Robot", "no"
for line in machine.read("client.txt"):gmatch("[^\n]+") do
  local k, v = line:match("^(%a+):%s*(%S+)")
  if k == "server" then SERVER = v elseif k == "name" then NAME = v elseif k == "join" then JOIN = v end
end
if not NAME:match("^[%w_]+$") or #NAME < 3 or #NAME > 16 then
  machine.log("client.txt: the name is 3 to 16 letters, digits or _: Robot instead")
  NAME = "Robot"
end

machine.name("minecraft")
machine.screen(3, 2)
machine.fps(30)

local wall = {x = 6, y = 1, z = 1, w = 3, h = 2}
-- fullscreen: over the player's whole window while seated, if they took the server's pack
screens.add("main", {at = {x = wall.x, y = wall.y, z = wall.z}, maps = {wall.w, wall.h}, fullscreen = true})
place.seat({x = 7.5, y = 0, z = 2.7, cow = "temperate"})
place.frame("polished_blackstone")
machine.poster("poster.png")
place.view({x = 4, y = -1, z = -1}, {x = 11, y = 6, z = 9})
std.free_seats()

local W, H = wall.w * 128, wall.h * 128
mouse.cursor(true)
windows.on_open(function(w)
  if w.kind == "popup" then return true end
  timer.after(0.2, function()
    for _, x in windows.list() do
      if x.id == w.id then x:fit(W, H) end
    end
  end)
  return {x = 0, y = 0, w = W, h = H}
end)

local running = false
-- directly, the first start downloads the game (start.sh says so): never stopped meanwhile
local fetching = false
machine.on_line(function(line)
  if line:match("^fetching ") then
    fetching = true
  elseif line:match("files fetched and checked$") then
    fetching = false
  end
  machine.log(line)
end)
local function start()
  running = true
  machine.run({"/bin/sh", system.folder() .. "/start.sh"}, {HOME = system.temp(), MC_FOLDER = system.folder(), MC_NAME = NAME, MC_SERVER = SERVER, MC_JOIN = JOIN,
    MC_WIDTH = tostring(W), MC_HEIGHT = tostring(H)})
end
local function stop()
  running = false
  machine.run(nil)
end
machine.on_exit(function(code)
  fetching = false
  if not running then return end
  if code == 3 then
    running = false
    machine.log("the client can't start here (start.sh's line above): not started again")
    return
  end
  machine.log("the client ended (" .. code .. "): started again")
  timer.after(5, function() if running then start() end end)
end)

local now = 0
timer.every(0.25, function() now += 0.25 end)

local HELD = {forward = "w", back = "s", left = "a", right = "d", jump = "space", sneak = "lshift", sprint = "lctrl"}
local left, right = false, false
local sneak_since = nil
local sneak_seat = nil

local function let_go()
  if left then mouse.up("left") end
  if right then mouse.up("right") end
  left, right, sneak_since = false, false, nil
  for _, k in HELD do keys.up(k) end
end

local function button(which, down)
  if which == "left" then
    if down ~= left then left = down; if down then mouse.down("left") else mouse.up("left") end end
  elseif down ~= right then
    right = down
    if down then mouse.down("right") else mouse.up("right") end
  end
end

local function tap(k)
  keys.down(k)
  timer.after(0.05, function() keys.up(k) end)
end

-- F: a line (or a /command) from the seated player, said by him in the game's own chat: what a
-- player types is hostile (one line, no control characters, one every 3 s), and logged with who
-- typed it. At 10 frames a second: half a second for its chat to open, and for the text.
local said_at = -10
local function chat(seat)
  world.ask(seat, "Say as " .. NAME, function(line)
    line = line:gsub("%c", " "):match("^%s*(.-)%s*$")
    if line == "" then return end
    if now - said_at < 3 then
      seats.say(seat, "One line every 3 seconds")
      return
    end
    said_at = now
    machine.log(seat.name .. " as " .. NAME .. ": " .. line)
    let_go()
    local command = line:sub(1, 1) == "/"
    tap(command and "slash" or "t")
    timer.after(0.5, function()
      text.type(command and line:sub(2) or line)
      timer.after(0.5, function() tap("enter") end)
    end)
  end)
end

seats.on_key(function(seat, key, down)
  local k = HELD[key]
  if k then
    if down then keys.down(k) else keys.up(k) end
    if key == "sneak" then
      sneak_since = down and now or nil
      sneak_seat = seat
    end
    return
  end
  if key == "attack" or key == "use" then
    button(key == "attack" and "left" or "right", down)
    return
  end
  if not down then return end
  if key:match("^slot%d$") then
    tap("num" .. key:sub(5))
  elseif key == "drop" then
    tap("q")
  elseif key == "inventory" then
    tap("e")
  elseif key == "swap" then
    chat(seat)
  elseif key == "advancements" then
    tap("f5")
  end
end)

-- the game at its default sensitivity turns 0.15 degrees a pixel
seats.on_join(function(seat)
  seats.look(seat, true, {screen = "main"})
  machine.log("seated: " .. seat.name .. " plays " .. NAME)
  timer.after(1, function()
    seats.say(seat, "You play " .. NAME .. ". F: chat. L: third person. Hold Shift 3 s to get up")
  end)
end)
seats.on_look(function(seat, dyaw, dpitch)
  mouse.relative(dyaw / 0.15, dpitch / 0.15)
end)

timer.every(0.25, function()
  if sneak_since == nil then return end
  local held = now - sneak_since
  if held >= 3 then
    sneak_since = nil
    seats.unseat(sneak_seat)
  elseif held >= 1 then
    seats.say(sneak_seat, "Keep holding Shift to get up (" .. math.ceil(3 - held) .. ")")
  end
end)

seats.on_leave(function(seat)
  let_go()
  machine.log("the seat is free")
end)

holograms.add("help", {x = wall.x + wall.w / 2, y = wall.y + wall.h + 1.3, z = wall.z + 0.05},
  "Right-click the cow: play   Shift 3 s: get up", 0xffffff, {fixed = true, width = 5, height = 0.4})

-- Reset, under the screen: anyone in the view restarts the client (stuck, or in a menu nobody can
-- leave), once a minute at most and only with the seat free. Starting it again ends the old one
-- first (no on_exit).
local RESET_EVERY = 60
local reset_at = -RESET_EVERY
holograms.add("reset", {x = wall.x + wall.w / 2, y = wall.y - 0.35, z = wall.z + 0.05},
  "[ Reset ]", 0xff5555, {click = true, fixed = true, scale = 0.8, width = 1.2, height = 0.35})
holograms.on_click(function(id, player)
  if id ~= "reset" then return end
  if std.taken(1) then
    world.tell(player, "Someone is playing: reset when the seat is free.")
    return
  end
  local wait = math.ceil(reset_at + RESET_EVERY - now)
  if wait > 0 then
    world.tell(player, "Reset again in " .. wait .. " s.")
    return
  end
  reset_at = now
  machine.log(player.name .. " reset the client")
  world.tell(player, "The client restarts: back in a few seconds.")
  let_go()
  start()
end)

-- nobody watching for 30 s: the client stops (no processor used, its player out of any world),
-- unless it is downloading the game; back when someone comes (it takes some seconds to start)
local alone_since = nil
world.on_watchers(function(n)
  if n == 0 then
    alone_since = alone_since or now
  else
    alone_since = nil
    if not running then
      machine.log("someone came: the client starts")
      start()
    end
  end
end)
timer.every(1, function()
  if running and not fetching and alone_since ~= nil and now - alone_since >= 30 then
    machine.log("nobody watching for 30 s: the client stops")
    stop()
  end
end)

-- at the start too (then out after 30 s, if nobody watches)
alone_since = 0
start()
