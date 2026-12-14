# Apoma's demos

Fifteen machines for Apoma: apps, games and films on screens inside Minecraft. They need Apoma itself,
which is sold on BuiltByBit; what is here is free.

**To try them:** download this whole page (**Code**, **Download ZIP**), unpack it, and put its folder
inside Apoma's, beside `jars` and `compositor`. Then, in it, `python3 demo.py --eula` (on Windows
`python demo.py --eula`) starts a Minecraft server with all of them: [more](#all-of-them-at-once).

Machines to run and look at, and to read: each is one `machine.luau`, short and commented, using
free content only. All but two bring their app with them, or need none: one static program for
each processor (x86_64, aarch64) that runs on any Linux, so there is nothing to install, in Docker or
without it. Only `browser` and `minecraft` need more: an image that Docker builds once (its
header's `docker:`), or, for `browser`, Chromium on the computer.

The programs are in `apps/`, and each example's `app.txt` names its own. `demo.py` puts them
together; to take an example to your own server, copy the files of `apps/<that name>/` into the
example's folder, beside `machine.luau`.

| Example | What you see | What its script shows |
|---|---|---|
| `hello` | A test picture, a seat, a "Say hello" button | The basics: a screen, a label, a seat and its cow, a button that asks a question (a dialog) and answers in chat, the keys a seated player presses drawn on the screen |
| `tictactoe` | Tic-tac-toe for two | A game in Luau alone, no app: drawing, clicks on the screen, two seats taking turns |
| `2048` | The sliding-tiles puzzle, after Gabriele Cirulli's | A game in Luau alone for one seat: the walking keys (`seats.on_key`), drawing that moves, the view held on the screen, a fresh game for the next player |
| `doom` | Freedoom in Chocolate Doom | A real game carried in the machine's own folder, one static program with nothing to install (it runs without Docker too): Minecraft's keys as the game's, the view held on the screen while playing, the game started over when the seat is left |
| `movies` | The Blender Foundation's open movies | Steering an app through its stdin (`machine.send`), hearing what it prints (`machine.on_line`), buttons, a list in a file of the machine's own, pausing when nobody watches |
| `glaciers` | A 360 video all round you | One picture cut into the six walls of a room (`screens.add`), hidden seats, free looking, a held key to get up |
| `browser` | Chromium on Wikipedia | Clicks on the screen as the app's mouse, typing through a dialog (`text.type`), keys pressed by the script, any address |
| `chess` | Chess against Stockfish: play white | A program with no window as the app: the script draws the board and hears the clicks, the program gets lines on its stdin (`machine.send`) and answers on its stdout (`machine.on_line`) |
| `notepad` | A text editor (Lite XL), a page anyone may write on | Typing into an app through a dialog (`text.type`), the app's clipboard heard, keys pressed by the script |
| `whiteboard` | A page to draw on together, on the wall and on the floor | One picture on two screens (`screens.add`, one lying on the floor), held clicks (`screen.on_hold`), several players drawing at once, a drawing kept in the script |
| `jukebox` | Public-domain classical music, its sound drawn on the wall | An app's sound, a picture made from it, a list in a file of its own as buttons |
| `tv` | Free-to-air TV channels from all over the world, a remote control on the floor | A list fetched by a helper app and heard line by line (`machine.on_line`), one picture on two screens (the wall, the floor), an app started again with other arguments, questions in dialogs (`world.ask`), what to do when a stream gives nothing |
| `sega` | A Sega Mega Drive for two, **your own games** (`roms/README.md`: none come with it) | An emulator as the app, two players on one app with their own keys (`std.console`), the machine's files as a list, a button that checks before it acts |
| `kolibri` | A PC on the wall running KolibriOS (a whole small free system on one floppy: games, an editor, a paint program) that everyone clicks; sit down for its keys | A PC emulator steered through its monitor (`machine.send`), a mouse walked to each click in paced steps (past the system's mouse acceleration), clicks from everyone, keys from a seat (`std.controls`), an app paused by its own command |
| `minecraft` | A Minecraft 26.3 client to sit down and play, on this server (offline mode) | A game that wants a mouse (the seated player's head: `seats.on_look`, `mouse.relative`), keys held as long as the player holds them, typing into its chat through a dialog, an app that leaves when nobody watches. Docker only |

In the seated games (`2048`, `doom`) hold Shift for a second to get up; in `glaciers` and `minecraft`, three seconds; at the `sega`, look down at your cow and hit it.

## All of them at once

```sh
python3 demo.py paper --eula --op YOUR_NAME        # or fabric, neoforge
```

`demo.py` downloads the server (Paper with PacketEvents, Fabric with Fabric API, NeoForge),
adds Apoma from `../jars`, makes a fresh flat world (no structures, no mobs), sets every example
side by side in an arcade at night, each on a wall of its own, and starts them all. Nothing of the world is kept: the next start is the same again. Ctrl+C stops everything.
`--eula` says you accept Minecraft's EULA; `--port`
changes the port (25565); `--offline` lets anyone join under any name. `--only NAME` places
and starts only those; `--off NAME` places one (its wall built) but doesn't start it, to save
memory: all fifteen together take about 11 GB (`minecraft` alone up to 3 GB while someone plays).

In the arcade the quiet machines (no sound of their own: `browser`, `chess`, `2048` and so on) run
for players up to 24 blocks away. The ones with sound run only for those in front of them, as their scripts
say, or you would hear them all at once; from further away they show their poster. `--plain` makes
plain walls by day instead, with every script as it is in `examples/`.

It needs Python 3.9 or newer (what macOS has), Java 25 or newer and Docker (how to install them:
"Try it" in Apoma's `README.md`), and runs on Linux, macOS and Windows. On macOS and Windows the
machines run in Docker (Docker Desktop, which must be running); `--mode direct` is Linux only.
On Windows, start it as `python demo.py paper ...`. The compositor is the one in `../compositor`
(another: `APOMA_COMPOSITOR`).

### The server it makes

It stays in `test-server/`, beside `demo.py`: a whole server, to see where everything goes on
your own.

```
test-server/
  downloads/                    what the demo downloaded
  paper-26.3/                   a folder for each kind of server and Minecraft version
    server.jar
    server.properties
    plugins/
      packetevents-….jar        what Apoma needs on Paper
      apoma.jar                 from jars/
      Apoma/
        config.yml              the settings: which machines start, where the compositor is
        machines/               each machine's folder, copied from examples/ (the quiet
                                ones' view box made wider, unless --plain)
        placements.yml          where each one stands (/apoma place writes it)
        logs/                   a log for each machine
    logs-demo/server.log
```

With Fabric and NeoForge, `apoma.jar` is in `mods/` and Apoma's files are in `config/apoma/`.
What each `.yml` file holds: "Where everything is" in Apoma's `docs/install.md`. Here
`config.yml` names the compositors in `../compositor` by their whole path; on your own server they
can be beside it.

Every start of `demo.py` writes the settings, the machines and the world again, so change the
machines in `examples/`, not there. To try settings on Paper without losing them, start the server
yourself in its folder: `java -jar server.jar nogui`. `APOMA_DEMO_DIR` puts it all in another folder. Delete
`test-server/` whenever you like, with the demo stopped: the next start makes it again.

The optional sound pack (the machines' better sound) is offered to everyone who joins, from Apoma's
address, as on every server ("Better sound" in `docs/install.md`); players may decline it.

## Running one

You need a server with the Apoma plugin and the compositor (`apoma-compositor-x86_64`,
`apoma-compositor-aarch64`, or a folder with both). The server starts the machines itself: copy
the example's folder, with its app's files beside its `machine.luau` (above), into `machines/` beside Apoma's `config.yml` and name it under `run:`
("Starting machines" in `docs/install.md`). Or start it by hand, with the
Spigot and Paper plugin's jar, on the computer the server runs on:

```sh
export APOMA_COMPOSITOR=../compositor   # the folder with both
java -jar apoma-spigot.jar hello tictactoe       # in Docker, if Docker answers; else directly
java -jar apoma-spigot.jar --direct hello        # directly, without Docker
```

It dials the plugin's own address on the same computer, `127.0.0.1:7700`, where no token is
needed; `--world` names another ("By hand" in Apoma's `docs/machines.md`).
Ctrl+C stops them.

`python3 demo.py --test` runs the [test machines](tests/README.md) instead: GTK 4, Qt 6, X11 and sound,
each checking itself, in Docker and directly, with a PASS, FAIL or SKIP for each.

- **Docker**: the machine's image is built from its header's `docker:` the first time (a minute or
  two) and kept; it is built again only when that Dockerfile changes. One of a single `FROM` line
  (`tictactoe`) is that image, pulled, not built. The compositor for the image's processor is
  mounted in: an ARM computer (a Mac with Apple silicon) runs x86_64 images too, emulated, given
  a folder with both compositors.
- **Directly**: the compositor for this computer runs the script as it is, as you. A machine that
  can't run (its app isn't beside it, no Chromium for `browser`) stops before anything starts and
  says what is missing (its `machine.check`).

Then place it in the world: on Paper, Spigot, Purpur, Folia, Fabric and NeoForge with `/apoma`
(a menu of the connected machines: look at a wall or the floor, right click to place, F to turn);
on Minestom with `stage().place(...)` from your code (see "Minestom" in `docs/install.md`). A machine that isn't
placed is connected and shown to nobody.

These hosts build no blocks: placed by hand, the six screens of `glaciers` hang in the air (`demo.py`
builds its black box).

## Writing your own

Copy an example's folder and change its `machine.luau`. The header at the top:

```lua
--[[ machine
docker:
  FROM debian:trixie-slim
  RUN apt-get update -qq && apt-get install -y -qq --no-install-recommends mpv
docker-cpus: 1
docker-memory: 512m
]]
```

Then, in the script, what it needs where it runs, and its own files and a folder to write in by
`system.folder()` and `system.temp()` (never `/app` or `/tmp` by name: directly, those are the
computer's):

```lua
machine.check(function(mode)
  if system.has("mpv") then return true end
  return false, "needs mpv (Debian, Ubuntu: apt install mpv; Arch: pacman -S mpv)"
end)
```

The examples run as root in Docker, with Chromium's sandbox off: they are a showcase, quick to
try. For a machine that stays, run it as a user of its own. The whole API is in
Apoma's `docs/scripting.md`, the helpers (`std.controls`, `std.get_up_on_left_click` ...) in its `std.luau`.

## Credits and licences

The examples' own files (the scripts, `demo.py`) are under the [MIT licence](LICENSE): copy, change and
share them. Apoma itself is not. What they show belongs to others, all of it free to use:

| | What | Licence | From |
|---|---|---|---|
| `doom` | Freedoom: Phase 1; Chocolate Doom 3.1.1 | BSD-3-Clause; GPL-2.0 | [where from](doom/README.md) |
| `movies` | Big Buck Bunny, Sintel, Tears of Steel, Caminandes: Llama Drama (CC BY 3.0); Elephants Dream (CC BY 2.5); Spring (CC BY 4.0), all (c) Blender Foundation | Creative Commons Attribution: the credit is shown under each film | Wikimedia Commons, streamed |
| `browser` | Wikipedia's pages | CC BY-SA, their authors (credited under the screen) | wikipedia.org, live |
| `glaciers` | "Fly Above Alaskan Glaciers in 360", NASA Goddard | Public domain | Wikimedia Commons, streamed |
| `hello` | mpv's test picture (FFmpeg's testsrc2) | Generated | |
| `jukebox` | Chopin: Polonaise B. 13, Mazurka Op. 24 no. 4, Nocturne Op. 55 no. 1 (Musopen recordings) | Public domain (CC0) | archive.org, streamed |
| `jukebox` | Mussorgsky: Pictures at an Exhibition, Promenade, Skidmore College Orchestra | Public domain (CC0) | archive.org, streamed |
| `2048` | The puzzle is Gabriele Cirulli's; this script is our own | | github.com/gabrielecirulli/2048 |
| `kolibri` | KolibriOS 0.7.7.0 | GPL-2.0 | [where from](kolibri/KOLIBRIOS.md) |
| `browser`, `minecraft` | Chromium, Java, Mesa and the rest of their images | Their own free licences | Debian |

The programs in `apps/`, each run by Apoma as a program of its own, unchanged but where it says so:

| `apps/` | For | What | Licence |
|---|---|---|---|
| `doom` | `doom` | Chocolate Doom: [its own page](doom/README.md) | GPL-2.0 |
| `mpv` | `hello`, `movies`, `jukebox`, `glaciers`, `tv` | [mpv](https://github.com/mpv-player/mpv) 0.42.0 with [FFmpeg](https://ffmpeg.org) 8.1.4, [libass](https://github.com/libass/libass) 0.17.5, [libplacebo](https://code.videolan.org/videolan/libplacebo) 7.387.0, OpenSSL | GPL-3.0 (as built) |
| `qemu` | `kolibri` | [QEMU](https://www.qemu.org) 11.1.4, its PC alone, with the BIOS that comes with it (SeaBIOS) | GPL-2.0; SeaBIOS LGPL-3.0 |
| `sega` | `sega` | [Mednafen](https://mednafen.github.io) 1.32.1, its Mega Drive, Master System and Game Gear alone | GPL-2.0 |
| `chess` | `chess` | [Stockfish](https://github.com/official-stockfish/Stockfish) 11 | GPL-3.0 |
| `notepad` | `notepad` | [Lite XL](https://github.com/lite-xl/lite-xl) 2.1.7, with Lua 5.4.7, its fonts Fira Sans and JetBrains Mono | MIT; the fonts OFL-1.1 |

Built into them, where they need it: [SDL](https://github.com/libsdl-org/SDL) 2.32.10 (zlib licence;
changed: it draws a window through Wayland's shared memory, without OpenGL), FreeType, HarfBuzz,
PCRE2, GLib, pixman, zlib, libpng, PulseAudio's client library 17.0 (LGPL-2.1), Wayland 1.23.1,
libxkbcommon, libffi and musl.
