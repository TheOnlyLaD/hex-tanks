class_name LooksView
## Builds the shapes of a look, see looks.gd. Every material comes from Shapes, so they follow the art style.
## Sizes fit a normal tank: a hat stands on the head at height 0 and is at most 0.95 m wide to a side.

static var _jobs := {}


static func _white(line := 0.03) -> Material:
	return Shapes.paint(Style.colour("paper"), line)


static func _ink() -> Material:
	return Shapes.paint(Color("2b1a14"), 0.0)


static func _gold() -> Material:
	return Shapes.paint(Color("ffd15c"), 0.03)


## `k` shrinks the hats higher in a stack. Whatever should spin goes into `spinners`.
static func hat(h: Node3D, id: String, c: Color, k: float, spinners: Array[Node3D]) -> void:
	var main := Shapes.paint(c)
	var dark := Shapes.paint(c.darkened(0.25), 0.03)
	if id == "wizard":
		Shapes.put(h, Shapes.rod(0.92 * k, 0.86 * k, 0.09), main)
		Shapes.put(h, Shapes.hat(0.56 * k, 1.35 * k, 0.5), main, Vector3(0, 0.03, 0))
		Shapes.put(h, Shapes.rod(0.58 * k, 0.52 * k, 0.14), _gold(), Vector3(0, 0.1, 0))
		return
	h = _group(h)
	h.scale = Vector3(k, k, k)
	match id:
		"top":
			Shapes.put(h, Shapes.rod(0.92, 0.88, 0.09), main)
			Shapes.put(h, Shapes.rod(0.5, 0.62, 1.0), main, Vector3(0, 0.52, 0))
			Shapes.put(h, Shapes.rod(0.56, 0.58, 0.2), _white(), Vector3(0, 0.17, 0))
		"party":
			Shapes.put(h, Shapes.rod(0.68, 0.0, 1.5), main, Vector3(0, 0.72, 0))
			for y in [0.22, 0.62, 1.0]:
				var r := func(at: float) -> float: return 0.68 * (1.0 - (at + 0.03) / 1.5) + 0.03
				Shapes.put(h, Shapes.rod(r.call(y - 0.08), r.call(y + 0.08), 0.16), _white(0.0), Vector3(0, y, 0))
			Shapes.put(h, Shapes.star(8, 0.3, 0.16, 0.1), _white(), Vector3(0, 1.5, 0), Vector3(-0.9, 0, 0))
		"boat":  # a folded newspaper hat
			for side in [-1.0, 1.0]:
				var leaf := _group(h, Vector3(0, 0, side * 0.46))
				leaf.rotation.x = -side * 0.46
				Shapes.put(leaf, Shapes.cutout([Vector2(-0.8, 0), Vector2(0.8, 0), Vector2(0, 1.05)], 0.06), main)
				Shapes.put(leaf, Shapes.cutout([Vector2(-1.0, -0.06), Vector2(1.0, -0.06), Vector2(0.76, 0.3), Vector2(-0.76, 0.3)], 0.06), _white(), Vector3(0, 0, side * 0.07))
				for row in 2:  # a hint of print
					Shapes.put(leaf, Shapes.box(Vector3(1.2 - row * 0.2, 0.035, 0.02), 0.005), Shapes.paint(Color("8b7a68"), 0.0), Vector3(0, 0.06 + row * 0.11, side * 0.11), Vector3.ZERO, false)
		"propeller":
			_cap(h, main)
			for i in 3:
				Shapes.put(h, Shapes.box(Vector3(0.86, 0.06, 0.07), 0.02), dark, Vector3(0, 0.64, 0), Vector3(0, i * PI / 3, 0))
			Shapes.put(h, Shapes.rod(0.42, 0.42, 0.08), dark, Vector3(0.62, 0.06, 0))
			Shapes.put(h, Shapes.rod(0.05, 0.05, 0.36, 6), _ink(), Vector3(0, 0.78, 0))
			var blades := _group(h, Vector3(0, 0.95, 0))
			for side in [-1.0, 1.0]:
				Shapes.put(blades, Shapes.box(Vector3(0.72, 0.06, 0.26), 0.03), _white(), Vector3(side * 0.38, 0, 0), Vector3(side * 0.35, 0, 0))
			Shapes.put(blades, Shapes.ball(0.11), _gold())
			spinners.append(blades)
		"viking":
			_cap(h, main)
			Shapes.put(h, Shapes.rod(0.71, 0.69, 0.18), _gold(), Vector3(0, 0.02, 0))
			Shapes.put(h, Shapes.box(Vector3(1.28, 0.12, 0.14), 0.03), _gold(), Vector3(0, 0.46, 0)).scale.x = 0.62
			for side in [-1.0, 1.0]:
				var horn := _group(h, Vector3(0, 0.18, side * 0.6))
				Shapes.put(horn, Shapes.rod(0.2, 0.15, 0.36, 8), _white(), Vector3(0, 0.06, side * 0.16), Vector3(side * 1.1, 0, 0))
				Shapes.put(horn, Shapes.rod(0.15, 0.0, 0.62, 8), _white(), Vector3(0, 0.4, side * 0.36), Vector3(side * 0.12, 0, 0))
		"mushroom":
			Shapes.put(h, Shapes.lathe([Vector2(0.0, -0.02), Vector2(0.78, 0.0), Vector2(0.95, 0.16), Vector2(0.84, 0.52), Vector2(0.5, 0.82), Vector2(0.0, 0.92)]), main)
			for i in 6:
				var a := i * TAU / 6 + 0.3
				var low := i % 2 == 0
				var out := Vector3(cos(a), 0.55 if low else 1.3, sin(a)).normalized()
				var dot := Shapes.put(h, Shapes.rod(0.2 if low else 0.15, 0.17 if low else 0.12, 0.09, 8), _white(0.0), Vector3(cos(a), 0, sin(a)) * (0.88 if low else 0.6) + Vector3(0, 0.36 if low else 0.73, 0))
				dot.quaternion = Quaternion(Vector3.UP, out)
			Shapes.put(h, Shapes.rod(0.2, 0.17, 0.09, 8), _white(0.0), Vector3(0, 0.9, 0))
		"cowboy":
			Shapes.put(h, Shapes.rod(0.72, 0.72, 0.08), main).scale = Vector3(1.32, 1, 0.92)
			for side in [-1.0, 1.0]:
				Shapes.put(h, Shapes.box(Vector3(1.3, 0.08, 0.42), 0.03), main, Vector3(0, 0.17, side * 0.72), Vector3(-side * 0.85, 0, 0))
			Shapes.put(h, Shapes.rod(0.54, 0.42, 0.7), main, Vector3(0, 0.36, 0)).scale.x = 1.12
			Shapes.put(h, Shapes.rod(0.57, 0.54, 0.16), _white(), Vector3(0, 0.13, 0)).scale.x = 1.12
			Shapes.put(h, Shapes.box(Vector3(0.62, 0.05, 0.2), 0.02), dark, Vector3(0, 0.71, 0))
		"cat":
			_cap(h, main)
			Shapes.put(h, Shapes.rod(0.71, 0.69, 0.2), dark, Vector3(0, 0.02, 0))
			for side in [-1.0, 1.0]:
				var ear := _group(h, Vector3(0.05, 0.42, side * 0.4))
				ear.rotation = Vector3(side * 0.3, PI / 2, 0)
				Shapes.put(ear, Shapes.cutout([Vector2(-0.38, -0.1), Vector2(0.38, -0.1), Vector2(0, 0.78)], 0.2), main)
				Shapes.put(ear, Shapes.cutout([Vector2(-0.2, 0.06), Vector2(0.2, 0.06), Vector2(0, 0.52)], 0.05), _white(0.0), Vector3(0, 0, 0.11))
		"duck":
			Shapes.put(h, Shapes.ball(0.7, 0.72), main, Vector3(-0.08, 0.38, 0)).scale.z = 0.88
			Shapes.put(h, Shapes.rod(0.26, 0.0, 0.55, 5), main, Vector3(-0.72, 0.68, 0), Vector3(0, 0, 0.85))
			Shapes.put(h, Shapes.ball(0.42), main, Vector3(0.34, 1.05, 0))
			Shapes.put(h, Shapes.box(Vector3(0.36, 0.13, 0.4), 0.05), Shapes.paint(Color("ff9d2e"), 0.03), Vector3(0.8, 1.0, 0))
			for side in [-1.0, 1.0]:
				Shapes.put(h, Shapes.ball(0.3, 0.7), dark, Vector3(-0.18, 0.48, side * 0.52), Vector3(0, 0, 0.3)).scale.z = 0.5
				Shapes.put(h, Shapes.ball(0.12), _white(0.02), Vector3(0.62, 1.2, side * 0.2))
				Shapes.put(h, Shapes.ball(0.07), _ink(), Vector3(0.71, 1.22, side * 0.21))
		"bucket":
			Shapes.put(h, Shapes.rod(0.76, 0.56, 0.9), main, Vector3(0, 0.36, 0))
			Shapes.put(h, Shapes.rod(0.81, 0.81, 0.13), dark, Vector3(0, -0.04, 0))
			Shapes.put(h, Shapes.rod(0.44, 0.44, 0.04), dark, Vector3(0, 0.82, 0))
			for i in 7:  # the handle hangs around the back
				var a := PI / 2 + i * PI / 6
				Shapes.put(h, Shapes.box(Vector3(0.09, 0.09, 0.48), 0.03), Shapes.paint(Color("c3ced4"), 0.03), Vector3(cos(a) * 0.86, 0.12 - cos(a) * 0.34, sin(a) * 0.86), Vector3(0, -a, 0))
		"cake":
			Shapes.put(h, Shapes.rod(0.76, 0.76, 0.5), main, Vector3(0, 0.22, 0))
			Shapes.put(h, Shapes.rod(0.8, 0.8, 0.12), _white(), Vector3(0, 0.42, 0))
			Shapes.put(h, Shapes.rod(0.7, 0.7, 0.1), main, Vector3(0, 0.47, 0))
			Shapes.put(h, Shapes.rod(0.45, 0.45, 0.42), main, Vector3(0, 0.72, 0))
			Shapes.put(h, Shapes.rod(0.5, 0.5, 0.12), _white(), Vector3(0, 0.88, 0))
			Shapes.put(h, Shapes.rod(0.4, 0.4, 0.1), main, Vector3(0, 0.94, 0))
			for i in 6:
				var a := i * TAU / 6
				Shapes.put(h, Shapes.ball(0.1), dark, Vector3(cos(a) * 0.63, 0.6, sin(a) * 0.63))
			Shapes.put(h, Shapes.rod(0.08, 0.08, 0.42, 6), _white(), Vector3(0, 1.2, 0))
			Shapes.put(h, Shapes.ball(0.12, 1.6), Shapes.paint(Color("ffc83c"), 0.0, 3.0), Vector3(0, 1.5, 0), Vector3.ZERO, false)
		"cup":
			Shapes.put(h, Shapes.rod(0.62, 0.56, 0.2), _white(), Vector3(0, 0.06, 0))
			Shapes.put(h, Shapes.rod(0.24, 0.13, 0.3), _gold(), Vector3(0, 0.3, 0))
			Shapes.put(h, Shapes.lathe([Vector2(0.0, 0.42), Vector2(0.24, 0.44), Vector2(0.5, 0.7), Vector2(0.6, 1.1), Vector2(0.62, 1.32), Vector2(0.5, 1.32), Vector2(0.44, 1.05), Vector2(0.0, 0.8)]), main)
			Shapes.put(h, Shapes.rod(0.66, 0.66, 0.09), _gold(), Vector3(0, 1.3, 0))
			Shapes.put(h, Shapes.rod(0.55, 0.55, 0.04), dark, Vector3(0, 1.34, 0))
			for side in [-1.0, 1.0]:
				Shapes.put(h, Shapes.ring(0.17, 0.27), _gold(), Vector3(0, 0.98, side * 0.72), Vector3(0, 0, PI / 2))
			Shapes.put(h, Shapes.star(5, 0.24, 0.11, 0.08), _white(), Vector3(0.6, 0.94, 0), Vector3(0, PI / 2, 0))
		"halo":
			_cap(h, main)
			Shapes.put(h, Shapes.rod(0.71, 0.69, 0.16), _white(), Vector3(0, 0.02, 0))
			Shapes.put(h, Shapes.rod(0.04, 0.04, 0.5, 6), _white(0.0), Vector3(-0.6, 0.72, 0), Vector3(0, 0, 0.12))
			Shapes.put(h, Shapes.ring(0.6, 0.78), Shapes.paint(Color("ffe27a"), 0.04, 0.9), Vector3(0, 1.0, 0))
		"grad":
			_cap(h, main)
			Shapes.put(h, Shapes.rod(0.72, 0.68, 0.3), main, Vector3(0, 0.1, 0))
			Shapes.put(h, Shapes.box(Vector3(1.32, 0.1, 1.32), 0.02), main, Vector3(0, 0.66, 0), Vector3(0, PI / 4, 0))
			Shapes.put(h, Shapes.rod(0.1, 0.1, 0.08, 8), _gold(), Vector3(0, 0.74, 0))
			Shapes.put(h, Shapes.box(Vector3(0.07, 0.05, 0.84), 0.01), _gold(), Vector3(0, 0.73, 0.42))
			Shapes.put(h, Shapes.rod(0.13, 0.06, 0.42, 8), _gold(), Vector3(0, 0.52, 0.86))
		"chef":
			Shapes.put(h, Shapes.rod(0.62, 0.62, 0.5), main, Vector3(0, 0.2, 0))
			for i in 6:
				var a := i * TAU / 6
				Shapes.put(h, Shapes.ball(0.38), _white(), Vector3(cos(a) * 0.48, 0.74, sin(a) * 0.48))
			Shapes.put(h, Shapes.ball(0.52), _white(), Vector3(0, 0.98, 0))

		"hatbox":
			Shapes.put(h, Shapes.rod(0.7, 0.7, 0.62), main, Vector3(0, 0.3, 0))
			Shapes.put(h, Shapes.rod(0.78, 0.78, 0.2), _white(), Vector3(0, 0.68, 0))
			for i in 2:
				Shapes.put(h, Shapes.box(Vector3(1.6, 0.05, 0.18), 0.01), dark, Vector3(0, 0.79, 0), Vector3(0, i * PI / 2, 0))
			for side in [-1.0, 1.0]:
				Shapes.put(h, Shapes.ball(0.24, 0.55), dark, Vector3(0, 0.88, side * 0.22), Vector3(side * 0.4, 0, 0))
			Shapes.put(h, Shapes.ball(0.12), _gold(), Vector3(0, 0.9, 0))
		"pot":
			Shapes.put(h, Shapes.rod(0.5, 0.68, 0.6), main, Vector3(0, 0.28, 0))
			Shapes.put(h, Shapes.rod(0.78, 0.78, 0.2), dark, Vector3(0, 0.6, 0))
			Shapes.put(h, Shapes.rod(0.68, 0.68, 0.04), Shapes.paint(Style.colour("board").darkened(0.45), 0.0), Vector3(0, 0.7, 0))
			Shapes.put(h, Shapes.rod(0.05, 0.05, 0.6, 6), Shapes.paint(Color("5d9a3c"), 0.02), Vector3(0, 0.98, 0))
			for i in 6:
				var a := i * TAU / 6
				Shapes.put(h, Shapes.ball(0.17, 0.55), _white(), Vector3(cos(a) * 0.24, 1.3, sin(a) * 0.24))
			Shapes.put(h, Shapes.ball(0.17), _gold(), Vector3(0, 1.34, 0))
		"egg":
			_cap(h, main)
			var white := []
			for i in 20:
				var a := i * TAU / 20
				white.append(Vector2.from_angle(a) * (0.72 + 0.1 * sin(a * 3.0) + 0.06 * sin(a * 5.0 + 1.0)))
			Shapes.put(h, Shapes.cutout(white, 0.12), _white(), Vector3(0, 0.62, 0), Vector3(-PI / 2, 0, 0))
			Shapes.put(h, Shapes.ball(0.3, 0.75), Shapes.paint(Color("ffb52e"), 0.03), Vector3(0.05, 0.72, 0.04))
		"guard":
			Shapes.put(h, Shapes.rod(0.66, 0.66, 0.34), dark, Vector3(0, 0.14, 0))
			Shapes.put(h, Shapes.rod(0.68, 0.88, 0.2), main, Vector3(0, 0.4, 0))
			Shapes.put(h, Shapes.rod(0.88, 0.78, 0.12), main, Vector3(0, 0.56, 0))
			Shapes.put(h, Shapes.rod(0.69, 0.69, 0.07), _gold(), Vector3(0, 0.27, 0))
			Shapes.put(h, Shapes.rod(0.44, 0.44, 0.07), _ink(), Vector3(0.56, 0.02, 0), Vector3(0, 0, -0.2))
			Shapes.put(h, Shapes.star(5, 0.2, 0.09, 0.08), _gold(), Vector3(0.8, 0.42, 0), Vector3(0, PI / 2, 0))
			Shapes.put(h, Shapes.ring(0.52, 0.62), _white(0.0), Vector3(0, 0.62, 0))
			Shapes.put(h, Shapes.rod(0.1, 0.08, 0.08, 8), _gold(), Vector3(0, 0.65, 0))
		"space":
			Shapes.put(h, Shapes.ball(0.82, 0.95), main, Vector3(-0.06, 0.24, 0))
			Shapes.put(h, Shapes.rod(0.74, 0.74, 0.16), _white(), Vector3(-0.02, -0.12, 0))
			for side in [-1.0, 1.0]:
				Shapes.put(h, Shapes.rod(0.22, 0.22, 0.16, 10), _white(), Vector3(-0.06, 0.26, side * 0.8), Vector3(PI / 2, 0, 0))
			Shapes.put(h, Shapes.box(Vector3(1.1, 0.08, 0.26), 0.03), _white(), Vector3(-0.1, 0.96, 0))
			Shapes.put(h, Shapes.rod(0.04, 0.04, 0.5, 6), _ink(), Vector3(-0.3, 1.18, 0.3))
			Shapes.put(h, Shapes.ball(0.11), Shapes.paint(Color("ffc83c"), 0.02, 1.5), Vector3(-0.3, 1.46, 0.3))
		"pumpkin":
			for i in 7:
				var a := i * TAU / 7
				Shapes.put(h, Shapes.ball(0.42, 1.05), main, Vector3(cos(a) * 0.4, 0.36, sin(a) * 0.4))
			Shapes.put(h, Shapes.rod(0.13, 0.08, 0.34, 6), Shapes.paint(Color("5d7a34"), 0.03), Vector3(-0.03, 0.92, 0), Vector3(0, 0, 0.25))
			for side in [-1.0, 1.0]:
				Shapes.put(h, Shapes.cutout([Vector2(-0.14, -0.1), Vector2(0.14, -0.1), Vector2(0, 0.16)], 0.08), _ink(), Vector3(0.8, 0.46, side * 0.24), Vector3(0, PI / 2, 0))
			Shapes.put(h, Shapes.cutout([Vector2(-0.34, 0.08), Vector2(-0.12, 0.0), Vector2(0, 0.07), Vector2(0.12, 0.0), Vector2(0.34, 0.08), Vector2(0.16, -0.14), Vector2(-0.16, -0.14)], 0.08), _ink(), Vector3(0.8, 0.2, 0), Vector3(0, PI / 2, 0))

		"explorer":
			Shapes.put(h, Shapes.rod(0.95, 0.72, 0.14), main, Vector3(0, 0.02, 0)).scale.x = 1.08
			Shapes.put(h, Shapes.ball(0.7, 0.92), main, Vector3(0, 0.12, 0))
			Shapes.put(h, Shapes.rod(0.72, 0.7, 0.16), _white(), Vector3(0, 0.17, 0))
			for i in 3:
				Shapes.put(h, Shapes.box(Vector3(1.24, 0.05, 0.05), 0.01), dark, Vector3(0, 0.6, 0), Vector3(0, i * PI / 3, 0)).scale.x = 0.62
			Shapes.put(h, Shapes.rod(0.12, 0.1, 0.1, 8), _gold(), Vector3(0, 0.79, 0))
		"castle":
			Shapes.put(h, Shapes.rod(0.72, 0.66, 0.8), main, Vector3(0, 0.34, 0))
			Shapes.put(h, Shapes.rod(0.78, 0.78, 0.16), main, Vector3(0, 0.76, 0))
			Shapes.put(h, Shapes.rod(0.6, 0.6, 0.04), dark, Vector3(0, 0.85, 0))
			for i in 8:
				var a := i * TAU / 8 + PI / 8
				Shapes.put(h, Shapes.box(Vector3(0.2, 0.26, 0.32), 0.03), main if i % 2 else _white(), Vector3(cos(a) * 0.67, 0.94, sin(a) * 0.67), Vector3(0, -a, 0))
			Shapes.put(h, Shapes.box(Vector3(0.08, 0.42, 0.34), 0.03), _ink(), Vector3(0.7, 0.24, 0))
			Shapes.put(h, Shapes.rod(0.04, 0.04, 0.9, 6), _ink(), Vector3(0, 1.28, 0))
			Shapes.put(h, Shapes.cutout([Vector2(0, -0.2), Vector2(0, 0.2), Vector2(-0.56, 0)], 0.05), _gold(), Vector3(-0.03, 1.52, 0), Vector3(-0.5, 0, 0))
		"snowman":
			Shapes.put(h, Shapes.rod(0.74, 0.7, 0.16), main, Vector3(0, 0.02, 0))
			Shapes.put(h, Shapes.ball(0.6, 0.7), _white(), Vector3(0, 0.28, 0))
			Shapes.put(h, Shapes.ball(0.42), _white(), Vector3(0, 0.84, 0))
			Shapes.put(h, Shapes.rod(0.45, 0.45, 0.15), main, Vector3(0, 0.6, 0))
			Shapes.put(h, Shapes.box(Vector3(0.09, 0.4, 0.18), 0.03), main, Vector3(0.55, 0.4, 0.22), Vector3(0, 0, 0.2))
			Shapes.put(h, Shapes.rod(0.1, 0.0, 0.42, 6), Shapes.paint(Color("ff9d2e"), 0.02), Vector3(0.58, 0.86, 0), Vector3(0, 0, -PI / 2))
			for side in [-1.0, 1.0]:
				Shapes.put(h, Shapes.ball(0.07), _ink(), Vector3(0.36, 1.0, side * 0.15))
			Shapes.put(h, Shapes.rod(0.4, 0.4, 0.07), main, Vector3(0, 1.18, 0))
			Shapes.put(h, Shapes.rod(0.27, 0.27, 0.26), main, Vector3(0, 1.32, 0))
		"bomb":
			Shapes.put(h, Shapes.rod(0.62, 0.62, 0.16), _white(), Vector3(0, 0.0, 0))
			Shapes.put(h, Shapes.ball(0.66), main, Vector3(0, 0.46, 0))
			Shapes.put(h, Shapes.rod(0.26, 0.26, 0.22), dark, Vector3(0, 1.08, 0))
			for i in 3:  # the fuse bends over
				Shapes.put(h, Shapes.ball(0.09), _white(0.02), Vector3(-0.02 - i * i * 0.05, 1.22 + i * 0.08, 0))
			Shapes.put(h, Shapes.star(8, 0.26, 0.12, 0.12), Shapes.paint(Color("ffc83c"), 0.02, 2.5), Vector3(-0.32, 1.5, 0), Vector3(-0.9, 0, 0), false)
		"fedora":
			Shapes.put(h, Shapes.rod(0.95, 0.9, 0.08), main).scale.z = 0.92
			Shapes.put(h, Shapes.rod(0.56, 0.44, 0.62), main, Vector3(0, 0.33, 0)).scale.x = 1.15
			Shapes.put(h, Shapes.rod(0.59, 0.56, 0.2), _ink(), Vector3(0, 0.14, 0)).scale.x = 1.15
			Shapes.put(h, Shapes.box(Vector3(0.66, 0.06, 0.16), 0.02), dark, Vector3(0.04, 0.64, 0))
			Shapes.put(h, Shapes.cutout([Vector2(-0.1, -0.1), Vector2(0.1, -0.1), Vector2(0.18, 0.5), Vector2(0, 0.66), Vector2(-0.12, 0.4)], 0.05), _white(), Vector3(-0.1, 0.3, 0.6), Vector3(0.15, 0, 0.4))
		"knight":
			_cap(h, main)
			Shapes.put(h, Shapes.rod(0.73, 0.7, 0.2), dark, Vector3(0, 0.04, 0))
			Shapes.put(h, Shapes.box(Vector3(0.36, 0.4, 1.0), 0.1), main, Vector3(0.62, 0.2, 0), Vector3(0, 0, -0.35))
			for y in [0.12, 0.26]:
				Shapes.put(h, Shapes.box(Vector3(0.06, 0.06, 0.72), 0.01), _ink(), Vector3(0.8 - y * 0.28, y, 0), Vector3(0, 0, -0.35), false)
			for side in [-1.0, 1.0]:
				Shapes.put(h, Shapes.rod(0.14, 0.14, 0.1, 8), _gold(), Vector3(0.36, 0.24, side * 0.6), Vector3(PI / 2, 0, 0))
			for i in 4:  # the plume
				Shapes.put(h, Shapes.ball(0.3 - i * 0.035), _white(), Vector3(0.12 - i * 0.3, 0.8 + 0.12 * sin(i * 1.3) - i * i * 0.03, 0)).scale.z = 0.6
		"plunger":
			Shapes.put(h, Shapes.lathe([Vector2(0.0, -0.08), Vector2(0.78, -0.06), Vector2(0.72, 0.22), Vector2(0.48, 0.52), Vector2(0.2, 0.66), Vector2(0.0, 0.68)]), main)
			Shapes.put(h, Shapes.rod(0.82, 0.8, 0.12), dark, Vector3(0, -0.02, 0))
			Shapes.put(h, Shapes.rod(0.17, 0.14, 0.24), dark, Vector3(0, 0.7, 0))
			Shapes.put(h, Shapes.rod(0.09, 0.09, 0.7, 8), _white(), Vector3(0, 1.05, 0))
			Shapes.put(h, Shapes.ball(0.14), _white(), Vector3(0, 1.42, 0))
		"keg":
			Shapes.put(h, Shapes.lathe([Vector2(0.0, -0.06), Vector2(0.56, -0.06), Vector2(0.7, 0.24), Vector2(0.74, 0.46), Vector2(0.7, 0.68), Vector2(0.56, 0.98), Vector2(0.0, 0.98)]), main)
			for y in [0.12, 0.8]:
				Shapes.put(h, Shapes.rod(0.7, 0.7, 0.12), dark, Vector3(0, y, 0))
			Shapes.put(h, Shapes.rod(0.48, 0.48, 0.05), _white(0.0), Vector3(0, 1.0, 0))
			Shapes.put(h, Shapes.cutout([Vector2(0.06, 0.3), Vector2(-0.18, -0.04), Vector2(-0.02, -0.04), Vector2(-0.08, -0.3), Vector2(0.18, 0.06), Vector2(0.03, 0.06)], 0.08), _white(), Vector3(0.76, 0.46, 0), Vector3(0, PI / 2, 0))
			for i in 3:  # the fuse hangs over the edge
				Shapes.put(h, Shapes.ball(0.08), _white(0.02), Vector3(-0.04 - i * 0.12, 1.08 + 0.12 * sin(i * 1.5), 0.1))
			Shapes.put(h, Shapes.star(6, 0.2, 0.09, 0.1), Shapes.paint(Color("ffc83c"), 0.02, 2.5), Vector3(-0.42, 1.12, 0.1), Vector3(-0.9, 0, 0), false)
		"soup":
			Shapes.put(h, Shapes.lathe([Vector2(0.0, -0.06), Vector2(0.44, -0.04), Vector2(0.74, 0.22), Vector2(0.78, 0.44), Vector2(0.64, 0.7), Vector2(0.0, 0.7)]), main)
			Shapes.put(h, Shapes.rod(0.78, 0.74, 0.14), dark, Vector3(0, 0.74, 0))
			Shapes.put(h, Shapes.rod(0.62, 0.62, 0.05), Shapes.paint(Color("8fd14a"), 0.0, 0.5), Vector3(0, 0.81, 0))
			for b in [[0.22, 0.2, 0.17], [-0.24, 0.12, 0.12], [0.02, -0.32, 0.1]]:
				Shapes.put(h, Shapes.ball(b[2], 0.8), Shapes.paint(Color("b4ea6c"), 0.02, 0.5), Vector3(b[0], 0.85, b[1]))
			for side in [-1.0, 1.0]:
				Shapes.put(h, Shapes.ring(0.1, 0.19), dark, Vector3(0, 0.5, side * 0.86), Vector3(0, 0, PI / 2))
			var spoon := _group(h, Vector3(-0.3, 0.95, -0.22))
			spoon.rotation = Vector3(-0.35, 0, 0.45)
			Shapes.put(spoon, Shapes.rod(0.06, 0.06, 0.8, 6), _white(), Vector3(0, 0.24, 0))
			Shapes.put(spoon, Shapes.ball(0.13), _white(), Vector3(0, 0.66, 0))
		"bell":
			Shapes.put(h, Shapes.lathe([Vector2(0.0, -0.04), Vector2(0.86, -0.04), Vector2(0.84, 0.08), Vector2(0.62, 0.34), Vector2(0.52, 0.72), Vector2(0.36, 0.98), Vector2(0.0, 1.06)]), main)
			Shapes.put(h, Shapes.rod(0.9, 0.88, 0.12), _gold(), Vector3(0, 0.0, 0))
			Shapes.put(h, Shapes.rod(0.59, 0.56, 0.1), _white(0.0), Vector3(0, 0.5, 0))
			Shapes.put(h, Shapes.ring(0.12, 0.23), _gold(), Vector3(0, 1.22, 0), Vector3(PI / 2, 0, 0))


