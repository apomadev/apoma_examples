# Apps on Apoma: picture, sound, input

The compositor is a small desktop for one app: a Wayland display, Xwayland for X11 apps, a
PipeWire sound server, a keyboard, a pointer and touch. The app sees an ordinary Linux desktop with no
GPU. This page is what it offers, how each kind of app reaches it, and what to do when one
doesn't show or stays silent. The script side is in [docs/scripting.md](scripting.md#windows-the-apps-windows).

## What the app is given

| Variable | Value |
|---|---|
| `WAYLAND_DISPLAY` | the compositor's display (`wayland-5`) |
| `XDG_RUNTIME_DIR` | the machine's runtime folder (`$TMPDIR/apoma-<pid>`; with `--app-uid`, its `app/`) |
| `DISPLAY` | Xwayland's display, when it runs (below) |
| `PULSE_SERVER` | the sound server's Pulse socket |
| `PIPEWIRE_RUNTIME_DIR` | where its native PipeWire socket is (with `--app-uid` only; otherwise `XDG_RUNTIME_DIR` says it) |

And whatever the script passes to `machine.run(argv, env)`. When the compositor runs directly,
on a computer with a desktop session, the session's own display, sound and bus never reach the
app (`DISPLAY`, `WAYLAND_DISPLAY`, `XAUTHORITY`, `DBUS_SESSION_BUS_ADDRESS`, `PULSE_SERVER`,
`PIPEWIRE_REMOTE`, `XDG_SESSION_*` and the like are taken out), so it can't open a window on your
desktop instead. The app's other variables are the compositor's: in direct mode, your `HOME`.
Give it a folder of its own (`HOME = system.temp()`), or it shares your settings and profiles.

## Picture: Wayland first

Wayland apps draw straight into the compositor. There is **no GPU**: no `linux-dmabuf`, so every
app draws in software into shared memory (`wl_shm`). OpenGL works through Mesa's software
renderer (llvmpipe; Debian `libgl1-mesa-dri libegl1`), slower than a GPU but fine for a few maps.

| App or toolkit | How it uses Wayland here |
|---|---|
| GTK 3, GTK 4 | by default (`GDK_BACKEND=wayland` to be sure) |
| Qt 5, Qt 6 | `QT_QPA_PLATFORM=wayland` and the Wayland plugin (Debian `qt6-wayland`, `qtwayland5`) |
| SDL 2 | `SDL_VIDEODRIVER=wayland` (else it tries X11) |
| SDL 3 | by default |
| Chromium, Chrome, Electron | `--ozone-platform=wayland --disable-gpu`; as root also `--no-sandbox` |
| Firefox | by default since 121 (older: `MOZ_ENABLE_WAYLAND=1`) |
| mpv | `--vo=wlshm` (its GPU outputs need a GPU) |
| ffplay | through SDL 2: `SDL_VIDEODRIVER=wayland` |
| foot, weston-terminal | by default |

Apps draw no title bar or borders. The first window fills the screen unless the script places
it (`windows.on_open`); `w:fit(w, h)` scales one that insists on its own size.

### X11 apps: Xwayland

With `x11: yes` in the machine's [header](scripting.md#the-header-the-machines-container) (by hand: the
compositor's `--x11`) and Xwayland on the computer or in the image (Debian, Ubuntu
`xwayland`; Arch `xorg-xwayland`), version 23.1 or newer (Debian 12's is older: X11 apps don't show
there directly, in Docker they do), the compositor starts Xwayland, is its window manager, and
gives the app `DISPLAY`. X11 windows are placed, fitted, clicked and closed like Wayland ones,
and copies go between both. Use it for apps with no Wayland at all (Wine, older SDL 1.2 games,
xterm); a Wayland app is faster and sharper.

Xwayland runs without GL acceleration (`-shm`: there is no GPU), so it needs no `libegl1`. Old
X apps draw their text with X's own core fonts, which an image doesn't have unless it installs
them: "Unable to create font set", or the app ends at once (Debian `xfonts-base`).
An X11 app picks its own window size: `w:fit` scales it to the screen.

## Sound: PipeWire

The compositor runs its own PipeWire (stereo, 16-bit, 48 kHz) and links every app's stream to
its sink: what plays becomes Minecraft's sounds, or the sound pack's. There is no sound card. An
app reaches it in any of these ways:

