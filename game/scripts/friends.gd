class_name Friends
## The people this player has met online and how it went, for record.gd. Kept on this computer, like everything in the record.
##
## A friend is an entry in `list`: name, mark, last (unix time) and the numbers in NUMBERS, most recently met last.
## The mark is a random number that each copy of the game makes up once and sends along with its looks. It says nothing about
## anybody, but it is how a friend stays the same friend under a new name. Without one (0) the name has to do.

## kills, deaths: how often I fizzled them and they me. matches: played against each other. wins, lost: those that I won, that they won.
## run: wins in a row, below 0 when they are theirs. best, worst: the longest run each way. with, with_won: matches on one side.
const NUMBERS: Array[String] = ["kills", "deaths", "matches", "wins", "lost", "run", "best", "worst", "with", "with_won", "evenings"]
const MOST := 40
const EVENING := 5 * 3600     ## Seconds without a match after which the next one is another evening.
const RUN := 3                ## So many wins in a row are worth a word.
const OLD: Array[String] = ["kills", "deaths", "matches", "wins"]  ## what versions before 12 kept

var list: Array[Dictionary] = []


## The entry of a player in a roster, or {}. With `make` there always is one.
func of(p: Dictionary, make := false) -> Dictionary:
	var mark: int = p.get("mark", 0)
	var found := -1
	if mark:
		found = list.find_custom(func(f): return f.mark == mark)
	if found < 0:  # the latest of that name, but nobody who is known to be someone else
		found = list.rfind_custom(func(f): return f.name == p.name and (f.mark == 0 or mark == 0))
	if found >= 0:
		return list[found]
	return _blank(p.name) if make else {}


## Someone was met: their entry, brought up to date and moved to the end.
func meet(p: Dictionary) -> Dictionary:
	var f := of(p, true)
	list.erase(f)
	list.append(f)
	if list.size() > MOST:
		list.remove_at(0)
	f.name = p.name
	if p.get("mark", 0):
		f.mark = p.mark
	var now := int(Time.get_unix_time_from_system())
	if now - f.last > EVENING:
		f.evenings += 1
	f.last = now
	return f


## A match against them is over: 1 I won, -1 they won, 0 someone else did. What there is to say about it: [title, text], or [].
func played(f: Dictionary, how: int, card := -1) -> Array:
	var led := signi(f.wins - f.lost)
	var run: int = f.run
	f.matches += 1
	if card >= 0:
		f.classes[card] = f.classes.get(card, 0) + 1
	if how == 0:
		return []
	f["wins" if how > 0 else "lost"] += 1
	f.run = how if signi(run) != how else run + how
	f.best = maxi(f.best, f.run)
	f.worst = maxi(f.worst, -f.run)
	var leads := signi(f.wins - f.lost)
	if run <= -RUN and how > 0:
		return ["Streak over", "%s had won %d in a row against you." % [f.name, -run]]
	if run >= RUN and how < 0:
		return ["Streak over", "%s ends your run of %d wins." % [f.name, run]]
	if leads != led and f.wins + f.lost > 2:
		return ["All square" if leads == 0 else "New leader", score(f)]
	if absi(f.run) >= RUN:
		return ["On a run", streak(f)]
	return []


# --- in words ---

## "You lead Bob 5 to 3.", or "" when neither has won yet.
static func score(f: Dictionary) -> String:
	if f.is_empty() or f.wins + f.lost == 0:
		return ""
	if f.wins == f.lost:
		return "You and %s are level at %d all." % [f.name, f.wins]
	return "You lead %s %d to %d." % [f.name, f.wins, f.lost] if f.wins > f.lost else "%s leads you %d to %d." % [f.name, f.lost, f.wins]


## "You won the last 4 against Bob.", or "" for a short run.
static func streak(f: Dictionary) -> String:
	if f.is_empty() or absi(f.run) < RUN:
		return ""
	return "You won the last %d against %s." % [f.run, f.name] if f.run > 0 else "%s won the last %d against you." % [f.name, -f.run]


## The class card they had most often, or -1.
static func favourite(f: Dictionary) -> int:
	var best := -1
	for c in f.classes:
		if best < 0 or f.classes[c] > f.classes[best]:
			best = c
	return best


## The friend with the most of something, or {}.
func most(what: String) -> Dictionary:
	var best := {}
	for f in list:
		if f[what] > best.get(what, 0):
			best = f
	return best


# --- the file ---

func pack() -> Array:
	return list


## Whatever still makes sense of `from`. `old` is a list of [name, [kills, deaths, matches, wins]].
func unpack(from: Variant, old: Variant) -> void:
	if from is Array:
		for q in from.slice(-MOST):
			if not (q is Dictionary and q.get("name") is String):
				continue
			var f := _blank(q.name)
			for k in NUMBERS + (["mark", "last"] as Array[String]):
				var n: Variant = q.get(k)
				if n is float and absf(n) < 1e15 and (n >= 0.0 or k == "run"):
					f[k] = int(n)
			if q.get("classes") is Dictionary:
				Record._numbers(q.classes, f.classes, true)
				for c in f.classes.keys():
					if c < 0 or c >= Cards.LIST.size() or not Cards.LIST[c].has("becomes"):
						f.classes.erase(c)
			list.append(f)
	elif old is Array:
		for q in old.slice(-MOST):
			if q is Array and q.size() == 2 and q[0] is String and q[1] is Array and q[1].size() == OLD.size() and q[1].all(Record._fine):
				var f := _blank(q[0])
				for i in OLD.size():
					f[OLD[i]] = int(q[1][i])
				f.lost = maxi(0, f.matches - f.wins)  # nobody kept who won the others. Between two people it was the other one
				list.append(f)


static func _blank(who: String) -> Dictionary:
	var f := {"name": Sim.clean_name(who), "mark": 0, "last": 0, "classes": {}}
	for k in NUMBERS:
		f[k] = 0
	return f
