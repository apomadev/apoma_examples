#!/usr/bin/env python3
"""The examples' demo: a Minecraft server with every example machine in a row, made from nothing
each time it starts.

    python3 demo.py [paper|fabric|neoforge] [--mc GROUP] [--release R] [--only NAME]...
              [--off NAME]... [--machines DIR] [--mode auto|docker|direct] [--port 25565]
              [--op NAME] [--offline] [--eula] [--plain]
    python3 demo.py --test [--mode docker|direct] [--only NAME]...

It fetches the server (Paper with PacketEvents, Fabric with Fabric API, NeoForge), adds
Apoma's plugin or mod from ../jars, makes
a fresh flat world (no structures, no mobs, peaceful), places each example side by side in an
arcade at night (arcade(): a wall of its own blocks behind each, its screen and two blocks round
it, a pillar to the next) with the blocks its script asks for (place.fill), and the server starts
every machine (config.yml run:). The quiet ones are seen from further away than their scripts say
(QUIET). --plain: plain walls by day, and the scripts as they are. Ctrl+C stops it all. Nothing is kept but the downloads: the next start is the same again.

--test runs the test machines (tests/) instead, with no server: each started by apoma-run
alone (docs/machines.md), in Docker and directly (or the one --mode), until its "TEST
DONE" (or APOMA_TEST_TIMEOUT seconds once it runs; default 90). A test passes with no "TEST FAIL"
and every "TEST NEED <regex>" found in its log; skipped when it can't run here or skipped
everything. The exit code: 1 if any failed.

Needs: Python 3.9 or newer, Java 25 and Docker. The compositor: ../compositor, or APOMA_COMPOSITOR (the binary,
or a folder of apoma-compositor-<processor>).
--mc: the group of Minecraft versions (docs/versions.md; default the newest that isn't experimental), --release: a
release of it (default the group's newest: Paper has none for plain 26.1). --only: only these
machines; --off: placed (their walls and blocks built) but not started, to save the computer's
memory; --machines: a folder of machines to use instead of the examples; --mode: how the
server starts them (auto: Docker if it answers; direct: the apps from this computer, Linux only).
The server is in test-server/ beside this file (APOMA_DEMO_DIR: elsewhere), a folder for each host
and release, for you to look at: every start here writes its settings, machines and world again.
Downloads are kept in its downloads/, checked against their checksums.
--eula: you accept Minecraft's EULA (https://aka.ms/MinecraftEULA), needed once.
--offline: anyone may join under any name (tests with bots); otherwise players sign in as usual.

The optional sound pack (the machines' better sound; players may decline it) is offered to everyone
who joins, from Apoma's address, as every server's default config does.
"""

import argparse
import hashlib
import json
import math
import os
import platform
import re
import shutil
import signal
import subprocess
import sys
import tempfile
import threading
import time
import uuid
import urllib.parse
import urllib.request

sys.dont_write_bytecode = True  # no __pycache__ left in the examples' folder

HERE = os.path.dirname(os.path.abspath(__file__))
PUBLIC = os.path.dirname(HERE)
JARS = os.path.join(PUBLIC, "jars")


def about():
    """Apoma's version, the Minecraft versions it runs on and its sound pack: Apoma's download has them
    in apoma.json and its jars in jars/; the source has a file for each, and builds the jars."""
    def read(*path):
        with open(os.path.join(*path), encoding="utf-8") as f:
            return f.read()
    if os.path.isfile(os.path.join(PUBLIC, "apoma.json")):
        return True, json.loads(read(PUBLIC, "apoma.json"))
    if not os.path.isfile(os.path.join(PUBLIC, "versions.json")):
        sys.exit(f"demo: Apoma isn't here. Put this whole folder ({os.path.basename(HERE)}) inside Apoma's own, beside "
                 "its jars and compositor folders, and start it there.")
    return False, {"version": read(PUBLIC, "VERSION").strip(), "versions": json.loads(read(PUBLIC, "versions.json")),
                   "pack": json.loads(read(PUBLIC, "pack.json"))}


