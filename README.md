# Eagle Eye Range

How far can your Eagle Eye go? For Hunters on **WoW Forever**.

Eagle Eye's tooltip says 50,000 yards, but on Forever the eye is cancelled once it gets about **1,600 yards** from your character (measured in game, from several spots and directions). Eagle Eye Range shows you that limit:

- **While Eagle Eye is channeled, open the world map**: a red ring marks the limit around you.
- **Point anywhere on the map** to see its distance from you, in red once it's out of reach.
- Works on zone and continent maps, at any zoom. Nothing shows when you aren't using Eagle Eye.

## Install

- **CurseForge app**: search for *Eagle Eye Range* with WoW Forever selected.
- **By hand**: download the zip from [Releases](https://github.com/mazdaguy-wow-addons/EagleEyeRange/releases) and extract it into
  `World of Warcraft\_forever_\Interface\AddOns`, so that you get `AddOns\EagleEyeRange\EagleEyeRange.toc`.

The green **Code → Download ZIP** button on GitHub gives the development files, not a ready-to-play add-on. Use a release.

## Commands

| Command | What it does |
|---|---|
| `/eer` | Show the current limit and the commands |
| `/eer <yards>` | Change the limit, e.g. `/eer 1500` |
| `/eer reset` | Back to 1,600 yards |
| `/eer test` | Show the map overlay without casting Eagle Eye (again to stop) |
| `/eer debug` | Print what the game reports when you cast (useful in bug reports) |

## Bugs and ideas

Open an [issue](https://github.com/mazdaguy-wow-addons/EagleEyeRange/issues). If the limit seems different where you are, tell us the zone and the distance at which your eye was cancelled.

## License

GNU General Public License v3.0 or later. See [LICENSE](LICENSE).
