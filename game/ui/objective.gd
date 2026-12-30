class_name UiObjective
extends Control
## What this round is about, in words. The banner says it before the round (job()), and a slim strip under the scores all through the
## fight (now()): first what to do this moment, then how far you are. Plain rounds, where the last one standing wins, have no strip.
## The words at the arrow in the arena are in goal_view.gd.

const GAP := 6.0             ## between the scores and the strip

## On a map with a goal of its own: the banner's big words, and how to do it. %d is what it takes.
const JOBS := {
	"trophy": ["Bring home the trophy!", "Drive over it to pick it up, then carry it back to your start."],
	"ring": ["Own the ring!", "Drive in to make it yours. It has to be yours for %d seconds in total."],
	"gems": ["Collect %d gems!", "Drive over a gem to pick it up. A new one lands after each."],
	"bells": ["Ring the bell %d times!", "Shoot the glowing bell. After each hit another one glows."],
	"paint": ["Paint %d bumpers!", "Shoot a bumper to give it your colour. Others can paint over it."],
	"tour": ["Collect all %d stars!", "Drive over the star in every room."],
	"race": ["Race through %d gates!", "Drive clockwise. Your next gate is the golden one."],
	"pinata": ["Smash the pinata!", "Keep shooting it. Whoever does enough damage first wins."],
}
## In a round with a twist and nothing else to do.
const TWISTS := {
	"table": "Stay clear of the lava",
	"main": "This round counts twice",
	"again": "Everyone comes back once",
	"first": "Your first cast hits triple",
	"rescue": "Rescue your teammate again and again",
}

var ui: Ui
var _tag: PanelContainer
var _text: Label
var _job := ""


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_tag = UiLook.tag("", UiLook.PANEL_LOW, 22, Color.WHITE)
	add_child(_tag)
	_text = _tag.get_node("Text")
	visible = false


