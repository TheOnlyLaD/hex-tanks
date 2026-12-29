class_name Shapes
## Meshes and materials made in code, so the project has no model files. Everything is cached.

static var INK: Color                    ## outlines
const STONE := Color("f6ecd6")
static var COLOURS: Array[Color]
static var coarse: bool
const U := 0.05  ## Metres per arena unit: the floor is 64 m x 36 m and a normal tank is 2 m wide.

static var _mats := {}
static var _meshes := {}


static func _static_init() -> void:
	restyle()


## Reads everything from Style again and forgets what was made for the last one.
static func restyle() -> void:
	INK = Style.colour("line")
	COLOURS = [Style.team(0), Style.team(1), Style.team(2), Style.team(3), Style.team(4)]
	coarse = Style.value("coarse")
	_mats.clear()
	_meshes.clear()
	Weld.restyle()


## Arena position to 3D position.
static func at(x: float, y: float, height := 0.0) -> Vector3:
	return Vector3((x - Sim.W / 2.0) * U, height, (y - Sim.H / 2.0) * U)


static func outline(width := 0.06) -> StandardMaterial3D:
	var key := "line%s" % width
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = INK
		m.cull_mode = BaseMaterial3D.CULL_FRONT
		m.grow = true
		m.grow_amount = width * float(Style.value("line_width"))
		_mats[key] = m
	return _mats[key]


## Painted cardboard. `kraft` is bare brown card. Other themes paint it their own way.
static func card(c: Color, line := 0.0, glow := 0.0, kraft := false) -> Material:
	if not Style.is_a("cardboard"):
		return paint(c, line, glow)
	var key := "card%s/%s/%s/%s" % [c.to_html(), line, glow, kraft]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/card.gdshader")
		m.set_shader_parameter("col", c)
		m.set_shader_parameter("glow", glow)
		m.set_shader_parameter("kraft", 1.0 if kraft else 0.0)
		if line > 0.0:
			m.next_pass = outline(line)
		_mats[key] = m
	return _mats[key]


## The usual material for anything painted, in the current art style, with an outline `line` metres thick.
static func paint(c: Color, line := 0.06, glow := 0.0, rough := 0.7) -> Material:
	if Style.is_a("cardboard"):
		return card(c.lerp(Color("c9a070"), 0.1), line, glow * 0.2)
	if Style.is_a("ink"):
		return inked(c.lerp(Color("d9c393"), 0.1), line)
	if Style.is_a("night"):
		return _moonlit(c, line, glow)
	if Style.is_a("sweet"):
		return _candy(c, line, glow)
	var key := "%s/%s/%s/%s" % [c.to_html(), line, glow, rough]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = rough
		m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		m.specular_mode = BaseMaterial3D.SPECULAR_TOON
		m.metallic_specular = 0.35
		m.rim_enabled = true
		m.rim = 0.35
		m.rim_tint = 0.6
		if glow > 0.0:
			m.emission_enabled = true
			m.emission = c
			m.emission_energy_multiplier = glow
		if line > 0.0:
			m.next_pass = outline(line)
		_mats[key] = m
	return _mats[key]


## Flat pigment with hatched shadows, for Living Manuscript. Also takes a colour per vertex or per instance, like card().
static func inked(c: Color, line := 0.0) -> ShaderMaterial:
	var key := "ink%s/%s" % [c.to_html(), line]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/ink.gdshader")
		m.set_shader_parameter("col", c)
		if line > 0.0:
			m.next_pass = outline(line)
		_mats[key] = m
	return _mats[key]


## Smooth and a little shiny, for Midnight Magic. A tank's own colour glows faintly, so tanks are easy to find in the dark.
static func _moonlit(c: Color, line: float, glow: float) -> StandardMaterial3D:
	var key := "night%s/%s/%s" % [c.to_html(), line, glow]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c.darkened(0.1)
		m.roughness = 0.4
		m.metallic = 0.12
		m.rim_enabled = true
		m.rim = 0.8
		m.rim_tint = 0.7
		var team := COLOURS.any(func(t): return t.s > 0.3 and c.s > 0.5 and c.v > 0.62 and absf(angle_difference(t.h * TAU, c.h * TAU)) < 0.13)
		if glow > 0.0 or team:
			m.emission_enabled = true
			m.emission = c
			m.emission_energy_multiplier = minf(glow, 1.5) if glow > 0.0 else 0.38
		if line > 0.0:
			m.next_pass = outline(line)
		_mats[key] = m
	return _mats[key]


## Hard candy, for Sweet Shop: smooth, with a clear highlight.
static func _candy(c: Color, line: float, glow: float) -> StandardMaterial3D:
	var key := "candy%s/%s/%s" % [c.to_html(), line, glow]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.28
		m.metallic_specular = 0.6
		if glow > 0.0:
			m.emission_enabled = true
			m.emission = c
			m.emission_energy_multiplier = minf(glow, 1.0) * 0.5
		if line > 0.0:
			m.next_pass = outline(line)
		_mats[key] = m
	return _mats[key]


