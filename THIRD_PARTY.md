# Third-party code and data

This package puts together free software from other projects. Their license
texts are in the app's `licenses/` folder.

| Part | Where it comes from | License |
|---|---|---|
| Game engine | [ioquake3](https://github.com/ioquake/ioq3), commit `2d3151f` | GPL-2.0-or-later (`COPYING-ioquake3-GPL-2.0.txt`) |
| Libraries built into the engine (libjpeg, and the others ioquake3 bundles) | ioquake3's `code/thirdparty` | their own free licenses, listed in ioquake3's sources |
| Game data (`baseoa/*.pk3`, `missionpack/mp-pak0.pk3`) | [OpenArena 0.8.8](https://openarena.ws), unchanged | GPL-2.0 (`COPYING-OpenArena-GPL-2.0.txt`); the editable sources of the art are at http://openarena.ws/svn/source/ |
| webOS changes (`patches/`, `scripts/`, `webos/`, `cmake/`) | this repository | GPL-2.0-or-later, like the engine (`LICENSE`) |
| `compat/` firmware symbol check | sm64coopdx-webos | see `compat/LICENSE-APACHE-2.0` |

The engine binary links the TV's own SDL2 (zlib license) at run time; SDL2 is
not shipped in the package.

OpenArena and ioquake3 are separate projects. This port is not made or
endorsed by either.
