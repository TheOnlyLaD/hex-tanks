class_name StatSheet
## A tank's stats the way a player reads them: a name and a number for each. Cards show what they change by comparing two of these,
## so a card can't leave anything out. tests/content_test.gd fails for a stat that neither has a row here nor is in IN_WORDS.

## Stats that only switch something on, which the card's own text describes.
const IN_WORDS := ["umbrella", "change", "dog", "dozer", "rabbit", "wrecking", "truck", "axel", "hard", "van", "feedback", "chord", "bass", "wave", "bless", "ghost", "hook", "trade", "wiggle", "hungry", "glue", "cannon", "mirror", "jumpy", "decoy",
	"orbit", "freeze", "drain", "pinball", "soup", "disco", "cactus", "council", "unholy", "cooker", "scorpion", "trade_bomb", "snake", "buffet",
	"policy", "burn", "finale", "trojan", "brain", "pocket", "quiz", "swift", "blower", "kitchen", "smoke", "popstar", "getaway", "sniper", "cloak",
	"plough", "chill", "ticket", "rev", "helping", "lost", "freezer", "gift", "flip", "rites", "souls", "soul", "mosquito", "parcel", "bouncy_castle", "fridge",
	"deal", "therapy",
	"train", "runaway", "powder", "splash", "tube", "whirl", "clock", "cuckoo", "bomb", "twice",
	"cables", "body", "aid", "five", "doors", "hats", "through", "brew", "bonk"]