## Laid over a tank for the moment it is hit.
static func flash_paint() -> StandardMaterial3D:
	if not _mats.has("flash"):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(1.0, 0.98, 0.92, 0.8)
		_mats["flash"] = m
	return _mats["flash"]


static func glass(c: Color, alpha: float, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var film := Style.is_a("cardboard")  # clear plastic film instead of glass
	m.albedo_color = Color(c, alpha * (0.9 if film else 1.0))
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.5 if film else 0.1
	m.rim_enabled = true
	m.rim = 1.0
	if Style.is_a("ink"):  # a thin wash of colour
		m.rim_enabled = false
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		return m
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = glow * (0.25 if film else 1.0)
	return m


## A box with rounded edges.
## Not `fine` takes a third of the triangles, for things as small as flying bits. Edges this thin never need more.
static func box(size: Vector3, r := 0.15, fine := true) -> ArrayMesh:
	fine = fine and r > 0.05
	var key := [size, r, fine]
	if _meshes.has(key):
		return _meshes[key]
	r = minf(r, minf(size.x, minf(size.y, size.z)) * 0.49)
	var inner := size / 2.0 - Vector3.ONE * r
	var steps := [-1.0, -0.62, -0.28, 0.28, 0.62, 1.0] if fine else [-1.0, -0.28, 0.28, 1.0]  # points sit in the rounded edge, none are wasted on the flat middle
	var across := steps.size()
	var mid := (across - 1) / 2.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base := 0
	for face in 6:
		var n := Vector3.ZERO
		n[face / 2] = 1.0 if face % 2 == 0 else -1.0
		var u := Vector3.ZERO
		u[(face / 2 + 1) % 3] = 1.0
		var v := n.cross(u)
		for i in across:
			for j in across:
				var dir: Vector3 = (n + u * steps[i] + v * steps[j]).normalized()
				var corner := Vector3.ZERO
				for a in 3:
					var side: float = n[a] if n[a] != 0.0 else (signf(u[a] * (i - mid)) if u[a] != 0.0 else signf(v[a] * (j - mid)))
					corner[a] = side * inner[a]
				var on_flat_u: bool = absf(i - mid) < 1.0
				var on_flat_v: bool = absf(j - mid) < 1.0
				var normal := dir
				if on_flat_u: normal -= u * normal.dot(u)
				if on_flat_v: normal -= v * normal.dot(v)
				normal = normal.normalized()
				st.set_normal(normal)
				st.add_vertex(corner + normal * r)
		for i in across - 1:
			for j in across - 1:
				var a := base + i * across + j
				for k in [a, a + across + 1, a + across, a, a + 1, a + across + 1]:
					st.add_index(k)
		base += across * across
	_meshes[key] = st.commit()
	return _meshes[key]


## How many sides a round thing needs to stay within 3 mm of round.
static func _sides(r: float) -> int:
	return 24 if r > 0.35 else maxi(8, ceili(PI / acos(1.0 - 0.003 / maxf(r, 0.01))))


static func ball(r: float, squash := 1.0, fine := true) -> SphereMesh:
	return _keep(["ball", r, squash, fine], func():
		var m := SphereMesh.new()
		m.radius = r
		m.height = r * 2.0 * squash
		m.radial_segments = 8 if coarse or not fine else _sides(r)
		m.rings = m.radial_segments / 2
		return m)


## A cylinder, or a cone when the radii differ.
static func rod(bottom: float, top: float, height: float, sides := 20) -> CylinderMesh:
	return _keep(["rod", bottom, top, height, sides], func():
		var m := CylinderMesh.new()
		m.bottom_radius = bottom
		m.top_radius = top
		m.height = height
		m.radial_segments = mini(sides, 8) if coarse else mini(sides, _sides(maxf(bottom, top)))
		m.rings = 0  # the sides are straight, so more would look the same
		return m)


static func ring(inner: float, outer: float) -> TorusMesh:
	return _keep(["ring", inner, outer], func():
		var m := TorusMesh.new()
		m.inner_radius = inner
		m.outer_radius = outer
		m.rings = 32
		m.ring_segments = 10
		return m)


## A shape spun around the vertical axis. `outline_points` go from bottom to top as (radius, height).
static func lathe(points: Array, sides := 20) -> ArrayMesh:
	return _keep(["lathe", points, sides], func():
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in points.size():
			for j in sides + 1:
				var a := j * TAU / sides
				st.add_vertex(Vector3(cos(a) * points[i].x, points[i].y, sin(a) * points[i].x))
		for i in points.size() - 1:
			for j in sides:
				var a := i * (sides + 1) + j
				var b := a + sides + 1
				for k in [a, a + 1, b, a + 1, b + 1, b]:
					st.add_index(k)
		st.generate_normals()
		return st.commit())


## A floppy wizard hat: a cone whose tip bends over.
static func hat(r: float, height: float, bend: float) -> ArrayMesh:
	return _keep(["hat", r, height, bend], func():
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rows := 3 if coarse else 7
		var sides := 7 if coarse else 16
		for i in rows + 1:
			var k := float(i) / rows
			for j in sides + 1:
				var a := j * TAU / sides
				var w := r * (1.0 - k) * (1.0 - 0.25 * sin(k * PI))
				st.add_vertex(Vector3(cos(a) * w - bend * k * k, height * (k - 0.12 * k * k * k), sin(a) * w + bend * 0.5 * k * k))
		for i in rows:
			for j in sides:
				var a := i * (sides + 1) + j
				var b := a + sides + 1
				for n in [a, a + 1, b, a + 1, b + 1, b]:
					st.add_index(n)
		st.generate_normals()
		return st.commit())


## A flat cut-out star facing +Z, a little uneven, as if cut with scissors.
static func star(points: int, outer: float, inner: float, depth: float) -> ArrayMesh:
	return _keep(["star", points, outer, inner, depth], func():
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var v := []
		for i in points * 2:
			var r := (outer if i % 2 == 0 else inner) * (1.0 + 0.13 * sin(i * 5.1))
			v.append(Vector3(cos(i * PI / points) * r, sin(i * PI / points) * r, 0))
		var d := Vector3(0, 0, depth / 2.0)
		for i in v.size():
			var a: Vector3 = v[i]
			var b: Vector3 = v[(i + 1) % v.size()]
			for t in [d, b + d, a + d, -d, a - d, b - d, a + d, b + d, b - d, a + d, b - d, a - d]:
				st.add_vertex(t)
		st.generate_normals()
		st.index()
		return st.commit())


## A flat outline cut from thick card, facing +Z. `points` go around the edge, x right and y up.
static func cutout(points: Array, depth := 0.12) -> ArrayMesh:
	return _keep(["cutout", points, depth], func():
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var flat := PackedVector2Array(points)
		if Geometry2D.is_polygon_clockwise(flat):
			flat.reverse()
		var d := Vector3(0, 0, depth / 2.0)
		var tris := Geometry2D.triangulate_polygon(flat)
		for i in range(0, tris.size(), 3):
			var t := [flat[tris[i]], flat[tris[i + 1]], flat[tris[i + 2]]]
			if (t[1] - t[0]).cross(t[2] - t[0]) < 0.0:
				t.reverse()
			for k in [0, 2, 1]:
				st.add_vertex(Vector3(t[k].x, t[k].y, 0) + d)
			for k in [0, 1, 2]:
				st.add_vertex(Vector3(t[k].x, t[k].y, 0) - d)
		for i in flat.size():
			var a := Vector3(flat[i].x, flat[i].y, 0)
			var b := Vector3(flat[(i + 1) % flat.size()].x, flat[(i + 1) % flat.size()].y, 0)
			for v in [a + d, b + d, b - d, a + d, b - d, a - d]:
				st.add_vertex(v)
		st.generate_normals()
		st.index()
		return st.commit())


## Points around a circle with `n` corners, for cutout(). Every second one sits at `inner`, if given.
static func circle(n: int, r: float, inner := 0.0) -> Array:
	return range(n).map(func(i): return Vector2.from_angle(i * TAU / n) * (inner if inner > 0.0 and i % 2 else r))


## Glues coloured pieces into one mesh, for things drawn in large numbers. `pieces` are [mesh, transform, colour].
## Use it with merged_paint().
static func merge(pieces: Array) -> ArrayMesh:
	var linear := not merged_paint() is StandardMaterial3D  # our own shaders want colours that way
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in pieces:
		var from: Array = p[0].surface_get_arrays(0)
		var at: Transform3D = p[1]
		var turn := at.basis.inverse().transposed()
		var order: PackedInt32Array = from[Mesh.ARRAY_INDEX] if from[Mesh.ARRAY_INDEX] else PackedInt32Array(range(from[Mesh.ARRAY_VERTEX].size()))
		st.set_color(p[2].srgb_to_linear() if linear else p[2])
		for i in order:
			st.set_normal((turn * from[Mesh.ARRAY_NORMAL][i]).normalized())
			st.add_vertex(at * from[Mesh.ARRAY_VERTEX][i])
	st.index()  # corners that are the same count once
	return st.commit()


static func merged_paint(line := 0.05) -> Material:
	if Style.is_a("cardboard"):
		return card(Color.WHITE, line, 0.05)
	if Style.is_a("ink"):
		return inked(Color.WHITE, line)
	var key := "merged%s" % line
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.next_pass = outline(line)
		_mats[key] = m
	return _mats[key]


static func _keep(key: Array, make: Callable) -> Variant:
	if not _meshes.has(key):
		_meshes[key] = make.call()
	return _meshes[key]


static func put(parent: Node3D, mesh: Mesh, mat: Material, pos := Vector3.ZERO, turn := Vector3.ZERO, shadow := true) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = pos
	m.rotation = turn
	if not shadow:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	return m
