class_name Chat
## What players can say to each other with a button: phrases from the wheel, small faces for card picks, and marks for teammates.
##
## All of it goes through the controls as `taunt_kind` and comes back in Sim.Ev.TAUNT, or Sim.Ev.CALL for a mark, so it needs no
## packets of its own. The numbers go online: add at the end of LINES and FACES, never reorder. The four taunts on keys 1 to 4
## are Cards.TAUNTS, and what rivals and bosses say has the numbers in between, see Rivals.

const MARK := 140                ## The player marks a spot. The host works out what for, see Call.
const FACE := 144                ## From here on, FACES: how a card that someone picked goes down.
const FIRST := 160               ## From here on, LINES.
const MOST := 4.0                ## So many things in a row, then
const AGAIN := 2.2               ## one more every so many seconds.
const GAP := 0.5                 ## Seconds between two of them.
const GRID := 5.1                ## A marked spot is sent in steps of this many arena units, one byte each way.
const NEAR := 75.0               ## A mark this close to a tank means that tank.

## What a mark says: a spot on the floor, a foe, a teammate, or the player themselves.
enum Call { HERE, FOE, MATE, HELP }

const FACES: Array[String] = ["Love it", "Ha ha", "Whoa", "Grr"]

const LINES: Array[String] = [
	"Behind you!", "So close!", "Missed me!", "Truce?", "Revenge!", "Not the hat!", "All part of my plan.", "Nice shot!",  # in a fight
	"Stay together!", "On my way!", "Wait for me!", "You go first.", "Sorry!",                # with teammates
	"Good luck!", "Hurry up!", "Still reading!", "I wanted that!", "You'll regret that.", "Trust me.", "Uh-oh.", "Tough choice!",  # over the cards
	"Ready?", "One more!", "Good game!", "Back in a minute!", "Someone's coming.", "Last one!", "Love the hat!", "Rematch!",  # before and after a match
]

## The eight phrases on the wheel, clockwise from the top.
const FIGHT := ["Nice shot!", "So close!", "Missed me!", "Behind you!", "Truce?", "All part of my plan.", "Not the hat!", "Revenge!"]
const TEAM := ["Nice shot!", "On my way!", "Stay together!", "Behind you!", "Sorry!", "You go first.", "Wait for me!", "Revenge!"]
const CARDS := ["Good luck!", "Hurry up!", "Still reading!", "I wanted that!", "Uh-oh.", "You'll regret that.", "Tough choice!", "Trust me."]
const LOBBY := ["Ready?", "One more!", "Good game!", "Back in a minute!", "Last one!", "Someone's coming.", "Love the hat!", "Rematch!"]


## The number of a phrase.
static func at(line: String) -> int:
	return FIRST + LINES.find(line)


## What the wheel offers now.
static func wheel(ph: int, team: bool) -> Array:
	match ph:
		Sim.Ph.LOBBY, Sim.Ph.WIN:
			return LOBBY
		Sim.Ph.DRAFT:
			return CARDS
	return TEAM if team else FIGHT


static func is_face(kind: int) -> bool:
	return kind >= FACE and kind < FACE + FACES.size()


## Whether a player may send this. Only bots say the lines of rivals and bosses.
static func allowed(kind: int) -> bool:
	return (kind >= 0 and kind < Cards.TAUNTS.size()) or kind == MARK or is_face(kind) or (kind >= FIRST and kind < FIRST + LINES.size())


## The words for a number in an event, whoever said it.
static func words(kind: int) -> String:
	if kind >= FIRST and kind < FIRST + LINES.size():
		return LINES[kind - FIRST]
	return FACES[kind - FACE] if is_face(kind) else Rivals.words(kind)


## What stands beside a mark. `name` is whoever is meant.
static func call_words(what: int, name: String) -> String:
	match what:
		Call.FOE: return "Get %s!" % name
		Call.MATE: return "%s!" % name
		Call.HELP: return "Help!"
	return "Here!"


## A spot in the arena as two bytes, and back.
static func pack_spot(at_: Vector2) -> Vector2i:
	return Vector2i(clampi(roundi(at_.x / GRID), 0, 255), clampi(roundi(at_.y / GRID), 0, 255))


