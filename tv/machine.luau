--[[ machine
docker:
  FROM alpine:3.22
docker-cpus: 2
docker-memory: 1g
]]
-- TV: live free-to-air channels from all over the world on a big wall, and a remote control
-- lying on the floor in front of it: the channel list (a click on a row tunes to it, Up and Down
-- page it), Ch - and Ch +, Number (type one) and Search (a name or a country). The channels are
-- Free-TV's list (https://github.com/Free-TV/IPTV), fetched when the machine starts. Paused while
-- nobody watches; a live channel starts again from now when someone comes back.
--
-- What it shows: one picture on two screens (screens.add: the video on the wall, the remote on
-- the floor), a list fetched by a helper app and heard line by line (machine.on_line), an app
-- started again and again with other arguments (machine.run), questions in dialogs
-- (world.ask), what to do when a stream gives nothing, and pausing when nobody watches.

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
]]
-- how: the shell's last line, when it isn't just mpv (the channel list, below)
local function mpv(args, how)
  machine.run({"sh", "-c", RUN .. (how or 'exec "$app" "$@"'), "sh", system.folder(), MPV, table.unpack(args)}, {HOME = system.temp()})
end

machine.name("tv")
-- the picture: the video (6 x 5 maps) above the remote control (6 x 3)
machine.screen(6, 8)
machine.fps(30)
-- sound and picture half a second late, together: lips match
machine.delay(0.5)
-- what players see on the wall from outside its view
machine.poster("poster.png")

place.view({x = 4, y = -1, z = -1}, {x = 14, y = 9, z = 9})
local VW, VH = 6 * 128, 5 * 128 -- the video: the wall
local P = VH -- the remote control's top in the picture
screens.add("wall", {from = {x = 0, y = 0, w = VW, h = VH}, at = {x = 6, y = 1, z = 1}, facing = "south", maps = {6, 5}})
screens.add("floor", {from = {x = 0, y = P, w = VW, h = 3 * 128}, at = {x = 6, y = 0, z = 2}, facing = "up", maps = {6, 3}})

-- mpv's window: the video's part of the picture, whatever size it asks. mpv opens it only once
-- the stream gives a picture: then the channel plays
local playing
windows.on_open(function(w)
  if w.kind ~= "toplevel" then return false end
  playing()
  timer.after(0.1, function()
    for _, x in windows.list() do
      if x.id == w.id then x:fit(VW, VH) end
    end
  end)
  return {x = 0, y = 0, w = VW, h = VH}
end)

-- lower case for searching: ASCII, and Cyrillic and Greek capitals (string.lower knows only ASCII)
local function lower(s)
  local out = {}
  for _, c in utf8.codes(s) do
    if c >= 0x41 and c <= 0x5a then c += 32
    elseif c >= 0x410 and c <= 0x42f then c += 32
    elseif c >= 0x400 and c <= 0x40f then c += 80
    elseif (c >= 0x391 and c <= 0x3a1) or (c >= 0x3a3 and c <= 0x3ab) then c += 32
    end
    table.insert(out, utf8.char(c))
  end
  return table.concat(out)
end

-- the channels, read from Free-TV's playlist once it has come (fetch, below)
local channels, byNumber = {}, {}
local fetching = true -- the list is still coming (below)
local fetched -- the list has come: the first channel (below)
-- the list Ch + and Ch - go through: a search's results, or every channel
local list, query = channels, nil
local at = 1 -- where the current channel is in `list`
local current = nil
local state = "tuning" -- "tuning", "playing", "nosignal"
local retried = false -- the channel was started again once (a stall, an end)
-- Ch + and Ch - scan as a TV does: a dead channel they reach is passed over the same way (15
-- in a row at most); one picked by number or from a search says "No signal"
local seeking, sought = 0, 0
local still = 0 -- seconds without a picture
local osd = 0 -- seconds left: the channel's name on the video
local first = 1 -- the list's top row (it pages on its own; a new channel brings it along)
local ROWS = 7

