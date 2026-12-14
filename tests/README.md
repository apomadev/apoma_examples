# Test machines

Not a showcase: machines that check the compositor gives apps what `docs/apps.md`
says, each checking itself, with no server or player needed.

```sh
export APOMA_COMPOSITOR=/path/to/a/folder/of/compositors   # or the binary
cd examples
python3 demo.py --test                            # every test, in Docker and directly
python3 demo.py --test --mode docker --only gtk   # one mode, some tests
```

| Test | What it checks |
|---|---|
| `gtk` | A GTK 4 app on Wayland: its window's title and app_id, its picture, mouse buttons and a finger at the right pixel, a key, text in any language (text-input-v3), the clipboard both ways, a popup and a second window |
| `qt` | The same for a Qt 6 app |
| `x11` | An X11 app through Xwayland (`xev`): its window, its picture, mouse buttons at the right pixel, a key, text as key presses, the clipboard between X11 and the script (`xclip`) |
| `sound` | A beep through native PipeWire (`pw-play`), ALSA (`aplay`, through `pipewire-alsa`) and PulseAudio (`paplay`): each stream reaches the compositor's sink |

All four share one image (their `docker:` is the same: Docker builds it once). Directly, they
use what this computer has: a missing app makes its test SKIP, never FAIL.

## How a test works

The script drives its app (keys, mouse, text, the clipboard, lines on the app's stdin) and reads
what the app says back on stdout (`machine.on_line`), and its picture (`screen.on_frame`). It
logs `TEST PASS`, `TEST FAIL` or `TEST SKIP` for each check, then `TEST DONE`. What only the
compositor sees, it asks for with `TEST NEED <regex>`: a line the log must have (the sound
streams). Each runs by the plugin's jar alone (`--once`, "By hand" in `docs/machines.md`),
and `demo.py --test` reads the log: a test passes with no `TEST FAIL` and every `TEST NEED`
found; it gives up on one 90 s after it runs (`APOMA_TEST_TIMEOUT`).

The harness at the top of each script (between its `---- the test harness` lines) is
[harness.luau](harness.luau), copied in: change that, then every copy.
