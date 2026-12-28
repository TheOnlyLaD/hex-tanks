class_name Friends
## The hosts this computer has played with, newest first, so their next game can be joined without pasting an address again.
## Kept in a file on this computer only. Each is {name, room, at}: `room` holds their addresses, the one that worked first.

const FILE := "user://friends.cfg"
const MOST := 6
const ADDRESSES := 4       ## How many are kept for each friend.
const ANYBODY := "Wizard"  ## The name of everyone who didn't type one, so it doesn't tell friends apart.


static func all() -> Array:
	var cfg := ConfigFile.new()
	if cfg.load(FILE) != OK:
		return []
	var saved: Variant = cfg.get_value("friends", "hosts", [])
	if not saved is Array:
		return []
	return saved.filter(func(f): return f is Dictionary and f.get("name") is String and f.get("room") is String and f.get("at") is float and Net.parse(f.room)).slice(0, MOST)


## A game was joined. `worked` is the address that answered, `room` everything that was tried.
static func remember(host: String, room: String, worked: String) -> void:
	var at := Net.parse(worked + " " + room)
	var public := func(a): return not Net.is_private(a[0])
	var others := []
	for f in all():
		var had := Net.parse(f.room)
		if not (had.has(at[0]) or (same_name(f.name, host) and host != ANYBODY)):
			others.append(f)
		elif not at.any(public):  # joined at home this time: keep the address for when they are elsewhere
			at.append_array(had.filter(public))
	others.push_front({"name": host, "room": write(at.slice(0, ADDRESSES)), "at": Time.get_unix_time_from_system()})
	_save(others.slice(0, MOST))


static func forget(room: String) -> void:
	_save(all().filter(func(f): return f.room != room))


## The friend with one of these addresses, or "".
static func whose(room: String) -> String:
	var at := Net.parse(room)
	for f in all():
		if Net.parse(f.room).any(func(a): return at.has(a)):
			return f.name
	return ""


static func same_name(a: String, b: String) -> bool:
	return a.to_lower() == b.to_lower()


## The other way round from Net.parse().
static func write(addresses: Array) -> String:
	return " ".join(addresses.map(func(a): return "%s:%d" % a))


## "today", "yesterday", "5 days ago"
static func when(at: float) -> String:
	var shift: int = Time.get_time_zone_from_system().bias * 60  # days begin at midnight here
	var days := int((Time.get_unix_time_from_system() + shift) / 86400.0) - int((at + shift) / 86400.0)
	return "today" if days < 1 else "yesterday" if days == 1 else "%d days ago" % days


static func _save(list: Array) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("friends", "hosts", list)
	cfg.save(FILE)