local function play(c)
  current, state, osd, still = c, "tuning", 6, 0
  if at < first or at >= first + ROWS then first = math.max(1, at - 2) end
  mpv({c.url, "--no-config", "--quiet", "--ao=pulse", "--vo=wlshm",
    "--geometry=" .. VW .. "x" .. VH, "--no-border", "--no-input-default-bindings", 
    "--network-timeout=15", "--cache=yes", "--demuxer-readahead-secs=5",
    "--user-agent=Mozilla/5.0 (X11; Linux x86_64; rv:140.0) Gecko/20100101 Firefox/140.0",
    -- the stream's playlists may only lead to the web (never a file of the machine's)
    "--demuxer-lavf-o=protocol_whitelist=[http,https,tls,tcp,crypto,hls,httpproxy,data]"})
end

local function tune(c)
  for i, x in list do
    if x == c then at = i end
  end
  retried, seeking = false, 0
  play(c)
end

local function advance(d)
  at = (at - 1 + d) % #list + 1
  retried, seeking = false, d
  play(list[at])
end

local function step(d)
  if #list == 0 then return end
  sought = 0
  advance(d)
end

-- the channel gives nothing: on to the next while scanning, else "No signal"
local function dead()
  if seeking ~= 0 and sought < 15 and #list > 1 then
    sought += 1
    advance(seeking)
    return
  end
  seeking, state = 0, "nosignal"
  machine.run(nil)
end

local function search(text)
  local words = {}
  for w in lower(text):gmatch("%S+") do table.insert(words, w) end
  if #words == 0 or text:lower() == "all" then
    list, query, first = channels, nil, math.max(1, (current and current.n or 1) - 2)
    for i, c in channels do
      if c == current then at = i end
    end
    return
  end
  local found = {}
  for _, c in channels do
    local ok = true
    for _, w in words do
      if not c.find:find(w, 1, true) then ok = false break end
    end
    if ok then table.insert(found, c) end
  end
  if #found == 0 then
    return false
  end
  list, query, at, first = found, text, 1, 1
  return true
end

-- a stream that ends or stops: "No signal" (Ch + and Ch - still work); once more first
machine.on_exit(function()
  if fetching then fetched() return end
  if state == "tuning" or state == "playing" then
    if seeking == 0 and not retried and current then
      retried = true
      local c = current
      timer.after(3, function() if current == c and state ~= "nosignal" then play(c) end end)
      return
    end
    dead()
  end
end)
function playing()
  if state == "tuning" then retried = false end
  state, still, seeking, sought = "playing", 0, 0, 0
end
local paused = false
timer.every(1, function()
  if osd > 0 then osd -= 1 end
  if paused or fetching or state ~= "tuning" then return end
  still += 1
  -- no picture: 25 s to start (slow servers; 15 s while scanning). Once it plays, a stream
  -- that stops ends mpv (--network-timeout): machine.on_exit
  if still >= (seeking ~= 0 and 15 or 25) then
    still = 0
    if retried or seeking ~= 0 then
      dead()
    else
      retried = true
      machine.log("no picture: the channel again")
      play(current)
    end
  end
end)

-- paused while nobody watches; live, so it starts again (from now) when they come back
world.on_watchers(function(n)
  local was = paused
  paused = n == 0
  if paused and not was and not fetching then
    machine.pause()
  elseif was and not paused and current and not fetching then
    retried = false
    play(current)
  end
end)

-- per player: a touch a half second, a question in 4 s; for everyone: a new channel a second
local busy, now, lastTune = {}, 0, -10
timer.every(0.25, function() now += 0.25 end)
local function allowed(player, what, seconds)
  local key = player.name .. "/" .. what
  if busy[key] and now + 0.01 < busy[key] then return false end
  busy[key] = now + seconds
  return true
end
timer.every(60, function()
  for k, t in busy do
    if t < now then busy[k] = nil end
  end
end)
local function canTune()
  if now - lastTune < 1 then return false end
  lastTune = now
  return true
end