RELEASED, ABOUT = about()
VERSIONS = ABOUT["versions"]
PACK = ABOUT["pack"]  # the sound pack offered: its url and sha1
MC = None      # the release the server runs (main: --release, else the group's newest)
GROUP = None   # its group (--mc)
MACHINES = HERE  # where the machines are (--machines)
UA = "apoma-demo/1.0"
ORDER = ["hello", "tictactoe", "2048", "doom", "browser", "chess", "kolibri", "movies", "glaciers", "whiteboard", "jukebox", "notepad", "tv", "sega", "minecraft"]
# no sound of their own, so the arcade shows them from further away: who is in a machine's view box
# sees it and hears it, and several heard at once would be noise
QUIET = {"hello", "tictactoe", "2048", "browser", "chess", "kolibri", "whiteboard", "notepad"}
FAR = 24   # blocks to each side of their own view box, and in front of the wall
# the arcade's wall behind each; another machine's: OTHERS in turn
THEMES = {"hello": "polished_tuff", "tictactoe": "purpur_block", "2048": "smooth_sandstone", "doom": "polished_blackstone_bricks",
          "browser": "smooth_quartz", "chess": "dark_oak_planks", "kolibri": "prismarine_bricks", "movies": "deepslate_tiles",
          "glaciers": "packed_ice", "whiteboard": "birch_planks", "jukebox": "mangrove_planks", "notepad": "waxed_cut_copper",
          "tv": "polished_andesite", "sega": "blue_terracotta", "minecraft": "mossy_stone_bricks"}
OTHERS = ["polished_tuff", "smooth_sandstone", "deepslate_tiles", "birch_planks"]
COOL = {"browser", "kolibri", "glaciers", "hello", "tv"}   # their lamps are whiter
DEFAULT_VIEW = (-4.0, -4.0, -4.0, 20.0, 12.0, 20.0)
WALL_MARGIN = 2  # blocks of wall round each screen
Y, Z = -60, -3
WALLS = ["gray_concrete", "light_gray_concrete"]
FLAT = json.dumps({"layers": [{"block": "minecraft:bedrock", "height": 1}, {"block": "minecraft:dirt", "height": 2},
                              {"block": "minecraft:grass_block", "height": 1}], "biome": "minecraft:the_void"})
NUM = r"(-?[\d.]+)"
BOX = r"\{x = " + NUM + r", y = " + NUM + r", z = " + NUM + r"\}"


def log(*a):
    print("demo:", *a, flush=True)


def fetch_json(url):
    with urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": UA}), timeout=60) as r:
        return json.load(r)


def download(url, path, algo=None, digest=None):
    """url to path once: kept, unless its checksum (when known) doesn't match."""
    if os.path.exists(path) and (not digest or hashlib.new(algo, open(path, "rb").read()).hexdigest() == digest):
        return path
    log("downloading", os.path.basename(path))
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": UA}), timeout=300) as r:
        data = r.read()
    if digest and hashlib.new(algo, data).hexdigest() != digest:
        sys.exit(f"demo: {url}: the checksum doesn't match")
    with open(path + ".part", "wb") as f:
        f.write(data)
    os.replace(path + ".part", path)
    return path


def modrinth(project, loader, cache):
    q = urllib.parse.urlencode({"loaders": json.dumps([loader]), "game_versions": json.dumps([MC])})
    versions = fetch_json(f"https://api.modrinth.com/v2/project/{project}/version?{q}")
    if not versions:
        sys.exit(f"demo: no {project} for {loader} {MC} on Modrinth")
    f = next((f for f in versions[0]["files"] if f.get("primary")), versions[0]["files"][0])
    return download(f["url"], os.path.join(cache, f["filename"]), "sha512", f["hashes"]["sha512"])


WINDOWS = os.name == "nt"
LINUX = sys.platform.startswith("linux")


def gradle(folder):
    """The command that builds a folder of this repository: its one Gradle wrapper, as this system
    runs it."""
    return [os.path.join(PUBLIC, "gradlew.bat" if WINDOWS else "gradlew"), "-p", os.path.join(PUBLIC, folder)]


def our_jar(host):
    """The plugin or mod from this repository, built for the group (Paper: one jar for all)."""
    folder = {"paper": "spigot", "fabric": "fabric", "neoforge": "neoforge"}[host]
    libs = JARS if RELEASED else os.path.join(PUBLIC, folder, "build", "libs")
    if not RELEASED:
        log("building the", folder, "jar for", GROUP)
        subprocess.run([*gradle(folder), "-q", "--console=plain", "assemble", *([] if host == "paper" else [f"-Papoma_mc={GROUP}"])], cwd=os.path.join(PUBLIC, folder), check=True)
    version = ABOUT["version"]
    want = f"apoma-spigot-{version}.jar" if host == "paper" else f"apoma-{host}-{version}+mc{GROUP}.jar"
    return os.path.join(libs, want)


# ------------------------------------------------------------------ the examples and their places

def offline_uuid(name):
    """The id an offline-mode server gives a name (as vanilla: a v3 UUID of "OfflinePlayer:" + name)."""
    h = bytearray(hashlib.md5(("OfflinePlayer:" + name).encode()).digest())
    h[6] = h[6] & 0x0F | 0x30
    h[8] = h[8] & 0x3F | 0x80
    return uuid.UUID(bytes=bytes(h))


def examples():
    names = [n for n in os.listdir(MACHINES) if os.path.isfile(os.path.join(MACHINES, n, "machine.luau"))]
    return [n for n in ORDER if n in names] + sorted(n for n in names if n not in ORDER)


