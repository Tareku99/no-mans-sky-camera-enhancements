# Camera Enhancements repository instructions

- Maintain two variants: Minotaur and Nautilon cameras only, and those same vehicle changes plus the third person camera.
- Keep AMUMSS, extracted game data, build outputs, build logs, and local paths out of Git. The `legacy-4.15` release preserves the original packages.
- For game updates, compare the scripts with the current vanilla camera data using a compatible MBINCompiler. Verify that every intended camera edit applies to the expected field. A Lua syntax check alone does not establish game compatibility.
- Build each variant separately. Record the game build and tool versions, and distinguish package validation from in-game testing in release notes.
- Use pull requests for changes to `main`. Keep legacy and preview releases separate from stable Nexus distribution.