## Every row by name: [number, text, whether less is better].
static func of(s: Dictionary) -> Dictionary:
	var base := Cards.BASE
	var out := {}
	var share := 1.0
	var count: int = s.n
	if s.shotgun:
		share = 0.23 if s.sand else 0.31
		count += 8 if s.sand else 4
	if s.stutter:
		share *= 0.31 if s.stutter > 4 else 0.46
	var hurt: float = s.dmg * share
	var small := 0.8 if s.shotgun else 1.0
	if s.double:
		out["Damage"] = [hurt * 1.35, "0 or %d" % roundi(hurt * 2.7)]
	elif s.dice:
		out["Damage"] = [hurt * 1.18, "%d to %d" % [roundi(hurt * 0.25), roundi(hurt * 2.9)]]
	elif s.drums:
		out["Damage"] = [hurt * 1.4, "%d to %d" % [roundi(hurt), roundi(hurt * 1.8)]]
	else:
		out["Damage"] = [hurt, "%d" % roundi(hurt) if hurt >= 10.0 else "%.1f" % hurt]
	out["Casts a second"] = [1.0 / s.rate, "%.1f" % (1.0 / s.rate)]
	out["Bolts a cast"] = _count(count * (1 + s.stutter + s.volley))
	out["Bolt speed"] = _percent(s.bs / base.bs)
	out["Bolt size"] = _percent(s.br * small / base.br)
	out["Bolts last"] = _seconds(s.life * (0.34 if s.shotgun else 1.0))
	out["Bounces"] = _count(s.bounce)
	out["Aim wobble"] = [s.spread, "%d°" % roundi(rad_to_deg(s.spread)), true]
	if not s.hook:
		out["Knockback"] = _percent(s.kb * (0.35 if s.shotgun else 1.0) / base.kb)
	out["Drive speed"] = _percent(s.spd / base.spd)
	out["Tank size"] = _percent(s.r / base.r, true)
	out["Ward wait"] = _seconds(s.ward_cd, true)
	out["Ward lasts"] = [s.ward_t, "%.2f s" % s.ward_t]
	out["Hop wait"] = _seconds(s.hop_cd, true)
	out["Hop distance"] = _percent(s.hop_v * s.hop_t / (base.hop_v * base.hop_t))
	out["Landing damage"] = _count(s.stomp)

	# Only for tanks that have it.
	if s.vamp:
		out["Hits heal you"] = _percent(s.vamp)
	if s.regen:
		out["Health a second"] = [s.regen, "%.1f" % s.regen]
	if s.homing:
		out["Homing a second"] = _turn(s.homing)
	if s.steer:
		out["Steering a second"] = _turn(s.steer)
	if s.magnet:
		out["Slow zone (tanks)"] = _tanks(Sim.CRAWL_OUT + Sim.CRAWL_MORE * (s.magnet - 1.0))
	if s.rush:
		out["Speeds up"] = _percent(s.bs * s.rush / base.bs)
	if s.split:
		out["Splits into"] = _count(int(pow(s.fan, s.split)))
		out["Damage a piece"] = _count(hurt * pow(0.55, s.split))
	if s.boom:
		out["Blast reach (tanks)"] = _tanks(s.boom)
		out["Blast damage"] = _count(hurt * (0.6 + s.boom / 300.0))
	if s.grow:
		out["Damage gain a second"] = _count(15 * s.grow)
		out["Growth a second"] = _percent(s.grow * s.grow_rate / base.br)
		out["Biggest bolt"] = _percent(s.max_r / base.br)
	if s.ret:
		out["Returning damage"] = _count(hurt * 1.6)
	if s.slow:
		out["Slows for"] = _seconds(s.slow)
	if s.rear:
		out["Bolts backward"] = _count(s.rear)
	if s.side:
		out["Bolts around the side"] = _count(2 * s.side)
	if s.echo:
		out["Repeats a cast"] = _count(s.echo)
	if s.itch:
		out["Itch damage"] = _count(s.itch * (10 if s.itch_deep else 6))
	if s.charge:
		out["Wound-up damage"] = _times(s.charge)
		out["Wound-up size"] = _times(s.charge_r)
	if s.sticky:
		out["Bolts stay stuck"] = _seconds(s.stick_t)
		out["Stuck bolts"] = _count(s.stick_n)
	if s.second:
		out["Stops in the air"] = _count(s.second)
	if s.muddle:
		out["Muddles for"] = _seconds(s.muddle)
	if s.fumble:
		out["Fumbles for"] = _seconds(s.fumble)
	if s.puff:
		out["Puffs a hit"] = _count(s.puff)
	if s.kick:
		out["Sign damage"] = [s.kick, "+%d%%" % roundi(s.kick * 100.0)]
	if s.rocks:
		out["Rock damage"] = _count(36 if s.encore else 38)
		out["Rock every"] = [1 if s.encore else 3, "cast" if s.encore else "3 casts", true]
	if s.ram:
		out["Ram damage"] = _count(s.ram)
	if s.mine:
		out["Potion every"] = _seconds(Sim.potion_wait(s), true)
	if s.quill:
		out["Bolts when hit"] = _count(s.quill)
	if s.lives:
		out["Comebacks"] = _count(s.lives)
	if s.owl:
		out["Owl casts every"] = _seconds(1.5 / s.owl, true)
	if s.panic:
		out["Panics at health"] = [s.panic, "always" if s.panic >= 1.0 else "%d%%" % roundi(s.panic * 100.0)]
	if s.popper:
		out["Bolts a hop"] = _count(6 * s.popper)
	if s.pan:
		out["Frying pans"] = _count(s.pan)
	if s.gnome:
		out["Gnome every"] = _seconds(3.5 if s.party else 6.0 / s.gnome, true)
		out["Gnomes at once"] = _count(maxi(3 if s.party else 1, s.gnome))
	if s.bubble:
		out["Bubble back in"] = _seconds(7.0 / s.bubble, true)
	if s.lap:
		out["Lap lasts"] = _seconds(s.lap)
	if s.chair:
		out["Seated casting"] = [s.chair, "+%d%%" % (50 * s.chair)]
	if s.vanish:
		out["Invisible for"] = _seconds(s.vanish)
	if s.mend:
		out["Soup heals"] = _count(s.mend)
	if s.space:
		out["Ward shove"] = _percent(s.space / base.kb)
	if s.payback > 1.0:
		out["Hit after ward"] = _times(s.payback * (0.8 if s.revenge else 1.0))
	if s.bump:
		out["Flat for"] = _seconds(s.bump)
	if s.rouser:
		out["Stones a boulder"] = _count(s.rouser)
	if s.castle:
		out["Shields"] = _count(s.castle)
		out["Shield damage"] = _count(roundi(s.bash))
	if s.edges:
		out["Shield bounces"] = _count(SimCastle.SKIPS + s.edges)
	if s.show:
		out["Doubles"] = _count(s.show)
	if s.trick > 1.0:
		out["Hit after a swap"] = _times(s.trick)
	if s.hearse:
		out["Ghost for"] = _seconds(s.hearse)
		out["Back with health"] = _count(s.grave)
	if s.steals:
		out["Haunting steals"] = _count(s.steals)
	if s.carry:
		out["Little ghosts hold for"] = _seconds(s.carry)
	if s.sip:
		out["Health a catch"] = _count(s.sip)
	if s.shed:
		out["Flowers"] = _count(s.shed)
	if s.compost:
		out["Bolts a dead flower"] = _count(s.compost)
	if s.trap:
		out["Holds for"] = _seconds(s.trap)
	if s.regrow:
		out["Grows back in"] = _seconds(s.regrow, true)
	if s.truck:
		out["Speed on your ice"] = _percent(s.spd * s.skate / base.spd)
	if s.scoop:
		out["Hits on your ice"] = [s.scoop, "+%d%%" % roundi(s.scoop * 100.0)]
	if s.wagons:
		out["Wagons"] = [s.train + s.wagons, "%d, up to %d" % [s.train, s.wagons]]
	if s.dining:
		out["Health a wagon"] = _count(s.dining)
	if s.sub:
		out["Dives for"] = _seconds(s.sub)
	if s.kraken:
		out["Tentacles hold for"] = _seconds(s.kraken)
	if s.second_wind:
		out["Second wind for"] = _seconds(s.second_wind)
	if s.snap:
		out["Ward chills for"] = _seconds(s.snap)
	if s.blink:
		out["Ward zap (tanks)"] = _tanks(s.blink)
	if s.fame:
		out["Fame lasts"] = _seconds(s.fame)
	if s.steal:
		out["Can steal"] = [s.steal, "1 a round" if s.steal == 1 else "%d a tank" % s.steal]
	if s.shark:
		out["Shark bite"] = _count(roundi(s.shark))
	if s.agent:
		out["Fame pays you"] = _percent(s.agent)
	if s.hug:
		out["Ward pulls (tanks)"] = _tanks(s.hug)
	if s.daze:
		out["Leaves them dizzy"] = _seconds(s.daze)
	if s.sugar:
		out["Sugar rush lasts"] = _seconds(s.sugar)
	if s.misery:
		out["Pain shared"] = _percent(s.misery)
	out["Health"] = _count(s.hp)
	return out