## Every frame. `top` is where the scores end. True while it shows.
func refresh(top: float) -> void:
	var said := now(ui) if ui.phase() == Sim.Ph.FIGHT else []
	visible = not said.is_empty()
	if not visible:
		_job = ""
		return
	var text: String = said[0] + ("   " + said[1] if said[1] else "")
	if _text.text != text:
		_text.text = text
		UiLook.fit(_text, get_viewport_rect().size.x * 0.6, 22)
	_tag.reset_size()
	_tag.position = Vector2((get_viewport_rect().size.x - _tag.size.x) / 2.0, top + GAP)
	if said[0] != _job:  # only news moves, a count that goes up doesn't
		_job = said[0]
		_tag.pivot_offset = _tag.size / 2.0
		_tag.scale = Vector2.ONE * 1.2
		create_tween().tween_property(_tag, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Where it ends, for what has to stay below it.
func bottom() -> float:
	return _tag.position.y + _tag.size.y if visible else 0.0


## For the banner: big words, how to do it, and what else wins. [] if being the last one standing is all.
static func job(ui: Ui) -> Array:
	if ui.snap.get("goal", []):
		var many := SimGoal.goal_need(ui.snap.map, ui.mode(), ui.roster.players.size())
		var words: Array = JOBS[Maps.LIST[ui.snap.map].win.kind].map(func(t): return t % many if "%d" in t else t)
		return words + ["Being the last %s standing wins too." % ("team" if Modes.teams(ui.mode()) else "one")]
	if Modes.hat_mode(ui.mode()):
		return ["Wear the golden hat!", "Drive over it to put it on. %d seconds in total win." % Modes.hold(ui.snap.get("twist", -1)), "Fizzled tanks come back."]
	if Modes.ball_mode(ui.mode()):
		return ["Spill their cauldrons!", "Shoot the big ball into them. %d spills close one, and the last one open wins." % Modes.BALL.spills, "Guard your own. Fizzled tanks come back."]
	return []


## During the fight: what to do, and how far along. [] for a plain round.
static func now(ui: Ui) -> Array:
	var me: int = ui.my_colour
	var mine: Dictionary = ui.tank(me)
	var playing: bool = not mine.is_empty() and mine.alive and not mine.get("ghost", false)
	var goal: Array = ui.snap.get("goal", [])
	if goal:
		return _goal_now(ui, goal, me, playing)
	if Modes.hat_mode(ui.mode()):
		return _hat_now(ui, me, playing)
	if Modes.ball_mode(ui.mode()):
		return ["Shoot the ball into someone else's cauldron" if playing else "The last open cauldron wins", ""]
	var twist: int = ui.snap.get("twist", -1)
	if twist < 0 or ui.boss() >= 0:
		return []
	var id: String = Twists.LIST[twist].id
	if id == "wanted":
		var who := Twists.ahead(ui.roster.players, ui.mode())
		if who < 0 or not ui.tank(who).get("alive", false):
			return []
		return ["You are wanted: stay alive" if who == me else "Get %s for full health" % _name(ui, who), ""]
	return [TWISTS[id], ""] if TWISTS.has(id) and (playing or id == "main") else []


static func _goal_now(ui: Ui, goal: Array, me: int, playing: bool) -> Array:
	var kind: String = Maps.LIST[ui.snap.map].win.kind
	var need := SimGoal.goal_need(ui.snap.map, ui.mode(), ui.roster.players.size())
	var share := {}
	var best := -1
	for q in goal[6]:
		share[q[0]] = q[1] / 200.0
		if q[1] > 0 and (best < 0 or share[q[0]] > share[best]):
			best = q[0]
	var by: int = goal[2] - 1
	var ours: bool = by >= 0 and (by == me or _mates(ui, by, me))
	if kind == "trophy":
		if by < 0:
			return ["Grab the trophy" if playing else "Nobody has the trophy", ""]
		if by == me:
			return ["Bring it home!", ""]
		return ["Protect %s and the trophy" % _name(ui, by) if ours and playing else "Stop %s! They have the trophy" % _name(ui, by) if playing else "%s has the trophy" % _name(ui, by), ""]
	if not playing:
		return ["%s is closest" % _name(ui, best), _count(kind, share[best], need)] if best >= 0 else []
	var count := _count(kind, share.get(me, 0.0), need)
	match kind:
		"ring":
			if goal[5]:
				return ["Chase them out of the ring", count]
			return ["Drive into the ring" if by < 0 else "The ring is yours: guard it" if ours else "Drive in and take %s's ring" % _name(ui, by), count]
		"gems": return ["Grab the next gem", count]
		"bells": return ["Shoot the glowing bell", count]
		"paint": return ["Shoot bumpers to paint them", count]
		"tour": return ["Drive over the stars", count]
		"race": return ["Drive through the golden gate", count]
	return ["Shoot the pinata", count]


static func _count(kind: String, share: float, need: int) -> String:
	if kind == "pinata":
		return "%d%%" % floori(share * 100.0)
	return ("%d of %d s" if kind == "ring" else "%d of %d") % [floori(share * need + 0.01), need]


static func _hat_now(ui: Ui, me: int, playing: bool) -> Array:
	var hold: float = Modes.hold(ui.snap.get("twist", -1))
	for t in ui.snap.tanks:
		if t.get("hat", false):
			var left := "%d s left" % ceili((1.0 - t.worn) * hold)
			return ["Keep the hat on!" if t.c == me else "Shoot %s for the hat" % _name(ui, t.c) if playing else "%s has the hat" % _name(ui, t.c), left]
	return ["Put on the golden hat" if playing else "Nobody has the hat", ""]


static func _mates(ui: Ui, a: int, b: int) -> bool:
	return b >= 0 and Modes.teams(ui.mode()) and Modes.side(ui.mode(), a) == Modes.side(ui.mode(), b)


static func _name(ui: Ui, c: int) -> String:
	var all: String = ui.player(c).get("name", "Someone")
	return all if all.length() <= 12 else all.left(11) + "."
