class_name Options
extends Node
## What the player can set: volumes, window or fullscreen, graphics, controller shake and how good bots are. It remembers them and applies them.
## The screen for it is ui/settings.gd. To change what a graphics level does, edit LEVELS.

signal changed
signal restyled            ## the art style is another one now: make everything that is on screen again

const FILE := Style.FILE
const OLD_FILE := "user://ui.cfg"      ## Sound and music were plain on/off switches here until 5.1.
const SAVE_AFTER := 0.4                ## Seconds, so dragging a slider doesn't write the file every frame.

## scale: how sharp the 3D view is drawn (menus always stay sharp). contact: soft dark edges where things touch (SSAO).
## glow: bright things shine into the picture around them, in the themes that ask for it. shadow: size of the shadow picture.
## effects: how many bits, puffs and wreckage pieces fly about, from 0 to 1.
const LEVELS: Array[Dictionary] = [
	{"name": "Low", "text": "Fastest. A little blurry, with fewer flying bits.", "scale": 0.6, "msaa": Viewport.MSAA_DISABLED, "shadow": 1024, "contact": false, "glow": false, "effects": 0.4},
	{"name": "Medium", "text": "For laptops and older PCs.", "scale": 1.0, "msaa": Viewport.MSAA_2X, "shadow": 2048, "contact": false, "glow": true, "effects": 0.75},
	{"name": "High", "text": "Everything on. Best with a graphics card.", "scale": 1.0, "msaa": Viewport.MSAA_2X, "shadow": 4096, "contact": true, "glow": true, "effects": 1.0},
]

var music := 1.0           ## 0 to 1
var sound := 1.0
var fullscreen := false
var graphics := 2          ## a position in LEVELS
var shake := true          ## controller vibration
var close_up := true       ## the camera moves in during a fight. Off: always the whole arena
var jolt := true           ## the picture shakes on hits and explosions
var bots := 1              ## a position in Sim.SKILLS, for games on this computer

var _bots_picked := false  # until then the game suggests a level, see suggest_bots()
var _theme: String = Style.OFFERED[0]  # what the player chose, even if a test forces another one
var _save_in := -1.0
var _lit: Environment      # the arena light the graphics level was last applied to; every new arena brings its own


func _init() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(FILE) == OK:
		music = clampf(float(cfg.get_value("sound", "music", 1.0)), 0.0, 1.0)
		sound = clampf(float(cfg.get_value("sound", "effects", 1.0)), 0.0, 1.0)
		fullscreen = bool(cfg.get_value("picture", "fullscreen", false))
		graphics = clampi(int(cfg.get_value("picture", "graphics", 2)), 0, LEVELS.size() - 1)
		shake = bool(cfg.get_value("controller", "shake", true))
		_theme = str(cfg.get_value("picture", "theme", _theme))
		close_up = bool(cfg.get_value("picture", "close_up", true))
		jolt = bool(cfg.get_value("picture", "shake", true))
		_bots_picked = cfg.has_section_key("game", "bots")
		bots = clampi(int(cfg.get_value("game", "bots", 1)), 0, Sim.SKILLS.size() - 1)
		return
	if RenderingServer.get_video_adapter_type() in [RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU, RenderingDevice.DEVICE_TYPE_CPU]:
		graphics = 1
	if cfg.load(OLD_FILE) == OK:
		var on := bool(cfg.get_value("player", "sound", true))
		sound = 1.0 if on else 0.0
		music = 1.0 if on and bool(cfg.get_value("player", "music", true)) else 0.0


func _ready() -> void:
	_apply_sound()
	_apply_graphics()
	_apply_jolt()
	if fullscreen:
		_apply_window()


func _process(dt: float) -> void:
	if _save_in >= 0.0:
		_save_in -= dt
		if _save_in < 0.0:
			save()
	var now := get_viewport().find_world_3d().environment
	if now and now != _lit:
		_light(now)


func _exit_tree() -> void:
	if _save_in >= 0.0:
		save()


func save() -> void:
	_save_in = -1.0
	var cfg := ConfigFile.new()
	cfg.set_value("sound", "music", music)
	cfg.set_value("sound", "effects", sound)
	cfg.set_value("picture", "fullscreen", fullscreen)
	cfg.set_value("picture", "graphics", graphics)
	cfg.set_value("picture", "theme", _theme)
	cfg.set_value("picture", "close_up", close_up)
	cfg.set_value("controller", "shake", shake)
	cfg.set_value("picture", "shake", jolt)
	if _bots_picked:
		cfg.set_value("game", "bots", bots)
	cfg.save(FILE)


func set_music(to: float) -> void:
	music = clampf(to, 0.0, 1.0)
	_apply_sound()
	_touched()


func set_sound(to: float) -> void:
	sound = clampf(to, 0.0, 1.0)
	_apply_sound()
	_touched()


func set_fullscreen(on: bool) -> void:
	fullscreen = on
	_apply_window()
	_touched()


func set_graphics(level: int) -> void:
	graphics = clampi(level, 0, LEVELS.size() - 1)
	_apply_graphics()
	_touched()


## Changes the art style at once, also in the middle of a match. Only this computer sees it.
func set_theme(id: String) -> void:
	_theme = id
	if Style.ACTIVE != id:
		Style.use(id)
		for one in [Shapes, UiLook, Overlay]:  # everything that keeps colours of its own
			one.restyle()
		restyled.emit()
	_touched()


func set_close_up(on: bool) -> void:
	close_up = on
	_touched()


func set_shake(on: bool) -> void:
	shake = on
	_touched()


func set_jolt(on: bool) -> void:
	jolt = on
	_apply_jolt()
	_touched()


func set_bots(level: int) -> void:
	bots = clampi(level, 0, Sim.SKILLS.size() - 1)
	_bots_picked = true
	_touched()


## A level for someone who hasn't picked one.
func suggest_bots(level: int) -> void:
	if not _bots_picked and bots != level:
		bots = level
		changed.emit()


func _touched() -> void:
	_save_in = SAVE_AFTER
	changed.emit()


func _apply_sound() -> void:
	for pair in [["Music", music], ["Sfx", sound]]:
		var bus := AudioServer.get_bus_index(pair[0])
		if bus >= 0:
			AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(0.0001, pair[1] * pair[1])))  # squared, so half way sounds like half
			AudioServer.set_bus_mute(bus, pair[1] <= 0.0)


func _apply_window() -> void:
	get_window().mode = Window.MODE_FULLSCREEN if fullscreen else Window.MODE_WINDOWED


func _apply_jolt() -> void:
	CameraRig.strength = 1.0 if jolt else 0.0


func _apply_graphics() -> void:
	var l := LEVELS[graphics]
	SpellsView.detail = l.effects
	var view := get_viewport()
	view.scaling_3d_scale = l.scale
	view.msaa_3d = l.msaa
	RenderingServer.directional_shadow_atlas_set_size(l.shadow, true)
	var now := view.find_world_3d().environment
	if now:
		_light(now)


func _light(e: Environment) -> void:
	_lit = e
	if not e.has_meta("contact"):
		e.set_meta("contact", e.ssao_enabled)  # what the art style asked for
		e.set_meta("glow", e.glow_enabled)
	e.ssao_enabled = e.get_meta("contact") and LEVELS[graphics].contact
	e.glow_enabled = e.get_meta("glow") and LEVELS[graphics].glow
