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
x11: yes
]]
-- A test machine (demo.py --test): an X11 app through Xwayland. Its window, its picture, the
-- mouse, a key, text as key presses, the clipboard between X11 and the script.

machine.check(function(mode)
  if not system.has("Xwayland") then return false, "needs Xwayland (Debian, Ubuntu: apt install xwayland; Arch: pacman -S xorg-xwayland)" end
  if not system.has("xev") then return false, "needs xev (Debian, Ubuntu: apt install x11-utils; Arch: pacman -S xorg-xev)" end
  return true
end)
machine.name("x11")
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
local opened = {}
windows.on_open(function(w)
  table.insert(opened, {kind = w.kind, title = w.title, app_id = w.app_id})
  if w.kind == "popup" then return true end
  return {x = 0, y = 0, w = W, h = H}
end)
local seen_light = false
screen.on_frame(function(f)
  local c = f:pixel(400, 300)
  if c then
    local r, g, b = rgb(c)
    if r > 200 and g > 200 and b > 200 then seen_light = true end
  end
end)
local copied = nil
clipboard.on_change(function(t) copied = t end)
local TO_APP, FROM_APP = "from the script ✓ ü", "from the X11 app ✓ ß"

-- the app: a shell running each line the script sends, side by side
machine.run({"sh", "-c", 'while IFS= read -r l; do sh -c "$l" & done'}, {HOME = system.temp()})

local function click(button)
  return function(nxt)
    mouse.move(400, 300)
    mouse.click(button == 3 and "right" or "left")
    line("%(%d+,%d+%), root:", 3, function(l)
      local x, y
      if l then x, y = string.match(l, "%((%d+),(%d+)%), root:") end
      line("button " .. button .. ",", 3, function(b)
        check(b ~= nil and near(tonumber(x), 400, 3) and near(tonumber(y), 300, 3), "X11: mouse button " .. button .. " at 400,300",
          (l or "no position") .. " / " .. (b or "no button"))
        nxt()
      end)
    end)
  end
end

run({
  function(nxt)
    machine.send("exec xev -name apoma-xev -geometry 512x384+0+0 -event button -event keyboard")
    until_(function() return #opened > 0 end, 15, function(ok)
      check(ok and opened[1].kind == "toplevel", "an X11 window opens (Xwayland)", ok and (tostring(opened[1].title) .. " / " .. tostring(opened[1].app_id)) or "none in 15 s")
      nxt()
    end)
  end,
  function(nxt)
    until_(function() return seen_light end, 5, function(ok)
      check(ok, "its picture (white at 400,300)")
      nxt()
    end)
  end,
  click(1),
  click(3),
  function(nxt)
    keys.tap("a")
    line("keysym 0x61, a%)", 3, function(l)
      check(l ~= nil, "X11: the key a")
      nxt()
    end)
  end,
  function(nxt)
    text.type("hi")
    line("keysym 0x68, h%)", 3, function(h)
      line("keysym 0x69, i%)", 3, function(i)
        check(h ~= nil and i ~= nil, "X11: text.type as key presses")
        nxt()
      end)
    end)
  end,
  function(nxt)
    if not system.has("xclip") then
      skip("X11: the clipboard both ways", "no xclip here")
      return nxt()
    end
    clipboard.set(TO_APP)
    timer.after(0.3, function()
      machine.send([[printf 'PASTE %s\n' "$(xclip -o -selection clipboard)"]])
      line("^PASTE", 3, function(l)
        check(l == "PASTE " .. TO_APP, "clipboard: the script's copy pasted in X11", l or "nothing came")
        machine.send("printf %s '" .. FROM_APP .. "' | xclip -i -selection clipboard")
        until_(function() return copied == FROM_APP end, 3, function(ok)
          check(ok, "clipboard: an X11 app's copy heard", tostring(copied))
          nxt()
        end)
      end)
    end)
  end,
})
