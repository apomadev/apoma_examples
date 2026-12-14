# doom

The game comes with this example, so there is nothing to install: `doom-x86_64` and `doom-aarch64`
are Chocolate Doom as one static program each, for any Linux; `freedoom1.wad` has the levels.

| In this folder | From | Licence |
|---|---|---|
| `doom-x86_64`, `doom-aarch64` | [Chocolate Doom](https://github.com/chocolate-doom/chocolate-doom) 3.1.1 | GPL-2.0 (`LICENSE-GPL-2.0.md`) |
| built into them | [SDL](https://github.com/libsdl-org/SDL) 2.32.10 (changed: it draws a window through Wayland's shared memory, without OpenGL) and [SDL_mixer](https://github.com/libsdl-org/SDL_mixer) 2.8.2 | zlib |
| | [PulseAudio](https://www.freedesktop.org/wiki/Software/PulseAudio/)'s client library 17.0 | LGPL-2.1 |
| | [Wayland](https://gitlab.freedesktop.org/wayland/wayland) 1.23.1, [libxkbcommon](https://github.com/xkbcommon/libxkbcommon), [libffi](https://github.com/libffi/libffi), [musl](https://musl.libc.org) | MIT |
| `freedoom1.wad` | [Freedoom](https://github.com/freedoom/freedoom) 0.13.0 | BSD-3-Clause (`LICENSE-freedoom.txt`) |

Chocolate Doom runs as a program of its own, which Apoma starts. Other WAD files work too: put
one here and change its name in `machine.luau`.
