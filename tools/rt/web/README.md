# Web / phone playtest build (77.64)

- Export preset: `web_export_presets.cfg` (preset "Web": single-threaded, no extensions, 16:9 letterbox via
  `window/stretch/aspect="keep"` and a black clear colour in the export copy's project.godot).
- Templates: Godot 4.7.2 `web_nothreads_release.zip` / `web_nothreads_debug.zip` in
  `~/.local/share/godot/export_templates/4.7.2.stable/`.
- After exporting, paste `rotate_snippet.html` before `</head>` in `index.html`: on a phone held upright it covers
  the game with "turn your phone sideways", and the first tap goes full-screen and locks landscape (Android; iOS
  only shows the prompt).
- Hosted for playtests on GitHub Pages (repo `inlieuofalbert-sketch/albi-logprzrr77r728gy`, branch main, root).
- Touch: `RT_TOUCH=1 ... -s res://tools/rt/v8/touch_checks.gd` drives real ScreenTouch / ScreenDrag events.
