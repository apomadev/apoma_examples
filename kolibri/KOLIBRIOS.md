# KolibriOS

`kolibri.img` is KolibriOS's floppy image with one change (below): the English build 0.7.7.0+8930 (git commit
d50642c, built 29 September 2025), from
<https://builds.kolibrios.org/en_US/kolibrios-0.7.7.0+8930-d50642c-img.7z> (SHA-256 of the
archive: `d90f8fdb574f3ab6be98f899f96244433bf0e1ff071c58736d4e55fa1aa73f54`; of its
`kolibri.img`: `3ff24874235e2c4d39ba7cd7fb7a2ceb32a45923c0604ec17a8505c0a3a04cc2`; of ours:
`84290b36813e0c7d9460a6aa075877b72f0b3eb3e57f8641029f979334f6ce8d`).

KolibriOS is free software by the KolibriOS team, under the GNU General Public License version 2
(`COPYING.txt`). Its source: <https://git.kolibrios.org/KolibriOS/kolibrios> (commit d50642c for
this build). Its site: <https://kolibrios.org>.

The change: the boot loader's first choice of screen mode is 640 x 480 instead of 1024 x 768 (the
bytes `b9 20 00 b8 00 04 bb 00 03`, once in the image, became `b9 20 00 b8 80 02 bb e0 01`), so the
screen fits the wall at one pixel a map pixel.

A newer build: download the `-img.7z` from <https://builds.kolibrios.org/en_US/>, unpack
`kolibri.img` here with the same change, and update this page.
