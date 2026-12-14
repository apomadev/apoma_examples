--[[ machine
docker:
  FROM debian:trixie-slim
  RUN apt-get update -qq && apt-get install -y -qq --no-install-recommends chromium fonts-dejavu-core fonts-noto-core \
   && rm -rf /var/lib/apt/lists/*
docker-cpus: 2
docker-memory: 2g
]]
-- Browser: Chromium on a wall, starting on Wikipedia. Click the page to click it; the buttons
-- beside it go back, scroll, open an address (or search Wikipedia), type into the page, and go
-- home. Anyone in front of it may use it.
--
-- What it shows: the player's clicks on the screen as the app's mouse (screen.on_click,
-- mouse.*), typing through a dialog (world.ask, text.type), keys pressed by the script
-- (keys.*), and the app started again on another page.

-- Chromium: Debian's in the image; directly, whichever this computer has
local CHROMIUM = nil
for _, name in {"chromium", "chromium-browser", "google-chrome-stable", "google-chrome"} do
  if system.has(name) then CHROMIUM = name break end
end
machine.check(function(mode)
  if CHROMIUM then return true end
  return false, "needs Chromium or Chrome (Debian, Ubuntu: apt install chromium; Arch: pacman -S chromium)"
end)

machine.name("browser")
machine.screen(6, 4)                  -- 768 x 512 pixels
-- what players see on the wall from outside its view
machine.poster("poster.png")
machine.fps(15)

local HOME = "https://en.wikipedia.org/wiki/Special:Random"

place.screen({x = 5, y = 1, z = 1})
place.view({x = 3, y = -1, z = -1}, {x = 13, y = 8, z = 9})   -- who sees it: those just in front
holograms.add("title", {x = 8, y = 5.55, z = 1.2}, "BROWSER", 0x55ffff, {fixed = true})
holograms.add("credit", {x = 8, y = 0.75, z = 1.4}, "Wikipedia's text: CC BY-SA, its authors", 0xaaaaaa,
  {fixed = true, scale = 0.6})
local BUTTONS = {
  {id = "back", text = "< Back", y = 4.4},
  {id = "up", text = "Scroll up", y = 3.7},
  {id = "down", text = "Scroll down", y = 3.0},
  {id = "address", text = "Address...", y = 2.3},
  {id = "type", text = "Type...", y = 1.6},
  {id = "home", text = "Random page", y = 0.9},
}
for _, b in BUTTONS do
  holograms.add(b.id, {x = 12.2, y = b.y, z = 1.6}, b.text, 0xffffff,
    {fixed = true, click = true, width = 1.8, height = 0.5})
end

-- The app's own pointer drawn on the screen, so everyone sees where it is
mouse.cursor(true)

-- Chromium on Wayland, the page alone filling the screen (kiosk), drawn on the processor. Its
-- text-input (the IME flags) lets text.type write into the page; its profile in this run's own
-- folder (system.temp). --no-sandbox: in a container Chromium runs as root, which its sandbox
-- refuses (and a hosting panel's container has none to give it).
local function open(url)
  machine.run({CHROMIUM, "--ozone-platform=wayland", "--enable-wayland-ime", "--wayland-text-input-version=3",
    "--kiosk", "--no-sandbox", "--disable-gpu", "--no-first-run", "--disable-features=Translate",
    "--user-data-dir=" .. system.temp() .. "/chromium", url}, {HOME = system.temp()})
end

-- A click on the page: the mouse there, the same button
screen.on_click(function(player, x, y, button)
  mouse.move(x, y)
  mouse.click(if button == "right" then "right" else "left")
end)

-- What was typed in the address dialog: an address as it is, anything else a Wikipedia search
local function address(typed)
  typed = string.gsub(typed, "^%s+", "")
  if typed == "" then return end
  if string.find(typed, "^https?://") then return open(typed) end
  if string.find(typed, "^[%w-]+%.[%w.-]+") and not string.find(typed, " ") then return open("https://" .. typed) end
  local q = string.gsub(typed, "[^%w%-_.~ ]", function(c) return string.format("%%%02X", string.byte(c)) end)
  open("https://en.wikipedia.org/w/index.php?search=" .. string.gsub(q, " ", "+"))
end

holograms.on_click(function(id, player)
  if id == "back" then
    keys.down("lalt")
    keys.tap("left")
    keys.up("lalt")
  elseif id == "up" then
    mouse.scroll(0, -5)
  elseif id == "down" then
    mouse.scroll(0, 5)
  elseif id == "address" then
    world.ask(player, "Address, or something to look up on Wikipedia", address)
  elseif id == "type" then
    world.ask(player, "Type into the page (click a box on the page first)", function(typed)
      text.type(typed)
    end)
  elseif id == "home" then
    open(HOME)
  end
end)

machine.on_exit(function(code)
  machine.log("Chromium ended (" .. code .. "), again in 5 s")
  timer.after(5, function() open(HOME) end)
end)

open(HOME)
