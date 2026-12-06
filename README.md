# No Man's Sky Camera Suite

This repository preserves the original Camera Enhancements mod sources and release files for No Man's Sky.

## Maintenance

Development is now aided by AI. Because my time is limited, the mod won't be updated for every No Man's Sky release.

## Variants

- **Minotaur + Nautilon** — camera adjustments for the Minotaur and Nautilon.
- **Minotaur + Nautilon + Third Person** — the same vehicle adjustments plus the custom on-foot third-person camera settings.

The Lua scripts currently declare `NMS_VERSION = "4.15"`. They are preserved as a historical baseline; compatibility with current game versions has not yet been verified.

## Files

- The Lua scripts are the editable AMUMSS sources.
- The [legacy 4.15 release](https://github.com/Tareku99/no-mans-sky-camera-suite/releases/tag/legacy-4.15) contains both original `.pak` builds, `.7z` downloads, and Lua scripts.
- `Mod_Pictures/` contains the original mod images.

## Building

The scripts use AMUMSS. Build with an AMUMSS and MBINCompiler version compatible with the target game version. The local `AMUMSS/` folder is excluded from Git because it contains the builder, cached game data, and generated output; it remains in this working directory.
