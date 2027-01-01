# Radio Memory

Turn the radio off in one car and it stays off in the next one, also when a trainer spawned it. Leave it on and the next car has it on. For PengVIn, needs VISE.

- The station is remembered too: about two seconds after you get in, the next car plays what you listened to last. Stations of Custom Radio count as well. In story missions the station is left alone.
- What you do with the radio while driving always counts. Only in the first two seconds or so after you get in can the mod still turn it off again, if you had left it off.
- It only acts when you are the driver, and never during a cutscene.
- Cars in story missions are set too. Songs the story plays itself are left alone, and what you change during a mission holds until the mission ends.
- Your choice is kept when you quit the game.

> **This mod is designed to work on a NON-OFFICIAL port of GTA VI on PC.**
> It may be unstable or not work properly.
>
> This mod contains no files belonging to Rockstar Games, no port or files required for a port, and no bypassing of anti-piracy protections.

## Install

Download the zip from [Releases](https://github.com/SilentProvider244/radio-memory/releases), unpack it into PengVIn's `mods` folder and switch the mod on. VISE has to be installed too.

## Settings

Under **Mods > Radio Memory**: on or off, whether it acts in story missions, and whether it remembers the station.

## Build

    ./build.sh

You need Rust. Copy `dist/radio-memory` into PengVIn's `mods` folder and switch the mod on. `tests/run.sh` plays the rules through in a made-up world.

## Licence

GPL-3.0-or-later, see [LICENSE](LICENSE). `crates/pengvin-mod` is PengVIn's mod SDK (GPL-3.0-or-later), `crates/vise-bridge` belongs to VISE ([MIT](LICENSE-VISE.txt)). Not affiliated with or endorsed by Rockstar Games or Take-Two Interactive.