def read_machine(name):
    s = open(os.path.join(MACHINES, name, "machine.luau"), encoding="utf-8").read()
    v = re.search(r"place\.view\(" + BOX + r", " + BOX + r"\)", s)
    view = tuple(float(x) for x in v.groups()) if v else DEFAULT_VIEW
    fills = [(tuple(float(x) for x in m.groups()[:6]), m.group(7))
             for m in re.finditer(r"place\.fill\(" + BOX + r", " + BOX + r', "([a-z_]+)"\)', s)]
    return {"name": name, "view": view, "fills": fills, "wall": wall(s)}


def wall(s):
    """The wall behind the machine's screen (place.screen and machine.screen, or the first upright
    screens.add): WALL_MARGIN blocks of it on each side and above, as (first x, past the last x,
    the height); None: no screen found (the wall follows the view)."""
    at = re.search(r"place\.screen\(" + BOX + r"\)", s)
    size = re.search(r"machine\.screen\((\d+), *(\d+)\)", s)
    screen = (float(at.group(1)), float(at.group(2)), int(size.group(1)), int(size.group(2))) if at and size else None
    if not screen:
        for a in re.finditer(r'screens\.add\("[^"]+", \{([^\n]*)\}\)', s):
            body = a.group(1)
            at, maps = re.search(r"at = " + BOX, body), re.search(r"maps = \{(\d+), (\d+)\}", body)
            if 'facing = "up"' not in body and at and maps:
                screen = (float(at.group(1)), float(at.group(2)), int(maps.group(1)), int(maps.group(2)))
                break
    if not screen:
        return None
    x, y, w, h = screen
    return math.floor(x) - WALL_MARGIN, math.ceil(x + w) + WALL_MARGIN, math.ceil(y + h) + WALL_MARGIN


def layout(machines):
    """Side by side along x, a block between one wall and the next; a wall behind each (the plot's
    z 0, where the examples' screens hang): its screen and WALL_MARGIN blocks round it (a machine
    without a plain screen: as wide as its view); the boxes their scripts fill."""
    x, blocks = 0.0, []
    for i, m in enumerate(machines):
        v = m["view"]
        if m["wall"]:
            left, right, height = m["wall"]
        else:
            left, right, height = math.floor(v[0]), math.ceil(v[3]), max(4, min(int(v[4]), 8))
        o = math.ceil(x - left)
        m["origin"] = o
        m["span"] = (o + left, o + right - 1)
        blocks.append((o + left, Y, Z, o + right - 1, Y + height - 1, Z, WALLS[i % 2]))
        for (a, b), block in [((f[0][:3], f[0][3:]), f[1]) for f in m["fills"]]:
            blocks.append((o + int(a[0]), Y + int(a[1]), Z + int(a[2]), o + int(b[0]), Y + int(b[1]), Z + int(b[2]), block))
        x = o + right + 1
    return blocks, x


def arcade(machines):
    """layout()'s walls as an arcade: one height for all, each in its own blocks with lamps above,
    pillars with lanterns and plants between, a dark floor with a strip of light along the wall."""
    plots, end = layout(machines)
    walls = [b for b in plots if b[6] in WALLS and b[2] == b[5] == Z]
    fills = [b for b in plots if b not in walls]
    top = max(b[4] for b in walls) + 1   # the lamps' row
    first, last = min(b[0] for b in walls) - 1, max(b[3] for b in walls) + 1
    blocks = [(first - 3, Y - 1, Z - 1, last + 3, Y - 1, Z + 17, "polished_deepslate"),
              (first - 3, Y - 1, Z + 1, last + 3, Y - 1, Z + 1, "ochre_froglight"),
              (first - 3, Y - 1, Z + 12, last + 3, Y - 1, Z + 12, "waxed_cut_copper"),
              (first - 3, Y, Z - 1, last + 3, top + 1, Z - 1, "deepslate_bricks"),
              (first - 3, top + 1, Z, last + 3, top + 1, Z, "deepslate_brick_slab")]
    for i, (m, w) in enumerate(zip(machines, walls)):
        blocks.append((w[0], Y, Z, w[3], top - 1, Z, THEMES.get(m["name"], OTHERS[i % len(OTHERS)])))
        blocks.append((w[0], top, Z, w[3], top, Z, "pearlescent_froglight" if m["name"] in COOL else "ochre_froglight"))
    for x in [first] + [w[3] + 1 for w in walls]:
        blocks += [(x, Y, Z, x, top, Z, "stripped_dark_oak_log"),
                   (x, top - 1, Z + 1, x, top - 1, Z + 1, "dark_oak_fence[north=true]"),
                   (x, top - 2, Z + 1, x, top - 2, Z + 1, "lantern[hanging=true]"),
                   (x, Y - 1, Z + 1, x, Y - 1, Z + 1, "moss_block"),
                   (x, Y, Z + 1, x, Y, Z + 1, "flowering_azalea_leaves[persistent=true]")]
    blocks += [(x, Y + 4, Z + 4, x, Y + 4, Z + 4, "light[level=13]") for x in range(first, last + 1, 4)]
    return blocks + fills, end


