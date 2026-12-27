class_name GameName
## The game's name, for everything players see inside the game. To rename it, change these two lines, and
## `config/name` in project.godot and the product name in export_presets.cfg.
## It was called Hex Tanks up to 6.0. The online room names and the settings folder keep that name on purpose:
## changing them would cut off older copies or lose saved settings.

const TEXT := "Treadful Magic"
static var rows: Array[String] = ["TREADFUL", "MAGIC"]  ## how the title screen stacks it, top row first. Up to three rows look good.
