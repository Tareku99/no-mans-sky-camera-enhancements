# No Man's Sky Camera Enhancements

Camera Enhancements adjusts the Minotaur and Nautilon cameras, with an optional preset for the on-foot third-person camera.

## Maintenance

Development is now aided by AI. Because my time is limited, the mod won't be updated for every No Man's Sky release.

## Install

Choose **one** ZIP from [GitHub Releases](https://github.com/Tareku99/no-mans-sky-camera-enhancements/releases).

- **Vehicles** adjusts the Minotaur and Nautilon.
- **Third person** includes the vehicle changes and adjusts the on-foot camera.

Extract the ZIP into the game's `GAMEDATA/MODS/` directory. The resulting path should look like `GAMEDATA/MODS/NMSCameraEnhancements-vehicles/GCCAMERAGLOBALS.GLOBAL.MBIN`. Both variants replace the same camera data, so use one at a time and check for conflicts with other camera mods.

The modern build was verified against No Man's Sky **7.16** on Windows Steam (build **27085133**). Verification covered the generated camera data and ZIPs. The on-foot third-person camera passed a player smoke test. Vehicle and Vortex installation checks are pending. The [legacy 4.15 release](https://github.com/Tareku99/no-mans-sky-camera-enhancements/releases/tag/legacy-4.15) preserves the original packages and Lua.

## Build from source

The two Lua scripts define the camera changes. To build on Windows, use Python 3.13, [HGPAKtool 1.1.3](https://github.com/monkeyman192/HGPAKtool/releases/tag/1.1.3), and [MBINCompiler v7.15.2-pre1](https://github.com/monkeyman192/MBINCompiler/releases/tag/v7.15.2-pre1) with its matching libMBIN. Install the Python dependency in a virtual environment.

```powershell
py -3.13 -m venv .local/venv
.local/venv/Scripts/python.exe -m pip install --only-binary=:all: -r scripts/requirements.txt
.local/venv/Scripts/python.exe scripts/build.py --game 'D:\path\to\No Man''s Sky' --extractor .local/hgpaktool.exe --compiler .local/MBINCompiler.exe --output dist
```

The command reads the installed game, checks the original camera file's hash, verifies that the compiler preserves its data, and checks each rebuilt field. It writes both ZIPs and `SHA256SUMS.txt` to `dist/`. Game files and build tools stay local.

## Publish

1. Build from the release commit and smoke test each variant separately.
2. Create a draft GitHub release with a stable `vX.Y.Z` tag and attach both ZIPs and `SHA256SUMS.txt`.
3. Publish the release. GitHub Actions verifies the asset checksums and layout, then uploads both ZIPs to the existing Nexus mod files. GitHub prereleases and legacy tags are excluded. A manual run verifies the assets by default. Enable **Upload a stable GitHub release to Nexus** to publish an existing stable release. After a partial upload, rerun only the failed jobs.

Configure these once in **Settings → Secrets and variables → Actions**:

- Secret `NEXUSMODS_API_KEY` with a Nexus key for the mod owner.
- Variable `NEXUS_VEHICLES_FILE_ID` for the vehicle-only file.
- Variable `NEXUS_THIRD_PERSON_FILE_ID` for the combined variant.

Use the existing file IDs from the [mod's Files page](https://www.nexusmods.com/nomanssky/mods/2328?tab=files). The two file IDs are different from the page ID.
