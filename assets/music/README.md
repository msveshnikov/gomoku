# Music

Drop the Suno tracks here as `.ogg` (or `.mp3`). Names decide where they play:

- `menu_*.ogg` — title screen and menus (e.g. `menu_1.ogg`, `menu_2.ogg`)
- `game_*.ogg` — during a game (several tracks are rotated)

`scripts/sfx.gd` finds them on start, so no code change is needed: add the files, reopen the
project in Godot once (to import them), and rebuild.
