# Gomoku 3D

Five in a row on a real goban — a remake (2026) of the old Android game `com.maxsoft.gomoku2`
(the original Java project is kept in `legacy/`).

- **3D, but the board lies in front of you**: a tea house (day / evening / night) or a workshop with a
  steel board, pieces fly in from the bowls, contact shadows, sparks, fireworks on a win.
- **Four piece sets**: classic stones, nuts & bolts, glass marbles (3 wins), gems (beat the Master).
- **A strong AI** (`scripts/brain.gd`): incremental pattern tables over 3⁸ line keys, threat classes per
  point, VCF (victory by continuous fours) search, PVS negamax with transposition table, iterative
  deepening and forced-move extensions, and a root guard against the opponent's forced wins.
  Levels: Novice, Amateur, Master, Grandmaster. In tests Grandmaster beat Master 4:0, Master beat Amateur 3:1.
- **Online** through the Village relay (`wss://maxims.top/village-ws`, rooms `gomoku-*`): quick match,
  private 4-letter rooms, 60 s per move, emotes, rematch with colours swapped.
- **Two players on one device**, undo, hint, threat warnings, 2D top view, coordinates, RU / EN.
- Landscape and portrait, mouse and touch (double tap to place on touch screens).

Live: https://maxims.top/gomoku/ (Web build + `Gomoku.apk`).

## Tools

- Godot 4.7.2: `C:\Users\msves\OneDrive\Рабочий стол\Godot_v4.7.2-stable_win64.exe`
- Blender 5.2: `C:\Program Files\Blender Foundation\Blender 5.2\blender.exe`
- Python 3.12 with numpy, pillow

## Rebuild

```
python blender/scripts/make_textures.py                                   # assets/textures/*.png
blender -b --factory-startup -P blender/scripts/build_set.py              # goban, steel board, bowls, pieces + set.json
blender -b --factory-startup -P blender/scripts/build_room.py [-- --no-render]   # tearoom, workshop + *_layout.json
godot --headless --path . --import
```

Godot assembles everything at runtime from `assets/levels/*.json` (markers, lights, cameras) and the
glTF files; there are no hand-edited scenes besides `scenes/main.tscn`.

## Test

```
godot --path . -- --autotest [--shots-only]            # renders/game/*.png + autotest.log
godot --path . --resolution 540x1080 -- --autotest --portrait --shots-only
godot --path . -- --autotest --online --qroom=t1       # run twice at once: two clients play online
godot --headless --path . -s scripts/tools/ai_match.gd -- --a=3 --b=2 --games=4   # AI vs AI
```

Flags: `--lang=en|ru`, `--room=tea_day|tea_evening|tea_night|workshop`, `--set=stones|hardware|marbles|gems`,
`--unlock_all`, `--server=wss://...`.

## Build & deploy

```
godot --headless --path . --export-release "Windows Desktop" build/windows/Gomoku.exe
godot --headless --path . --export-release "Web" build/web/index.html
godot --headless --path . --export-debug "Android" build/android/Gomoku.apk     # debug-signed (no release key here)
scp build/web/* build/android/Gomoku.apk ubuntu@severance.lol:/var/www/maxims/gomoku/
```

### Google Play

```
godot --headless --path . --export-release "Android Play" build/play/Gomoku.aab   # Gradle build, upload key
godot --path . -- --store --lang=en      # store screenshots -> renders/game/  (also --lang=ru)
godot --path . --fixed-fps 30 --write-movie renders/trailer/raw_en.avi -- --trailer --lang=en   # ~37 s, quits itself
ffmpeg -i renders/trailer/raw_en.avi -vf "fade=t=in:d=0.4,fade=t=out:st=36:d=1.2,format=yuv420p" -af "loudnorm=I=-14:TP=-1.5" -c:v libx264 -crf 19 -c:a aac -b:a 192k -movflags +faststart renders/trailer/gomoku_trailer_en.mp4
python scripts/tools/play_store.py       # banners + 1920x1080 screenshots -> store/play/
```

Needs `android/build` (Godot Android build template) and the upload key in `~/.android/gomoku-upload.jks`
(see `decisions.md`). Listing texts: `store/listing.md`; privacy policy: `store/privacy.html`, deployed to
https://maxims.top/gomoku/privacy.html. Trailer: https://www.youtube.com/watch?v=hOwrAzVJc2s.
Bump `version/code` and `version/name` in both Android presets for each Play release. `android/build/.gdignore`
must exist, or Godot imports the template icons and Gradle fails.

3D MSAA is 2x on desktop/web and off on Android (Mali + Godot 4.7 MSAA leak), see `scripts/world.gd`.

## Layout

- `scripts/main.gd` game flow, input, online protocol; `hud.gd` all UI (built in code); `board_view.gd`
  pieces and markers on the board; `world.gd` room + lights + moods; `camera_rig.gd`; `fx.gd`; `pieces.gd`
- `scripts/brain.gd` rules + engine, `ai.gd` levels; `net.gd` relay client; `game.gd` settings, stats,
  strings; `sfx.gd` sounds and music
- `shaders/` board grid, glass, gem, sky, contact shadow, rings
- `assets/music/` — put the Suno tracks here (`menu_*.ogg`, `game_*.ogg`)
