--[[ machine
docker:
  FROM debian:trixie-slim
  RUN apt-get update \
   && apt-get install -y --no-install-recommends python3-gi gir1.2-gtk-4.0 python3-pyqt6 qt6-wayland \
        xwayland x11-utils xclip pipewire-bin pipewire-alsa alsa-utils pulseaudio-utils libpulse0 \
        libpipewire-0.3-modules libgl1-mesa-dri libegl1 fonts-dejavu-core \
   && rm -rf /var/lib/apt/lists/*
docker-cpus: 2
docker-memory: 1g
]]
-- A test machine (demo.py --test): GTK 4 on the compositor's Wayland. Its picture, the mouse, a
-- finger, a key, text in any language, the clipboard both ways, a popup and a second window.
-- The app is app.py, beside this script.

machine.check(function(mode)
  if not system.has("python3") then return false, "needs Python 3 with GTK 4 (Debian, Ubuntu: apt install python3-gi gir1.2-gtk-4.0; Arch: pacman -S python-gobject gtk4)" end
  return true
end)
machine.name("gtk")
machine.screen(4, 3)
machine.fps(10)

-- ---- the test harness: copied as it is into every test machine (a script can't require files) ----
-- Steps run in order, each function(next) calling next() when done. What happened goes to the
-- log as "TEST PASS|FAIL|SKIP what", then "TEST DONE": demo.py --test reads them there. "TEST NEED
-- <regex>": a line the compositor's log must also have (what the script can't see: sound).
local passed, failed, skipped = 0, 0, 0
local function pass(what) passed += 1 machine.log("TEST PASS " .. what) end
local function fail(what, why) failed += 1 machine.log("TEST FAIL " .. what .. (why and (": " .. tostring(why)) or "")) end
local function skip(what, why) skipped += 1 machine.log("TEST SKIP " .. what .. ": " .. why) end
local function need(regex) machine.log("TEST NEED " .. regex) end
local function check(ok, what, why) if ok then pass(what) else fail(what, why) end end

local waiting = nil
machine.on_line(function(line)
  machine.log("app: " .. line)
  if string.find(line, "^MISSING") then
    skip("all", string.sub(line, 9))
    machine.log(string.format("TEST DONE %d passed, %d failed, %d skipped", passed, failed, skipped))
    waiting = nil
    return
  end
  local w = waiting
  if w and string.find(line, w.pattern) then
    waiting = nil
    w.done(line)
  end
end)
-- the app's next line matching a Lua pattern: done(line), or done(nil) after `seconds`
local function line(pattern, seconds, done)
  local w = {pattern = pattern, done = done}
  waiting = w
  timer.after(seconds, function()
    if waiting == w then
      waiting = nil
      done(nil)
    end
  end)
end
-- done(true) as soon as ok() is, done(false) after `seconds`
local function until_(ok, seconds, done)
  local t0, t = 0, nil
  t = timer.every(0.1, function()
    t0 += 0.1
    if ok() then t:cancel() done(true)
    elseif t0 >= seconds then t:cancel() done(false) end
  end)
end
local function run(steps)
  local i = 0
  local function step()
    i += 1
    local s = steps[i]
    if not s then
      machine.log(string.format("TEST DONE %d passed, %d failed, %d skipped", passed, failed, skipped))
      return
    end
    local ok, e = pcall(s, step)
    if not ok then
      fail("step " .. i, e)
      step()
    end
  end
  step()
end
local function near(a, b, by) return a and b and math.abs(a - b) <= by end
local function rgb(c) return bit32.band(bit32.rshift(c, 16), 0xff), bit32.band(bit32.rshift(c, 8), 0xff), bit32.band(c, 0xff) end
local function reddish(c)
  if not c then return false end
  local r, g, b = rgb(c)
  return r > 200 and g < 60 and b < 60
end
-- ---- end of the harness ----

-- what each test does (its steps) ------------------------------------------------------------
local W, H = 512, 384
local opened = {}             -- windows as the app opened them
local first = nil             -- its main window
windows.on_open(function(w)
  table.insert(opened, {kind = w.kind, title = w.title, app_id = w.app_id})
  if w.kind == "popup" then return true end
  if not first then
    first = w
    return {x = 0, y = 0, w = W, h = H}
  end
  return {x = 300, y = 240, w = 200, h = 120}
end)
local seen_red = false
screen.on_frame(function(f)
  if reddish(f:pixel(256, 300)) then seen_red = true end
end)
local wants_text = false
text.on_request(function(shown) wants_text = shown end)
local copied = nil
clipboard.on_change(function(t) copied = t end)
local TYPED = "héllo мир 日本 ✓"
local TO_APP, FROM_APP = "from the script ✓ ü", "from the app ✓ ß"

local function click(button)
  return function(nxt)
    mouse.move(200, 300)
    mouse.click(button == 3 and "right" or "left")
    line("^CLICK " .. button .. " ", 3, function(l)
      local x, y
      if l then x, y = string.match(l, "^CLICK %d+ (%d+) (%d+)") end
      check(near(tonumber(x), 200, 3) and near(tonumber(y), 300, 3), "mouse button " .. button .. " at 200,300", l or "nothing came")
      nxt()
    end)
  end
end

machine.run({"python3", system.folder() .. "/app.py"}, {HOME = system.temp(), GDK_BACKEND = "wayland", NO_AT_BRIDGE = "1"})
run({
  function(nxt)
    line("^READY", 30, function(l)
      check(l ~= nil, "the window shows", "no READY in 30 s")
      check(first ~= nil and first.title == "apoma gtk test" and first.app_id == "dev.apoma.test.gtk", "windows.on_open: its title and app_id",
        first and (tostring(first.title) .. " / " .. tostring(first.app_id)) or "no window")
      nxt()
    end)
  end,
  function(nxt)
    until_(function() return seen_red end, 5, function(ok)
      check(ok, "its picture (red at 256,300)")
      nxt()
    end)
  end,
  click(1),
  click(3),
  function(nxt)
    touch.down(0, 300, 300)
    timer.after(0.05, function() touch.up(0) end)
    line("^CLICK ", 3, function(l)
      check(l and string.find(l, "touchscreen$") and near(tonumber(string.match(l, "^CLICK %d+ (%d+)")), 300, 3), "a finger at 300,300", l or "nothing came")
      nxt()
    end)
  end,
  function(nxt)
    keys.tap("b")
    line("^KEY ", 3, function(l)
      check(l == "KEY b", "the key b", l or "nothing came")
      nxt()
    end)
  end,
  function(nxt)
    machine.send("focus")
    machine.send("clear")
    until_(function() return wants_text end, 3, function(ok)
      check(ok, "text.on_request: its field wants text")
      text.type(TYPED)
      line("^TEXT .", 3, function(l)
        check(l == "TEXT " .. TYPED, "text.type, any language", l or "nothing came")
        nxt()
      end)
    end)
  end,
  function(nxt)
    clipboard.set(TO_APP)
    timer.after(0.3, function()
      machine.send("paste")
      line("^PASTE", 3, function(l)
        check(l == "PASTE " .. TO_APP, "clipboard: the script's copy pasted in the app", l or "nothing came")
        nxt()
      end)
    end)
  end,
  function(nxt)
    machine.send("copy " .. FROM_APP)
    until_(function() return copied == FROM_APP end, 3, function(ok)
      check(ok, "clipboard: the app's copy heard", tostring(copied))
      nxt()
    end)
  end,
  function(nxt)
    machine.send("popup")
    until_(function()
      for _, w in opened do if w.kind == "popup" then return true end end
      return false
    end, 3, function(ok)
      check(ok, "a popup opens")
      nxt()
    end)
  end,
  function(nxt)
    machine.send("dialog")
    until_(function()
      for _, w in opened do if w.title == "apoma gtk second" then return true end end
      return false
    end, 3, function(ok)
      check(ok, "a second window opens")
      nxt()
    end)
  end,
})
