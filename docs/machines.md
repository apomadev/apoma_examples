# Running machines

A machine is an app and its script, run by the **Apoma compositor**: it starts the app, offers
it a screen (a wall of 128 x 128 maps) and a sound card, turns its picture into maps and its sound
into Minecraft's sounds, runs the script, and dials your server's Apoma plugin. The compositor is
one program for Linux, `apoma-compositor-x86_64` or `apoma-compositor-aarch64`, in
`compositor/`. Keep `apoma-compositor-sounds` beside it: without that file there is no sound.

## The quickest way: the server starts it

Paper, Fabric and NeoForge start machines on their own computer: their folders in `machines/`
beside `config.yml`, named under `run:` ([starting machines](install.md#starting-machines)).
Restarted when they end, stopped with the server, their logs in `logs/`.

## By hand: apoma-run

`apoma-run` starts machines: it reads a machine's header, gets its image, runs the compositor and stops it
all in order. The server starts its own machines with it, and you can start machines with it yourself. It
comes twice, in `compositor/`; both do the same, with the same options:

| | `apoma-run-x86_64`, `apoma-run-aarch64` | `apoma-run.jar` |
|---|---|---|
| Runs on | Linux, the one for the processor | Windows, macOS, Linux |
| Needs | nothing | Java 21 or newer |
| Memory, for each machine a server starts | about 1 MB | about 50 MB |
| If `apoma-run` itself is killed | its machines stop too | a machine may keep running; in Docker, till it is started again |

**Which one, and when:**

| You want | Use |
|---|---|
| A server on Linux that starts its own machines | the program. The server takes it by itself when it is beside the compositor; you run nothing |
| The same on Windows or macOS | `apoma-run.jar`. The server takes it by itself too, with its own Java |
| A Linux server without the program | `apoma-run.jar`: the server takes it only when the program for its processor isn't there |
| A machine on another Linux computer than the server's (a heavy game, say) | the program, by hand: that computer needs no Java and no Minecraft server |
| The same on a Windows or macOS computer | `apoma-run.jar`, by hand, with Java 21 and Docker Desktop |
| To try a machine you are writing, without restarting it from the server | either, by hand: the program on Linux, the jar elsewhere |

On Linux, in a folder with the machines' folders (`apoma-run` here is the program for your processor):

```sh
apoma-run hello                                      # dials 127.0.0.1:7700, the plugin on this computer
apoma-run --direct hello                             # no Docker: the app from this computer
apoma-run --world wss://play.example.org:7700 --token-file hello.token hello   # another computer
apoma-run --machines ~/my-machines arcade1 arcade2   # your own folder of machines
```

On Windows and macOS, with Docker Desktop running:

```sh
java -jar path/to/compositor/apoma-run.jar hello     # the rest as above, except --direct
```

Both find the compositor beside themselves.

| Option | |
|---|---|
| `NAME...` | Folders of `--machines` (default: the current folder), each with its `machine.luau` |
| `--docker`, `--direct` | In Docker (its header's `docker:`), or the app from this computer (Linux only). Default: Docker when it answers and the header has a `docker:` |
| `--world` | The server: `host:port` on this computer (default `127.0.0.1:7700`), or `ws://` or `wss://` |
| `--token-file` | The machine's [token](install.md#tokens), for one `NAME` |
| `--insecure` | Allow `ws://` to another computer (your own network, or a TLS proxy in front) |
| `--compositor` | The compositor, or a folder with `apoma-compositor-x86_64` and `-aarch64` (default: the folder `apoma-run` is in) |
| `--logs` | Each machine's log, `NAME.log` (default `logs`) |
| `--once` | Each runs once, not started again; the exit code is its own (3: it can't run here) |

It reads the machine's header (the top of its `machine.luau`, [docs/scripting.md](scripting.md#the-header-the-machines-container)):
in Docker, its image (built from its `docker:` once, or pulled), the compositor for the image's
processor and the limits. Directly, the compositor for this
computer runs the script with whatever this computer has; the machine's check says what is
missing. A machine that ends is started again, ever more seldom; one whose check says it can't
run here is not, and when none can, it ends. Ctrl+C stops them. On Linux the
machines of `apoma-run-x86_64` and `-aarch64` stop even if it is killed.

In Docker, the container runs as root, on the host's network. For a machine that stays on
another computer, run it as a user of its own (`--app-uid`, below), and give it a token.

## Running it yourself

The compositor runs inside any Linux container (or computer) with the app:

```sh
compositor [options] /app/machine.luau
```

Everything it is told comes as options, never from its environment, so the app inherits none of
it, and a mistyped option stops it with a message. Each takes `--option value` or
`--option=value`; `compositor --help` lists them.

| Option | |
|---|---|
| `--world URL` | Where to dial: `ws://host:port/m/<name>`, the server's `listen` address and the machine's name |
| `--listen ADDR` | Instead: `address:port` to listen on, for a server that dials machines (the machine's `url` in its config) |
| `--token-file FILE` | A file holding this machine's token ([tokens](install.md#tokens)); none needed on the server's own computer |
| `--insecure` | Allow `ws://` to another computer (the network is your own, or a TLS proxy in front) |
| `--x11` | Xwayland started, for X11 apps (the header's `x11: yes`) |
| `--mode docker\|direct` | How it was started, for the script's check (`system.mode()`); not given, guessed |
| `--pack-sound none` | No sound for players who loaded the sound pack (they hear nothing from the machine, so leave the server's `pack` empty too); not given, the pack's sound |
| `--std FILE` | The standard library, `std.luau`, if not the one built in |
| `--assets DIR` | The vanilla sounds, for a compositor built without its sound bank (`/assets` by default) |
| `--library DIR` | A library several machines share (`/library` by default) |
| `--currency NAME\|SHORT\|DECIMALS` | The server's money, for scripts (`diamond ore\|ore\|8` by default) |
| `--map-level 0-9\|off` | How hard the maps are compressed (`3`); `off`: the server compresses them instead |
| `--snapshot FILE.png` | The screen written there every 10 s (seeing windows without a world) |
| `--debug-input` | Each click and finger logged with what is under it |
| `--app-uid UID` | A compositor started as root runs its apps as this user |

### With Docker Compose

Your own Compose file can run machines, with nothing of Apoma's starting them. Here the demo `doom`, on
the Minecraft server's computer (Linux), its folder with its app's files in `machines/doom`:

```yaml
services:
  doom:
    image: alpine:3.22
    init: true
    restart: unless-stopped
    network_mode: host          # the plugin is at 127.0.0.1:7700
    working_dir: /app
    cpus: 1
    mem_limit: 1g
    shm_size: 512m
    volumes:
      - ./compositor/apoma-compositor-x86_64:/opt/compositor:ro     # on ARM: -aarch64
      - ./compositor/apoma-compositor-sounds:/opt/apoma-compositor-sounds:ro
      - ./machines/doom:/app:ro
    entrypoint: [/opt/compositor, --mode, docker, --world, "ws://127.0.0.1:7700/m/doom", /app/machine.luau]
```

- **The header isn't read:** the image, `docker-cpus`, `docker-memory` and `x11: yes` (`--x11`) are yours
  to write here. For a `docker:` with more than a `FROM` line, put it in a `Dockerfile` and use `build:`.
- **Don't name the machine under `run:`** in `config.yml`, or the server starts it too.
- **The sound file goes beside the compositor** in the container, under its own name, as above.
- **The compositor must be executable:** `chmod +x compositor/apoma-compositor-*`.
- **On another network or computer:** the server's `listen`, a [token](install.md#tokens)
  (`--token-file`) and `--insecure` or `wss://`, as [below](#machines-on-another-computer).

The app gets `WAYLAND_DISPLAY`, `XDG_RUNTIME_DIR` and `PULSE_SERVER`: any Wayland app, any X11
app through Xwayland, and anything that plays sound through PulseAudio or PipeWire works. An app
that talks PipeWire itself needs PipeWire's client modules in its image (Debian:
`libpipewire-0.3-modules`, which `--no-install-recommends` leaves out); PulseAudio needs nothing more.
`--shm-size 512m` (or more) is needed for browsers. The app's keyboard layout is built in: any
image works as it is.

## Apps

What the compositor offers an app (Wayland, Xwayland, PipeWire and Pulse, keys, pointer, touch),
what each toolkit needs to use it, and what to do when one doesn't show or stays silent:
[apps](apps.md).

## Sound

Players hear the machine's sound as Minecraft's own sounds, picked and played to sound like the
app, with no resource pack. A server may also offer an optional pack for
[better sound](install.md#better-sound).

## Machines on another computer

Run the compositor wherever the app runs best (a computer with a graphics card, another
datacenter). The server then needs `listen` on an address that computer can reach, the machine
and its token under `machines` in its config, and, since `ws://` is not encrypted, either `insecure: true` on a
network of your own (a VPN, a private network) or a TLS proxy in front of the server's port. The
machine gets the token in a file (`--token-file`).

For a server nothing outside can reach, the other way round: the machine listens
(`--listen`), and the server dials it (the machine's `url` in its config, `wss://` through
a TLS proxy, with the machine's token).

## Only machines you trust

A machine may do everything the [API](scripting.md#the-api) offers: there is nothing to allow first.
To players near it, it can show text and dialogs of its own and send chat lines; run directly, its
app is a program on your computer like any other. So read a machine's script before you run one
somebody else wrote, as you would a plugin. It can take a player's money only where the server's own
code gives machines a way to (on Minestom).