static func spot(small: Vector2i) -> Vector2:
	return Vector2(minf(small.x * GRID, Sim.W), minf(small.y * GRID, Sim.H))


## A face as a paper sticker, drawn on any control. `r` is its radius.
static func draw_face(on: CanvasItem, kind: int, mid: Vector2, r: float, rim: Color, ink: Color) -> void:
	on.draw_circle(mid + Vector2(0, r * 0.09), r * 1.2, Color(ink, 0.45))
	on.draw_circle(mid, r * 1.2, ink)
	on.draw_circle(mid, r * 1.12, rim)
	on.draw_circle(mid, r * 0.9, Color("ff8d6b") if kind - FACE == 3 else Color("ffd84a"))
	var w := maxf(2.0, r * 0.13)
	var eye := Vector2(r * 0.36, -r * 0.18)
	match kind - FACE:
		0:  # hearts for eyes
			for s in [-1.0, 1.0]:
				_heart(on, mid + Vector2(eye.x * s, eye.y), r * 0.33, Color("e0344f"))
			on.draw_arc(mid + Vector2(0, r * 0.12), r * 0.42, 0.35, PI - 0.35, 14, ink, w, true)
		1:  # eyes shut, laughing
			for s in [-1.0, 1.0]:
				var e := mid + Vector2(eye.x * s, eye.y)
				on.draw_polyline([e + Vector2(-r * 0.18, r * 0.08), e + Vector2(0, -r * 0.12), e + Vector2(r * 0.18, r * 0.08)], ink, w, true)
			var mouth := PackedVector2Array()
			for i in 13:
				mouth.append(mid + Vector2(0, r * 0.12) + Vector2.from_angle(PI * i / 12.0) * r * 0.5)
			on.draw_colored_polygon(mouth, ink)
			on.draw_circle(mid + Vector2(0, r * 0.42), r * 0.16, Color("e0344f"))
		2:  # wide eyes, round mouth
			for s in [-1.0, 1.0]:
				on.draw_circle(mid + Vector2(eye.x * s, eye.y), r * 0.22, Color.WHITE)
				on.draw_circle(mid + Vector2(eye.x * s, eye.y), r * 0.1, ink)
			on.draw_circle(mid + Vector2(0, r * 0.42), r * 0.22, ink)
		_:  # cross
			for s in [-1.0, 1.0]:
				var e := mid + Vector2(eye.x * s, eye.y)
				on.draw_circle(e + Vector2(0, r * 0.1), r * 0.12, ink)
				on.draw_line(e + Vector2(r * 0.24 * s, -r * 0.2), e + Vector2(-r * 0.16 * s, 0), ink, w, true)
			on.draw_arc(mid + Vector2(0, r * 0.66), r * 0.34, PI + 0.4, TAU - 0.4, 12, ink, w, true)


static func _heart(on: CanvasItem, mid: Vector2, r: float, colour: Color) -> void:
	for s in [-0.42, 0.42]:
		on.draw_circle(mid + Vector2(r * s, -r * 0.25), r * 0.52, colour)
	on.draw_colored_polygon([mid + Vector2(-r * 0.88, -r * 0.02), mid + Vector2(r * 0.88, -r * 0.02), mid + Vector2(0, r * 0.95)], colour)


## A speech bubble whose tip points at `tip`. It opens downwards from the tip if `below`, else it stands on it. Returns its box.
static func draw_bubble(on: CanvasItem, tip: Vector2, text: String, size: int, rim: Color, ink: Color, below := false, shift := 0.0) -> Rect2:
	var font := Overlay.FONT
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var box := Rect2(tip.x + shift - wide / 2.0 - 10.0, tip.y + 12.0 if below else tip.y - 22.0 - size, wide + 20.0, size + 10.0)
	var y := box.position.y if below else box.end.y
	var base := clampf(tip.x, box.position.x + 14.0, maxf(box.position.x + 14.0, box.end.x - 14.0))
	on.draw_colored_polygon([Vector2(base - 9, y), Vector2(base + 9, y), tip], ink)
	on.draw_rect(box.grow(5.0), ink)
	on.draw_rect(box.grow(3.0), rim)
	on.draw_rect(box, Color.WHITE)
	on.draw_string(font, Vector2(box.position.x + 10.0, box.position.y + size * 0.86 + 3.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, ink)
	return box
