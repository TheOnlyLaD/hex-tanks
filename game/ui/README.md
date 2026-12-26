# Screens

- `ui.tscn` is every screen. `ui.gd` lists what to call and what it reports back.
- `look.gd` holds every colour, font, corner and size. The style comes from `scripts/style.gd`: each value has one entry per style.
- Card pictures go in `art/<style>/<card id>.webp`, 672 x 432. Cards without one show a plain stand-in.
- `art/source/` draws the cardboard pictures: `python3 art.py svg && node render.mjs svg png` (needs Playwright), then save as WebP.
- `paper/` is the cut-paper look: boxes, tape, the title, and two grain textures.
- `demo.tscn` (open it, press F6) plays the real rules on a flat arena. F1 to F7 jump between screens.
- `tests/ui_test.tscn` clicks through everything: `godot --headless --path . res://ui/tests/ui_test.tscn`
