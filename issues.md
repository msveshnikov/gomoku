# Issues and workarounds

- Brain: out-of-bounds read for diagonal neighbours at the last row → 5 wall rows below the board (`ROWS = N + 9`).
- Contact shadow quads (`blend_mul`) showed as brown squares under the Mobile renderer's tonemapping →
  switched to alpha blending (`shaders/blob.gdshader`).
- Kenney download links need the site session cookie → curl with a cookie jar and Referer.
- Fonts lack ☰ ☺ 🔒 ● and kanji → menu / chat / difficulty icons are drawn in code (`scripts/icon.gd`),
  the seal shows "5".
- Web build has no threads: the AI search runs on the main thread and the page pauses while it thinks
  (≤ 1.6 s). A frame-sliced search would fix it if it bothers players.
- HUD root with full-rect anchors overrode its size every frame → anchored top-left, sized manually.
- Online "Rematch" replaced the result panel with one titled DRAW while waiting for the opponent, so every
  online game looked like a draw (3.0.0). Now the panel stays and only the button says "Rematch requested…";
  `--autotest --online` checks it, `--autotest --aiwin` checks a real win against the AI.
- The Android build template was unzipped by hand without `android/build/.gdignore`: Godot then imported its
  icons, and the stray `*.webp.import` files broke Gradle (`mergeReleaseResources`). Keep the `.gdignore` there.
