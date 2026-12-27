class_name GameName
## The game's name, for everything players see inside the game. To rename it, change these two lines, and
## `config/name` in project.godot and the product name in export_presets.cfg.
## It was called Hex Tanks up to 6.0. The online room names, the settings folder and the download keep that name on purpose:
## changing them would cut off older copies, lose saved settings or break links.

const TEXT := "Treadful Magic"
static var rows: Array[String] = ["TREADFUL", "MAGIC"]  ## how the title screen stacks it, top row first. Up to three rows look good.
