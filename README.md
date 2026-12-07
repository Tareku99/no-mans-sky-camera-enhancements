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

## Release flow

| Action | Result |
| --- | --- |
| Open or update a pull request | GitHub checks the Lua source. |
| Run **Camera Enhancements CI and Release** on a pushed feature branch | Builds that commit and publishes a GitHub prerelease with a commit-specific beta tag. |
| Run **Camera Enhancements CI and Release** on main, or merge into main | Builds both packages. A new stable version publishes to GitHub and triggers Nexus. An already published version runs the build without publishing again. |

All runs are under [Camera Enhancements CI and Release](https://github.com/Tareku99/no-mans-sky-camera-enhancements/actions/workflows/build-release.yml). Publishing a stable release starts a separate run under that same workflow so a failed Nexus upload can be retried without rebuilding.

The GitHub workflow uses the version in `VERSION`. Bump it in a PR to request the next stable release. The Windows build agent polls for the owner's validated workflow requests, builds the exact requested commit with local game data, and reports the result back to the GitHub run. The host must be awake with the agent running. Build errors are recorded in `.local/release-worker.log`.

## Local release command

Run these commands on Windows with the supported game installed, the Python environment from the build section, and an authenticated GitHub CLI. The release script fetches the selected branch and builds its committed source in a temporary folder. The packages stay under `.local/release-builds/` for testing or reuse.

```powershell
# List the branches you can build.
git fetch origin
git branch -r

# Build and publish a beta from a pushed feature branch.
./scripts/New-ModRelease.ps1 -Version 5.0.1 -Branch my-feature `
  -Game "D:\path\to\No Man's Sky" -Extractor .local/hgpaktool.exe `
  -Compiler .local/MBINCompiler.exe -Python .local/venv/Scripts/python.exe

# Build from main and publish the stable release.
./scripts/New-ModRelease.ps1 -Version 5.0.1 -Branch main `
  -Game "D:\path\to\No Man's Sky" -Extractor .local/hgpaktool.exe `
  -Compiler .local/MBINCompiler.exe -Python .local/venv/Scripts/python.exe
```

Add `-BuildOnly` to build and check the packages without creating a release. Use that mode to smoke test each variant before invoking the stable release command. A push or merge to main runs CI. The local release command starts the full release build because it needs the installed game data.

The stable tag must point to a commit on `main`. Prereleases stay on GitHub. If a Nexus upload fails temporarily, use **Re-run failed jobs** on the automatic GitHub Actions run.


The publish workflow calls the [shared Nexus publisher](https://github.com/Tareku99/.github/blob/main/docs/shared-actions.md#shared-nexus-mods-publishing) for ZIP verification and uploads.

Configure these once in **Settings → Secrets and variables → Actions**:

- Secret `NEXUSMODS_API_KEY` with a Nexus key for the mod owner.
- Variable `NEXUS_VEHICLES_FILE_ID` for the vehicle-only file.
- Variable `NEXUS_THIRD_PERSON_FILE_ID` for the combined variant.

Use the existing file IDs from the [mod's Files page](https://www.nexusmods.com/nomanssky/mods/2328?tab=files). The two file IDs are different from the page ID.
