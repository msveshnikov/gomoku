# Decisions

Choices made without asking, with the reason.

- **Engine**: Godot 4.7.2, Mobile renderer on desktop, Compatibility on web and Android (same as the other games).
- **2.5D**: a real 3D room, but the game camera looks at the board from the player's side at 56° and fits the
  whole board to the screen; a 2D (top) view is one button away. Orbit / zoom are allowed but reset per game.
- **No ChatGPT concept art** for this game: the look is a known one (Japanese tea house with a goban, a
  workshop for the nuts & bolts set); colours and props were decided directly in the Blender scripts.
- **Units**: 1 unit = one grid spacing (2.2 cm). Blender Z up, player at −Y → Godot +Z. Board top centre
  comes from `set.json` + `MARK_board`.
- **Rules**: free-style gomoku (five or more wins, no renju restrictions), 15×15 like the old game.
  Black moves first.
- **AI levels** = search budgets of one engine: Novice is a one-ply evaluator that misses threats 38% of the
  time; Amateur depth 3 with noise; Master depth 8 / 1.3 s + VCF; Grandmaster depth 12 / 3.2 s + VCF +
  root guard. Web has no threads: search time capped at 0.9 / 1.6 s there.
- **Online protocol** follows Sea Battle: quick match lobby (two lowest ids pair, the lowest invents a room),
  private 4-letter rooms, `hello / move{c,n} / resign / timeout / emote / rematch / bye`. Colours: lower
  relay id plays black in round 0, then they alternate. 60 s per move; a client reports its own timeout,
  the other side ends the game 8 s after the opponent's clock ran out (frozen client).
- **Unlocks**: marbles after 3 wins, gems after beating Master — gives the AI ladder a reason.
- **Touch**: on touch screens a move needs two taps (first shows a ring) — fat-finger protection on a
  15×15 board. Setting: auto / on / off.
- **Sounds** downloaded from Kenney (CC0). Music: the user's Suno tracks in `assets/music/`
  (`menu_*`, `game_*`, picked up automatically).
- **Android package** is a new app `com.maxsoft.gomoku3d`, version 3.0.0 (code 30000) (2026-12-11). The old
  `com.maxsoft.gomoku2` upload key was not available, so the remake is published as a separate Play app.
- **Google Play**: preset "Android Play" (Gradle build, AAB, target SDK 36, armeabi-v7a + arm64), signed with
  the upload key `~/.android/gomoku-upload.jks` (password in `~/.android/gomoku-upload.txt`, wired through the
  git-ignored `.godot/export_credentials.cfg`). Play App Signing holds the app key. Console app id
  4971992367885756794.
- **Store answers**: no ads, no advertising ID (no AD_ID permission), free, target age 13+. IARC: 3+/Everyone
  in most regions, USK 16 (online interaction with other players). Data safety: approximate location, name
  (nickname), app interactions and device ID are collected by the relay for online play/analytics, encrypted
  in transit, not shared, deletable via https://maxims.top/gomoku/privacy.html#delete.
- **Store art** is generated: `--store` (autotest) shoots the screenshots, `--trailer` records the trailer
  with Movie Maker, `scripts/tools/play_store.py` makes the banners and 1920x1080 screenshots in `store/play/`.
  Store graphics are game renders, so Play's AI-content declaration is "don't mark".
- **APK preset** stays debug-signed for sideloading from the website.