def seen_from_afar(script):
    """A machine's script with its view box FAR wider and as deep (the arcade's QUIET ones)."""
    def wider(m):
        x0, y0, z0, x1, y1, z1 = (float(v) for v in m.groups())
        return (f"place.view({{x = {x0 - FAR:g}, y = {y0:g}, z = {z0:g}}}, {{x = {x1 + FAR:g}, y = {y1 + 4:g}, z = {FAR}}})"
                "   -- wider than the example's: demo.py's arcade")
    return re.sub(r"place\.view\(" + BOX + ", " + BOX + r"\)[^\n]*", wider, script, count=1)


def with_app(name, folder):
    """The app a machine's app.txt names, out of apps/, beside its script."""
    txt = os.path.join(MACHINES, name, "app.txt")
    if not os.path.isfile(txt):
        return
    with open(txt, encoding="utf-8") as f:
        app = f.read().strip()
    src = os.path.join(MACHINES, "apps", app)
    if not os.path.isdir(src):
        sys.exit(f"demo: {name} needs its app: {src} isn't there")
    shutil.copytree(src, folder, dirs_exist_ok=True)


# ------------------------------------------------------------------ the servers

def properties(folder, port, online):
    p = os.path.join(folder, "server.properties")
    have = {}
    if os.path.exists(p):
        for line in open(p, encoding="utf-8"):
            if "=" in line and not line.startswith("#"):
                k, v = line.rstrip("\n").split("=", 1)
                have[k] = v
    have.update({"server-port": str(port), "online-mode": "true" if online else "false",
                 "level-type": "minecraft\\:flat", "generator-settings": FLAT.replace(":", "\\:"),
                 "generate-structures": "false", "difficulty": "peaceful", "gamemode": "creative",
                 "spawn-protection": "0", "motd": "Apoma examples", "level-name": "world",
                 "white-list": "false"})
    with open(p, "w", encoding="utf-8") as f:
        for k, v in have.items():
            f.write(f"{k}={v}\n")


def compositors(given):
    """APOMA_COMPOSITOR (a binary, or a folder of apoma-compositor-<processor>): by processor."""
    if os.path.isdir(given):
        found = {a: os.path.join(given, "apoma-compositor-" + a) for a in ("x86_64", "aarch64")}
        found = {a: p for a, p in found.items() if os.path.isfile(p)}
        for p in found.values():
            if not os.access(p, os.X_OK):   # some zips don't say that it is a program
                os.chmod(p, 0o755)
        return found
    with open(given, "rb") as f:
        head = f.read(20)
    arch = {0x3e: "x86_64", 0xb7: "aarch64"}.get(head[18] if head[:4] == b"\x7fELF" else 0)
    return {arch: given} if arch else {}


def apoma_run(compositor):
    """What starts machines, beside the compositors, as the server picks it: Linux's program, else the jar."""
    beside = compositor if os.path.isdir(compositor) else os.path.dirname(compositor)
    arch = {"amd64": "x86_64", "arm64": "aarch64"}.get(platform.machine().lower(), platform.machine().lower())
    program = os.path.join(beside, "apoma-run-" + arch)
    if LINUX and os.path.isfile(program):
        if not os.access(program, os.X_OK):
            os.chmod(program, 0o755)
        return [program]
    jar = os.path.join(beside, "apoma-run.jar")
    return ["java", "-jar", jar] if os.path.isfile(jar) else None


def config(folder, machines, compositor, mode, off):
    """Apoma's config.yml, and the machines it starts itself (run:) copied into its machines/."""
    os.makedirs(folder, exist_ok=True)
    ours = os.path.join(folder, "machines")
    shutil.rmtree(ours, ignore_errors=True)
    for m in machines:
        shutil.copytree(os.path.join(MACHINES, m["name"]), os.path.join(ours, m["name"]))
        with_app(m["name"], os.path.join(ours, m["name"]))
        if not PLAIN and m["name"] in QUIET:
            script = os.path.join(ours, m["name"], "machine.luau")
            with open(script, encoding="utf-8") as f:
                text = seen_from_afar(f.read())
            with open(script, "w", encoding="utf-8", newline="\n") as f:
                f.write(text)
    paths = "".join(f"    {a}: {json.dumps(p)}\n" for a, p in compositors(compositor).items()) or "    {}\n"
    with open(os.path.join(folder, "config.yml"), "w", encoding="utf-8") as f:
        f.write("listen: 127.0.0.1:7700\ninsecure: false\nmachines: {}\n"
                f"run:\n  compositor:\n{paths}  mode: {mode}\n"
                f"  machines: [{', '.join(m['name'] for m in machines if m['name'] not in off)}]\n"
                f"pack:\n  url: {json.dumps(PACK['url'])}\n  fullscreen: {json.dumps(PACK.get('fullscreen', False))}\n"
                f"  sha1: {json.dumps(PACK['sha1'])}\n")


