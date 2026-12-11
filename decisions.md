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
- **Android package** keeps the old id `com.maxsoft.gomoku2`, version 3.0.0 (code 30000), so it can replace
  the old app in the store (needs the old upload key from `legacy/keys`).
- **No Play (AAB) preset** yet: needs a Gradle build template; the APK preset is debug-signed for sideloading.
