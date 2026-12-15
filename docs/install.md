# Installing Apoma on a server

Apoma needs the Java your server needs (25 for Minecraft 26.1 and newer, 21 for 1.21) and one of
the hosts below. Pick the jar
for your server; on Fabric, NeoForge and Minestom also the one for your Minecraft version
([versions](versions.md)).

| Server | Jar | Also needs | Config folder |
|---|---|---|---|
| Spigot, Paper, Purpur, Folia | `apoma-spigot-<version>.jar` (one for every Minecraft version since 1.21.6) | [PacketEvents](https://modrinth.com/plugin/packetevents) | `plugins/Apoma/` (`config.yml`) |
| Fabric, Quilt | `apoma-fabric-<version>+mc<group>.jar` | Fabric API | `config/apoma/` (`config.yml`) |
| NeoForge | `apoma-neoforge-<version>+mc<group>.jar` | nothing | `config/apoma/` (`config.yml`) |
| Minestom | `apoma-minestom-<version>+mc<group>.jar`, a library | your server's own code | wherever your code says |
| Velocity (optional) | `apoma-velocity-<version>.jar` | the plugin on the servers behind it | none |

Plain CraftBukkit is not supported. Folia is: machines, seats and players are handled on their
own regions' threads.

## Systems

The plugin runs wherever Java does. The machines need the compositor, a Linux program: on Linux
it runs directly or in Docker; on Windows and macOS only in Docker (Docker Desktop runs a Linux
VM for it). A system is **supported** once the test below passed on it, **to test** until then.

| System | Modes | Processor | Status | Last tested |
|---|---|---|---|---|
| Ubuntu 26.04 | direct, Docker | aarch64 | to test (runs on our development computer, not yet from a fresh install) | |
| Debian 13 | direct | x86_64 | `hello` on a server and all test machines passed, on an emulated computer; the rest of the test to do | 2026-12-13 |
| Ubuntu 24.04, Debian 12 and 13 | Docker | x86_64 | works: the same containers ran on x86_64 in Docker Desktop on Windows | 2026-12-14 |
| Ubuntu 24.04, Debian 12 | direct | x86_64 | should work: the same programs ran on Debian 13 and on game hosting | |
| Debian 13 | direct | aarch64 | `hello`, `tictactoe` and all test machines passed, in a clean container; the rest of the test to do | 2026-12-13 |
| Ubuntu 24.04 | direct | aarch64 | the same, but text in other languages doesn't reach Qt apps (its Qt is 6.4) | 2026-12-13 |
| Debian 12 | direct | aarch64 | the same as Ubuntu 24.04, and X11 apps don't show (its Xwayland is older than 23.1): use Docker for those | 2026-12-13 |
| Ubuntu 24.04, Debian 12 and 13 | Docker | aarch64 | to test | |
| Game hosting without Docker | direct | x86_64 | works: `doom`, where the host lets plugins start programs. Machines that need no app (`tictactoe`) and those that carry theirs (`doom`) run; the others need their apps on the host, or a [computer of their own](machines.md) | 2026-12-14 |
| Pterodactyl, Pelican | direct | x86_64 | to test; should work the same (on aarch64, `tictactoe` ran in Pterodactyl's Java 25 image) | |
| macOS, Apple Silicon | Docker Desktop | aarch64; x86_64 images under Rosetta | all fifteen examples ran; the rest of the test to do | 2026-12-13 |
| macOS, Intel | Docker Desktop | x86_64 | not tested | |
| Windows 10 and 11 | Docker Desktop (WSL 2) | x86_64 | works, tried on one computer; the rest of the test to do | 2026-12-14 |
| Windows 11 on ARM | Docker Desktop 4.30 or newer (WSL 2) | aarch64; x86_64 images may not run | not tested | |

Not tried: rootless Docker, Podman.

**The test**, on a fresh computer, with the release's jars and compositors and [the demos](https://github.com/apomadev/apoma_examples):

1. `python3 demo.py paper --eula` starts the server and every example, with nothing else installed
   but Java, Python and Docker (Linux direct mode: Chromium for `browser`).
2. `hello`: its picture shows; sitting down, the keys pressed show on the screen; "Say hello" asks and answers.
3. `doom`: the game plays with Minecraft's keys, its sound is heard.
4. `browser`: a click on a link opens it; text typed through the dialog appears.
5. `chess`: it takes a move and answers. (X11 apps: `python3 demo.py --test`.)
6. `/apoma`: every machine running; **Restart** on one starts it again; `/apoma reload` keeps the others running.
7. Ctrl+C: the server and every machine stop, no container left (`docker ps`).
8. Started again: the same, without building the images again.

## Where everything is

On Spigot, Paper, Purpur and Folia:

```
your server/
  plugins/
    packetevents-….jar
    apoma-spigot-….jar
    Apoma/                        made at the first start
      config.yml                  the settings: you edit it
      placements.yml              where each machine stands: /apoma writes it
      apoma-compositor-x86_64     you put it here, from compositor/ (on ARM: -aarch64)
      apoma-run-x86_64            this too (on ARM: -aarch64): it starts the machines
                                  (Windows and macOS: apoma-run.jar instead)
      apoma-compositor-sounds     this too, from compositor/: without it there is no sound
      machines/                   you make it
        hello/                    a folder for each machine, its name is the machine's
          machine.luau            its script, and any files of its own beside it
      logs/
        hello.log                 what the machine and its app say
      run/                        Apoma's own: leave it
```

**Which files of `compositor/` to copy**: all of them always works. The ones each computer needs:

| This server runs on | It needs |
|---|---|
| Linux | `apoma-compositor-x86_64`, `apoma-run-x86_64`, `apoma-compositor-sounds` |
| Linux on ARM | `apoma-compositor-aarch64`, `apoma-run-aarch64`, `apoma-compositor-sounds` |
| Windows, macOS on Intel | `apoma-compositor-x86_64`, `apoma-run.jar`, `apoma-compositor-sounds` |
| macOS on Apple silicon, Windows on ARM | `apoma-compositor-aarch64`, `apoma-run.jar`, `apoma-compositor-sounds` |

On ARM, `apoma-compositor-x86_64` too for images that exist for x86_64 only.

On Fabric, Quilt and NeoForge the jars go in `mods/`, and the `Apoma/` folder is `config/apoma/`.
In Docker mode, the machines' apps are not in these folders: they are in images that Docker keeps.

| File | Who writes it | What it holds | When a change counts |
|---|---|---|---|
| `config.yml` | you | Which machines this server starts and how, machines on other computers, the sound pack ([all its keys](#the-config)) | `/apoma reload` |
| `placements.yml` | `/apoma` | Where each machine stands ([its keys](#placementsyml)) | when the server starts |

To see all this filled in, start the `demo.py` of [the demos](https://github.com/apomadev/apoma_examples) and look in
[the server it makes](https://github.com/apomadev/apoma_examples#the-server-it-makes).

## The config

Written with its defaults on the first start, the same `config.yml` on Paper, Fabric and NeoForge.

```yaml
listen: 127.0.0.1:7700
insecure: false
machines: {}
run:
  compositor:
    x86_64: apoma-compositor-x86_64
    aarch64: apoma-compositor-aarch64
  mode: auto
  machines: []
pack:
  url: "https://apomadev.pages.dev/apoma-fullscreen.zip"
  sha1: "…"   # of this version's pack, already filled in
  fullscreen: true
```

| Key | What it is |
|---|---|
| `listen` | Where machines dial in. `127.0.0.1:7700` takes machines on this computer only, with no token. Any other address needs a token for every machine (below). `""`: none dial in. |
| `insecure` | `ws://` from other computers is not encrypted: allowed only with `true`, when the network between is your own, or something in front (a TLS proxy) encrypts it. |
| `machines` | Machines on other computers, by name: each one's `token` ([tokens](#tokens)), and `url` for a machine that listens instead, which the server then dials (`wss://example.org/m/name`; `wss://` checks the certificate): for a server nothing outside can reach. Machines on this computer need nothing here. |
| `run` | Machines this server starts itself ([below](#starting-machines)). |
| `pack` | Where your players get the optional pack ([better sound](#better-sound)): Apoma's own address unless you host it. `url: ""`: none is offered. `fullscreen`: whether that pack has the [fullscreen](#fullscreen) shader too. |

### Tokens

A machine on another computer proves who it is with a token: 32 to 128 letters, digits, `-` or
`_`, the same on both ends. The machine holds it in a file (`--token-file`), the server in
its config:

```sh
openssl rand -hex 32 > arcade1.token    # make one; give the file to the machine
```

```yaml
machines:
  arcade1:
    token: "the same token"
  arcade2:                                  # one that listens, which the server dials
    token: "its own token"
    url: "wss://example.org/m/arcade2"
```

A token is good for its own machine's name only. To change one, change it on both ends; the
machine connects again with the new one.

## Starting machines

The server can start machines on its own computer, stop them when it stops, and start them again
when they end. Put each machine's folder (its `machine.luau` and files) in `machines/` beside
`config.yml`, the files of `compositor/` beside it too, and name the machines:

```yaml
run:
  compositor:                        # beside config.yml unless a path says otherwise
    x86_64: apoma-compositor-x86_64
    aarch64: apoma-compositor-aarch64
  # launcher: /opt/apoma/apoma-run-x86_64    only if no apoma-run is beside the compositor
  mode: auto                         # auto, docker or direct
  machines: [hello, tictactoe]       # or {hello: {}, doom: {mode: direct}}: one's own mode
```

**A first start can take time.** In Docker, a machine whose header installs its app does that first: a
few minutes, longer for a big one (of the demos only `browser` and `minecraft`, a whole game; the others
bring their app). Until then its screen doesn't show. `/apoma` says "building its image", and
`logs/<name>.log` shows how far it is. Don't stop the server meanwhile: an install that isn't finished
begins again. This happens once for each machine; later starts take seconds.

**A demo's app.** Each demo's folder has its app's files beside its `machine.luau`: copy the whole
folder ([on your own server](https://github.com/apomadev/apoma_examples#on-your-own-server)).

**Modes.** `docker`: in a container made from the machine's header (`docker:`, built once and
again only when it changes; a lone `FROM` line is pulled), with its `docker-cpus` and
`docker-memory`. `direct`: the compositor runs on this computer and starts the app from it
(Linux only; the machine's [check](scripting.md#machinecheck-and-system-can-it-run-here) says
what is missing). `auto`: Docker if it answers and the machine has a `docker:`, otherwise
directly. On Windows and macOS only Docker works (Docker Desktop; the machines reach the server
as `host.docker.internal`).

**Compositors.** Keep `apoma-compositor-sounds` in the same folder as them: it is what they make
Minecraft's sounds with, one file for both. Each is optional, but this computer's own processor's is needed. With both, an
ARM computer also runs x86_64 images (emulated, slower); without the x86_64 one it warns once.
A Docker machine gets the compositor for its image's processor.

**apoma-run.** What starts each machine, reads its header and runs the compositor in Docker or directly.
It is there twice, and the server takes the first it finds beside the compositor:

1. `apoma-run-x86_64` (on ARM `apoma-run-aarch64`), a small program: on Linux.
2. `apoma-run.jar`, the same in Java, run with the server's own Java: on Windows and macOS always, and
   on Linux when the program isn't there. It takes about 50 MB of memory for each machine; the program, 1 MB.

`launcher:` names one somewhere else, either of them. You only run one yourself for a machine on another
computer, or to try a machine: [which one, and when](machines.md#by-hand-apoma-run).

**While running.** Each machine's output goes to `logs/<name>.log` (kept under 4 MB, the older
part in `<name>.log.old`). One that ends is started again after 10 s, waiting twice as long each
time it ends again quickly (at most 5 minutes) and back to 10 s once one ran 5 minutes. A machine
whose check says it can't run here (exit code 3) isn't started again until **Restart** in
`/apoma`. When the server stops, the machines are asked to stop and killed if they haven't
in 10 s. They stop too if the server crashes or is killed.

**Tokens.** With `listen` on this computer only, none are needed. Listening further, the server
makes a token for each machine it starts at every start (in `run/`, beside `config.yml`, never
in the config). A name is either under `run:` or under `machines:`, not both.

## Better sound

Players are offered a resource pack (25 MB: sounds, and the shader for [fullscreen](#fullscreen)) when they join. With it the machines sound much
closer to the real thing; without it players hear them in Minecraft's own sounds. Each player is asked
once and may decline. There is nothing to set up.

Players' games download it from Apoma's address, `apomadev.pages.dev`, a site on Cloudflare, which sees
their IP addresses as any web host does. To offer none, set `url: ""` under `pack` and run `/apoma
reload`. To host it yourself:

1. Put `apoma-fullscreen.zip` (it comes with Apoma) on any web host players can download from, with a
   direct link to the file itself, not to a page about it. Upload it as it is: unpacked or zipped again,
   its SHA-1 changes and players' games refuse it.
2. Write its address in `url`; `sha1` is already right. Then `/apoma reload`.

After an update of Apoma, take `url`, `sha1` and `fullscreen` from the new default config: yours keeps the old ones,
which go on working, with the old pack. If you host the pack, upload the new one under a new name. A
server with a resource pack of its own keeps it: players' games use both.

## Fullscreen

A machine can fill the whole window of a seated player instead of its wall (`fullscreen` in
[scripting.md](scripting.md#fullscreen)). Minecraft allows that only with a resource pack, which has one changed
shader. It is in the same optional pack as the sounds, and `pack: fullscreen: true` in the config says so.
There is nothing to set up on a new server; one updated from 1.0.0 needs the new `pack:` lines ([above](#better-sound)).

- Players who decline the pack sit at the same machines and see them on their walls.
- It works from Minecraft 1.21.6, and for players who join on another version through ViaVersion.
- Shader mods such as Iris, with a shader pack on, may replace that shader. The picture then stays broken until
  they turn their shader pack off or decline the server's pack.
- A modded client with a renderer of its own, such as Potato3D in the `minecraft` demo, may ignore the shader too:
  its player should decline the pack.
- Set `fullscreen: true` only for a pack that has the shader: without it, players would see the wrong thing.

## Placing machines: /apoma

`/apoma` opens a menu of the connected machines; who may use it: operators, or with LuckPerms
the permission `apoma.place`.

- **Place** or **Move**: an outline of the machine follows your aim. Look at a wall or the floor
  where its screen should be; right-click places it, F turns it a quarter, left-click cancels
  (so does `/apoma cancel`). A moved machine stays where it was until then.
- **Turn**: a placed machine, a quarter turn.
- **Take away**: the machine stays connected and is shown to nobody.
- **Restart**: a machine this server starts itself, stopped and started again (after its check
  said no, too: once its app is installed). The menu shows what such a machine is doing while it
  isn't connected: building its image, can't run here and why, ended and when it starts again.
  Pressed after starting Docker, it asks Docker again.

The menu also says what keeps machines from starting: no compositor or no `apoma-run` for this computer
beside `config.yml`, a folder in `machines/` not named under `run:` (listed as
"not under run:"), and with nothing at all, how a first machine gets there.

**Reload.** `/apoma reload` (also from the console: `apoma reload`) reads `config.yml` again,
no restart needed. A config with a mistake changes nothing and says what is wrong. When only
`run:` or `pack` changed, machines newly named under `run:` start, those no
longer named (or given another mode) stop, and the rest keep running; a changed `listen`,
`insecure` or `machines`, or a server that makes tokens, starts the lines and every machine
again (placed machines keep their places and reconnect).

The same as commands: `/apoma place|move|turn|remove|restart <machine>`, `/apoma cancel`, `/apoma reload`. Where each
machine stands is kept in `placements.yml` beside the config. A machine that connects but was
never placed is shown to nobody.

Apoma builds no blocks: the screen hangs where it is placed. Build the room round it yourself.

### placements.yml

`/apoma` writes this file; you don't need to edit it. To do it by hand, stop the server first: it is
read only at the start, and `/apoma` writes it whole. A mistake in it keeps Apoma from starting.

```yaml
machines:
  hello:              # the machine's name
    world: world      # on Fabric and NeoForge: minecraft:overworld
    x: 10             # the block its script's own places are counted from
    y: 64
    z: -3
    turn: 0           # which way it faces: 0 south, 1 west, 2 north, 3 east
```

## Minestom

Minestom has no plugins: Apoma is a library your server calls.

```java
MinestomApoma apoma = new MinestomApoma(Map.of("hall", instance), new Placements());
apoma.listen("127.0.0.1:7700", null, false);
apoma.stage().place("hello", new Basis("hall", 10, 41, -12, 0));
```

Your code can start machines as the plugins do (`run:` [above](#starting-machines)):
`Launcher.start(new Launcher.Settings(compositors, "auto", machines), new Launcher.Where(...))`,
and `close()` it when the server stops.

`worlds`: the instances machines may stand in, by name. No commands, no chat: placing is your code's (`stage().place`). Start the
server with `-Dminestom.new-socket-write-lock=true`, so maps go out as they are made.

## Velocity

Behind a Velocity proxy every map passes through it. The Velocity plugin forwards a machine's
maps to players as the server compressed them, instead of unpacking and packing each again
(much less processor). It needs the Apoma plugin on the servers behind it, and the player and
server on the same Minecraft version (else Velocity handles the maps as usual).

## The licence check

Apoma's compositor and `apoma-run` ask BuiltByBit, where you bought it, whether your copy may still be used: when a
machine starts, and once a day while it runs. They send only the code that BuiltByBit wrote into your
download, over HTTPS to `api.builtbybit.com`, which sees your server's IP address as any website does.
Nothing about your server, players or machines is sent.

- **Your server needs to reach `api.builtbybit.com`** (port 443), and so do containers you run the
  compositor in yourself. A machine starts once BuiltByBit has answered, usually at once. Without
  an answer it waits, asking every 10 seconds; after 10 minutes it gives up and is started again a little
  later. A machine that runs stops only when BuiltByBit hasn't been reached for a day.
- **If the answer is no** (a refund, for example), the machines stop, or don't start, and `/apoma` says why. Your
  Minecraft server is never touched.
- **Use the zip from your own BuiltByBit account.** Every download has a code of its own; a copy without
  one doesn't start.
