class_name Newest
extends HTTPRequest
## Reads the newest version's number from the download page, once, when the game starts.
## It only looks: nothing is downloaded or installed, and without internet nothing happens.

signal found(version: String)  ## Only when it is newer than this copy.

const PAGE := "https://github.com/TheOnlyLaD/treadful-magic"
const SOURCE := "https://raw.githubusercontent.com/TheOnlyLaD/treadful-magic/main/game/scripts/net.gd"  ## `main` has released versions only

var version := ""  ## What the page said, "" until then.


func _init() -> void:
	timeout = 10.0
	body_size_limit = 1 << 20
	request_completed.connect(_on_answer)


func look() -> void:
	request(SOURCE)


func _on_answer(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != RESULT_SUCCESS or code != 200:
		return
	var n := read(body.get_string_from_utf8())
	if n.is_empty():
		return
	version = "%d.%d" % n
	if n[0] > Net.VERSION or (n[0] == Net.VERSION and n[1] > Net.BUILD):
		found.emit(version)


## VERSION and BUILD from the text of net.gd, or nothing if they aren't there.
static func read(text: String) -> Array:
	var out := []
	for word in ["VERSION", "BUILD"]:
		var at := RegEx.create_from_string("(?m)^const %s := (\\d{1,4})\\b" % word).search(text)
		if not at:
			return []
		out.append(int(at.get_string(1)))
	return out