def plain(v):
    """A YAML value, quoted only where YAML would read something else (2048, on)."""
    word = isinstance(v, str) and re.fullmatch(r"[A-Za-z][\w:-]*[\w]", v) and v.lower() not in ("yes", "no", "on", "off", "true", "false", "null")
    return v if word else json.dumps(v)


def prepare(host, folder, cache, port, online, placements, blocks, spawn, machines, compositor):
    """The server's files; the command that starts it; where Apoma's files go."""
    for w in ("world", "world_nether", "world_the_end"):
        shutil.rmtree(os.path.join(folder, w), ignore_errors=True)
    if host == "minestom":
        open(os.path.join(folder, "placements.yml"), "w").write(json.dumps(placements))
        with open(os.path.join(folder, "blocks.txt"), "w") as f:
            for b in blocks:
                f.write(" ".join(str(x) for x in b) + "\n")
        started = [m["name"] for m in machines if m["name"] not in OFF]
        args = [str(port), os.path.join(folder, "placements.yml"), os.path.join(folder, "blocks.txt"),
                str(spawn[0]), str(spawn[1]), "online" if online else "offline", MACHINES, os.path.join(folder, "logs-machines"),
                compositor, MODE, ",".join(started) or "-", PACK["url"], PACK["sha1"]]
        return [*gradle("minestom"), "-q", "--console=plain", "demoServer", f"-Papoma_mc={GROUP}", "--args=" + " ".join(args)], os.path.join(PUBLIC, "minestom")
    properties(folder, port, online)
    if host == "paper":
        b = fetch_json(f"https://fill.papermc.io/v3/projects/paper/versions/{MC}/builds")[0]["downloads"]["server:default"]
        jar = download(b["url"], os.path.join(cache, b["name"]), "sha256", b["checksums"]["sha256"])
        plugins = os.path.join(folder, "plugins")
        os.makedirs(plugins, exist_ok=True)
        for j in os.listdir(plugins):
            if j.endswith(".jar"):
                os.remove(os.path.join(plugins, j))
        shutil.copy(modrinth("packetevents", "paper", cache), plugins)
        shutil.copy(our_jar("paper"), os.path.join(plugins, "apoma.jar"))
        ours = os.path.join(plugins, "Apoma")
        config(ours, machines, compositor, MODE, OFF)
        command = ["java", "-Xmx2g", "-jar", shutil.copy(jar, os.path.join(folder, "server.jar")), "nogui"]
    else:
        mods = os.path.join(folder, "mods")
        shutil.rmtree(mods, ignore_errors=True)
        os.makedirs(mods)
        if host == "fabric":
            loader = fetch_json(f"https://meta.fabricmc.net/v2/versions/loader/{MC}")[0]["loader"]["version"]
            installer = fetch_json("https://meta.fabricmc.net/v2/versions/installer")[0]["version"]
            jar = download(f"https://meta.fabricmc.net/v2/versions/loader/{MC}/{loader}/{installer}/server/jar",
                           os.path.join(cache, f"fabric-server-{MC}-{loader}-{installer}.jar"))
            shutil.copy(modrinth("fabric-api", "fabric", cache), mods)
            command = ["java", "-Xmx2g", "-jar", shutil.copy(jar, os.path.join(folder, "server.jar")), "nogui"]
        else:
            meta = urllib.request.urlopen(urllib.request.Request(
                "https://maven.neoforged.net/releases/net/neoforged/neoforge/maven-metadata.xml", headers={"User-Agent": UA})).read().decode()
            # its newest for the release (a beta where there is nothing else yet: 26.1, 26.4)
            found = [v for v in re.findall(r"<version>([^<]+)</version>", meta) if v.startswith(MC + ("." if MC.count(".") == 2 else ".0."))]
            if not found:
                sys.exit(f"demo: no NeoForge for {MC}")
            version = ([v for v in found if "beta" not in v] or found)[-1]
            args = os.path.join(folder, "libraries", "net", "neoforged", "neoforge", version, "win_args.txt" if WINDOWS else "unix_args.txt")
            if not os.path.exists(args):
                inst = download(f"https://maven.neoforged.net/releases/net/neoforged/neoforge/{version}/neoforge-{version}-installer.jar",
                                os.path.join(cache, f"neoforge-{version}-installer.jar"))
                log("installing NeoForge", version, "(once)")
                subprocess.run(["java", "-jar", inst, "--install-server", folder], cwd=folder, check=True, stdout=subprocess.DEVNULL)
            command = ["java", "-Xmx2g", "@" + args, "nogui"]
        shutil.copy(our_jar(host), os.path.join(mods, "apoma.jar"))
        ours = os.path.join(folder, "config", "apoma")
        config(ours, machines, compositor, MODE, OFF)
    with open(os.path.join(ours, "placements.yml"), "w", encoding="utf-8") as f:   # as /apoma writes it
        f.write("machines:\n")
        for name, at in placements["machines"].items():
            f.write(f"  {plain(name)}:\n" + "".join(f"    {k}: {plain(v)}\n" for k, v in at.items()))
    return command, folder


