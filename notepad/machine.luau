--[[ machine
docker:
  FROM alpine:3.22
docker-cpus: 1
docker-memory: 256m
]]
-- Notepad: a text editor on a wall, a page anyone in front of it may write on. Click the page
-- to put the cursor there; Type... asks what to write (its font has Latin, Greek and Cyrillic),
-- the other buttons add a line, copy, paste, undo and clear. What was last copied hangs under it.
--
-- What it shows: an app a player types in through text-input (text.type, text.on_request), the
-- app's clipboard heard (clipboard.on_change), and keys pressed by the script.

-- The editor, Lite XL, comes with this machine: one static program for each processor and its data/,
-- beside this script, so there is nothing to install. Unpacking or uploading can take away its mark as
-- a program: set again, or, where this folder can't be written (in Docker), on a copy (with data/
-- beside that: it looks there). editor.lua makes it a plain page.
local EDITOR = "notepad-" .. system.arch()
machine.check(function(mode)
  if system.exists(system.folder() .. "/" .. EDITOR) and system.exists(system.folder() .. "/data/core/init.lua") then return true end
  return false, EDITOR .. " and its data folder aren't beside machine.luau"
end)
local RUN = [[
app="$1/$2"
[ -x "$app" ] || chmod +x "$app" 2>/dev/null || { [ -x "$HOME/app" ] || cp "$app" "$HOME/app" && chmod +x "$HOME/app" && app="$HOME/app"; ln -sfn "$1/data" "$HOME/data"; }
mkdir -p "$HOME/page" "$HOME/settings"
cat "$1/editor.lua" > "$HOME/settings/init.lua"
cd "$HOME/page"
exec "$app"
]]

machine.name("notepad")
local W, H = 896, 640
machine.screen(7, 5)                  -- 896 x 640 pixels
-- what players see on the wall from outside its view
machine.poster("poster.png")
machine.fps(10)

place.screen({x = 4.5, y = 1, z = 1})
place.view({x = 2, y = -1, z = -1}, {x = 14, y = 9, z = 9})
holograms.add("title", {x = 8, y = 6.55, z = 1.2}, "NOTEPAD", 0xaaddff, {fixed = true})
holograms.add("copied", {x = 8, y = 0.75, z = 1.4}, "", 0xaaaaaa, {fixed = true, scale = 0.6})
local BUTTONS = {
  {id = "type", text = "Type...", y = 5.2},
  {id = "enter", text = "New line", y = 4.5},
  {id = "copy", text = "Copy all", y = 3.8},
  {id = "paste", text = "Paste", y = 3.1},
  {id = "undo", text = "Undo", y = 2.4},
  {id = "clear", text = "Clear", y = 1.7},
}
for _, b in BUTTONS do
  holograms.add(b.id, {x = 12.9, y = b.y, z = 1.6}, b.text, 0xffffff,
    {fixed = true, click = true, width = 1.8, height = 0.5})
end

-- Its window fills the screen
windows.on_open(function(w)
  if w.kind == "popup" then return true end
  return {x = 0, y = 0, w = W, h = H}
end)

screen.on_click(function(player, x, y, button)
  mouse.move(x, y)
  mouse.click(if button == "right" then "right" else "left")
end)
mouse.cursor(true)

-- The first time the editor asks for text: a greeting, typed in as anyone would (a moment later, its
-- page is open by then)
local greeted = false
text.on_request(function(shown)
  if shown and not greeted then
    greeted = true
    timer.after(1, function() text.type("Hello! Write anything here: Grüße, Γειά σου, привет.\n") end)
  end
end)

-- What the app copied, under the screen
clipboard.on_change(function(t)
  local first = string.match(t, "^[^\n]*") or ""
  if utf8.len(first) and utf8.len(first) > 40 then first = string.sub(first, 1, utf8.offset(first, 41) - 1) .. "..." end
  holograms.text("copied", "Copied: " .. first, 0xaaaaaa)
end)

local function ctrl(key)
  keys.down("lctrl")
  keys.tap(key)
  keys.up("lctrl")
end

holograms.on_click(function(id, player)
  if id == "type" then
    world.ask(player, "What to write (click the page first to choose where)", function(typed)
      text.type(typed)
    end)
  elseif id == "enter" then
    keys.tap("enter")
  elseif id == "copy" then
    ctrl("a")
    ctrl("c")
  elseif id == "paste" then
    ctrl("v")
  elseif id == "undo" then
    ctrl("z")
  elseif id == "clear" then
    ctrl("a")
    keys.tap("del")
  end
end)

local function start()
  machine.run({"sh", "-c", RUN, "sh", system.folder(), EDITOR}, {HOME = system.temp(), LITE_USERDIR = system.temp() .. "/settings",
    LITE_SCALE = "1", SDL_VIDEODRIVER = "wayland", SDL_FRAMEBUFFER_ACCELERATION = "0"})
end

machine.on_exit(function(code)
  machine.log("the editor ended (" .. code .. "), again in 3 s")
  timer.after(3, start)
end)

start()