-- the remote control (the picture's bottom 768 x 384, the floor; its top toward the wall):
-- a heading, seven rows of the list with Up and Down beside them, and four buttons nearest the
-- players
local HEAD, ROW, BUTTONS = P + 8, 34, P + 3 * 128 - 104
local LISTW = VW - 128
local function rowY(r) return HEAD + 34 + (r - 1) * ROW end
local keys = {
  {id = "down", text = "Ch -", x = 0},
  {id = "up", text = "Ch +", x = 192},
  {id = "number", text = "Number", x = 384},
  {id = "search", text = "Search", x = 576},
}

local function ask(player, id)
  if not allowed(player, "ask", 4) then
    world.tell(player, "Wait a few seconds.")
    return
  end
  if id == "number" then
    world.ask(player, "Channel number (1 to " .. #channels .. ")", function(text)
      local c = byNumber[tonumber(text:match("%d+") or "") or -1]
      if not c then
        world.tell(player, "No channel " .. text:sub(1, 12) .. ".")
      elseif canTune() then
        tune(c)
      end
    end)
  else
    world.ask(player, "Search: a channel's name or country (news, bbc, italy ...); all: every channel", function(text)
      text = text:gsub("[%c\t]", " "):sub(1, 64)
      if search(text) == false then
        world.tell(player, "Nothing found for \"" .. text .. "\".")
      end
    end)
  end
end

-- touches on the floor (the wall is only watched)
screen.on_click(function(player, x, y, button, which)
  if which ~= "floor" or not allowed(player, "touch", 0.5) then return end
  if y >= BUTTONS then
    for _, k in keys do
      if x >= k.x and x < k.x + 192 then
        if k.id == "up" or k.id == "down" then
          if canTune() then step(k.id == "up" and 1 or -1) end
        else
          ask(player, k.id)
        end
      end
    end
    return
  end
  local top = rowY(1)
  if y < top or y >= rowY(ROWS + 1) then return end
  if x >= LISTW then
    -- Up (the upper half) and Down page the list
    local up = y < top + ROWS * ROW // 2
    first = math.clamp(first + (up and -ROWS or ROWS), 1, math.max(1, #list - ROWS + 1))
    return
  end
  local c = list[first + (y - top) // ROW]
  if c and canTune() then tune(c) end
end)

-- the text cut (a whole character at a time: names are UTF-8) to fit `width`
local function fit(text, scale, width)
  while #text > 1 and screen.text_width(text, scale) > width do
    text = text:sub(1, (utf8.offset(text, -1) or #text) - 1)
  end
  return text
end

local function centred(d, x, y, w, text, colour, scale)
  d:text(x + (w - screen.text_width(text, scale)) // 2, y, text, colour, scale)
end

screen.on_draw(function(d)
  -- the video: "Tuning..." or "No signal" while there is none, the channel for a few seconds
  if state ~= "playing" then
    d:rect(0, 0, VW, VH, 0x000000)
    centred(d, 0, VH // 2 - 16, VW, state == "tuning" and "Tuning..." or "No signal", 0xffffff, 4)
  end
  if current and (osd > 0 or state ~= "playing") then
    d:rect(0, 0, VW, 64, 0x000000)
    d:text(12, 8, fit(current.n .. "  " .. current.name, 3, VW - 24), 0xffff55, 3)
    local about = {}
    for _, part in {current.cats, current.country, current.langs} do
      if part ~= "" then table.insert(about, (part:gsub(",", ", "))) end
    end
    d:text(12, 40, fit(table.concat(about, " - "), 2, VW - 24), 0xcccccc, 2)
  end
  -- the remote control
  d:rect(0, P, VW, 3 * 128, 0x0c0c14)
  local head = (query and ("\"" .. query .. "\": ") or "All channels: ") .. #list
  d:text(16, HEAD + 4, fit(head, 2, LISTW - 24), 0x55ffff, 2)
  for r = 1, ROWS do
    local c = list[first + r - 1]
    if c then
      local y = rowY(r)
      d:rect(8, y, LISTW - 16, ROW - 4, c == current and 0x30307a or 0x1a1a26)
      d:text(16, y + 7, fit(c.n .. "  " .. c.name .. "  (" .. c.country .. ")", 2, LISTW - 40), 0xffffff, 2)
    end
  end
  local half = ROWS * ROW // 2
  d:rect(LISTW, rowY(1), 120, half - 4, 0x26264a)
  centred(d, LISTW, rowY(1) + half // 2 - 12, 120, "Up", 0xffffff, 3)
  d:rect(LISTW, rowY(1) + half, 120, half - 4, 0x26264a)
  centred(d, LISTW, rowY(1) + half + half // 2 - 12, 120, "Down", 0xffffff, 3)
  for _, k in keys do
    d:rect(k.x + 6, BUTTONS, 180, 96, 0x2a4a2a)
    centred(d, k.x + 6, BUTTONS + 36, 180, k.text, 0xffffff, 3)
  end
end)

-- Free-TV's playlist (https://github.com/Free-TV/IPTV: free-to-air channels from their
-- broadcasters' own streams), fetched by mpv at each start; the shell prints each channel as one
-- line, its #EXTINF and its address joined by a tab, a few hundred a second (the script hears 256
-- lines a turn; more at once would be dropped)
local PLAYLIST = "https://raw.githubusercontent.com/Free-TV/IPTV/master/playlist.m3u8"
-- an attribute's value ("-" in its name escaped: in a pattern it is a repeat)
local function attr(line, name) return line:match((name:gsub("%-", "%%-")) .. '="([^"]*)"') or "" end
-- Free-TV's markers after a name (circled letters, U+24B6..U+24E9) and spaces trimmed
local function clean(name)
  if not utf8.len(name) then return "" end
  local out = {}
  for _, c in utf8.codes(name) do
    if c < 0x24B6 or c > 0x24E9 then table.insert(out, utf8.char(c)) end
  end
  return (table.concat(out):gsub("%s+", " "):match("^%s*(.-)%s*$"))
end
local seen = {}
machine.on_line(function(line)
  if not fetching then return end
  local info, url = line:match("^(#EXTINF[^\t]*)\t(%S+)$")
  if not info then return end
  local raw = info:match(",([^,]*)$") or ""
  local group = attr(info, "group-title")
  -- left out: geo-blocked (Ⓖ: they mostly fail from a server elsewhere), YouTube and Twitch
  -- (no yt-dlp here), video on demand (not live), anything but http and https
  if raw:find("\u{24BC}") or raw:find("\u{24CE}") or url:find("youtu", 1, true) or url:find("twitch.tv", 1, true)
    or group:upper():sub(1, 3) == "VOD" or not url:match("^https?://") then
    return
  end
  local name = clean(raw)
  local cut = utf8.offset(name, 41) -- 40 characters at most (not bytes: names are UTF-8)
  if cut then name = name:sub(1, cut - 1) end
  if name == "" or seen[name:lower() .. " " .. url] then return end
  seen[name:lower() .. " " .. url] = true
  local code = attr(info, "tvg-country"):sub(1, 2):upper()
  if not utf8.len(group) then group = "" end
  local c = {n = #channels + 1, name = name, cats = "", country = group, langs = "", url = url}
  c.find = lower(name .. " " .. code .. " " .. group)
  table.insert(channels, c)
  byNumber[c.n] = c
end)

function fetched()
  fetching = false
  seen = nil
  machine.log(#channels .. " channels")
  if #channels > 0 then
    at, seeking = 1, 1
    play(channels[1])
  else
    state = "nosignal"
    machine.log("no channels: Free-TV's playlist couldn't be fetched")
  end
end

state = "tuning"
mpv({"--no-config", "--really-quiet", "--network-timeout=30", "--stream-dump=/dev/stdout", PLAYLIST}, [["$app" "$@" | {
  info=
  while IFS= read -r line; do case "$line" in
    "#EXTINF"*) info=$line;;
    http*) [ -z "$info" ] || { printf '%s\t%s\n' "$info" "$line"; info=; sleep 0.003; };;
  esac; done
}]])
