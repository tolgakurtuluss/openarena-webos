# Changelog

## 0.1.3

- Each release now carries a Homebrew Channel manifest (`com.tk.openarena.manifest.json`), so the app can be listed in the Homebrew Channel. The listing file is in `docs/hbc/`.
- No changes to the game itself.

## 0.1.2

- Joining online servers really works now. 0.1.1 still stopped at "Awaiting gamestate" on servers that run a current ioquake3 set up for OpenArena: they use the old Quake 3 connection format for protocol 71 and the TV used the newer one. The TV now uses the old format everywhere, like the OpenArena 0.8.8 client.
- PC players on OpenArena 0.8.8 can join a game hosted on the TV.

Tested on a PC across two separate networks against the official 0.8.8 server and a current ioquake3 server set up for OpenArena, plus the 0.8.8 PC client joining a TV-hosted game. Confirmed on a webOS 5 TV: it joins public servers and plays online.

## 0.1.1

- Joining online servers works. On 0.1.0 every OpenArena 0.8.8 server stopped at "Awaiting gamestate" because the game sent protocol 0 to them; it now sends 71.
- README has photos from a real TV.

Tested on a TV: 0.1.0 runs on webOS 5 with menus, single player and the server list working. The 0.1.1 connection fix was tested on a PC against the official 0.8.8 server and a current ioquake3 server.

## 0.1.0

First build of OpenArena for LG webOS TVs.

- ioquake3 engine for 32-bit ARM TVs, drawing with OpenGL ES (GLES 2 and 3 both work).
- OpenArena 0.8.8 game data inside the package, unchanged, so you can join pure online servers.
- TV remote: Back works like Escape (opens the menu in a match, goes back in menus).
- Gamepad works out of the box: left stick moves, right stick turns, right trigger fires. In menus the d-pad or left stick moves and A picks, B goes back, Start opens the menu.
- LG's built-in virtual pads are skipped, so a real gamepad is used.
- The on-screen keyboard only opens for the console and chat.
- Server list uses OpenArena's master server (dpmaster) and protocol 71.
- Lighter TV defaults: normal and specular mapping off, smaller memory use.
- Settings, downloads and logs go to the app's own home folder (`OpenArena/` there), with `stdout.log` and `baseoa/qconsole.log` for bug reports.
- Load check against 14 webOS firmwares (1.2 to 11).

Not yet tried on a real TV.