## What taking a card changes for a tank that holds `cards`: see changes(). Counts a fusion it completes and the oldest card it pushes
## out. `finds` are the treasures of the solo adventure.
static func card(which: int, cards := [], rules := [], custom := Custom.plain(), finds := []) -> Array:
	var then := cards + [which]
	Cards.trim(then)
	var from := Modes.stats(cards, rules, custom)
	var to := Modes.stats(then, rules, custom)
	Treasures.improve(from, finds)
	Treasures.improve(to, finds)
	return changes(from, to)


## What changes from one tank to another: a list of [true for better, name, before, after, how much], the better ones first and the
## biggest change first among those. "before" is "" for something new. "how much" is 1 for something new, twice as much or half as much.
static func changes(from: Dictionary, to: Dictionary) -> Array:
	var a := of(from)
	var b := of(to)
	var out := []
	for k in b:
		var was: Array = a.get(k, [0.0, "", b[k].size() > 2])
		if was[1] == b[k][1]:
			continue
		var less: bool = b[k].size() > 2 and b[k][2] and was[1] != ""
		out.append([b[k][0] < was[0] if less else b[k][0] > was[0], k, was[1], b[k][1], _much(was, b[k])])
	for i in out.size():  # equal ones stay in the order of the rows
		out[i][4] -= i * 0.0001
	out.sort_custom(func(l, m): return l[4] > m[4])
	return out.filter(func(l): return l[0]) + out.filter(func(l): return not l[0])


static func _much(was: Array, now: Array) -> float:
	if was[1] == "" or was[0] <= 0.0 or now[0] <= 0.0:
		return 1.0
	return minf(1.0, absf(log(now[0] / was[0])) / log(2.0))


static func _count(n: float) -> Array:
	return [n, str(roundi(n))]


static func _percent(k: float, less := false) -> Array:
	return [k, "%d%%" % roundi(k * 100.0), less]


static func _seconds(n: float, less := false) -> Array:
	return [n, "%.1f s" % n, less]


static func _times(n: float) -> Array:
	return [n, "x%s" % str(snappedf(n, 0.1))]


static func _turn(n: float) -> Array:
	return [n, "%d°" % roundi(rad_to_deg(n))]


## A distance in tanks, which is easier to picture than arena units.
static func _tanks(far: float) -> Array:
	return [far, "%.1f" % (far / 40.0)]
