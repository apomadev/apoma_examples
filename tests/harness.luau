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
