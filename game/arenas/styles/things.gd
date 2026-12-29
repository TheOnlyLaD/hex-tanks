extends "cardboard/scenes.gd"
## The cardboard style's props for each surrounding, in the colours of another style, so that a garden looks like a garden in
## all of them. The style gives the colours with tint(colour) -> Material. Props that need writing on them are left out.

const KINDS := {
	"garden": ["flowers", "watering", "toadstool", "tree", "snail"],
	"kitchen": ["mug", "jam", "apple", "pancakes"],
	"school": ["books", "globe", "square"],
	"workshop": ["cogs", "bolts", "hammer", "paint"],
	"rail": ["blocks", "station", "tree", "top"],
	"space": ["rocket", "saturn", "star"],
	"haunt": ["pumpkin", "ghost", "grave", "candle"],
	"fair": ["tent", "balloons", "popcorn", "wheel", "cone"],
}


func _put(n: Node3D, mesh: Mesh, c: Color, at := Vector3.ZERO, turn := Vector3.ZERO, shadow := true, _bare := false) -> MeshInstance3D:
	return Shapes.put(n, mesh, st.call("tint", c), at, turn, shadow)


func make(kind: String) -> Node3D:
	var n := Node3D.new()
	call(kind, n)
	return n
