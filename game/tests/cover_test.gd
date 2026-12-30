extends Node
## Looks for screens where one thing covers another, or sticks out of the window: in every theme, in windows of different shapes,
## with normal and large text, and with the names of keys and of controller buttons.
## godot --headless --path . --fixed-fps 12 res://tests/cover_test.tscn [-- theme]

const SHAPES := [Vector2i(1280, 720), Vector2i(1280, 960), Vector2i(1720, 720)]  # most of them, 4:3 and very wide
const STAGES := ["menu", "lobby_solo", "lobby", "lobby_starter", "guest", "lobby_teams", "lobby_boss", "lobby_hat", "lobby_ball", "lobby_custom", "guest_custom", "news", "news_count", "count", "count_late", "count_map", "count_wanted", "count_goal", "fight_goal", "count_goal_trophy", "fight_goal_trophy", "count_goal_gems", "fight_goal_gems", "count_goal_bells", "fight_goal_bells", "count_goal_paint", "fight_goal_paint", "count_goal_tour", "fight_goal_tour", "count_goal_race", "fight_goal_race", "count_goal_pinata", "fight_goal_pinata", "fight_goal_out", "fight_twist", "fight_goal_teams", "fight_late", "count_teams",
	"count_chaos", "count_boss", "count_hat", "count_ball", "fight", "fight_teams", "fight_hat", "fight_ball", "fight_long", "over", "over_boss", "hand", "hand_class", "hand_santa", "rule", "rule_out", "rule_three",
	"table", "table_early", "hand_last", "rule_last", "table_last", "table_teams", "table_santa", "table_news", "table_out", "rule_out_teams", "table_out_teams", "awards", "awards_teams", "awards_starter", "lobby_alone", "quest_map", "quest_cards", "quest_treasure", "quest_event", "quest_won", "quest_boss", "quest_hud",
	"players", "settings", "settings_see", "looks", "feats", "friends", "match_rules", "match_cards", "match_maps", "presets", "quest_sheet"]

var demo: Node
var bad := {}


func _ready() -> void:
	demo = load("res://ui/demo.tscn").instantiate()
	add_child(demo)
	var wanted := OS.get_cmdline_user_args()
	for id in Style.OFFERED:
		if wanted and not wanted.has(id):
			continue
		demo.ui.options.set_theme(id)
		await _frames(3)
		for shape in SHAPES:
			get_window().size = shape
			for big in [false, true]:
				demo.ui.options.set_big_text(big)
				await _frames(2)
				demo.ui.pad.active = big != (shape.y == 720)  # each kind of names with each size of text
				demo.ui._name_keys()
				for s in STAGES:
					await _look(s, "%s %dx%d %s text, %s" % [id, shape.x, shape.y, "large" if big else "normal", "controller" if demo.ui.pad.active else "keys"])
	for what in bad:
		print("WRONG ", what, "   in ", bad[what].size(), " looks, such as ", bad[what][0])
	print("cover: ", "all fine" if bad.is_empty() else "%d WRONG" % bad.size())
	get_tree().quit(mini(bad.size(), 1))


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _look(stage: String, how: String) -> void:
	var ui: Ui = demo.ui
	ui.hinted.clear()
	ui.toast.clear()
	demo.stage(stage)
	demo.paused = true
	await _frames(2)
	ui.hints._fought = 9.0  # what would wait a moment shows now
	await _frames(9)  # cards have landed
	var room := get_viewport().get_visible_rect().grow(2.0)
	var there := _things(ui)
	for i in there.size():
		var one: Dictionary = there[i]
		if one.words and not room.encloses(one.rect):
			_note("%s: \"%s\" sticks out" % [stage, one.name], how)
		for k in range(i + 1, there.size()):
			var top: Dictionary = there[k]
			if one.words and top.solid and top.layer >= one.layer and one.rect.grow(-3.0).intersects(top.rect.grow(-3.0)) and not one.node.is_ancestor_of(top.node) and not top.node.is_ancestor_of(one.node):
				_note("%s: \"%s\" covers \"%s\"" % [stage, top.name, one.name], how)


func _note(what: String, how: String) -> void:
	bad.get_or_add(what, []).append(how)


## Everything with words or a background, from back to front. A screen that darkens what is behind it may cover that.
func _things(ui: Ui) -> Array:
	var out := []
	var layer := 0
	for screen in ui.get_children():
		if not screen is Control or not screen.is_visible_in_tree():
			continue
		layer += 1
		if screen.find_children("*", "ColorRect", true, false).any(func(c): return c.is_visible_in_tree() and c.color.a > 0.2):
			out.clear()  # nobody reads what is behind it now
		for c: Control in screen.find_children("*", "Control", true, false):
			if not c.is_visible_in_tree() or c.size.x < 2.0 or _faint(c) or c.is_queued_for_deletion():
				continue
			var words: bool = (c is Label or c is Button or c is LineEdit) and c.text != ""
			var solid: bool = c is Button or c is PanelContainer or c is LineEdit or (c is Label and c.has_theme_stylebox_override("normal") and c.text != "")
			if words or solid:
				out.append({"node": c, "rect": c.get_global_transform() * _filled(c), "words": words, "solid": solid, "layer": layer,
					"name": (c.text if words else _first(c)).left(26).replace("\n", " ")})
	return out


## Is it, or something it is in, too see-through to be there?
func _faint(c: Node) -> bool:
	while c is CanvasItem:
		if c.modulate.a < 0.1:
			return true
		c = c.get_parent()
	return false


## The part of a control that shows something: a plain label is often wider than its words.
func _filled(c: Control) -> Rect2:
	var all := Rect2(Vector2.ZERO, c.size)
	if not c is Label or c.has_theme_stylebox_override("normal") or c.get_line_count() < 1:
		return all
	var wide := 0.0
	for line in c.text.split("\n"):
		wide = maxf(wide, c.get_theme_font("font").get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, c.get_theme_font_size("font_size")).x)
	wide = minf(wide, all.size.x)
	all.position.x = {HORIZONTAL_ALIGNMENT_CENTER: 0.5, HORIZONTAL_ALIGNMENT_RIGHT: 1.0}.get(c.horizontal_alignment, 0.0) * (all.size.x - wide)
	all.size.x = wide
	return all


func _first(c: Control) -> String:
	for l in c.find_children("*", "Label", true, false):
		if l.text:
			return l.text
	return c.name
