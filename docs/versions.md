# Minecraft versions

Apoma runs on every Minecraft version since 26.1, the first whose server jar is not obfuscated;
on Spigot and Paper (Purpur and Folia too) on every one since 1.21.6.
Versions that share a network protocol form a **group**; a host is built for a group and runs on
every release in it.

| Group | Releases | Protocol | Paper / Spigot | Fabric | NeoForge | Minestom |
|---|---|---|---|---|---|---|
| 1.21.6 | 1.21.6 | 771 | yes | no | no | no |
| 1.21.7 | 1.21.7, 1.21.8 | 772 | yes | no | no | no |
| 1.21.9 | 1.21.9, 1.21.10 | 773 | yes | no | no | no |
| 1.21.11 | 1.21.11 | 774 | yes | no | no | no |
| 26.1 | 26.1, 26.1.1, 26.1.2 | 775 | yes (Paper from 26.1.1) | yes | yes | yes (26.1.2) |
| 26.2 | 26.2 | 776 | yes | yes | yes | yes |
| 26.3 | 26.3 | 777 | yes | yes | yes | yes |
| 26.4 | 26.4 | 778 | experimental | experimental | experimental | experimental |

26.4 is experimental: its Paper build is an alpha and its NeoForge a beta, and it has had less
testing than the others.

- **Paper, Purpur, Spigot, Folia:** one jar for every group, 1.21.6 to the newest. It needs the
  Java its server does: 21 for Minecraft 1.21, 25 from 26.1. It reads
  the server's protocol from PacketEvents when it starts.
- **Fabric, NeoForge, Minestom:** a jar for each group, named `...+mc<group>.jar`.
- **Velocity:** one jar; it knows the map packet of every group's protocol.
- **The compositor:** one build for every group. It plays only the sounds every release has
  alike, and Minecraft's map colours and font are the same in all of them.

Players may join on another version through ViaVersion and ViaBackwards: the screens are
translated with everything else.
