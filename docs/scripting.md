# Machine scripts

A **machine** is a screen in the world with a program behind it: an app, a game, or nothing but
its script. Everything a machine does is written in one file, `machine.luau`: which app runs, how
big the screen is, where the seats are, what a click does, what is drawn on top.

Scripts are written in [Luau](https://luau.org), a small language made from Lua. This page is the
whole API: every function, what it takes and gives back, its limits, and an example of each.

```lua
-- a whole machine: click the wall, the number goes up
machine.screen(2, 1)
local clicks = 0
screen.on_click(function(player)
  clicks += 1
  machine.log(player.name, "clicked")
end)
screen.on_draw(function(d)
  d:clear(0x203040)
  d:text(16, 48, "Clicks: " .. clicks, 0xffffff, 3)
end)
```

**On this page**

| | |
|---|---|
| [What a script can do](#what-a-script-can-do) | and what it can't |
| [The header](#the-header-the-machines-container) | The app's image, processors and memory |
| [How a script runs](#how-a-script-runs) | When your functions are called, what Luau has |
| [Coordinates](#coordinates), [colours](#colours), [players](#players-and-seats-as-values) | What the functions take and give |
| [The API](#the-api) | Every function, by area |
| [`std`](#std-the-standard-library) | Ready-made helpers: coins, controls, a list of games |
| [Complete machines](#complete-machines) | Whole scripts to start from |
| [Limits](#limits), [errors](#errors-you-may-see), [good scripts](#writing-good-scripts) | |

## What a script can do

- Run an app in the machine's container, hear when it ends, talk to it through its input and
  output, pause it.
- See what the app shows, draw on top of it, or draw the whole screen with no app at all.
- Press the app's keys, move its mouse, touch it, type into it, use its clipboard.
- Place and size the app's windows.
- Seat players and hear their keys, their head and their clicks; show them texts, buttons and
  questions.
- Hang parts of the picture on walls, floors and ceilings.
- Ask the server to take money, where the server has it.

A script can't open files outside the machine's folder, use the network itself, give itself more
memory or internet, or take money without the server's check. The app it starts can do what its
container (or, run directly, your computer) lets it.

## The header: the machine's container

A machine is a folder with its script `machine.luau` and whatever files it needs. The script
starts with a header that says how it runs; whatever starts the
machine reads it (the server does, and [`apoma-run`](machines.md#by-hand-apoma-run)).

```lua
--[[ machine
docker:                             -- its image: a Dockerfile, indented, built once
  FROM debian:trixie-slim
  RUN apt-get update -qq && apt-get install -y -qq --no-install-recommends mpv
docker-cpus: 1                      -- processors, in Docker
docker-memory: 512m                 -- memory, in Docker
x11: yes                            -- only for an app that needs X11 (docs/apps.md): Xwayland is started
]]
machine.screen(6, 4)
```

One key a line, `key: value`, a ` -- ` comment after it ignored; `docker:` alone, then its
Dockerfile, every line indented (two spaces, taken off; `#` comments are the Dockerfile's). It is
built with nothing else (no `COPY`: the machine's folder is mounted at `/app` when it runs), and
tagged with its own hash, so a changed one is built again. A `docker:` of one `FROM` line is that
image as it is (pulled, not built): `FROM ghcr.io/someone/app:1.4`, `FROM image@sha256:...` for the
very same bytes, `FROM --platform=linux/amd64 ...` for an app made for x86_64 only (on an ARM
computer, emulated). The compositor is never in the image: it is mounted in, the one for the
image's processor. `docker-cpus` and `docker-memory` limit the container; run directly, nothing
limits the machine.

Run directly (no Docker), the header's `docker:` is not read: the app comes from the computer, and
the script's check (`machine.check`) says what it lacks. A machine with no `docker:` runs only
directly.

A library of files shared by several machines may be mounted too (the compositor's `--library`):
scripts read it as `"library/..."` paths.

## How a script runs

The script runs once from top to bottom when the machine starts. That first run sets the machine
up: its screen, its plot, its seats. After it, only the functions you handed over run: from
`screen.on_click`, `timer.every` and so on.

- **Some calls are only for the start**, and are an error later: `machine.screen`,
  `machine.check`, everything of `place` but `place.text`, `screens.add` and `screens.room`. Each
  section says so.
- **`machine.screen` must be called**, or the machine doesn't start.
- **Every `on_...` adds a listener**; several for one event run in the order they were added.
- **One thing at a time.** While a function of yours runs, the picture waits. There is no time
  limit, so never loop until something happens: use a timer.
- **An error doesn't stop the machine.** It goes to the machine's log with its line, and the
  next event runs as usual. An error during the first run does: the machine doesn't start.
- **A change to the script** needs the machine restarted (`/apoma`, its **Restart**).

Luau's own libraries are there: `string`, `table`, `math`, `coroutine`, `buffer`, `bit32`, `utf8`,
`vector`, and `os.time`, `os.date`, `os.clock`. Not there: `io`, `require`, `loadstring`. A script may use
256 MB of memory. Nothing a script remembers outlives a restart.

## Coordinates

Each machine has a **plot**: a box in the world, 16 blocks wide, 8 high and 16 deep unless it asks for
another size (`place.plot`). Whoever places the machine decides where the plot is and which way it
faces; a script only knows its own coordinates, in blocks, from the plot's back bottom left corner:

```text
        y (up)
        |
        |    ________________      the screen, on the plot's back
        |   |                |
        |   |     screen     |
        |   |________________|
        |
        |________________________ x (to the right, as players see the screen)
       /
      /        players stand here
     /
    z (toward the players)
```

A place is a table: `{x = 8, y = 1, z = 2.5}`. Parts of a block are fine. Seats, labels and
holograms must be inside the plot.

**Pixels** are another matter: a map is 128 x 128 pixels and one block in the world, so
`machine.screen(6, 4)` is a picture of 768 x 512 pixels. Pixels count from the top left, `x` to
the right, `y` **down**.

## Colours

A colour is a number, `0xRRGGBB`: `0xff0000` red, `0x00ff00` green, `0xffffff` white. Players see
the nearest of Minecraft's map colours on a screen; texts in the world show the exact one.

## Players and seats, as values

Functions you hand over get small tables that say who it was.

**A player**: `player.name`, always. What else depends on the event:

| | Where | |
|---|---|---|
| `player.name` | everywhere | The name, at most 16 characters. Show it; don't keep things under it |
| `player.seat` | `screen.on_click` | The number of the seat they sit on, or `nil` |
| `player.button` | `seats.on_cow`, `holograms.on_click` | `"left"` or `"right"` |
| `player.click` | `seats.on_cow`, `holograms.on_click`, right clicks only | What `seats.sit` and `world.charge` need: proof of the click. Good for 30 s (for money, 10 s) |
| `player.seated` | `seats.on_cow` | `true` when it is the cow of the seat they sit on |
| `player.uuid` | `seats.on_cow` | The player's id, or `nil` |

**A seat**: `seat.index` (1 for the first `place.seat`, 2 for the next), `seat.name` (who sits there;
in `seats.on_cow`, who clicked) and `seat.uuid`. The uuid is the player's id in lowercase
(`"aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee"`), or `nil` if the server didn't say. It is the one to
keep scores under: on a server that doesn't check accounts, anybody can take a name. In
`seats.on_cow` the seat has no uuid; the player has.

## The API

| | |
|---|---|
| [`machine`](#machine-the-app-and-the-screen) | The screen's size, the app, files, the log |
| [`machine.check`, `system`](#machinecheck-and-system-can-it-run-here) | Can it run here, and where is here |
| [`place`](#place-where-things-go) | Where the screen, seats, labels and blocks go |
| [`screen`](#screen-the-picture) | Seeing, drawing, clicks on the screen |
| [`seats`](#seats-players-who-sit) | Sitting down, keys, the held view |
| [`players`, `world`](#world-and-players) | Who is near, chat, questions, money |
| [`holograms`](#holograms-floating-texts-and-buttons) | Floating texts and buttons |
| [`timer`, `random`](#timer-and-random) | Later, again and again, by chance |
| [`keys`, `mouse`, `touch`, `text`](#input-into-the-app) | Input into the app |
| [`clipboard`, `selection`](#clipboard-and-selection) | What the app copied |
| [`windows`](#windows-the-apps-windows) | The app's windows |
| [`screens`](#screens-several-walls-and-rooms) | Several screens, and rooms |

## machine: the app and the screen

### `machine.screen(w, h)`

The picture's size in maps, `w` wide and `h` high. A map is 128 x 128 pixels and one block. Only at the
start; every machine needs it.

- `w`: 1 to 8. `h`: 1 to 8 for one wall; up to 32 when the picture is cut into several with
  `screens.add`.
- The app sees a monitor of that many pixels. More maps look sharper and cost more: every changed
  map goes to every player near.

```lua
machine.screen(6, 4)     -- 768 x 512 pixels, six blocks wide and four high
```

### `machine.name(name)`

What the machine is called in the server's log and in messages to players: letters, digits, `_`
and `-`, at most 32. It isn't how the server knows the machine (that is the name in `config.yml`).
Without it, `"machine"`.

```lua
machine.name("films")
machine.screen(6, 4)
```

### `machine.fps(n)`

Pictures a second, 1 to 60 (default 30). Say it at the start. A board game is fine with 10, a film
wants 24 to 30; fewer cost less for everyone.

```lua
machine.screen(2, 2)
machine.fps(10)          -- a chess board doesn't need more
```

### `machine.poster(file)`

What players see on the screen from outside its view (`place.view`): a PNG from the machine's
folder, stretched to the screen's size. Call it after `machine.screen`. It may change at any time.

- `file`: a path like `"poster.png"`, or `nil` for none: players who leave the view then keep the last
  picture they saw.

```lua
machine.screen(6, 4)
machine.poster("poster.png")
```

### `machine.dither(way, strength)`

How colours between Minecraft's map colours are shown. Without it, a sky or a face shows bands;
dithering mixes dots of two colours instead, and makes the maps about 30% to 65% bigger. Say it at the start.

- `way`: `"none"` (the default), `"bayer"` (a fine, even grid) or `"noise"` (an uneven grain).
- `strength`: 0 to 64 (default 24).

```lua
machine.screen(6, 4)
machine.dither("bayer", 24)     -- photographs and films look smoother
```

### `machine.delay(seconds)`

How long the picture and the sound are held back, so that they arrive together. Say it at the start.

- `0` (the default): nothing is held back. Best for games. The sound pack's sound then trails the picture a
  little.
- `0.2` to `3`: both leave that much later. For films `0.5` or more keeps the sound pack's sound in step. A
  value shorter than the sound needs is raised, and the log says so.

```lua
machine.screen(6, 4)
machine.delay(0.5)       -- a cinema: lips and voices together
```

### `machine.hiss(level)`

Only for players with the sound pack: how much of the sound's breathy part (cymbals, wind, "s") is added as
noise, from `0` (the default: none) to `1`. Too much is heard as a steady hiss. Say it at the start.

```lua
machine.screen(6, 4)
machine.hiss(0.3)
```

### `machine.run(command, env)`

Starts the app. One runs at a time: another `machine.run` stops the one before it, with everything that one
started (and its `machine.on_exit` isn't called).

- `command`: a list, the program and its arguments: up to 64. No shell is involved, so spaces
  and quotes need no care. `nil`: no app; the script's drawing is the whole picture.
- `env`: variables to set for it, `{NAME = "value"}`. The way to the screen and to the sound is added by
  itself ([what the app is given](apps.md#what-the-app-is-given)).
- A program that can't be started calls `machine.on_exit` with `-1`, and the log says why.

```lua
machine.screen(6, 4)
machine.run({"mpv", "--vo=wlshm", "--loop=inf", system.folder() .. "/film.webm"},
  {HOME = system.temp()})
```

### `machine.on_exit(function(code) ... end)`

Called when the app ends by itself: `code` is its exit code, 0 usually meaning all is well, or `-1`
if it was killed or couldn't be started. Start it again from here, or start the next one; wait a moment
first, or an app that fails at once is started over and over.

```lua
local function start()
  machine.run({"chocolate-doom"}, {HOME = system.temp()})
end
machine.on_exit(function(code)
  machine.log("the game ended with", code)
  timer.after(2, start)
end)
start()
```

### `machine.pause()`, `machine.resume()`

Freezes the app and goes on with it later, where it was. While paused it uses no processor, the
picture stands still, and `screen.on_frame` and `screen.on_draw` aren't called; timers are. A new
`machine.run` isn't paused.

```lua
-- nobody watching: the film waits
world.on_watchers(function(n)
  if n == 0 then machine.pause() else machine.resume() end
end)
```

### `machine.send(line)`

Writes one line to the app's input (stdin), for programs that take commands that way. At most
64 KiB, with no line break in it (one is added). If the app doesn't read, 256 lines wait and the rest are
dropped, which the log says.

```lua
-- mpv takes commands on its input when started like this
machine.run({"mpv", "--vo=wlshm", "--idle=yes", "--input-ipc-client=fd://0"})
screen.on_click(function()
  machine.send('{"command": ["cycle", "pause"]}')
end)
```

### `machine.on_line(function(line) ... end)`

Called for each line the app prints (stdout), without its line break. With no listener, those
lines go to the machine's log. What the app prints as errors (stderr) always goes to the log.

```lua
-- a chess program answers "bestmove e2e4"
machine.run({"stockfish"})
machine.on_line(function(line)
  local move = line:match("^bestmove (%S+)")
  if move then machine.log("it plays", move) end
end)
machine.send("position startpos")
machine.send("go movetime 500")
```

### `machine.files(folder)`

The names of what is in a folder of the machine's, sorted: files and folders, without those that start with a
dot. No argument: the machine's own folder. A folder that isn't there is an error.

```lua
for _, name in machine.files("videos") do
  machine.log("a list:", name)
end
```

### `machine.read(file)`

A text file of the machine's, as one string: at most 1 MB, in UTF-8. The path is inside the machine's folder,
like `"videos/list.txt"`; `..` and paths from `/` are errors.

```lua
local films = {}
for line in machine.read("videos/list.txt"):gmatch("[^\n]+") do
  table.insert(films, line)
end
machine.log(#films, "films")
```

### `machine.log(...)`

Writes its arguments, with spaces between, to the machine's log (`logs/<name>.log`), at most 1000
characters a call. Players never see it.

```lua
seats.on_join(function(seat)
  machine.log(seat.name, "sat down on seat", seat.index)
end)
```

## machine.check and system: can it run here

A machine runs in a Docker container made from its header, or **directly**: on the computer as it
is, with the programs that are there. `system` says where it is; `machine.check` stops a machine that
can't work before anything of it starts.

A machine that runs both ways uses `system.folder()` for its own files and `system.temp()` for what
the app writes, never `/app` or `/tmp` by name: directly, those are the computer's.

### `machine.check(function(mode) ... end)`

Asked at once, so write it at the top of the script. `mode` is `"docker"` or `"direct"`. Answer `true`
and the script goes on. Answer `false` and a reason, and it stops there: `/apoma` and the log
show the reason, and the machine isn't tried again until somebody restarts it. An error, or no answer,
counts as no. Only at the start.

```lua
machine.check(function(mode)
  if system.has("mpv") then return true end
  return false, "needs mpv (Debian, Ubuntu: apt install mpv; Arch: pacman -S mpv)"
end)
machine.screen(6, 4)
```

### `system.has(program)`

`true` if the program can be started: a name looked up as a shell would (on `PATH`), or a path.

```lua
local browser = if system.has("chromium") then "chromium" else "google-chrome"
machine.run({browser, "--ozone-platform=wayland", "--disable-gpu", "https://example.org"})
```

### `system.exists(path)`

`true` if a file or folder is there. This is the one function that takes a whole path.

```lua
machine.check(function()
  if system.exists(system.folder() .. "/game.wad") then return true end
  return false, "game.wad isn't beside machine.luau"
end)
machine.screen(5, 4)
```

### `system.folder()`

The machine's own folder as a whole path, without a `/` at its end: `"/app"` in Docker, wherever it
is when run directly. Use it to tell the app where its files are. (`machine.read`,
`machine.poster` and the like take paths inside that folder already.)

```lua
machine.run({"mpv", "--vo=wlshm", system.folder() .. "/film.webm"})
```

### `system.temp()`

A folder the app may write in, as a whole path: empty when the machine starts, gone when it stops. A
good home for a browser's profile or a game's settings.

```lua
machine.run({"chocolate-doom"}, {HOME = system.temp()})
```

### `system.mode()`, `system.os()`, `system.arch()`

Where the machine runs: `system.mode()` is `"docker"` or `"direct"`; `system.os()` is `"linux"`;
`system.arch()` is the processor, `"x86_64"` or `"aarch64"` (ARM).

```lua
-- a program carried in the machine's folder, one file for each processor
local game = system.folder() .. "/game-" .. system.arch()
machine.run({game})
machine.log("running", system.mode(), "on", system.os(), system.arch())
```

## place: where things go

Everything of `place` but `place.text` is only for the start, in the plot's [coordinates](#coordinates). What
doesn't fit the plot is refused by the server, which says why in its log.

### `place.screen(at)`

The screen's bottom left corner, for a machine with one screen. Without it: in the middle of the
plot, `y = 1`, `z = 1`. `z` is at least 1. (Several screens: `screens.add`.)

```lua
machine.screen(4, 3)
place.screen({x = 6, y = 1, z = 1})      -- from x 6 to 10, in the middle of 16
```

### `place.plot(size)`

The plot's size, in whole blocks: at most 64 wide (`x`), 16 high (`y`) and 64 deep (`z`). Without it 16 x 8 x 16.
Ask for no more than you use: it is what the one who places the machine needs room for.

```lua
machine.screen(8, 8)
place.plot({x = 12, y = 10, z = 12})     -- 8 maps high don't fit under 8 blocks with y = 1
```

### `place.seat(seat)`

A seat for one player, and its number: 1 for the first, 2 for the next; 8 at most. A small glowing cow
stands at it to be clicked, with room for a label above (`seats.label`). Clicking does nothing by itself: what
it means is the script's (`seats.on_cow`, or `std.free_seats`).

- `x`, `y`, `z`: where.
- `cow`: `"temperate"` (the default, brown), `"warm"`, `"cold"`, or `"none"`: no cow, and players sit down
  another way (a hologram's click and `seats.sit`).
- `cow_at`: a place for the cow away from the seat. Getting up puts the player there too: for a seat in
  a closed room.
- `eyes = true`: `y` is where the player's eyes are, not the seat. The seat itself is 1.64 blocks lower and
  must still be in the plot.
- `hidden = true`: nobody else sees the player while they sit. For rooms many watch from the same point.

```lua
machine.screen(3, 2)
local left = place.seat({x = 6, y = 0, z = 5, cow = "warm"})
local right = place.seat({x = 10, y = 0, z = 5, cow = "cold"})
seats.label(left, "Player 1", 0xff5555)
seats.label(right, "Player 2", 0x5599ff)
```

### `place.label(id, at, text, colour)`, `place.text(id, text, colour)`

A floating text that turns to each viewer, and its change later. `place.label` only at the start,
16 at most; `place.text` at any time. At most 64 characters; `colour` is white if not said. For texts that
come and go, have several lines or can be clicked, see `holograms`.

- `id`: your own name for it: letters, digits, `_` and `-`, at most 32.

```lua
machine.screen(4, 4)
place.label("title", {x = 8, y = 5.6, z = 1.2}, "2048", 0xffaa00)
timer.after(60, function()
  place.text("title", "GAME OVER", 0xff5555)
end)
```

### `place.view(from, to)`

Who watches: players inside this box, between two corners, see the live picture and hear the machine.
Everybody else sees its poster. Without it: the plot and 4 blocks around it. It may reach up to 64
blocks past the plot. `place.view("world")`: everyone in that world.

Keep the box of a machine with sound small, or neighbours hear it too.

```lua
machine.screen(4, 3)
place.screen({x = 6, y = 1, z = 1})
place.view({x = 2, y = -1, z = 1}, {x = 14, y = 8, z = 12})    -- only those in front of it
```

### `place.near(from, to)`

A second box, which only tells the script who comes in and goes out (`world.on_near`). Same reach as
`place.view`.

```lua
machine.screen(4, 3)
place.near({x = 6, y = -1, z = 1}, {x = 10, y = 4, z = 4})
world.on_near(function(player, inside)
  if inside then world.tell(player, "Right-click the cow to play.") end
end)
```

### `place.frame(block)`

A frame of blocks around the screen. Only servers that build a machine's blocks show it: that is a
Minestom server that says so; Paper, Fabric and NeoForge never change your world.

- `block`: `black_concrete`, `gray_concrete`, `white_concrete`, `iron_block`, `gold_block`,
  `polished_blackstone`, `polished_deepslate`, `smooth_stone`, `dark_oak_planks`, `spruce_planks`,
  `cyan_terracotta`, `quartz_block` or `obsidian`.

```lua
machine.screen(5, 4)
place.frame("polished_blackstone")
```

### `place.fill(from, to, block)`

A box of blocks, both corners included, built in the order written: 32 boxes at most, 4096 blocks
each, all inside the plot. Built only where `place.frame` is.

- `block`: one of the frame's blocks, or concrete in `blue`, `light_blue`, `cyan`, `red`, `orange`, `yellow`,
  `lime`, `green`, `purple`, `magenta`, `pink`, `brown` or `light_gray` (`"blue_concrete"`); `"air"` to hollow
  out what an earlier box filled; `"barrier"` for a wall nobody sees.

```lua
machine.screen(2, 2)
place.fill({x = 5, y = 0, z = 0}, {x = 10, y = 4, z = 5}, "blue_concrete")   -- a solid block
place.fill({x = 6, y = 1, z = 1}, {x = 9, y = 3, z = 5}, "air")              -- made a booth
```

## screen: the picture

Each picture is made in this order: the app's windows, then `screen.on_frame` (look), then
`screen.on_draw` (draw), then it goes to the players.

### `screen.on_frame(function(f) ... end)`

Called for every picture, before anything is drawn on it: `f` is the app's picture, to look at.
Use `f` only during the call. Its functions: `f:width()`, `f:height()`, `f:pixel(x, y)`,
`f:average(x, y, w, h)` and `f:matches(file, x, y, tolerance)`, below.

```lua
-- the game's lamp turns red when a player is out of coins
local out = false
screen.on_frame(function(f)
  local red = f:pixel(20, 12) == 0xff0000
  if red and not out then machine.log("out of coins") end
  out = red
end)
```

### `screen.on_draw(function(d) ... end)`

Called for every picture, to draw on top of the app's: `d` has the functions below, and all of
`f`'s. Nothing drawn stays for the next picture, so draw everything each time. With no app
the picture starts black and the drawing is all there is.

```lua
-- the film's title along the bottom
screen.on_draw(function(d)
  d:rect(0, d:height() - 24, d:width(), 24, 0x000000)
  d:text(8, d:height() - 16, "Now playing: Sintel", 0xffffff)
end)
```

### `d:width()`, `d:height()`

The picture's size in pixels: 128 for each map.

```lua
screen.on_draw(function(d)
  d:rect(d:width() // 2 - 1, 0, 2, d:height(), 0xffffff)     -- a net down the middle
end)
```

### `d:clear(colour)`

Fills the whole picture; black if no colour is said.

```lua
screen.on_draw(function(d)
  d:clear(0x101018)
end)
```

### `d:rect(x, y, w, h, colour)`

A filled rectangle, `x`, `y` its top left corner. What is off the picture isn't drawn. Circles and
lines are made of small ones.

```lua
-- a ball going round
local t = 0
timer.every(0.05, function() t += 0.05 end)
screen.on_draw(function(d)
  local x, y = d:width() / 2 + math.cos(t) * 80, d:height() / 2 + math.sin(t) * 80
  d:rect(x - 4, y - 4, 8, 8, 0xffff55)
end)
```

### `d:text(x, y, text, colour, scale)`

One line of text, `x`, `y` its top left corner, and its width in pixels back. Every language's
letters are there (GNU Unifont).

- `colour`: white if not said.
- `scale`: whole numbers, 1 to 16 (default 1). A line is `8 * scale` pixels high; 2 and up read well from a
  few blocks away.
- At most 500 characters.

```lua
local score = 1250
screen.on_draw(function(d)
  local w = d:text(8, 8, "Score ", 0xaaaaaa, 2)
  d:text(8 + w, 8, tostring(score), 0xffff55, 2)     -- right after it
end)
```

### `screen.text_width(text, scale)`

How many pixels wide `d:text` will draw it, to centre a text or keep it on the screen. `scale` 1 if not said.

```lua
local function centred(d, y, text, colour, scale)
  d:text((d:width() - screen.text_width(text, scale)) // 2, y, text, colour, scale)
end
screen.on_draw(function(d)
  centred(d, 40, "INSERT COIN", 0xffff55, 3)
end)
```

### `d:image(x, y, file)`

A PNG of the machine's, `x`, `y` its top left corner, at its own size. Its see-through pixels stay
see-through (less than half see-through counts as solid). At most 2048 x 2048 pixels; read once and kept.

```lua
screen.on_draw(function(d)
  d:image(d:width() - 40, 8, "coin.png")
end)
```

### `f:pixel(x, y)`, `d:pixel(x, y, colour)`

Reads a pixel's colour (`nil` off the picture), or, in `screen.on_draw` with a colour, sets it. For
small things: thousands of single pixels a picture are slow; use `d:rect`.

```lua
-- a few stars
local stars = {}
for i = 1, 60 do stars[i] = {x = random.int(0, 767), y = random.int(0, 511)} end
screen.on_draw(function(d)
  for _, s in stars do d:pixel(s.x, s.y, 0xffffff) end
end)
```

### `f:average(x, y, w, h)`

The average colour of a part of the picture, as one number. Quick even for the whole screen: good to tell
whether something changed, or whether the app shows anything yet.

```lua
-- a black screen for 30 s: the stream is dead, try again
local dark = 0
timer.every(1, function() dark += 1 end)
screen.on_frame(function(f)
  if f:average(0, 0, f:width(), f:height()) ~= 0x000000 then dark = 0 end
  if dark >= 30 then
    dark = 0
    machine.log("nothing to see for 30 seconds")
  end
end)
```

### `f:matches(file, x, y, tolerance)`

`true` if a PNG of the machine's is on the picture with its top left corner at `x`, `y`. Cut it out of a
picture of the app (the compositor's `--snapshot` writes one). See-through pixels aren't compared.

- `tolerance`: how different it may be on average, 0 (exactly) to 255 (default 16).

`std.on_picture` calls you once when it appears.

```lua
local was = false
screen.on_frame(function(f)
  local now = f:matches("game_over.png", 120, 200)
  if now and not was then machine.log("game over") end
  was = now
end)
```

### `screen.on_click(function(player, x, y, button, screen) ... end)`

A player in the view clicked the picture, standing or seated. A click is one event, however long the
button is held.

- `player.name`, and `player.seat` if they sit at this machine.
- `x`, `y`: the pixel.
- `button`: `"left"` or `"right"`.
- `screen`: the screen's name (`screens.add`), or `"main"`.

A seated player whose view is held (`seats.look(seat, true)`) clicks no pixel: their buttons are the keys
`"attack"` and `"use"` in `seats.on_key`.

```lua
-- whoever clicks, clicks in the app
screen.on_click(function(player, x, y, button)
  mouse.move(x, y)
  mouse.click(button)
end)
```

### `screen.on_hold(function(player, phase, x, y, button, screen) ... end)`

The right button held on the picture by a standing player: `phase` is `"press"` first, `"move"` each
time their look moves to another pixel, and `"release"` at the end (about 0.3 s after they let go). The
press is a click too, so `screen.on_click` hears it as well. `player.name` says who: several may
hold at once.

```lua
-- draw on the wall by holding the right button
local dots = {}
screen.on_hold(function(player, phase, x, y)
  if phase ~= "release" then table.insert(dots, {x, y}) end
  if #dots > 2000 then table.remove(dots, 1) end
end)
screen.on_draw(function(d)
  d:clear(0xffffff)
  for _, p in dots do d:rect(p[1] - 2, p[2] - 2, 5, 5, 0x2040c0) end
end)
```

### `screen.started()`

Says that the app is ready. The server writes it in its log with the time, nothing else changes; helpful to see how
long an app takes. `std.hide_start` and `std.start_spam` call it for you.

```lua
screen.on_frame(function(f)
  if f:matches("menu.png", 0, 0) then screen.started() end
end)
```

## seats: players who sit

`place.seat` makes the seats, when the machine starts. A player clicks a seat's cow, your script decides
(`seats.on_cow`), and once they sit their Minecraft keys are yours (`seats.on_key`). While they sit, the server
doesn't act on those keys: dropping an item or opening the inventory does nothing else.

Where a function takes **who**, it may be a seat (the table, or its number) for whoever sits there, or the
player of a click on a cow, who needn't be seated.

### `seats.on_cow(function(seat, player) ... end)`

Somebody in the view clicked a seat's cow. `seat.index` says which; `player` has `name`, `uuid`, `button`,
`seated`, and for a right click `click`. A right click counts once a second for a player.

Nobody sits down, pays or gets up unless you say so here. [`std`](#std-the-standard-library) has the
usual ways ready: `std.free_seats`, `std.coins`, `std.get_up_on_left_click`.

```lua
seats.on_cow(function(seat, player)
  if player.button == "right" and not player.seated then
    seats.sit(seat, player)
  elseif player.button == "left" and player.seated then
    seats.unseat(seat)
  end
end)
```

### `seats.sit(seat, player)`

Seats the player of a right click: on a cow (always that cow's seat), or on a hologram (then on `seat`, the
table or the number). The click must be under 30 s old, the seat free, the player still in the view
and not seated already; otherwise nothing happens. `seats.on_join` tells you when they sit.

```lua
-- no cow: a sign seats you
machine.screen(3, 2)
local chair = place.seat({x = 8, y = 0, z = 4, cow = "none"})
holograms.add("play", {x = 8, y = 1.5, z = 4}, "Right-click to play", 0x55ff55,
  {click = true, width = 2, height = 0.5})
holograms.on_click(function(id, player)
  if id == "play" and player.click then seats.sit(chair, player) end
end)
```

### `seats.unseat(seat)`

Takes whoever sits there off the seat. `seat` is the table or the number.

```lua
-- three minutes each
local since = {}
seats.on_join(function(seat) since[seat.index] = os.clock() end)
seats.on_leave(function(seat) since[seat.index] = nil end)
timer.every(1, function()
  for i, t in since do
    if os.clock() - t > 180 then seats.unseat(i) end
  end
end)
```

### `seats.on_join(function(seat) ... end)`, `seats.on_leave(function(seat) ... end)`

Somebody sat down; somebody got up, for whatever reason (they were taken off, died, left the server). `seat` has
`index`, `name` and `uuid` in both, and `fullscreen`: whether a [fullscreen](#fullscreen) screen would be so for
them as they sat down.

```lua
seats.on_join(function(seat)
  seats.say(seat, "W A S D to walk, Space to jump")
  machine.log(seat.name, "plays")
end)
seats.on_leave(function(seat)
  machine.log(seat.name, "stopped")
end)
```

### `seats.on_key(function(seat, key, down) ... end)`

A seated player's key: `down` is `true` when pressed, `false` when let go. `key` is what the key does in
Minecraft, so players who changed their keys keep them:

| `key` | Usually | |
|---|---|---|
| `"forward"`, `"back"`, `"left"`, `"right"` | W, S, A, D | Held: `false` comes when they let go |
| `"jump"`, `"sneak"`, `"sprint"` | Space, Shift, Ctrl | Held. Shift doesn't get a player off the seat |
| `"drop"`, `"swap"` | Q, F | Only pressed: `true` and `false` come together |
| `"inventory"`, `"advancements"` | E, L | Only pressed |
| `"slot1"` to `"slot9"` | 1 to 9, the wheel | Only pressed |
| `"attack"`, `"use"` | Left and right button | Clicks off the screen, only pressed. With the view held (`seats.look(seat, true)`): every click, for as long as the button is held |

An app that looks at its keys once a picture misses a key that goes down and up at once. Hold those a moment:
`std.hold`, or `std.controls`, which does it for all of them.

```lua
-- walk with W A S D, Q for the game's menu
local arrows = {forward = "up", back = "down", left = "left", right = "right"}
seats.on_key(function(seat, key, down)
  if arrows[key] then
    if down then keys.down(arrows[key]) else keys.up(arrows[key]) end
  elseif key == "drop" and down then
    std.hold("escape")
  end
end)
```

### `seats.look(seat, on, target)`

Holds a seated player's view, so that their mouse plays the game instead.

- `seats.look(seat, true)`: their view stays on the screen, whatever their mouse does. Their head's turns come to
  `seats.on_look`, their buttons to `seats.on_key` as `"attack"` and `"use"`. Their hand and hotbar
  aren't shown.
- `seats.look(seat, true, target)`: on a [target](#a-target) instead of the middle of the screen. With a
  screen and a `distance`, the view hangs that many blocks (0.5 to 32) in front of that screen, wherever the seat is.
- `seats.look(seat, "free")`: they look round freely, and their turns come to `seats.on_look` as well.
  For a room to look round in.
- `seats.look(seat, false)`: their own view again. Getting up does that too.

With the view held, the cow can't be clicked: give another way to get up, like holding Shift.

```lua
machine.screen(5, 4)
place.seat({x = 8, y = 0, z = 5})
std.free_seats()
seats.on_join(function(seat)
  seats.look(seat, true)
  seats.say(seat, "Hold Shift to get up")
end)
-- Shift held for a second gets up
local held = {}
seats.on_key(function(seat, key, down)
  if key ~= "sneak" then return end
  if held[seat.index] then held[seat.index]:cancel() held[seat.index] = nil end
  if down then
    held[seat.index] = timer.after(1, function() seats.unseat(seat.index) end)
  end
end)
```

#### A target

What `seats.look` and `seats.face` look at:

- `{screen = "main", x = 100, y = 50}`: a pixel of the picture on that screen. Without `x` and `y`, the screen's
  middle; without `screen`, the first one (`"main"`). May have a `distance`.
- `{at = {x = 8, y = 2, z = 1}}`: a point of the plot.

### `seats.on_look(function(seat, dyaw, dpitch, yaw, pitch) ... end)`

A player whose view is held (`true` or `"free"`) turned their head, in degrees.

- `dyaw`, `dpitch`: how far since the last time: right and down are positive.
- `yaw`, `pitch`: where the head points now: `yaw` 0 into the plot's back, 90 to the right; `pitch` 90 straight
  down. `nil` if the server didn't say.

```lua
-- the head is the game's mouse
seats.on_look(function(seat, dyaw, dpitch)
  mouse.relative(dyaw * 8, dpitch * 8)
end)
```

### `seats.face(seat, target)`

Turns a seated player's own head once, to a [target](#a-target): they can look away again. Four times a
second at most; more are dropped.

```lua
seats.on_join(function(seat)
  seats.look(seat, "free")
  seats.face(seat, {screen = "main"})     -- they start looking at the screen
end)
```

### `seats.say(who, text)`

A line above the hotbar (the action bar), at most 100 characters. It fades after a few seconds, so say
it again to keep it. For a player of a click, within 30 s of it.

```lua
seats.on_cow(function(seat, player)
  if std.taken(seat.index) and not player.seated then
    seats.say(player, "Somebody is playing. Wait for your turn.")
  end
end)
```

### `seats.sound(who, sound, volume, pitch)`

Plays one of Minecraft's sounds to that player alone.

- `sound`: its name: `"minecraft:block.note_block.pling"`, `"minecraft:entity.experience_orb.pickup"`.
- `volume`: 0 to 1 (default 1). `pitch`: 0.5 to 2 (default 1). Values outside are brought inside.

```lua
local function right_answer(seat)
  seats.sound(seat, "minecraft:entity.player.levelup", 1, 1.5)
end
seats.on_key(function(seat, key, down)
  if key == "slot2" and down then right_answer(seat) end
end)
```

### `seats.label(number, text, colour)`

The text over a seat, at most 64 characters, `""` for none (as it starts). `number` is the seat's number, not
its table. `colour` is white if not said.

```lua
seats.on_join(function(seat) seats.label(seat.index, "playing: " .. seat.name, 0xffffff) end)
seats.on_leave(function(seat) seats.label(seat.index, "free - right-click the cow", 0x55ff55) end)
```

### `seats.cow(seat, cow)`

Changes a seat's cow: `"warm"`, `"cold"` or `"temperate"`. A seat made with `"none"` stays without.

```lua
-- the cow of whoever's turn it is
local turn = 1
timer.every(10, function()
  seats.cow(turn, "temperate")
  turn = turn % seats.count() + 1
  seats.cow(turn, "warm")
end)
```

### `seats.count()`

How many seats the script has made.

```lua
for i = 1, seats.count() do
  seats.label(i, "Player " .. i, 0xffffff)
end
```

## world and players

### `world.on_enter(function(player) ... end)`, `world.on_exit(function(player) ... end)`

A player came into the view (`place.view`), or left it. `player.name`.

```lua
world.on_enter(function(player)
  world.tell(player, "Welcome to the cinema, " .. player.name .. "!")
end)
world.on_exit(function(player)
  machine.log(player.name, "left")
end)
```

### `world.on_watchers(function(n) ... end)`

How many players are in the view, each time it changes. `0` also when the machine loses the server.

```lua
-- an empty hall costs nothing
world.on_watchers(function(n)
  if n == 0 then machine.pause() else machine.resume() end
end)
```

### `world.on_near(function(player, inside) ... end)`

A player came into the second box (`place.near`; `inside` is `true`) or left it (`false`).

```lua
machine.screen(4, 3)
place.near({x = 6, y = -1, z = 1}, {x = 10, y = 4, z = 4})
local near = 0
world.on_near(function(player, inside)
  near += if inside then 1 else -1
  holograms.add("near", {x = 8, y = 4.5, z = 1.2}, near .. " in front", 0xffffff)
end)
```

### `world.tell(player, text)`

A chat line to one player: the table of an event, or a name. At most 200 characters, three a second for one player;
only to those in the view.

```lua
screen.on_click(function(player)
  world.tell(player, "Sit down first: right-click the cow.")
end)
```

### `world.ask(player, title, function(text) ... end)`

Opens a small window with a text box for one player in the view. Your function gets what they typed, at most 256
characters; if they close the window, it is never called. `title` is at most 64 characters. A new question to
the same player replaces the one before it. 64 may be open at once.

The text is whatever they typed: check it before you use it.

```lua
holograms.add("go", {x = 12, y = 1.5, z = 1.5}, "Go to...", 0x55ffff, {click = true, fixed = true})
holograms.on_click(function(id, player)
  if id ~= "go" then return end
  world.ask(player, "An article of Wikipedia", function(text)
    local page = text:gsub("[^%w ]", ""):gsub(" ", "_")
    if page ~= "" then machine.send("https://en.wikipedia.org/wiki/" .. page) end
  end)
end)
```

### `world.charge(player, amount, function(ok, why) ... end)`

Asks the server to take money from the player of a right click on a cow. Then your function is called once: `ok` is
`true` when it is paid, or `false` and `why` says why not.

- Only a cow's click pays, not a hologram's, and each click once, within 10 s of it.
- `amount`: above 0, in the server's money (`0.05`), up to what the server allows in one go.
- Give what they paid for only after `ok`.

Money is there only where the server gives machines some: on a Minestom server whose code does. On Paper,
Spigot, Fabric and NeoForge every charge answers `false`, `"no money here"`.

`why` is one of `"too late: click the cow again"`, `"only a cow's click pays"`, `"already charged for that click"`,
`"the player left"`, `"not an allowed price"`, `"no money here"`, or the server's own words (not enough money).

```lua
seats.on_cow(function(seat, player)
  if player.button ~= "right" or std.taken(seat.index) then return end
  world.charge(player, 0.05, function(ok, why)
    if not ok then
      seats.say(player, "No coin: " .. why)
      return
    end
    seats.sit(seat, player)
    std.hold("num5")                       -- the game's coin
  end)
end)
```

### `world.money(amount)`, `world.currency`

`world.money` writes an amount as the server's players know it: `"0.05 ore"`. `world.currency` is
`{name = "diamond ore", short = "ore", decimals = 8}`: what the compositor was told with `--currency`.

```lua
machine.screen(3, 2)
place.label("price", {x = 8, y = 3.6, z = 1.2}, "A game: " .. world.money(0.05), 0x55ff55)
machine.log("paid in", world.currency.name)
```

### `players.scale(player, scale)`

Makes a player in the view smaller: 0.25 to 1 (their own size). A big screen looks bigger to a small
player. They get their own size back when they leave the view. `player` is a table with a name.

```lua
world.on_enter(function(player) players.scale(player, 0.5) end)
seats.on_join(function(seat) players.scale({name = seat.name}, 1) end)
```

## holograms: floating texts and buttons

Texts in the plot that the script makes, changes and takes away at any time, and that players can click:
the buttons of a machine. 32 at once.

### `holograms.add(id, at, text, colour, options)`

Makes one, or replaces the one with that `id`.

- `id`: your own name for it: letters, digits, `_` and `-`, at most 32.
- `at`: its place in the plot.
- `text`: up to 12 lines (`"\n"` between them), 64 characters a line, 256 in all.
- `colour`: white if not said.
- `options`, all optional:

| | | |
|---|---|---|
| `scale` | 0.25 to 4 | Its size (default 1) |
| `fixed = true` | | Flat, facing the way the screen does. Without it the text turns to each viewer |
| `facing` | `"south"`, `"north"`, `"east"`, `"west"` | Fixed, facing that way of the plot: `"south"` is toward the players, `"east"` to their right |
| `left = true` | | Lines start at the left instead of being centred |
| `click = true` | | Players can click it |
| `width`, `height` | 0.1 to 4 | The size of what can be clicked, in blocks (default 1.5 and 0.5) |

```lua
holograms.add("keys", {x = 12.5, y = 1.2, z = 1.4},
  "W A S D: walk\nSpace: jump\nQ: menu", 0xffffff, {scale = 0.6, fixed = true, left = true})
holograms.add("next", {x = 3, y = 1.2, z = 1.4}, "Next film >", 0xffff55,
  {click = true, width = 1.6, height = 0.6, fixed = true})
```

### `holograms.text(id, text, colour)`

Gives one a new text and colour (white if not said); the rest stays. An `id` that isn't there is an error.

```lua
holograms.add("clock", {x = 8, y = 5.5, z = 1.2}, "", 0xffffff)
timer.every(1, function()
  holograms.text("clock", os.date("!%H:%M:%S"), 0x55ffff)
end)
```

### `holograms.remove(id)`

Takes one away. One that isn't there is no error.

```lua
holograms.add("hello", {x = 8, y = 4, z = 2}, "Welcome!", 0x55ff55)
timer.after(10, function() holograms.remove("hello") end)
```

### `holograms.on_click(function(id, player) ... end)`

A player in the view clicked one made with `click = true`; at most four times a second for one player. `player` has
`name`, `button` and, for a right click, `click`, which `seats.sit` takes.

```lua
local films, now = {"Sintel", "Spring", "Caminandes"}, 1
holograms.add("next", {x = 12, y = 1.2, z = 1.4}, "Next film >", 0xffffff, {click = true, fixed = true})
holograms.on_click(function(id, player)
  if id == "next" then
    now = now % #films + 1
    holograms.text("next", "Next film > (" .. films[now] .. ")")
  end
end)
```

## timer and random

### `timer.after(seconds, function() ... end)`, `timer.every(seconds, function() ... end)`

`timer.after` calls your function once, that many seconds from now; `timer.every` again and again, the first time after
`seconds`. Parts of a second are fine, down to 0.01 for `timer.every`; a day at most. If the machine falls
behind, missed calls are left out, not made up for. 1000 timers at once.

Both give back a timer with one function, `t:cancel()`.

```lua
local left = 60
local t
t = timer.every(1, function()
  left -= 1
  if left == 0 then
    t:cancel()
    machine.log("time's up")
  end
end)
```

### `random.int(low, high)`, `random.float()`

Chance nobody can guess: `random.int` is a whole number from `low` to `high`, both included, all
equally likely; `random.float` is from 0 up to, but not including, 1. Use these where something is to be won.
Luau's `math.random` is different at every start and good enough for a star's place.

```lua
local dice = random.int(1, 6)
local lucky = random.float() < 0.1       -- one time in ten
machine.log("rolled", dice, lucky)
```

## Input into the app

The app has a keyboard, a mouse and a touch screen, and the script is the one using them. They go to
whatever window is there: the keyboard to the one that has it (`w:focus()`), the mouse and fingers to the one
under them. Points are the picture's pixels.

### `keys.down(key)`, `keys.up(key)`, `keys.tap(key)`

Presses a key, lets it go, or both (let go after 0.06 s). A key held for half a second begins to repeat, as on any
computer. Every `keys.down` needs its `keys.up`.

A game that looks at its keys once a picture may miss a tap: `std.hold` holds longer.

| Keys | Names |
|---|---|
| Letters, digits | `a` to `z`; `num0` to `num9` (the row above the letters) |
| Arrows | `up`, `down`, `left`, `right` |
| Beside the letters | `space`, `enter`, `escape`, `backspace`, `tab`, `caps` |
| Held with others | `lshift`, `rshift`, `lctrl`, `rctrl`, `lalt`, `ralt` |
| Signs | `minus`, `plus` (the `=` key), `openbracket`, `closebracket`, `semicolon`, `quote`, `tilde`, `backslash`, `less` (the `,` key), `more` (the `.` key), `slash` |
| Function keys | `f1` to `f12` |
| The rest | `ins`, `del`, `pageup`, `pagedown`, `pause`, `prtscreen`, `numlock`, `scrlock` |
| Number pad | `numpad0` to `numpad9`, `numpadplus`, `numpadminus`, `numpadstar`, `numpadslash`, `numpaddot`, `numpadenter` |
| Home, End | `numpadhome`, `numpadend` |

The keyboard is a US one, so a name is a place on it. To write text, use `text.type`.

```lua
-- Ctrl+L: a browser's address bar
keys.down("lctrl")
keys.tap("l")
timer.after(0.1, function() keys.up("lctrl") end)
```

### `mouse.move(x, y)`

Moves the pointer to a pixel.

```lua
screen.on_click(function(player, x, y)
  mouse.move(x, y)
  mouse.click()
end)
```

### `mouse.down(button)`, `mouse.up(button)`, `mouse.click(button)`

Presses a button where the pointer is, lets it go, or both. `button` is `"left"` (if not said), `"right"`,
`"middle"`, `"back"` or `"forward"`.

```lua
-- in a game played with the head: the buttons shoot and aim, as long as they are held
local buttons = {attack = "left", use = "right"}
seats.on_key(function(seat, key, down)
  local b = buttons[key]
  if b then
    if down then mouse.down(b) else mouse.up(b) end
  end
end)
```

### `mouse.scroll(dx, dy)`

Turns the wheel: one step is 1, right and down are positive, at most 100.

```lua
-- W and S scroll the page
seats.on_key(function(seat, key, down)
  if down and key == "forward" then mouse.scroll(0, -3) end
  if down and key == "back" then mouse.scroll(0, 3) end
end)
```

### `mouse.relative(dx, dy)`

Moves the mouse by so many pixels, wherever the pointer is. For games that look round with the mouse: they take the
pointer for themselves and hear only movement.

```lua
seats.on_look(function(seat, dyaw, dpitch)
  mouse.relative(dyaw * 10, dpitch * 10)
end)
```

### `mouse.on_lock(function(state) ... end)`

The app took the pointer (`"locked"`: it hears movement only, as in a game), keeps it in its window (`"confined"`),
or let it go (`"free"`, as in a menu).

```lua
-- while the game plays, the head aims; in its menus, it moves the pointer
local playing = false
local x, y = 384, 256
mouse.on_lock(function(state) playing = state == "locked" end)
seats.on_look(function(seat, dyaw, dpitch)
  if playing then
    mouse.relative(dyaw * 10, dpitch * 10)
  else
    x = math.clamp(x + dyaw * 10, 0, 767)
    y = math.clamp(y + dpitch * 10, 0, 511)
    mouse.move(x, y)
  end
end)
```

### `mouse.cursor(on)`

`true` draws the app's own pointer into the picture, `false` (as it starts) doesn't. Never drawn while the app hides or
locks it. Players who click the screen see where they look; a player who moves the pointer with keys or head needs
to see it.

```lua
mouse.cursor(true)
```

### `touch.down(finger, x, y)`, `touch.move(finger, x, y)`, `touch.up(finger)`

Up to ten fingers, 0 to 9, for apps made for a touch screen. A finger stays with the window it went down on.

```lua
-- the right button held is a finger
screen.on_hold(function(player, phase, x, y)
  if phase == "press" then touch.down(0, x, y)
  elseif phase == "move" then touch.move(0, x, y)
  else touch.up(0) end
end)
```

### `text.type(text)`

Types into the app, at most 4 KiB. If the app shows a text field and says so, any language works. If not, the text is
pressed on a US keyboard, which has no other letters: what it lacks is left out, and the log says so. (GTK 3 apps
say so only with `GTK_IM_MODULE=wayland` in their environment.)

```lua
screen.on_click(function(player, x, y)
  mouse.move(x, y)
  mouse.click()
  world.ask(player, "Write something", function(what)
    text.type(what)
    keys.tap("enter")
  end)
end)
```

### `text.on_request(function(shown) ... end)`

`true` when the app shows a text field that wants text, `false` when it no longer does. Not every app says it.

```lua
local last
screen.on_click(function(player, x, y)
  last = player
  mouse.move(x, y)
  mouse.click()
end)
text.on_request(function(shown)
  if shown and last then world.ask(last, "Type here", text.type) end
end)
```

## clipboard and selection

What the app copies (`clipboard`: Ctrl+C) and what is merely selected in it (`selection`: pasted with the middle
button). Text only, at most 64 KiB.

### `clipboard.set(text)`, `selection.set(text)`

Puts a text there for the app to paste.

```lua
-- a long text goes in faster pasted than typed
clipboard.set("Dear visitors,\nplease write something nice.\n")
keys.down("lctrl")
keys.tap("v")
timer.after(0.1, function() keys.up("lctrl") end)
```

### `clipboard.on_change(function(text) ... end)`, `selection.on_change(function(text) ... end)`

The app copied a text, or one was selected in it.

```lua
clipboard.on_change(function(text)
  machine.log("copied:", text:sub(1, 80))
end)
selection.on_change(function(text)
  machine.log(#text, "characters selected")
end)
```

## windows: the app's windows

Without a word from the script, the app's first window fills the screen, its menus show where the app puts them, and
other windows stay hidden. That is right for most apps. These functions are for the rest.

There are no title bars or borders. X11 windows (`x11: yes` in the header) are windows like the others.

### `windows.on_open(function(w) ... end)`

A window wants to appear. `w` is the [window](#a-window). The answer decides:

| Answer | |
|---|---|
| nothing (`nil`) | As if you had said nothing: the next listener is asked, then the rule above |
| `true` | Shown as the app asked |
| `{x = 0, y = 0, w = 768, h = 512}` | Shown there. With `w` and `h` the app is asked to be that size; most do, some insist on their own (`w:fit`) |
| `false` | Never shown, and asked to close |

```lua
machine.screen(6, 4)
windows.on_open(function(w)
  if w.kind == "popup" then return true end              -- menus where the app wants them
  if w.title == "Tip of the day" then return false end   -- not this one
  return {x = 0, y = 0, w = 768, h = 512}
end)
```

### `windows.on_close(function(w) ... end)`

A window is gone: its app closed it, or ended. You can't prevent it.

```lua
windows.on_close(function(w)
  machine.log("closed:", w.title)
end)
```

### `windows.on_change(function(w) ... end)`

Something about a window changed: its title, size, place, limits, or whether it is shown.

```lua
-- the page's name under the screen
holograms.add("page", {x = 8, y = 0.6, z = 1.4}, "", 0xaaaaaa, {scale = 0.6})
windows.on_change(function(w)
  if w.kind == "toplevel" and w.title then holograms.text("page", w.title, 0xaaaaaa) end
end)
```

### `windows.on_request(function(w, what) ... end)`

The app, or a click in it, asks for something. Answer `true` to allow it, `false` to refuse, nothing for the usual.

| `what` | | Usually |
|---|---|---|
| `"focus"` | A click on a window that doesn't have the keyboard | Yes |
| `"activate"` | The app wants a window in front, with the keyboard | Yes |
| `"maximize"`, `"fullscreen"` | To fill the screen | Yes |
| `"unmaximize"`, `"unfullscreen"` | And back | Yes |
| `"move"`, `"resize"` | To follow the pointer while a button is held | Yes |
| `"minimize"` | To be hidden | No: nothing would bring it back |

```lua
-- nobody drags the windows about
windows.on_request(function(w, what)
  if what == "move" or what == "resize" then return false end
end)
```

### `windows.list()`

All the windows there are now, as a list.

```lua
for _, w in windows.list() do
  machine.log(w.id, w.kind, w.title, w.shown)
end
```

### A window

What you can read of one (`nil` once it is gone, but `id`, `shown` and `open`):

| | |
|---|---|
| `w.id` | Its number; two `w` of the same window are equal (`==`) |
| `w.kind` | `"toplevel"` (a window) or `"popup"` (a menu, a list, a tooltip) |
| `w.title`, `w.app_id` | Its title, and which program it is of (`"org.gnome.TextEditor"`; an X11 window's class) |
| `w.parent` | The window it belongs to, or `nil` |
| `w.x`, `w.y`, `w.w`, `w.h` | Where it is and how big |
| `w.shown`, `w.open` | Is it shown? Is it still there? |
| `w.min_w`, `w.min_h`, `w.max_w`, `w.max_h` | The sizes the app accepts; 0: no limit |
| `w.fit_w`, `w.fit_h` | The box it is fitted into (`w:fit`), or `nil` |

### `w:fit(width, height)`

Draws the window scaled into a box of that size, whatever size the app insists on: the one way to be sure. Clicks
go to the right place all the same. `w:fit()` draws it as it is again.

```lua
-- a game that is always 320 x 200, on a wall of 768 x 512
machine.screen(6, 4)
windows.on_open(function(w)
  if w.kind ~= "toplevel" then return end
  w:fit(768, 512)
  return {x = 0, y = 0}
end)
```

### `w:move(x, y)`, `w:resize(width, height)`

Moves a window; asks its app to be another size. The app has the last word on its size.

```lua
-- two windows side by side
machine.screen(6, 4)
windows.on_open(function(w)
  if w.kind == "popup" then return true end
  local n = 0
  for _, other in windows.list() do
    if other.kind == "toplevel" and other.shown then
      other:move(0, 0)
      other:resize(384, 512)
      n += 1
    end
  end
  return {x = if n == 0 then 0 else 384, y = 0, w = 384, h = 512}
end)
```

### `w:show()`, `w:hide()`, `w:raise()`, `w:focus()`, `w:close()`

Shows it, hides it, brings it to the front, gives it the keyboard, asks the app to close it (as its X button would).

```lua
-- F swaps between the app's windows
local front = 0
seats.on_key(function(seat, key, down)
  if key ~= "swap" or not down then return end
  local all = {}
  for _, w in windows.list() do
    if w.kind == "toplevel" then table.insert(all, w) end
  end
  if #all == 0 then return end
  front = front % #all + 1
  all[front]:show()
  all[front]:raise()
  all[front]:focus()
end)
```

### `w:fullscreen(on)`, `w:maximize(on)`, `w:decorations(on)`

Tells the app to fill the screen, as a full-screen or as a maximized window; `false` takes it back.
`w:decorations(true)` lets the app draw its own title bar, `false` (as it starts) asks it not to. `true` if not said.

```lua
windows.on_open(function(w)
  if w.kind == "toplevel" then
    w:fullscreen(true)
    return true
  end
end)
```

## screens: several walls, and rooms

With `screens.add` the picture is cut into parts, each hung on a wall of its own, on the floor or on a ceiling. `"main"`,
the one screen at `place.screen`, is then not there.

### `screens.add(name, options)`

One screen. Only at the start, after `machine.screen`; 48 at most.

- `name`: letters, digits, `_` and `-`, at most 32.
- `maps = {w, h}`: its size, 1 to 8 each way. Needed.
- `at`: its lowest, leftmost, backmost block in the plot. Needed.
- `from = {x =, y =, w =, h =}`: the part of the picture it shows, in pixels, scaled to its maps. Without it, the whole
  picture.
- `facing`: which way it looks: `"south"` (the default: toward the players), `"north"`, `"east"`, `"west"`,
  `"up"` (it lies on the floor) or `"down"` (on a ceiling).
- `rotation`: 0, 90, 180 or 270 degrees clockwise.
- `view = {from, to}`: who is sent this screen, as two corners, when not everyone in the machine's view needs it.
- `back`: the block behind it, where blocks are built (`place.fill`'s): black concrete if not said.
- `fullscreen`: `true`, or a size of its own in maps `{w, h}` (1 to 8 each way): over a seated player's whole
  screen, if they have the server's pack ([below](#fullscreen)).

All the screens' heights together may be at most 32 maps. Clicks come to `screen.on_click` with the
pixel of the picture and the screen's name.

```lua
-- a game console with two screens: one on the wall, one on the floor to click on
machine.screen(2, 4)
screens.add("top", {from = {x = 0, y = 0, w = 256, h = 256}, at = {x = 7, y = 1, z = 1}, maps = {2, 2}})
screens.add("touch", {from = {x = 0, y = 256, w = 256, h = 256}, at = {x = 7, y = 0, z = 3},
  facing = "up", maps = {2, 2}})
screen.on_click(function(player, x, y, button, name)
  if name == "touch" then
    touch.down(0, x, y)
    touch.up(0)
  end
end)
```

### Fullscreen

With `fullscreen`, a screen fills the whole window of a seated player whose view is held at it
(`seats.look(seat, true, {screen = name})`), as if the app ran in Minecraft's place. Only for players who took a
resource pack with Apoma's shader ([install.md](install.md#fullscreen)). Everyone else, and anyone not seated,
sees the screen on its wall as ever, so a machine needs nothing more for them.

```lua
machine.screen(7, 4)
-- 4 x 2 maps on the wall, 7 x 4 (896 x 512 pixels, almost 16:9) fullscreen
screens.add("main", {at = {x = 6, y = 1, z = 1}, maps = {4, 2}, fullscreen = {7, 4}})
place.seat({x = 8, y = 0, z = 5})
std.free_seats()
seats.on_join(function(seat)
  seats.look(seat, true, {screen = "main"})
  if seat.fullscreen then seats.say(seat, "Hold Shift to get up") end
end)
```

- The picture keeps its shape, with black bars where the window is wider or higher. `{7, 4}` is closest to most
  windows. `{8, 8}` shows the most pixels.
- It is the screen's `from`, also for a wall of a `screens.room`: the room on the walls, the app's own picture
  fullscreen.
- Minecraft's crosshair stays in the middle. Labels and holograms are behind the picture.
- `seat.fullscreen` in `seats.on_join` says who has the pack, for an app that should draw differently for them.
- Its maps are sent besides the wall's, and made only while somebody sees them. They count in the 32 maps of
  height above.

### `screens.room(name, options)`

Paints an app's 3D view on the walls around a player, so that it seems to be all round them: straight where the view
looks, bent the right way onto the sides. Only at the start, after the `screens.add` of its walls; 8 at most. Nobody can
click a room's walls.

- `from = {x =, y =, w =, h =}`: the part of the picture with the view. Needed.
- `faces`: which screen is which wall: `{north = "front", west = "left", ...}` with `north`, `south`, `east`, `west`,
  `up` and `down`. `north` is the plot's back wall, whose screen faces `"south"`. Needed.
- `fov`: how many degrees the app's view is wide (default 90), and `fov_down` how many it is high (if not said, what
  the picture's shape gives). 1 to 179.
- `size`: each wall's sharpness in pixels, 16 to 512 (default 256).
- `fade`: after so many seconds, darken what the view has left behind. Without it, it stays.
- `yaw`, `pitch`: where the view looks at first (default 0): `yaw` 90 is to the right, `pitch` 90 down.

```lua
-- a half box round a seated player: front, sides, ceiling and floor
machine.screen(6, 4)
for name, f in {north = {at = {x = 1, y = 1, z = 1}, facing = "south"},
                west = {at = {x = 1, y = 1, z = 1}, facing = "east"},
                east = {at = {x = 3, y = 1, z = 1}, facing = "west"},
                up = {at = {x = 1, y = 3, z = 1}, facing = "down"},
                down = {at = {x = 1, y = 1, z = 1}, facing = "up"}} do
  screens.add(name, {at = f.at, facing = f.facing, maps = {3, 3}})
end
screens.room("booth", {from = {x = 0, y = 0, w = 768, h = 512}, size = 384, fov = 130,
  faces = {north = "north", west = "west", east = "east", up = "up", down = "down"}})

local eye = screens.hemisphere("booth")
place.seat({x = eye.x, y = eye.y, z = eye.z, eyes = true})
std.free_seats()
seats.on_join(function(seat)
  seats.look(seat, true, {screen = eye.screen, distance = eye.distance})
end)
```

### `screens.hemisphere(name)`, `screens.sphere(name)`

Where a player's eyes must be to see a room straight: in its middle. `screens.hemisphere` is for five walls (the open one
behind the player), `screens.sphere` for all six. They give back `{x, y, z, screen, distance}`: the point for
`place.seat` with `eyes = true`, and the wall in front with its distance for `seats.look`. The walls must be a cube:
square screens of one size, each facing the middle. Otherwise it is an error that says what is wrong.

```lua
-- all six walls, to look round in
machine.screen(6, 4)
local walls = {
  north = {at = {x = 1, y = 1, z = 1}, facing = "south"}, south = {at = {x = 1, y = 1, z = 3}, facing = "north"},
  west = {at = {x = 1, y = 1, z = 1}, facing = "east"}, east = {at = {x = 3, y = 1, z = 1}, facing = "west"},
  up = {at = {x = 1, y = 3, z = 1}, facing = "down"}, down = {at = {x = 1, y = 1, z = 1}, facing = "up"},
}
local faces = {}
for name, f in walls do
  screens.add(name, {at = f.at, facing = f.facing, maps = {3, 3}})
  faces[name] = name
end
screens.room("cube", {from = {x = 0, y = 0, w = 768, h = 512}, fov = 110, faces = faces})
local eye = screens.sphere("cube")
place.seat({x = eye.x, y = eye.y, z = eye.z, eyes = true, cow = "none", hidden = true})
machine.log("eyes at", eye.x, eye.y, eye.z, "and the front wall", eye.distance, "blocks away")
```

### `screens.aim(name, options)`

From now on the app's view looks another way, so it is painted elsewhere on the walls: `yaw` and `pitch` (0 if
not said), and, if said, a new `fov` and `fov_down` (`false`: again what the picture's shape gives). Tell it whenever
the app's camera turns. `from`: another part of the picture, like the room's own, for an app that now draws larger
or smaller; if not said, it stays.

```lua
machine.screen(6, 4)
screens.add("front", {at = {x = 1, y = 1, z = 1}, maps = {4, 4}})
screens.add("side", {at = {x = 4, y = 1, z = 1}, facing = "west", maps = {4, 4}})
screens.room("view", {from = {x = 0, y = 0, w = 768, h = 512}, faces = {north = "front", east = "side"}})
place.seat({x = 2, y = 1, z = 4})
-- the head turns the app's camera, and the picture follows it round the walls
seats.on_look(function(seat, dyaw, dpitch, yaw, pitch)
  mouse.relative(dyaw * 10, dpitch * 10)
  if yaw and pitch then screens.aim("view", {yaw = yaw, pitch = pitch}) end
end)
```

## std: the standard library

`std` is there in every script: ready-made pieces for what most machines do. It is plain Luau made of the functions
above, in the file `std.luau` in Apoma's folder: nothing in it a script couldn't do itself. Use it, leave
it, or copy a function into your script and change it.

Most of these listen to events and run before your own listeners. Call them once, at the start, after the seats
are placed.

### `std.free_seats()`

Seats for nothing: a right click on a free seat's cow sits the player down; on a taken one it says "Taken." No labels over
the seats. For getting up, add `std.get_up_on_left_click()`.

```lua
machine.screen(3, 2)
place.seat({x = 6, y = 0, z = 5})
place.seat({x = 10, y = 0, z = 5})
std.free_seats()
std.get_up_on_left_click()
```

### `std.get_up_on_left_click()`

A left click on the cow of your own seat gets you up, and whoever sits down is told so. Not with the view held
(`seats.look(seat, true)`): the cow can't be clicked then.

```lua
machine.screen(3, 2)
place.seat({x = 8, y = 0, z = 5})
std.free_seats()
std.get_up_on_left_click()
```

### `std.coins(options)`

An arcade's coins. A right click on a free seat's cow pays and sits down; on your own cow it buys one more coin.
Each coin presses the game's coin key, with a ping. The price shows over each seat, with who sits there. It can rise with
each coin, for each seat by itself, and falls back when all seats are empty.

| Option | Default | |
|---|---|---|
| `start` | 0 | The first coin's price. 0 is free: the label says FREE, and it works on every server |
| `multiply` | 1 | Each coin makes the next one's price so many times higher |
| `step` | 0 | Or, if that isn't more, so much higher |
| `coin` | `"num5"` | The app's coin key, or your own `function(seat)` |
| `hold` | 0.3 | How long the key is held, in seconds |
| `sound` | `true` | `false`: no ping |
| `labels` | `true` | `false`: no text over the seats |

It gives back a table: `.price(number)`, what a coin for that seat costs now, and `.reset()`, all prices back to the first.
Prices above 0 need a server with money (`world.charge`).

```lua
machine.screen(3, 3)
place.seat({x = 6, y = 0, z = 5, cow = "warm"})
place.seat({x = 10, y = 0, z = 5, cow = "cold"})
local start = {"num1", "num2"}
local coins = std.coins({
  start = 0.05, multiply = 2,              -- 0.05, 0.1, 0.2 ...
  coin = function(seat)
    std.hold("num5")                       -- a coin, then this player's start button
    timer.after(0.6, function() std.hold(start[seat.index]) end)
  end,
})
std.get_up_on_left_click()
machine.log("the first coin costs", world.money(coins.price(1)))
```

### `std.controls(map)`

Turns the seats' Minecraft keys into the app's: `map[seat's number][Minecraft's key] = the app's key`. Keys that can be
held are held as long as the player does; the others (Q, F, E, L, the hotbar, clicks) for 0.3 s, so that the app sees
them. Names on the left as in `seats.on_key`, on the right as in `keys.down`. A key that isn't in the map does nothing.

```lua
machine.screen(3, 3)
place.seat({x = 6, y = 0, z = 5})
place.seat({x = 10, y = 0, z = 5})
std.free_seats()
std.controls({
  {forward = "up", back = "down", left = "left", right = "right", jump = "lctrl", drop = "escape"},
  {forward = "w", back = "s", left = "a", right = "d", jump = "lshift"},
})
```

### `std.hold(key, seconds)`, `std.TAP`

Holds one of the app's keys down for so long (0.3 s if not said), then lets it go. `std.TAP` is 0.3: how long
`std.controls` holds keys that are only pressed.

```lua
holograms.add("start", {x = 12, y = 1.2, z = 1.4}, "Start", 0x55ff55, {click = true, fixed = true})
holograms.on_click(function(id)
  if id == "start" then std.hold("enter", std.TAP) end
end)
```

### `std.taken(number)`, `std.seated(name)`, `std.empty()`

Who sits where: `std.taken` is the name of who sits on that seat, or `nil`; `std.seated` is `true` if a player of that name sits
anywhere here; `std.empty` is `true` if nobody does.

```lua
screen.on_click(function(player)
  if not std.seated(player.name) then
    world.tell(player, if std.empty() then "Sit down to play." else "It's " .. (std.taken(1) or "somebody") .. "'s game.")
  end
end)
```

### `std.reset_when_empty(function() ... end)`

Calls your function when the last player gets up: start the game again for the next one.

```lua
local function new_game()
  machine.run({"chocolate-doom"}, {HOME = system.temp()})
end
new_game()
std.reset_when_empty(new_game)
```

### `std.console(options)`

A games console: a list of games on the screen, the chosen one played. A seated player goes through the list with W and S, ten at a
time with A and D, and starts with E or Space. When the game ends, the list is back; when its player gets
up, it goes on.

| Option | |
|---|---|
| `games` | The list: `{name = "Tanks", poster = "tanks.png"}` each, and whatever else you want in it. `poster` may be left out. Needed |
| `run` | `function(game)`: start it (`machine.run`). Needed |
| `controls` | The seats' keys while a game runs, as `std.controls` takes them. Needed |
| `start` | The key that starts a game (default `"inventory"`: E) |
| `title` | Over the list (default `"GAMES"`) |
| `poster` | One poster whatever is played; without it, the chosen game's |
| `help` | `{at = {x =, y =, z =}, text = "...", colour =, scale = 0.6, centre = true}`: a text beside the screen while a game runs |

It gives back `.list()`, which stops the game and shows the list, and `.playing()`, the game's table, or `nil`.

```lua
machine.screen(5, 4)
place.seat({x = 8, y = 0, z = 5})
std.free_seats()
std.get_up_on_left_click()
local console = std.console({
  title = "MY GAMES",
  games = {{name = "Tanks", file = "tanks.bin"}, {name = "Maze", file = "maze.bin"}},
  controls = {{forward = "up", back = "down", left = "left", right = "right", jump = "z", inventory = "enter"}},
  run = function(game)
    machine.run({"emulator", system.folder() .. "/games/" .. game.file}, {HOME = system.temp()})
  end,
  help = {at = {x = 11, y = 1.5, z = 1.4}, text = "W A S D: move\nSpace: fire\nE: start"},
})
std.reset_when_empty(console.list)         -- everybody gone: back to the list
```

### `std.view_box(screen, sides)`

Sets `place.view` to a box in front of the screen, nothing behind it, so that neighbours aren't disturbed. Only at the start.

- `screen`: where the screen is and its size in maps: `{x =, y =, z =, w =, h =}`.
- `sides`, in blocks, all optional: `left` and `right` (8) past its sides, `forward` (14) toward the players, `below` (2) and
  `above` (6).

```lua
machine.screen(4, 3)
place.screen({x = 6, y = 1, z = 1})
std.view_box({x = 6, y = 1, z = 1, w = 4, h = 3}, {forward = 10, left = 4, right = 4})
```

### `std.small_near_screen(scale)`

Players in the second box (`place.near`) become small, so the screen looks bigger: 0.25 to 1. They have their own size again when
they leave it or sit down.

```lua
machine.screen(4, 3)
place.near({x = 4, y = -1, z = 1}, {x = 12, y = 5, z = 7})
std.small_near_screen(0.4)
```

### `std.hide_start(pictures, text)`

Hides the app's first pictures (so many of them) behind a black screen that says "Loading...", or your `text`: for boot screens.
It gives back a function to call whenever you start the app again, which hides its start too.

```lua
machine.fps(30)
local hide_again = std.hide_start(30 * 5, "One moment...")      -- five seconds
local function start()
  hide_again()
  machine.run({"chocolate-doom"}, {HOME = system.temp()})
end
machine.on_exit(function() timer.after(2, start) end)
start()
```

### `std.start_spam(key, seconds, every)`

Presses a key again and again for so many `seconds`, every half second if `every` isn't said: gets a game past its intro.

```lua
machine.run({"chocolate-doom"}, {HOME = system.temp()})
std.start_spam("enter", 10)
```

### `std.on_picture(file, x, y, function() ... end, tolerance)`, `std.autopress(file, x, y, key, tolerance)`

`std.on_picture` calls your function when a PNG of the machine's appears at that place of the picture: once, and again only
after it went. `std.autopress` presses a key instead. `tolerance` is that of `f:matches` (default 16).

```lua
std.on_picture("game_over.png", 120, 200, function()
  for i = 1, seats.count() do seats.say(i, "Game over!") end
end)
std.autopress("language_menu.png", 0, 0, "enter")      -- always the first language
```

### `std.drag(x1, y1, x2, y2, seconds, button, function() ... end)`

Drags with the mouse: presses at the first point, moves to the second, lets go. `seconds` is 0.3 and `button` `"left"` if not said; your
function, if there is one, is called at the end.

```lua
-- a card from the pile to the middle of the table
std.drag(60, 400, 380, 250, 0.5, "left", function()
  machine.log("the card is played")
end)
```

### `std.pick(list)`, `std.shuffle(list)`

`std.pick` is one of a list by chance, `nil` if it is empty. `std.shuffle` mixes the list itself and gives it back. Both use
`random`.

```lua
local questions = std.shuffle({"The longest river?", "The highest mountain?", "The biggest lake?"})
machine.log("first:", questions[1])
machine.log("a colour:", std.pick({"red", "green", "blue"}))
```

## Complete machines

### A cinema

Films from a list, one after another by chance; a button for the next; it waits while nobody watches. It expects
`videos/list.txt` in its folder, an address on each line.

```lua
--[[ machine
docker:
  FROM debian:trixie-slim
  RUN apt-get update -qq && apt-get install -y -qq --no-install-recommends mpv ca-certificates
docker-cpus: 2
docker-memory: 1g
]]
machine.check(function()
  if system.has("mpv") then return true end
  return false, "needs mpv (Debian, Ubuntu: apt install mpv; Arch: pacman -S mpv)"
end)

machine.name("cinema")
machine.screen(6, 4)
machine.fps(25)
machine.delay(0.5)                 -- picture and sound together
machine.dither("bayer", 24)
place.screen({x = 5, y = 1, z = 1})
std.view_box({x = 5, y = 1, z = 1, w = 6, h = 4}, {forward = 12})

local films = {}
for line in machine.read("videos/list.txt"):gmatch("[^\n]+") do
  table.insert(films, line)
end

local function play()
  machine.run({"mpv", "--no-config", "--really-quiet", "--vo=wlshm", std.pick(films)}, {HOME = system.temp()})
end
machine.on_exit(function() timer.after(2, play) end)

holograms.add("next", {x = 12.2, y = 1.2, z = 1.4}, "Next film >", 0xffff55,
  {click = true, width = 1.6, height = 0.6, fixed = true})
local busy = false                 -- one change in three seconds, however many click
holograms.on_click(function(id, player)
  if id ~= "next" or busy then return end
  busy = true
  timer.after(3, function() busy = false end)
  play()
end)

world.on_watchers(function(n)
  if n == 0 then machine.pause() else machine.resume() end
end)
play()
```

### A quiz, with no app

The script draws everything. Whoever clicks the right answer first gets the point.

```lua
machine.name("quiz")
machine.screen(4, 3)                    -- 512 x 384
machine.fps(10)

local QUESTIONS = {
  {"How many sides has a hexagon?", "5", "6", "8", right = 2},
  {"What do creepers fear?", "Cats", "Dogs", "Foxes", right = 1},
  {"Which is the largest planet?", "Saturn", "Earth", "Jupiter", right = 3},
}
local points, at, said = {}, 1, nil
std.shuffle(QUESTIONS)

screen.on_click(function(player, x, y)
  if said then return end                -- already answered: the next one comes
  local answer = (y - 120) // 70 + 1
  if answer < 1 or answer > 3 then return end
  if answer ~= QUESTIONS[at].right then
    world.tell(player, "No!")
    return
  end
  points[player.name] = (points[player.name] or 0) + 1
  said = player.name .. " knew it! Points: " .. points[player.name]
  timer.after(3, function()
    said = nil
    at = at % #QUESTIONS + 1
  end)
end)

screen.on_draw(function(d)
  local q = QUESTIONS[at]
  d:clear(0x182848)
  d:text(24, 40, q[1], 0xffffff, 2)
  for i = 1, 3 do
    local good = said and i == q.right
    d:rect(24, 120 + (i - 1) * 70, 464, 56, if good then 0x208040 else 0x304878)
    d:text(44, 136 + (i - 1) * 70, q[i + 1], 0xffffff, 3)
  end
  if said then d:text(24, 350, said, 0xffff55, 2) end
end)
```

### An arcade game for two

Any game that shows a window: coins, keys for each seat, a fresh start when both are gone.

```lua
machine.name("tanks")
machine.screen(4, 3)
place.seat({x = 6, y = 0, z = 5, cow = "warm"})
place.seat({x = 10, y = 0, z = 5, cow = "cold"})

windows.on_open(function(w)             -- the whole wall, whatever size the game is
  if w.kind ~= "toplevel" then return end
  w:fit(512, 384)
  return {x = 0, y = 0}
end)

std.coins({start = 0, coin = "num5"})   -- free; a price here on a server with money
std.get_up_on_left_click()
std.controls({
  {forward = "up", back = "down", left = "left", right = "right", jump = "lctrl", swap = "num1"},
  {forward = "r", back = "f", left = "d", right = "g", jump = "a", swap = "num2"},
})

local function start()
  machine.run({"mygame", "-fullscreen"}, {HOME = system.temp(), SDL_VIDEODRIVER = "wayland"})
end
machine.on_exit(function() timer.after(2, start) end)
std.reset_when_empty(start)
start()
```

More to take apart, with their apps: [the demos](https://github.com/apomadev/apoma_examples).

## Limits

| | |
|---|---|
| The picture | 8 maps wide, 8 high on one wall; 32 high with `screens.add` |
| Pictures a second | 60 |
| The plot | 64 x 16 x 64 blocks; 16 x 8 x 16 if not asked |
| `place.view`, `place.near` | 64 blocks past the plot |
| Seats, labels, holograms | 8, 16, 32 |
| Screens, rooms | 48, 8 |
| `place.fill` | 32 boxes, 4096 blocks each |
| Texts | A label 64 characters; a hologram 12 lines of 64, 256 in all; `seats.say` 100; `world.tell` 200, three a second for one player; `d:text` 500 |
| Questions open | 64, one for each player |
| Timers | 1000 |
| Files read | 1 MB; pictures 2048 x 2048 pixels, PNG |
| The app's lines | 64 KiB each |
| `text.type`, the clipboard | 4 KiB, 64 KiB |
| The script's memory | 256 MB |
| A click, for sitting down or an answer | 30 s; for money, 10 s |

Texts for players lose line breaks (but for holograms), control characters and Minecraft's `§` codes: use the colour.

## Errors you may see

A machine's log is `logs/<name>.log` beside `config.yml`. A mistake in a function of yours looks like this, with the
lines that led to it, the innermost first:

```text
script: error: runtime error: keys: no key "spacebar" (names as "left", "lctrl", "num5", "a") (std.luau:57 < machine.luau:31)
```

Here line 31 of the script called `std.hold`, whose line 57 pressed the key.

| | |
|---|---|
| `the script never set the screen: machine.screen(w, h)` | Every script needs `machine.screen` |
| `place: only when the script starts` | `place`, `screens.add` and `machine.screen` can't be called from a function that runs later. Use `holograms` and `place.text` |
| `rect: drawing is for screen.on_draw` | Drawing in `screen.on_frame`, which only looks |
| `keys: no key "..."` | Not one of the [names](#keysdownkey-keysupkey-keystapkey) |
| `"...": a path inside the machine's folder` | A path with `..` or from `/`. `system.folder()` is for the app, not for `machine.read` |
| `...: not a PNG` | Pictures must be PNG |
| `attempt to index nil with '...'` | Something isn't there, often `player.click` or a seat that is free. Check it first |
| `... can't run here (docker, x86_64): ...` | `machine.check` answered no, and why |

When a machine is placed but not there, look in the server's log: it refuses what doesn't fit the plot and says what (`a seat at
{20.0, 0.0, 5.0} is outside the plot (16x8x16)`).

## Writing good scripts

- **Set up first, start the app last**, so nobody sees it half done.
- **Let it wait when nobody watches**: `world.on_watchers` with `machine.pause`. It is the biggest saving there is.
- **Restart with a pause**: `timer.after(2, start)` in `machine.on_exit`, never at once.
- **Anyone can click, many at once.** Remember what is going on (`busy` above), and check who is asking: `player.seat`,
  `std.seated`.
- **Say how to get up**, above all with the view held.
- **Never trust what players type.** Give it to the app as one argument in `machine.run`, not inside a shell's command.
- **Keep the view small** for machines with sound.
- **Draw with big pieces**: `d:rect`, `d:text` and `d:image` are fast, thousands of `d:pixel` aren't.
- **Keep scores under `player.uuid`**, not the name.