| The app speaks | It needs | For example |
|---|---|---|
| PulseAudio | `libpulse` (Debian `libpulse0`) | `mpv --ao=pulse`, `SDL_AUDIODRIVER=pulseaudio`, Chromium, Firefox |
| PipeWire | its client modules (Debian `libpipewire-0.3-modules`) | `mpv --ao=pipewire`, `pw-play`, SDL 3 |
| ALSA | PipeWire's ALSA plugin (Debian, Arch `pipewire-alsa`) | `aplay`, older games |
| JACK | PipeWire's JACK (Debian `pipewire-jack`, run with `pw-jack`) | audio tools |

Pulse is the safest choice in an image: one small library, and almost every player and toolkit
speaks it. "Failed to load cookie file" from a Pulse app is harmless (there is none to load).
In direct mode the app uses this computer's libraries, so a desktop with PipeWire already has
all four.

The compositor's log says when a stream reaches it: `audio: mpv (node 27) FL linked to the sink`.
No such line: the app found no sound server (below).

## Input

What a script sends goes to the app as a real keyboard, mouse or touchscreen would:

- **Keys** (`keys.*`, basic): XKB key names (`lctrl`, `space`, `a`), a US keyboard layout.
- **Text** (`text`): `text.type` puts any text, any language, into the app's text field through
  `text-input-v3`. GTK 4, Qt and foot use it by default; GTK 3 with `GTK_IM_MODULE=wayland`;
  Chromium with `--enable-wayland-ime --wayland-text-input-version=3`. An app with no text field
  asking gets plain ASCII key presses instead; so do Qt apps with Qt 6.4 (Debian 12, Ubuntu 24.04; Qt 6.8
  has it).
- **Pointer** (`pointer`): moves, buttons, the wheel, relative motion, and pointer locks for
  mouse-look games. `mouse.cursor(true)` draws the app's cursor into the picture for apps whose
  menus draw none.
- **Touch** (`touch`): ten fingers.

There are no game controllers.

## Direct mode or Docker

The same app reaches the compositor the same way in both. What differs is where it comes from:

- **Docker**: the image has what the header's `docker:` installs and nothing else. Install the
  app with what it needs from the tables above (`libpulse0`, `libgl1-mesa-dri`, `xwayland`,
  fonts: `fonts-dejavu-core`). `--no-install-recommends` keeps images small, but leaves out
  exactly these, so name them.
- **Direct**: this computer's own programs and libraries. The machine's `machine.check` says
  what's missing (`system.has("mpv")`), and a desktop computer usually has the rest.

## Checking it: the test machines

`demo.py --test` of [the demos](https://github.com/apomadev/apoma_examples) runs the test machines (its `tests/`): GTK 4, Qt 6,
X11 and every sound route, each checking its picture, input, text, clipboard and sound itself,
in Docker and directly. Their scripts and apps are working examples of everything above.

## When it doesn't work

| What you see | Why, and what to do |
|---|---|
| The log says `no window yet` | The app opened no Wayland window: it tried X11 (set its Wayland switch, above, or `x11: yes` in the header and Xwayland installed), or it failed; its own output is in the machine's log |
| An X11 app ends at once: "Unable to create font set" | X's core fonts: Debian `xfonts-base` |
| A Python GTK app: "Couldn't find foreign struct converter for 'cairo.Context'" | Debian `python3-gi-cairo` |
| The app crashes about EGL, GBM, DRI or dmabuf | It wants a GPU: `--disable-gpu` (Chromium), `--vo=wlshm` (mpv), `LIBGL_ALWAYS_SOFTWARE=1`, and Mesa's `libgl1-mesa-dri` in the image |
| Chromium exits at once in Docker | As root it needs `--no-sandbox`; it also wants `--shm-size` (Apoma's launcher gives 512m) |
| In direct mode, Chromium or Firefox opens in your desktop's browser | Single-instance apps hand over to one already running: give it its own profile (`--user-data-dir=` under `system.temp()`, Firefox `--profile` and `--no-remote`) |
| Picture, no sound | No `linked to the sink` line: install the app's sound library (table above); with ALSA, `pipewire-alsa` |
| An app wants a session bus | There is none: start it as `dbus-run-session -- app` (Debian `dbus`) |
| Boxes instead of letters | No fonts in the image: `fonts-dejavu-core`, `fonts-noto-core` |
| The window is the wrong size | Apps choose their own size: `w:fit(w, h)`, or the app's own size option |
| Exit code 3 | The machine's check said it can't run here, and why, just above in the log |
