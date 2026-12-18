# OpenArena for LG webOS TVs

[OpenArena](https://openarena.ws), the free Quake III-style arena shooter, running natively on LG webOS TVs. It plays online on the regular OpenArena servers, against bots offline, or on a LAN.

The package holds the [ioquake3](https://github.com/ioquake/ioq3) engine built for the TV's 32-bit ARM chip and OpenGL ES, plus the unchanged OpenArena 0.8.8 game data, so nothing else is needed.

> Status: 0.1.2. Tested on a webOS 5 TV with a gamepad: menus, single player and the online server list work. 0.1.2 fixes joining online servers, which stopped at "Awaiting gamestate" in 0.1.0 and 0.1.1.

## Screenshots

Photos of a real LG TV running the game.

| | |
|---|---|
| ![Main menu](docs/screenshots/main-menu.jpg) | ![In a single player match](docs/screenshots/in-game.jpg) |
| Main menu | Single player match with a gamepad |
| ![Online server list](docs/screenshots/server-list.jpg) | ![End of match podium](docs/screenshots/podium.jpg) |
| Online server list (118 servers) | End of match podium |
| ![Loading a map](docs/screenshots/loading.jpg) | |
| Loading Mini Arena | |

## Install

The `.ipk` is about 400 MB, so check that the TV has room first.

- **webOS Dev Manager** or **Homebrew Channel** (rooted TVs): install `com.tk.openarena_<version>_arm.ipk` from the Releases page.
- **Developer Mode + ares CLI**: `ares-install --device <your tv> com.tk.openarena_<version>_arm.ipk`

Then start **OpenArena** from the TV's app list.

## Controls

| | Gamepad | TV remote / keyboard |
|---|---|---|
| Move | left stick | arrow keys |
| Look / turn | right stick | – |
| Fire | right trigger | Ctrl |
| Zoom | left trigger | middle mouse |
| Jump / crouch | A / B | Space / C |
| Use item | X | Enter / OK |
| Next / previous weapon | Y, RB, d-pad up / LB, d-pad down | mouse wheel |
| Scores | Back / View | Tab |
| Menu | Start | Back / Escape |

In menus, the d-pad or left stick moves, **A** picks and **B** goes back. A USB or Bluetooth mouse and keyboard work too. Bindings can be changed in **Setup > Controls**.

LG's built-in virtual gamepads are skipped, so the first real gamepad is used. To pick another one, set `in_joystickNo` in the console.

## Settings and logs

Settings, downloaded maps and logs are kept in the app's home folder on the TV, in `OpenArena/`. If something goes wrong, `OpenArena/stdout.log` and `OpenArena/baseoa/qconsole.log` show what happened.

TV defaults differ from the PC game: normal and specular mapping are off (OpenArena has no such textures and they cost a lot on TV GPUs), and the memory budget is smaller.

## Build

```
scripts/build.sh
```

Needs Linux with git, curl, cmake, make, python3, unzip, node and npm. It downloads the [openlgtv webOS SDK](https://github.com/openlgtv/buildroot-nc4), ioquake3 at a pinned commit and the OpenArena 0.8.8 zip (checked by MD5), applies `patches/ioq3-webos.patch`, builds and packs the `.ipk` into `dist/` with LG's `ares-package`.

The engine links the TV's own SDL2. Functions that old TVs' SDL2 lacks are loaded weakly; `compat/check-compat.py` checks the build against library lists from 14 real firmwares (webOS 1.2 to 11). CI runs the build and this check on every push and publishes a release when the version in `webos/appinfo.json` changes.

## What the patch changes

For a file-by-file walkthrough of the whole port, see [PORTING.md](PORTING.md).


All changes are inside `#ifdef WEBOS_TV`, except one GLSL ES 1.00 fix in the GL2 renderer that also helps other GLES 2 devices.

- OpenArena as the base game (`baseoa`), protocol 71, dpmaster as the master server
- OpenGL ES by default, normal/specular mapping off, smaller hunk and zone
- Back key, gamepad defaults and menu navigation, virtual pad filtering
- On-screen keyboard only for console and chat
- Home folder, log file and SDL hints for webOS
- Runs on SDL 2.0.0 (webOS 1)
- Speaks protocol 71 over the old Quake 3 connection format, like the OpenArena 0.8.8 client, so it joins every public OpenArena server and PC players can join a game hosted on the TV

## License

The engine and this port are GPL-2.0-or-later. OpenArena's game data is GPL-2.0; its art sources are at http://openarena.ws/svn/source/. See [THIRD_PARTY.md](THIRD_PARTY.md).

This is an unofficial port, not made or endorsed by the OpenArena or ioquake3 teams.
