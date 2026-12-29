extends TreasureSim
## One tank against a whole side, for trying out solo fights that aren't in the game yet: see trip.gd.

var hero: Tank          # everyone else is on one side against this tank
var boost := {}         # tank -> what its stats are multiplied with, such as {"hp": 1.5, "dmg": 1.2}. "big" makes it a boss.
var why := ""           # what beat the hero: "foe", "self" or "world"
var ground := -1        # the map to play on, or -1 for the usual ones


func mates(a: Tank, b: Tank) -> bool:
	return a != b and a != null and b != null and a != hero and b != hero


func _fresh(p: Tank, at: Vector2) -> void:
	super(p, at)
	var more: Dictionary = boost.get(p, {})
	if more.get("big", false):
		p.s.r = minf(p.s.r * Modes.BOSS.r, Modes.BOSS.max_r)
		p.s.br *= Modes.BOSS.br
	for key in ["hp", "dmg", "spd", "rate"]:
		p.s[key] *= more.get(key, 1.0)
	p.size = p.s.r
	p.hp *= more.get("hp", 1.0)


func _next_map() -> int:
	return super() if ground < 0 else ground


func _seat() -> void:
	super()
	if ground < 0:
		return
	for i in tanks.size():
		var p := tanks[i]
		p.pos = Maps.seats(ground)[i]
		p.h = p.pos.angle_to_point(Vector2(W, H) / 2.0)
		p.aim = p.h


func _hurt(p: Tank, d: float, by: Tank, cause: int = Why.BOLT) -> void:
	super(p, d, by, cause)
	if p == hero and not p.alive and not why:
		why = "world" if by == null else ("self" if by == p else "foe")


## 1 when the hero won, 0 when they lost, -1 while it goes on.
func outcome() -> int:
	if not hero.alive:
		return 0
	return -1 if tanks.any(func(p): return p != hero and p.alive) else 1
