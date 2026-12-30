class_name Options
extends Node
## What the player can set: volumes, window or fullscreen, graphics, what makes the game easier to see, and how good bots are. It remembers them and applies them.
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
var jolt := 1.0            ## how much the picture shakes on hits and explosions, 0 to 1
var flashes := 1.0         ## how bright sudden flashes are, 0 to 1. Below 1, blinking warnings also slow down to under two a second
var big_text := false
var aim_line := true       ## dots that show where the next shot goes, see Crosshair
var chat := true           ## whether to show what others say, see Ui.hears()
var bots := 1              ## a position in Sim.SKILLS, for games on this computer

var _bots_picked := false  # until then the game suggests a level, see suggest_bots()
var _theme: String = Style.OFFERED[0]  # what the player chose, even if a test forces another one
var _save_in := -1.0
var _lit: Environment      # the arena light the graphics level was last applied to; every new arena brings its own


func _init() -> void:
	_load()
	if UiLook.bigger != big_text:  # letters were sized before the settings were read
		UiLook.bigger = big_text
		UiLook.restyle()


func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(FILE) == OK:
		music = clampf(read(cfg, "sound", "music", 1.0), 0.0, 1.0)
		sound = clampf(read(cfg, "sound", "effects", 1.0), 0.0, 1.0)
		fullscreen = read(cfg, "picture", "fullscreen", false)
		graphics = clampi(read(cfg, "picture", "graphics", 2), 0, LEVELS.size() - 1)
		shake = read(cfg, "controller", "shake", true)
		_theme = read(cfg, "picture", "theme", _theme)
		close_up = read(cfg, "picture", "close_up", true)
		var was: Variant = cfg.get_value("picture", "shake", 1.0)  # on or off until 7.0
		jolt = clampf(float(was), 0.0, 1.0) if was is bool or was is float or was is int else 1.0
		flashes = clampf(read(cfg, "access", "flashes", 1.0), 0.0, 1.0)
		big_text = read(cfg, "access", "big_text", false)
		aim_line = read(cfg, "game", "aim_line", true)
		chat = read(cfg, "game", "chat", true)
		_bots_picked = cfg.has_section_key("game", "bots")
		bots = clampi(read(cfg, "game", "bots", 1), 0, Sim.SKILLS.size() - 1)
		return
	if RenderingServer.get_video_adapter_type() in [RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU, RenderingDevice.DEVICE_TYPE_CPU]:
		graphics = 1
	if cfg.load(OLD_FILE) == OK:
		var on: bool = read(cfg, "player", "sound", true)
		sound = 1.0 if on else 0.0
		music = 1.0 if on and read(cfg, "player", "music", true) else 0.0


## A setting from a file that may be damaged or edited by hand: a value of another kind than `usual` counts as missing.
static func read(cfg: ConfigFile, section: String, key: String, usual: Variant) -> Variant:
	var v: Variant = cfg.get_value(section, key, usual)
	if (v is int or v is float) and (usual is int or usual is float) and is_finite(v):
		return v
	return v if typeof(v) == typeof(usual) and not v is float else usual


func _ready() -> void:
	_apply_sound()
	_apply_graphics()
	_apply_jolt()
	_apply_flashes()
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
	cfg.set_value("access", "flashes", flashes)
	cfg.set_value("access", "big_text", big_text)
	cfg.set_value("access", "clear_colours", Style.CLEAR)
	cfg.set_value("access", "shapes", Style.MARKS)
	cfg.set_value("game", "aim_line", aim_line)
	cfg.set_value("game", "chat", chat)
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
		_remake()
	_touched()


## Makes everything on screen again, for a change that colours or letters depend on.
func _remake() -> void:
	for one in [Shapes, UiLook, Overlay]:  # everything that keeps colours of its own
		one.restyle()
	_apply_flashes()
	restyled.emit()


## Turning the clear colours on also turns the shapes on. They can be turned off again by themselves.
func set_clear_colours(on: bool) -> void:
	if on != Style.CLEAR:
		Style.CLEAR = on
		Style.MARKS = Style.MARKS or on
		_remake()
	_touched()


func set_marks(on: bool) -> void:
	if on != Style.MARKS:
		Style.MARKS = on
		_remake()
	_touched()


func set_big_text(on: bool) -> void:
	if on != big_text:
		big_text = on
		UiLook.bigger = big_text
		_remake()
	_touched()


func set_flashes(to: float) -> void:
	flashes = clampf(to, 0.0, 1.0)
	_apply_flashes()
	_touched()


func set_close_up(on: bool) -> void:
	close_up = on
	_touched()


func set_aim_line(on: bool) -> void:
	aim_line = on
	_touched()


func set_chat(on: bool) -> void:
	chat = on
	_touched()


func set_shake(on: bool) -> void:
	shake = on
	_touched()


func set_jolt(to: float) -> void:
	jolt = clampf(to, 0.0, 1.0)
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
	CameraRig.strength = jolt


func _apply_flashes() -> void:
	SpellsView.flashes = flashes
	Overlay.flashes = flashes
	Shapes.flash_paint().albedo_color.a = 0.8 * flashes
	RenderingServer.global_shader_parameter_set("blink_rate", 1.0 if flashes >= 1.0 else 0.3)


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
