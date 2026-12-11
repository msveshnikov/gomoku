# Notes for coding agents

- Read `README.md` (tools, rebuild, test commands) and `decisions.md` first; log new choices there and
  failures in `issues.md`.
- Everything is generated: textures (`blender/scripts/make_textures.py`), models and room layouts
  (`build_set.py`, `build_room.py`). Change the script and re-run; never edit glTF/JSON by hand.
- UI is built in code (`scripts/hud.gd`, `ui_kit.gd`); all text goes through `Game.t()` with EN + RU.
- The engine (`scripts/brain.gd`) is performance-critical GDScript: keep `_update`, `gen_moves` and
  `_search` free of allocations. Check strength with `scripts/tools/ai_match.gd` after any change.
- 3D MSAA: off on Android only (`world.gd`, `project.godot` `msaa_3d.android=0`).
- After every change: `--autotest`, look at `renders/game/*.png`, then commit, export Windows/Web/Android
  and deploy to `ubuntu@severance.lol:/var/www/maxims/gomoku/`.
