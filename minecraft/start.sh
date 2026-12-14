#!/bin/sh
# Minecraft 26.3 with Potato3D (machine.luau): a fresh game folder each start (in this run's own
# folder), everything turned down, at the main menu as MC_NAME (offline mode) with MC_SERVER in
# its Multiplayer list; MC_JOIN=yes joins it at once. The game is in the image, at /opt/minecraft
# (machine.luau's docker:); directly, in this computer's cache, fetched the first time by the
# header's own script. WAYLAND_DISPLAY and the sound's PULSE_SERVER come from the compositor.
set -e
M=/opt/minecraft
if [ ! -f "$M/asset-index" ]; then
  # HOME is this run's own folder (machine.luau): the cache is in the user's real home
  home=$(getent passwd "$(id -u)" | cut -d: -f6)
  M="${XDG_CACHE_HOME:-${home:?}/.cache}/apoma/minecraft-26.3"
  if [ ! -f "$M/asset-index" ]; then
    echo "fetching Minecraft 26.3 into $M (once, about 600 MB)"
    # the header's script: the lines between <<'PY' and PY, without the header's two spaces
    sed -n "/<<'PY'\$/,/^  PY\$/p" "${MC_FOLDER:?}/machine.luau" | sed '1d;$d;s/^  //' > "$HOME/fetch.py"
    python3 -I "$HOME/fetch.py" "$(uname -m)" "$M"
  fi
fi
v=$(java -version 2>&1 | sed -n 's/.* version "\([0-9]*\).*/\1/p' | head -n 1)
if [ "${v:-0}" -lt 25 ]; then echo "needs Java 25 or newer (java -version: ${v:-none})"; exit 3; fi
G="${HOME:?}/minecraft"
rm -rf "$G"
mkdir -p "$G/mods" "$G/assets/skins"
cp "$M"/mods/*.jar "$G/mods/"
# the assets as links to the image's (read-only), beside a folder of its own: the client keeps the
# skins it downloads in assets/skins
ln -s "$M/assets/indexes" "$M/assets/objects" "$G/assets/"
cat > "$G/options.txt" <<O
renderDistance:2
simulationDistance:5
maxFps:15
enableVsync:false
renderClouds:"false"
particles:2
entityShadows:false
bobView:false
guiScale:1
pauseOnLostFocus:false
onboardAccessibility:false
skipMultiplayerWarning:true
joinedFirstServer:true
tutorialStep:none
narrator:0
soundCategory_music:0.3
O
# localhost in Docker Desktop is the container itself: the computer is host.docker.internal
server="$MC_SERVER"
case "$server" in
  localhost:*|127.0.0.1:*)
    if getent hosts host.docker.internal >/dev/null 2>&1; then server="host.docker.internal:${server#*:}"; fi ;;
esac
# the server in its list with its resource packs accepted (no prompt nobody could answer); quick
# play, if asked, joins through the list's entry for the address. servers.dat is NBT, uncompressed:
# {servers: [{name: "Server", ip: <server>, acceptTextures: 1b}]}
{
  printf '\012\000\000\011\000\007servers\012\000\000\000\001'
  printf '\010\000\004name\000\006Server'
  printf '\010\000\002ip\000'; printf "\\$(printf %03o ${#server})"; printf '%s' "$server"
  printf '\001\000\016acceptTextures\001'
  printf '\000\000'
} > "$G/servers.dat"
join=
[ "$MC_JOIN" = yes ] && join=yes
export ALSOFT_DRIVERS=pulse
# SDL (the game's windows) on the compositor's Wayland, Potato3D's frames by SDL's software renderer
export SDL_VIDEO_DRIVER=wayland SDL_RENDER_DRIVER=software
unset DISPLAY
N="$G/natives"
# the classpath without the native jars: their libraries are unpacked in $M/natives (LWJGL
# prefers unpacking its own from the classpath, into a folder it may not load from)
CP=$(tr ':' '\n' < "$M/classpath" | grep -v -- '-natives-' | sed "s|^|$M/|" | paste -sd:)
cd "$G"
exec java -Xmx3g -XX:+UseSerialGC \
  -XX:StackShadowPages=32 --enable-native-access=ALL-UNNAMED --add-exports java.base/jdk.internal.misc=ALL-UNNAMED \
  -Djava.library.path="$M/natives" -Dorg.lwjgl.librarypath="$M/natives" \
  -Djna.boot.library.path="$M/natives" -Djna.nounpack=true -Djna.tmpdir="$N/jna" \
  -Dio.netty.native.workdir="$N/netty" -XX:+UnlockDiagnosticVMOptions -XX:-UseBASE64Intrinsics \
  -cp "$CP:$M/client.jar" \
  net.fabricmc.loader.impl.launch.knot.KnotClient \
  --username "${MC_NAME:?}" --version 26.3 --gameDir "$G" --assetsDir "$G/assets" \
  --assetIndex "$(cat "$M/asset-index")" --uuid 00000000000000000000000000000000 --accessToken 0 \
  --versionType release --width "${MC_WIDTH:-384}" --height "${MC_HEIGHT:-256}" \
  ${join:+--quickPlayMultiplayer "$server"}
