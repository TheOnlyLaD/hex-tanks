class_name TeamView
extends Node3D
## What teammates see of each other: the hat a fizzled one leaves on the floor until it is rescued, and the wire of Jumper Cables.
## Everything is worked out from the snapshot, see sim_team.gd for the rules.

const LINKS := 11            ## Pieces of a wire.
const HOT := Color("ffe14a")

var _hats := {}              # colour slot -> {node, look, ring}
var _wire: Array[MeshInstance3D] = []


## `fallen` are the snapshot tanks whose hats lie there, `looks` what everyone wears, `wires` pairs of places (Vector2).
func pose(fallen: Array, looks: Dictionary, wires: Array, time: float) -> void:
	for h in _hats.values():
		h.node.hide()
	for p in fallen:
		var look: Array = Looks.clean(looks.get(p.c, []))
		if _hats.has(p.c) and _hats[p.c].look != look:
			_hats[p.c].node.queue_free()
			_hats.erase(p.c)
		if not _hats.has(p.c):
			_hats[p.c] = _new_hat(p.c, look)
		var h: Dictionary = _hats[p.c]
		h.node.show()
		h.node.position = Shapes.at(p.x, p.y)
		var up: float = p.worn  # it stirs more and more as the rescue goes on
		h.hat.position.y = 0.12 + up * 0.7 + absf(sin(time * (3.0 + up * 9.0))) * (0.08 + up * 0.25)
		h.hat.rotation = Vector3(0, time * up * 5.0, 0.28 * (1.0 - up) + sin(time * 7.0) * 0.06)
		h.ring.scale = Vector3.ONE * (1.0 + 0.06 * sin(time * 4.0))
	var used := 0
	for w in wires:
		var from: Vector2 = w[0]
		var to: Vector2 = w[1]
		var side := from.direction_to(to).orthogonal()
		var was := Shapes.at(from.x, from.y, 1.5)
		for i in range(1, LINKS + 1):
			var k := i / float(LINKS)
			var jump := sin(floorf(time * 24.0) * 2.7 + i * 4.1 + used) * 13.0 * float(i < LINKS)
			var at2 := from.lerp(to, k) + side * jump
			var at := Shapes.at(at2.x, at2.y, 1.5 - sin(k * PI) * 0.75)
			if used == _wire.size():
				_wire.append(Shapes.put(self, Shapes.rod(0.09, 0.09, 1.0, 5), Shapes.paint(HOT, 0.05, 1.2), Vector3.ZERO, Vector3.ZERO, false))
			var way := at - was
			if way.length() > 0.01:
				_wire[used].show()
				_wire[used].transform = Transform3D(Basis(Quaternion(Vector3.UP, way.normalized())) * Basis.from_scale(Vector3(1, way.length(), 1)), (at + was) / 2.0)
			was = at
			used += 1
	for i in range(used, _wire.size()):
		_wire[i].hide()


func _new_hat(slot: int, look: Array) -> Dictionary:
	var c: Color = Shapes.COLOURS[slot]
	var node := Node3D.new()
	add_child(node)
	var hat := Node3D.new()
	node.add_child(hat)
	var spinners: Array[Node3D] = []
	LooksView.hat(hat, Looks.entry(look, Looks.Part.HAT).id, c, 1.25, spinners)
	var flat := Vector3(-PI / 2, 0, 0)
	Shapes.put(node, Shapes.cutout(Shapes.circle(20, 1.55), 0.04), Shapes.paint(Color("fffdf6"), 0.0, 0.3), Vector3(0, 0.02, 0), flat, false)
	var ring := Shapes.put(node, Shapes.cutout(Shapes.circle(20, 2.0, 1.7), 0.04), Shapes.paint(c, 0.0, 0.8), Vector3(0, 0.03, 0), flat, false)
	return {"node": node, "look": look, "hat": hat, "ring": ring}
