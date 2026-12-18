# How this port works

This page walks through what it took to turn a PC game into an app for LG webOS TVs, file by file. It is written for people who want to port another native (C/C++) game the same way.

## The short version

OpenArena runs on [ioquake3](https://github.com/ioquake/ioq3), a C engine that uses SDL2 for windows, input and sound, and OpenGL for drawing. A webOS TV is also a Linux system with SDL2, so the engine is a good fit. What differs is:

| | Desktop PC | LG webOS TV |
|---|---|---|
| CPU | 64-bit x86 | 32-bit ARM (armv7, softfp) |
| Graphics | OpenGL | OpenGL ES 2 (ARM Mali or similar GPU) |
| C library | recent glibc | glibc 2.12 to 2.3x, depending on the year |
| SDL2 | whatever you install | the TV's own, from 2.0.0 (webOS 1) to 2.0.14 |
| Input | keyboard and mouse | TV remote, gamepad, LG's virtual pads |
| Files | your home folder | app folder is read-only, home may be jailed |
| Install | anything | an `.ipk` that LG's installer checks |

So the port has four parts:

1. **Cross-compile** the engine for the TV on a normal Linux PC.
2. **Patch** the engine for the TV's graphics, input, paths and memory.
3. **Ship the game data** in a form the engine and online servers accept.
4. **Package** it all as an `.ipk` the TV will install.

Two checks hold it together: a load check against real firmware library lists, and CI that rebuilds and releases on every version bump.

## 1. Cross-compiling

### `cmake/webos-toolchain.cmake`

A CMake toolchain file tells CMake "build for another machine". It points at the [openlgtv buildroot-nc4 SDK](https://github.com/openlgtv/buildroot-nc4), which contains:

- `arm-webos-linux-gnueabi-gcc`: a GCC that outputs 32-bit ARM code.
- a **sysroot**: headers and libraries matching what is on the TV (glibc, SDL2, EGL, GLESv2).

Building against the sysroot instead of your PC's libraries is what makes the binary load on the TV. If you linked against a newer glibc, the TV would refuse to start it with "version `GLIBC_2.xx' not found".

The `CMAKE_FIND_ROOT_PATH_MODE_*` lines make CMake look for libraries only in the sysroot, never on the build PC.

### `scripts/build.sh`

Downloads everything at fixed versions so a build is repeatable:

- the SDK (tag `2026.11-webos`),
- ioquake3 at a pinned commit,
- `openarena-0.8.8.zip`, checked by MD5.

Then it applies the patch and configures ioquake3 with:

| Option | Why |
|---|---|
| `-DCMAKE_C_FLAGS=-DWEBOS_TV` | turns on every TV-only change in the patch |
| `-DBUILD_RENDERER_GL1=OFF` | the old renderer needs desktop OpenGL; only the GL2 renderer can run on OpenGL ES |
| `-DBUILD_SERVER=OFF` | the TV only needs the client (it can still host a game from the menu) |
| `-DBUILD_GAME_LIBRARIES=OFF`, `-DBUILD_GAME_QVMS=OFF` | game logic comes from OpenArena's own `.qvm` files inside the paks, not from ioquake3's Quake 3 game code |
| `-DUSE_OPENAL=OFF` and friends | fewer libraries to depend on; sound goes through SDL |

The result is two files: the engine (`ioquake3`, renamed `openarena` in the package) and `renderer_opengl2.so`, which the engine loads at start-up.

## 2. The engine patch: `patches/ioq3-webos.patch`

ioquake3 itself is not copied into this repo. The build downloads it and applies one patch. That keeps the port small and easy to rebase on a newer engine.

Almost every change sits inside `#ifdef WEBOS_TV`, so the same source still builds the normal PC game.

### `code/qcommon/q_shared.h`, `qcommon.h`: identity

- Window title and home folder name `OpenArena`.
- Master server `dpmaster.deathmask.net`, which lists OpenArena servers.
- No `quake3://` URL handler (there is no browser to call it).

`BASEGAME` stays `baseq3` on purpose. ioquake3 has a "standalone" check that looks at the default base folder; renaming it made the engine ask for the commercial Quake 3 paks. Instead, the default of the `com_basegame` setting becomes `baseoa`.

### `code/qcommon/common.c`: start-up and memory

- `com_basegame` defaults to `baseoa`.
- **Protocol 71 over the old netchan** (`code/qcommon/common.c`, final form in 0.1.2): `com_legacyprotocol` defaults to `71`, the same as `com_protocol`. ioquake3 has two connection formats: the old Quake 3 netchan and its own newer one with a checksum. The whole OpenArena world uses the old one with protocol 71: OpenArena 0.8.8 servers, current ioquake3 servers set up for OpenArena (`com_legacyprotocol 71`) and the OpenArena 0.8.8 PC client. When both cvars are 71, ioquake3 uses the old format for everything, as a client and when hosting, so the TV matches them all.
  - 0.1.0 set it to `0`: 0.8.8 servers got "protocol 0" and refused it.
  - 0.1.1 sent 71 to 0.8.8 servers, but a current ioquake3 server set up for OpenArena still treats a protocol 71 client as old-format, while the TV used the new format. Neither side could read the other, so the client sat on "Awaiting gamestate".
  - Tested in 0.1.2 across two separate networks (so neither side counts it as LAN): the TV build joined the official 0.8.8 dedicated server and an ioquake3 server with `com_protocol 71` and `com_legacyprotocol 71`, and the OpenArena 0.8.8 PC client joined a game hosted by the TV build.
- **Joining 0.8.8 servers** (`code/client/cl_main.c`, added in 0.1.1): those servers answer `getchallenge` without a protocol number, and ioquake3 then sends `com_legacyprotocol` in the connect request. With the 0.1.2 default that is already 71; the edit only matters if someone sets the cvar to `0`.
- **Memory**: the "hunk" (big level memory) is 80 MB by default with a 48 MB minimum, and the "zone" (small allocations) is 24 MB. TVs have little free RAM.
- **TV config**: after `default.cfg`, the engine runs `webos.cfg` with the gamepad bindings. A detail that took a test to find: `exec` puts text at the *front* of the command buffer, so without a `Cbuf_Execute()` in between, `default.cfg`'s `unbindall` would run after our bindings and wipe them.
- `logfile 2`, so `qconsole.log` is written straight away for bug reports.

### `code/sys/sys_main.c`: paths and logs

webOS starts native apps with a read-only app folder and, on some setups, a jailed or unwritable home folder. On start-up the patch:

- finds the app folder from `/proc/self/exe`, so the engine finds `baseoa/` wherever the TV installed it;
- tests whether `$HOME` is writable and falls back to `<app folder>/userdata` if not;
- points the `XDG_*` folders there, so settings, downloaded maps and logs land in `OpenArena/`;
- sends `stdout` and `stderr` to `OpenArena/stdout.log`, because a TV app has no terminal;
- sets two SDL hints for webOS: let the app handle the remote's Back key, and hide the pointer after 5 seconds.

### `code/sys/sys_local.h`: old SDL

ioquake3 asks for SDL 2.0.5 or newer. webOS 1 TVs have 2.0.0, so the TV build lowers that check.

### `code/sdl/sdl_glimp.c`: OpenGL ES

- `r_preferOpenGLES 1`: ask for an OpenGL ES context first.
- `SDL_GL_ResetAttributes` does not exist in SDL 2.0.0. It is declared `#pragma weak` and only called if the TV's SDL has it. A **weak** reference means "link even if this function is missing; its address is then null". This is the trick that lets one binary run on webOS 1 through 11.

### `code/renderergl2/tr_glsl.c`: shader fix

On OpenGL ES 2, ioquake3 added `precision mediump sampler2DShadow;` to every shader. Strict GLSL ES 1.00 compilers (Mesa, and likely LG's Mali drivers) reject a default precision for that type and the shaders fail to compile. The patch writes the precision into each declaration instead (`#define sampler2DShadow mediump sampler2DShadow`). This one change is outside `#ifdef WEBOS_TV`, because it fixes every GLES 2 device.

### `code/renderergl2/tr_init.c`: lighter defaults

Normal and specular mapping are off. OpenArena has no normal or specular textures, so these only cost GPU time, and on GLES they also turned walls white.

### `code/sdl/sdl_input.c`: remote and gamepad

The biggest part of the patch (about 140 lines):

- **Back key** on the LG remote (scancode 482 / `SDL_SCANCODE_AC_BACK`) acts as Escape: menu in a match, back in menus.
- **Virtual pads**: webOS adds fake "LG virtual gamepad" devices. They are recognised by their USB vendor and product ids in the SDL GUID and skipped, so the first real gamepad is used.
- **Gamepad on by default**, with analog sticks.
- **Menus with a gamepad**: Quake 3 menus only understand keys and the mouse. While a menu is open, the d-pad and left stick send arrow keys, A sends Enter, B and Back send Escape, and Start always opens the menu. Each press remembers which key it sent, so the release matches even if the menu closed in between.
- **On-screen keyboard** only opens for the console and chat. SDL starts text input by default, which on a TV pops up LG's keyboard over the game.

## 3. Game data

OpenArena's data is the `.pk3` files in `baseoa/` and `missionpack/`. A `.pk3` is a plain zip with maps, textures, sounds and the game logic as `.qvm` bytecode.

**Nothing in them is changed.** Online servers in "pure" mode compare the client's pak checksums with their own; a modified pak would be refused. The `.qvm` bytecode runs in the engine's virtual machine (with an ARM JIT), so it needs no recompiling for ARM.

The only new file is `webos/webos.cfg`, the TV's gamepad bindings and stick sensitivity. It is copied next to the paks into `baseoa/`.

## 4. Packaging: `scripts/make-ipk.sh` and `webos/`

An `.ipk` is an `ar` archive (like a Debian `.deb`) with three members: `debian-binary`, `control.tar.gz` and `data.tar.gz`. The TV's installer checks more than that format:

- `data.tar.gz` must contain `usr/palm/applications/<app id>/` with the app and `usr/palm/packages/<app id>/packageinfo.json`;
- the `control` file needs webOS fields such as `webOS-Package-Format-Version`.

A hand-built package in an earlier port failed with "-5: ipk verified failed". So this one is made by LG's own packager, `ares-package` (from `@webos-tools/cli`), which writes all of that.

What goes into the app folder:

| Path in the app | From |
|---|---|
| `appinfo.json` | `webos/appinfo.json`: app id `com.tk.openarena`, version, `"type": "native"`, `"main": "openarena"` |
| `icon.png`, `largeIcon.png` | `webos/`, 80 and 130 px |
| `openarena` | the engine binary, stripped |
| `renderer_opengl2.so` | the renderer, stripped |
| `baseoa/*.pk3`, `missionpack/*.pk3` | OpenArena 0.8.8, unchanged |
| `baseoa/webos.cfg` | `webos/webos.cfg` |
| `licenses/` | GPL texts of the engine and the game data, this port's license, `THIRD_PARTY.md` |

At the end the script opens the finished `.ipk` and checks that every one of those paths and the webOS control fields are there.

## 5. Checks

### `compat/`: will it load on old TVs?

`check-compat.py` reads which shared libraries and functions the binaries need (their dynamic symbols) and compares them with lists taken from 14 real LG firmware images, webOS 1.2 to 11 (`webos-firmware-symbols.json.gz`, made with `extract-firmware-symbols.py`). A missing function would make the TV refuse to start the app. Weak references are reported as "fallback used" instead of failing. This is a load check, not a play test.

### `.github/workflows/build.yml`: CI

On every push GitHub Actions runs `scripts/build.sh`, the compat check and uploads the `.ipk`. When the version in `webos/appinfo.json` changes, it also creates a release with that version's notes from `CHANGELOG.md`.

### Tested here, before a TV

- ARM build: a static dedicated server built with the same SDK ran a two-minute bot match under `qemu-arm`.
- PC build with `-DWEBOS_TV`: menus and maps under OpenGL ES 3.2 and forced ES 2.0, bindings, paths and the unwritable-home fallback.

The real TV, its GPU, gamepads and the remote are tested by people with TVs.

## Lessons from sm64coopdx-webos

The same method was used for [sm64coopdx-webos](https://github.com/tolgakurtuluss/sm64coopdx-webos) first, and it hit problems that only showed on the TV. They are worth checking in any port:

- **64-bit data on a 32-bit TV.** sm64coopdx's sound banks were stored in the PC's 64-bit layout, with 8-byte pointers inside the data. On the TV a pointer is 4 bytes, so the game crashed while loading sound. The build now converts the banks to the 32-bit layout.
- **Alignment.** ARM stops with `SIGBUS` on some reads that are not aligned. Memory pools were only 4-byte aligned; they are now 8-byte aligned.
- **Shader strictness.** Mali's GLSL ES compiler rejected shaders that desktop drivers accept, the same kind of problem as the `sampler2DShadow` fix above.
- **Old SDL.** Functions that newer SDL2 has and webOS 1 lacks are loaded weakly, and the compat check proves it.
- **Packaging.** Use `ares-package`; hand-built `.ipk` files fail the installer's check.

OpenArena was easier: ioquake3 already supports ARM and OpenGL ES, and its data is in a fixed, portable format. Most of the work was settings, paths and input.

## Porting another game this way

1. Check it uses SDL2 (or can) and can draw with OpenGL ES 2.
2. Build it on your PC with OpenGL ES first. Fix shaders there.
3. Cross-compile with the toolchain file; fix 32-bit and alignment issues.
4. Run `compat/check-compat.py` on the binary; make missing SDL functions weak.
5. Map the remote's Back key and gamepad, move writable files out of the app folder, log to a file.
6. Pack with `ares-package` and install it on a TV.