static func _cap(h: Node3D, mat: Material) -> void:
	Shapes.put(h, Shapes.ball(0.7, 0.95), mat, Vector3(0, 0.0, 0))


static func _group(parent: Node3D, at := Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.position = at
	parent.add_child(n)
	return n


## The material of one piece of the hull that sits at `at`.
static func hull(paint: int, c: Color, at: Vector3) -> Material:
	if paint == 0:
		return Shapes.paint(c)
	var key := "%s/%d/%s/%s" % [Style.ACTIVE, paint, c.to_html(), at]
	if not _jobs.has(key):
		var paper := Style.is_a("cardboard")
		var second: Color = {"paper": Style.colour("paper"), "kraft": Style.colour("board").darkened(0.3), "dark": c.darkened(0.42)}[Looks.PAINTS[paint].with]
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/paint_job_ink.gdshader") if Style.is_a("ink") else preload("res://shaders/paint_job.gdshader")
		m.set_shader_parameter("col", c.lerp(Color("c9a070"), 0.1) if paper or Style.is_a("ink") else c)
		m.set_shader_parameter("second", second)
		m.set_shader_parameter("pattern", paint)
		m.set_shader_parameter("origin", at)
		m.set_shader_parameter("card", 1.0 if paper else 0.0)
		m.set_shader_parameter("glow", 0.38 if Style.is_a("night") else 0.0)
		m.next_pass = Shapes.outline(0.06)
		_jobs[key] = m
	return _jobs[key]


## Beard and anything worn on the face. The head is a ball of 0.52 m at height 0.55, looking along +X.
static func face(w: Node3D, id: String) -> void:
	var white := Shapes.paint(Color.WHITE, 0.04)
	var ink := _ink()
	match id:
		"moustache":
			for side in [-1.0, 1.0]:
				Shapes.put(w, Shapes.ball(0.17), white, Vector3(0.52, 0.32, side * 0.14))
				Shapes.put(w, Shapes.rod(0.15, 0.0, 0.62, 8), white, Vector3(0.44, 0.34, side * 0.46), Vector3(side * 1.25, 0, 0))
			return
		"braids":
			Shapes.put(w, Shapes.rod(0.3, 0.44, 0.4, 12), white, Vector3(0.36, 0.26, 0), Vector3(0, 0, 0.35))
			for side in [-1.0, 1.0]:
				for i in 3:
					Shapes.put(w, Shapes.ball(0.17 - i * 0.02), white, Vector3(0.52 + i * 0.07, 0.04 - i * 0.2, side * (0.2 + i * 0.05)))
				Shapes.put(w, Shapes.rod(0.14, 0.14, 0.08, 8), _gold(), Vector3(0.68, -0.5, side * 0.31))
			return
	Shapes.put(w, Shapes.rod(0.05, 0.44, 0.75, 12), white, Vector3(0.34, 0.12, 0), Vector3(0, 0, 0.35)).scale.z = 1.15
	var front := Vector3(0, 0, -PI / 2)
	match id:
		"glasses":
			for side in [-1.0, 1.0]:
				Shapes.put(w, Shapes.ring(0.17, 0.24), ink, Vector3(0.57, 0.72, side * 0.23), front)
				Shapes.put(w, Shapes.box(Vector3(0.6, 0.05, 0.05), 0.01), ink, Vector3(0.28, 0.75, side * 0.48))
			Shapes.put(w, Shapes.box(Vector3(0.05, 0.05, 0.12), 0.01), ink, Vector3(0.6, 0.74, 0))
		"shades":
			for side in [-1.0, 1.0]:
				Shapes.put(w, Shapes.box(Vector3(0.1, 0.27, 0.42), 0.04), ink, Vector3(0.6, 0.72, side * 0.24))
				Shapes.put(w, Shapes.box(Vector3(0.03, 0.05, 0.16), 0.01), _white(0.0), Vector3(0.655, 0.77, side * 0.24 - 0.06), Vector3(0.6, 0, 0), false)
				Shapes.put(w, Shapes.box(Vector3(0.6, 0.06, 0.05), 0.01), ink, Vector3(0.3, 0.78, side * 0.47))
			Shapes.put(w, Shapes.box(Vector3(0.08, 0.07, 0.2), 0.01), ink, Vector3(0.6, 0.8, 0))
		"mask":
			Shapes.put(w, Shapes.rod(0.55, 0.55, 0.26, 16), ink, Vector3(0, 0.72, 0))
			for side in [-1.0, 1.0]:
				Shapes.put(w, Shapes.ball(0.12), white, Vector3(0.5, 0.73, side * 0.2))
				Shapes.put(w, Shapes.ball(0.06), ink, Vector3(0.6, 0.73, side * 0.19))
				Shapes.put(w, Shapes.box(Vector3(0.4, 0.05, 0.14), 0.02), ink, Vector3(-0.7, 0.68, side * 0.1), Vector3(side * 0.3, side * 0.3, 0.3))
		"stars":
			for side in [-1.0, 1.0]:
				Shapes.put(w, Shapes.star(5, 0.33, 0.17, 0.08), _gold(), Vector3(0.58, 0.74, side * 0.27), Vector3(0, PI / 2, 0))
				Shapes.put(w, Shapes.star(5, 0.21, 0.11, 0.06), ink, Vector3(0.62, 0.74, side * 0.27), Vector3(0, PI / 2, 0), false)
				Shapes.put(w, Shapes.box(Vector3(0.6, 0.06, 0.05), 0.01), _gold(), Vector3(0.28, 0.78, side * 0.5))
			Shapes.put(w, Shapes.box(Vector3(0.06, 0.06, 0.16), 0.01), _gold(), Vector3(0.59, 0.76, 0))
		"monocle":
			Shapes.put(w, Shapes.ring(0.17, 0.25), _gold(), Vector3(0.58, 0.72, 0.22), front)
			for i in 4:
				Shapes.put(w, Shapes.ball(0.045), _gold(), Vector3(0.56 - i * 0.05, 0.46 - i * 0.12, 0.34 + i * 0.045))
		"patch":
			Shapes.put(w, Shapes.rod(0.23, 0.2, 0.1, 8), ink, Vector3(0.56, 0.72, 0.21), front)
			Shapes.put(w, Shapes.rod(0.545, 0.545, 0.07, 12), ink, Vector3(0, 0.76, 0), Vector3(-0.35, 0, 0))
		"clown":
			Shapes.put(w, Shapes.ball(0.23), Shapes.paint(Color("e0301e"), 0.03), Vector3(0.6, 0.52, 0))
			for side in [-1.0, 1.0]:
				for i in 3:
					Shapes.put(w, Shapes.ball(0.19), white, Vector3(0.05 - i * 0.14, 0.68 - i * 0.14, side * 0.54))


## The end of a wand, glowing in a light shade of the tank's colour. Flat shapes lie so that they show from above.
static func tip(w: Node3D, id: String, c: Color, at: Vector3) -> void:
	var glow := Shapes.paint(c.lerp(Color.WHITE, 0.4), 0.04, 1.8)
	var flat := Vector3(-PI / 2, 0, -PI / 2)
	match id:
		"bolt":
			var zig := [Vector2(0.08, 0.5), Vector2(-0.24, -0.06), Vector2(-0.03, -0.06), Vector2(-0.12, -0.52), Vector2(0.26, 0.1), Vector2(0.05, 0.1), Vector2(0.26, 0.5)]
			Shapes.put(w, Shapes.cutout(zig, 0.16), glow, at + Vector3(0.2, 0, 0), flat)
		"lens":
			Shapes.put(w, Shapes.ring(0.27, 0.38), _gold(), at + Vector3(0.24, 0, 0))
			Shapes.put(w, Shapes.rod(0.28, 0.28, 0.05, 16), glow, at + Vector3(0.24, 0, 0))
		"bubble":
			for b in [[0.0, 0.0, 0.26], [0.36, 0.16, 0.17], [0.3, -0.24, 0.12], [0.6, -0.04, 0.09]]:
				Shapes.put(w, Shapes.ball(b[2]), glow, at + Vector3(b[0], 0.05, b[1]))
		"lolly":
			Shapes.put(w, Shapes.rod(0.4, 0.4, 0.14, 20), glow, at + Vector3(0.24, 0, 0))
			for r in [0.13, 0.27]:
				Shapes.put(w, Shapes.ring(r - 0.05, r + 0.04), Shapes.paint(c.darkened(0.15), 0.0), at + Vector3(0.24, 0.06, 0), Vector3.ZERO, false)
		"key":
			Shapes.put(w, Shapes.rod(0.07, 0.07, 0.56, 8), _gold(), at + Vector3(0.12, 0, 0), Vector3(0, 0, PI / 2))
			Shapes.put(w, Shapes.ring(0.15, 0.29), _gold(), at + Vector3(0.6, 0, 0))
			Shapes.put(w, Shapes.ball(0.14), glow, at + Vector3(0.6, 0, 0))
			for x in [-0.06, 0.12]:
				Shapes.put(w, Shapes.box(Vector3(0.09, 0.1, 0.24), 0.02), _gold(), at + Vector3(x, 0, 0.16))
		"fork":
			Shapes.put(w, Shapes.rod(0.07, 0.07, 0.4, 8), _gold(), at + Vector3(0.0, 0, 0), Vector3(0, 0, PI / 2))
			Shapes.put(w, Shapes.box(Vector3(0.16, 0.12, 0.6), 0.04), glow, at + Vector3(0.24, 0, 0))
			for z in [-0.23, 0.0, 0.23]:
				Shapes.put(w, Shapes.box(Vector3(0.5, 0.1, 0.12), 0.04), glow, at + Vector3(0.52, 0, z))
		"pinwheel":
			for i in 4:
				var vane := _group(w, at + Vector3(0.2, 0, 0))
				vane.rotation.y = i * PI / 2
				Shapes.put(vane, Shapes.cutout([Vector2(0, 0), Vector2(0.5, 0.06), Vector2(0.4, 0.36), Vector2(0.14, 0.24)], 0.1), glow if i % 2 else _white(), Vector3.ZERO, Vector3(-PI / 2, 0, 0))
			Shapes.put(w, Shapes.ball(0.1), _gold(), at + Vector3(0.2, 0.07, 0))
		"star":
			Shapes.put(w, Shapes.star(5, 0.44, 0.2, 0.16), glow, at, flat)
		"moon":
			var edge := []
			for i in 11:
				edge.append(Vector2.from_angle(0.75 + i * (TAU - 1.5) / 10) * 0.38)
			for i in range(9, 0, -1):
				edge.append(Vector2(0.17, 0) + Vector2.from_angle(1.05 + i * (TAU - 2.1) / 10) * 0.28)
			Shapes.put(w, Shapes.cutout(edge, 0.16), glow, at, flat + Vector3(0, 0, PI / 2))
		"heart":
			var edge := []
			for i in 16:
				var a := i * TAU / 16
				edge.append(Vector2(pow(sin(a), 3.0) * 16.0, 13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a)) * 0.024)
			Shapes.put(w, Shapes.cutout(edge, 0.18), glow, at, Vector3(-PI / 2, 0, 0))
		"flower":
			for i in 5:
				var a := i * TAU / 5
				Shapes.put(w, Shapes.ball(0.18, 0.6), glow, at + Vector3(cos(a), 0, sin(a)) * 0.24)
			Shapes.put(w, Shapes.ball(0.16), _gold(), at + Vector3(0, 0.06, 0))
		"gem":
			Shapes.put(w, Shapes.rod(0.0, 0.3, 0.28, 6), glow, at + Vector3(-0.06, 0, 0), Vector3(0, 0, PI / 2))
			Shapes.put(w, Shapes.rod(0.3, 0.0, 0.42, 6), glow, at + Vector3(0.27, 0, 0), Vector3(0, 0, -PI / 2))
		_:
			Shapes.put(w, Shapes.ball(0.23), glow, at)