# ------------------------------------------------------------------ running it

def main():
    a = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    a.add_argument("host", nargs="?", default="paper", choices=["paper", "fabric", "neoforge"] + ([] if RELEASED else ["minestom"]))
    a.add_argument("--port", type=int, default=25565)
    a.add_argument("--op", action="append", default=[], help="a player to make an operator (not on Minestom)")
    a.add_argument("--offline", action="store_true")
    a.add_argument("--eula", action="store_true")
    a.add_argument("--mc", choices=[*VERSIONS["paper"]["groups"], *VERSIONS["groups"]], default=VERSIONS["default"], help="the group of Minecraft versions (1.21.x: paper only)")
    a.add_argument("--release", help="a release of the group (default its newest)")
    a.add_argument("--only", action="append", default=[], help="only this machine (again for more)")
    a.add_argument("--off", action="append", default=[], help="placed, but not started (again for more)")
    a.add_argument("--machines", help="a folder of machines instead of the examples")
    a.add_argument("--mode", choices=["auto", "docker", "direct"], default="auto", help="how the server starts them; --test: the one mode")
    a.add_argument("--plain", action="store_true", help="plain walls by day in place of the arcade, every script as it is")
    a.add_argument("--test", action="store_true", help="the test machines, with no server")
    o = a.parse_args()
    global MC, GROUP, MACHINES, MODE, OFF, PLAIN
    MODE = o.mode
    if MODE == "direct" and not LINUX:
        sys.exit("demo: --mode direct runs the compositor here, and it is a Linux program: on "
                 "macOS and Windows machines run in Docker (Docker Desktop), --mode docker or auto")
    OFF = set(o.off)
    PLAIN = o.plain or o.host == "minestom"   # (its server reads plain blocks only)
    GROUP = o.mc
    older = VERSIONS["paper"]["groups"]
    if GROUP in older and o.host != "paper":
        sys.exit(f"demo: {GROUP} is for paper only")
    releases = (older | VERSIONS["groups"])[GROUP]["releases"]
    MC = o.release or releases[-1]
    if MC not in releases:
        sys.exit(f"demo: {MC} isn't in the group {GROUP} ({', '.join(releases)})")
    if o.machines:
        MACHINES = os.path.abspath(o.machines)
    given = os.environ.get("APOMA_COMPOSITOR") or (os.path.join(PUBLIC, "compositor") if RELEASED else "")
    compositor = os.path.abspath(given)
    if not given or not compositors(compositor):
        sys.exit("demo: set APOMA_COMPOSITOR to the compositor binary, or a folder of apoma-compositor-<processor>")
    if o.test:
        sys.exit(tests(o, compositor))
    if not shutil.which("java"):
        sys.exit("demo: java not found")
    # on Linux the machines' apps may be here instead
    if MODE == "docker" or not LINUX:
        if not shutil.which("docker"):
            sys.exit("demo: docker not found")
        if subprocess.run(["docker", "info"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL).returncode:
            sys.exit("demo: Docker doesn't answer: start Docker Desktop, wait until `docker info` works, and run this again")
    # beside this file, where its layout is easy to find; the source keeps no server in it
    home = os.path.abspath(os.path.expanduser(os.environ.get("APOMA_DEMO_DIR") or (os.path.join(HERE, "test-server") if RELEASED else "~/.cache/apoma-demo")))
    cache = os.path.join(home, "downloads")
    folder = os.path.join(home, f"{o.host}-{MC}")
    os.makedirs(folder, exist_ok=True)
    eula = os.path.join(folder, "eula.txt")
    if o.host != "minestom":
        if o.eula:
            open(eula, "w").write("eula=true\n")
        elif "eula=true" not in (open(eula).read() if os.path.exists(eula) else ""):
            sys.exit("demo: Minecraft's EULA (https://aka.ms/MinecraftEULA): run again with --eula if you accept it")

    names = examples()
    for n in o.only + o.off:
        if n not in names:
            sys.exit(f"demo: no machine {n} in {MACHINES}")
    machines = [read_machine(n) for n in names if not o.only or n in o.only]
    blocks, end = layout(machines) if PLAIN else arcade(machines)
    spawn = (round(end / 2) + 0.5, 6.5)
    world = "minecraft:overworld" if o.host in ("fabric", "neoforge") else "world"   # how each host names it
    placements = {"machines": {m["name"]: {"world": world, "x": m["origin"], "y": Y, "z": Z, "turn": 0} for m in machines}}
    command, cwd = prepare(o.host, folder, cache, o.port, not o.offline, placements, blocks, spawn, machines, compositor)
    if o.offline and o.op and o.host in ("fabric", "neoforge"):
        # offline, these servers' /op looks the name up at Mojang (a real account's id, not the
        # offline player's): written here with the offline ids instead
        json.dump([{"uuid": str(offline_uuid(n)), "name": n, "level": 4, "bypassesPlayerLimit": False} for n in o.op],
                  open(os.path.join(folder, "ops.json"), "w"), indent=1)

    def containers():
        for m in machines if shutil.which("docker") else []:
            subprocess.run(["docker", "rm", "-f", "apoma-" + m["name"].lower()], capture_output=True)

    containers()
    logs = os.path.join(folder, "logs-demo")
    os.makedirs(logs, exist_ok=True)
    log(f"starting {o.host} {MC} on port {o.port}")
    server = subprocess.Popen(command, cwd=cwd, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                              encoding="utf-8", errors="replace", bufsize=1,
                              # its own group: Ctrl+C here is the demo's, which stops it in order
                              **({"creationflags": subprocess.CREATE_NEW_PROCESS_GROUP} if WINDOWS else {"start_new_session": True}))
    ready = threading.Event()

    def read():
        with open(os.path.join(logs, "server.log"), "w", encoding="utf-8") as f:
            for line in server.stdout:
                f.write(line)
                f.flush()
                if "Done (" in line or line.startswith("Done:"):
                    ready.set()
        ready.set()

    threading.Thread(target=read, daemon=True).start()

    def say(cmd):
        server.stdin.write(cmd + "\n")
        server.stdin.flush()

    def stop():
        log("stopping")
        if server.poll() is None:
            try:
                say("stop")
                server.wait(timeout=60)
            except (OSError, subprocess.TimeoutExpired):
                kill(server)
                server.wait()
        containers()   # the server stops its machines; these only if it couldn't

    def interrupted(*_):
        raise KeyboardInterrupt

    signal.signal(signal.SIGINT, interrupted)
    signal.signal(signal.SIGTERM, interrupted)
    try:
        run(o, server, ready, say, blocks, spawn, machines, logs)
    except KeyboardInterrupt:
        pass
    finally:
        signal.signal(signal.SIGINT, signal.SIG_IGN)
        signal.signal(signal.SIGTERM, signal.SIG_IGN)
        stop()


def kill(p):
    """A process and everything it started (Minestom's: Gradle, then Java)."""
    if WINDOWS:
        subprocess.run(["taskkill", "/T", "/F", "/PID", str(p.pid)], capture_output=True)
    else:
        os.killpg(p.pid, signal.SIGKILL)


def run(o, server, ready, say, blocks, spawn, machines, logs):
    ready.wait()
    if server.poll() is not None:
        sys.exit(f"demo: the server ended; see {logs}/server.log")
    if o.host != "minestom":
        xs = [b[0] for b in blocks] + [b[3] for b in blocks]
        # the game rules' names before 1.21.11
        mobs, clock, radius = (("doMobSpawning", "doDaylightCycle", "spawnRadius") if GROUP in ("1.21.6", "1.21.7", "1.21.9")
                               else ("spawn_mobs", "advance_time", "respawn_radius"))
        facing = "180" if GROUP in ("1.21.6", "1.21.7") else "180 0"   # the wall; the command took one angle before 1.21.9
        for cmd in [f"forceload add {min(xs)} {Z - 2} {max(xs)} {Z + 18}", f"gamerule {mobs} false", f"time set {'day' if PLAIN else 13200}",
                    f"gamerule {clock} false", "weather clear", "kill @e[type=!player]",
                    f"gamerule {radius} 0", f"setworldspawn {int(spawn[0])} {Y} {int(spawn[1])} {facing}"]:
            say(cmd)
        time.sleep(2)
        for b in blocks:
            say("fill " + " ".join(str(x) for x in b))
        if not (o.offline and o.host in ("fabric", "neoforge")):   # those: ops.json, written before the start
            for name in o.op:
                say("op " + name)

    folder = os.path.dirname(logs)
    where = os.path.join(folder, {"paper": "plugins/Apoma/logs", "minestom": "logs-machines"}.get(o.host, "config/apoma/logs"))
    log(f"join localhost:{o.port}; spawn at x {spawn[0]}, z {spawn[1]}, the machines along z {Z} (facing you):")
    for m in machines:
        v = m["view"]
        log(f"  {m['name']:<10} x {m['span'][0]} to {m['span'][1]}" + ("  (off)" if m["name"] in OFF else ""))
    log(f"the server's folder, to see how it is set up: {folder}")
    log(f"the sound pack offered from {PACK['url']} (optional for players)")
    log(f"the server's log in {logs}, the machines' in {where}; they take a minute to install their apps the first time; Ctrl+C stops everything")
    while server.poll() is None:
        time.sleep(0.5)


# ------------------------------------------------------------------ the test machines

def tests(o, compositor):
    """tests/, each run once by apoma-run alone; a line a test and mode, its verdict."""
    run = apoma_run(compositor)
    if not run:
        return f"demo: no apoma-run for this computer beside {compositor}"
    if run[0] == "java" and not shutil.which("java"):
        return "demo: java not found"
    folder = os.path.join(HERE, "tests")
    names = sorted(n for n in os.listdir(folder) if os.path.isfile(os.path.join(folder, n, "machine.luau")))
    for n in o.only:
        if n not in names:
            return f"demo: no test {n} in {folder}"
    names = o.only or names
    modes = ["docker", "direct"] if o.mode == "auto" else [o.mode]
    if not LINUX and "direct" in modes:
        modes.remove("direct")
        print("direct  (all)      SKIP  Linux only (the compositor is a Linux program)", flush=True)
    logs = tempfile.mkdtemp(prefix="apoma-tests.")
    limit = int(os.environ.get("APOMA_TEST_TIMEOUT", "90"))
    bad = False
    for mode in modes:
        if mode == "docker" and subprocess.run(["docker", "info"], capture_output=True).returncode != 0:
            print("docker  (all)      SKIP  Docker doesn't answer", flush=True)
            continue
        for n in names:
            out = os.path.join(logs, f"{n}-{mode}")
            log_file = os.path.join(out, n + ".log")
            # --plugin: it stops when its stdin closes, on every system (Windows has no SIGTERM)
            p = subprocess.Popen([*run, "--plugin", "--once", "--" + mode, "--machines", folder, "--logs", out,
                                  "--world", "127.0.0.1:9", "--compositor", compositor, n], stdin=subprocess.PIPE,
                                 stdout=subprocess.DEVNULL, stderr=open(os.path.join(logs, f"{n}-{mode}.launcher.log"), "w", encoding="utf-8"))
            text = ""
            ran = 0
            try:
                while p.poll() is None:
                    text = open(log_file, encoding="utf-8", errors="replace").read() if os.path.exists(log_file) else ""
                    if re.search(r"^script: TEST DONE", text, re.M):
                        break
                    if re.search(r"^(compositor|script):", text, re.M):
                        ran += 1
                        if ran >= limit:
                            break
                    time.sleep(1)
            finally:
                if p.poll() is None:
                    p.stdin.close()
                    try:
                        p.wait(timeout=30)
                    except subprocess.TimeoutExpired:
                        p.kill()
                        p.wait()
            code = p.returncode
            text = open(log_file, encoding="utf-8", errors="replace").read() if os.path.exists(log_file) else ""
            verdict, failed = verdict_of(text, code)
            bad = bad or failed
            print(f"{mode:<7} {n:<10} {verdict}", flush=True)
    print(f"\nthe tests' logs: {logs}")
    return 1 if bad else 0


def verdict_of(text, code):
    """One test's verdict from its log and the launcher's exit code (3: it couldn't run here)."""
    lines = text.splitlines()
    done = next((l[len("script: TEST DONE "):] for l in lines if l.startswith("script: TEST DONE")), None)
    fails = ["    " + l[len("script: TEST FAIL "):] for l in lines if l.startswith("script: TEST FAIL")]
    rest = "\n".join(l for l in lines if not l.startswith("script: TEST NEED "))
    missing = ["    never in the log: " + l[len("script: TEST NEED "):] for l in lines
               if l.startswith("script: TEST NEED ") and not re.search(l[len("script: TEST NEED "):], rest, re.M)]
    if code == 3 and done is None:
        why = next((l for l in lines if "can't run here" in l), "its check said no")
        return "SKIP  " + re.sub(r"^compositor: ", "", why), False
    if done is None:
        return f"FAIL  no TEST DONE (exit code {code})", True
    if fails or missing:
        return "FAIL  " + "\n".join([done] + fails + missing), True
    if done.startswith("0 passed, 0 failed"):
        skip = next((l[len("script: TEST SKIP "):] for l in lines if l.startswith("script: TEST SKIP")), "")
        return "SKIP  " + skip, False
    return "PASS  " + done, False


if __name__ == "__main__":
    main()
