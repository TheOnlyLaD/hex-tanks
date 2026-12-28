class_name Weld
## Joins the pieces of something that never move apart into one mesh, so it takes a few draw calls instead of hundreds.
## The picture stays the same: each point keeps the colour, glow, outline and place in its own piece that it had before.
## It knows the paints that Shapes makes. A piece with any other material is left alone.

const COATS := {"card": preload("res://shaders/weld_card.gdshader"), "ink": preload("res://shaders/weld_ink.gdshader"), "smooth": preload("res://shaders/weld_smooth.gdshader")}
const LINE := preload("res://shaders/weld_line.gdshader")
const FORMAT := (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT) \
	| (Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT) | (Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM3_SHIFT)

static var on := true          ## tests turn it off, to compare
static var _coats := {}        # paint and outline -> material
static var _made := {}         # what was joined -> WeakRef to the mesh, so wheels and tanks that are alike share one


## Forgets the materials of the last theme.
static func restyle() -> void:
	_coats.clear()
	_made.clear()


## Joins everything under `root` that isn't in `moving`. A node in `moving` keeps its place, and what hangs on it is joined on its own.
static func weld(root: Node3D, moving: Dictionary) -> void:
	if not on:
		return
	var groups := {}
	var rest: Array[Node3D] = []
	if root is MeshInstance3D:
		_sort_in(root, root, Transform3D.IDENTITY, groups)
	for n in root.get_children():
		_gather(root, n, Transform3D.IDENTITY, moving, groups, rest)
	for key in groups:
		var pieces: Array = groups[key]
		if pieces.size() < 2:
			continue
		var first: Array = pieces[0]
		var line := pieces.any(func(p): return p[2].line > 0.0)
		var node: MeshInstance3D = root if first[0] == root else null
		if not node:
			node = MeshInstance3D.new()
			root.add_child(node)
			node.cast_shadow = first[0].cast_shadow
		node.mesh = _join(pieces, line)
		node.material_override = _coat(first[2], line)
		for p in pieces:
			if p[0] != root:
				p[0].mesh = null
	rest.reverse()  # children first
	for n in rest:
		if n.get_child_count() == 0 and (n.get_class() == "Node3D" or n is MeshInstance3D and not n.mesh):
			n.get_parent().remove_child(n)
			n.free()


## Every node that a script holds on to, in a variable, a list or another object of ours. Those can move, vanish or change colour.
static func held(owner: Object, into := {}, seen := {}) -> Dictionary:
	seen[owner] = true
	for p in owner.get_property_list():
		if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and p.type in [TYPE_NIL, TYPE_OBJECT, TYPE_ARRAY, TYPE_DICTIONARY]:
			_note(owner.get(p.name), into, seen)
	return into


static func _note(value: Variant, into: Dictionary, seen: Dictionary) -> void:
	if value is Array:
		for v in value:
			_note(v, into, seen)
	elif value is Dictionary:
		for v in value.values():
			_note(v, into, seen)
	elif value is Node3D:
		into[value] = true
	elif value is RefCounted and value.get_script() and not seen.has(value):
		held(value, into, seen)


static func _gather(root: Node3D, n: Node, at: Transform3D, moving: Dictionary, groups: Dictionary, rest: Array[Node3D]) -> void:
	if n is not Node3D:
		return
	if moving.has(n) or not n.visible:
		weld(n, moving)
		return
	at = at * n.transform
	rest.append(n)
	if n is MeshInstance3D:
		_sort_in(root, n, at, groups)
	for c in n.get_children():
		_gather(root, c, at, moving, groups, rest)


static func _sort_in(root: Node3D, m: MeshInstance3D, at: Transform3D, groups: Dictionary) -> void:
	if not m.mesh or m.mesh.get_surface_count() != 1 or m.material_overlay:
		return
	var paint := _paint(m.material_override)
	if paint.is_empty():
		return
	var key := [paint.coat, paint.get("feel"), m.cast_shadow, paint.ink]
	if not groups.has(key):
		groups[key] = []
	groups[key].append([m, at, paint])
	assert(m == root or root.is_ancestor_of(m))


## What a material made by Shapes looks like, or {} if it isn't one that can be joined.
static func _paint(mat: Material) -> Dictionary:
	var line := 0.0
	var ink := Shapes.INK
	if mat and mat.next_pass:
		var edge := mat.next_pass as StandardMaterial3D
		if not edge or not edge.grow or edge.next_pass:
			return {}
		line = edge.grow_amount
		ink = edge.albedo_color
	if mat is ShaderMaterial:
		var paper: bool = mat.shader.resource_path.ends_with("cardboard/paper.gdshader")  # the arena's own card, the same without spots
		var card: bool = paper or mat.shader == preload("res://shaders/card.gdshader")
		if not card and mat.shader != preload("res://shaders/ink.gdshader"):
			return {}
		var c: Color = mat.get_shader_parameter("col").srgb_to_linear()
		if card:
			c.a = 1.0 - _number(mat, "kraft")
		return {"coat": "card" if card else "ink", "line": line, "ink": ink, "colour": c, "shine": Color(0, 0, 0, _number(mat, "glow") if card else 0.0), "spots": not paper, "srgb": false}
	var m := mat as StandardMaterial3D
	if not m or m.transparency or m.shading_mode != BaseMaterial3D.SHADING_MODE_PER_PIXEL or m.diffuse_mode != BaseMaterial3D.DIFFUSE_BURLEY or m.cull_mode != BaseMaterial3D.CULL_BACK:
		return {}
	var shine := m.emission.srgb_to_linear() * m.emission_energy_multiplier if m.emission_enabled else Color.BLACK
	shine.a = 0.0
	return {"coat": "smooth", "line": line, "ink": ink, "colour": m.albedo_color.srgb_to_linear(), "shine": shine, "spots": m.vertex_color_use_as_albedo, "srgb": true,
		"feel": [m.roughness, m.metallic, m.metallic_specular, m.rim if m.rim_enabled else 0.0, m.rim_tint]}


static func _number(mat: ShaderMaterial, what: String) -> float:
	var n: Variant = mat.get_shader_parameter(what)
	return n if n != null else 0.0


static func _coat(paint: Dictionary, line: bool) -> ShaderMaterial:
	var key := [paint.coat, paint.get("feel"), line, paint.ink]
	if not _coats.has(key):
		var m := ShaderMaterial.new()
		m.shader = COATS[paint.coat]
		if paint.has("feel"):
			for i in 5:
				m.set_shader_parameter(["rough", "metal", "gloss", "rim", "rim_tint"][i], paint.feel[i])
		if line:
			var edge := ShaderMaterial.new()
			edge.shader = LINE
			edge.set_shader_parameter("col", paint.ink)
			m.next_pass = edge
		_coats[key] = m
	return _coats[key]


static func _join(pieces: Array, line: bool) -> ArrayMesh:
	var key := [line]
	for p in pieces:
		key.append_array([p[0].mesh.get_rid(), p[1], p[2].colour, p[2].shine, p[2].line])
	if _made.has(key):
		var kept: ArrayMesh = _made[key].get_ref()
		if kept:
			return kept
	var tool := SurfaceTool.new()  # it is much quicker at joining the lists of corners than a script
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var normals := PackedVector3Array()
	var colours := PackedColorArray()
	var shines := PackedColorArray()
	var edges := PackedVector3Array()
	var places := PackedVector3Array()
	for p in pieces:
		var mesh: Mesh = p[0].mesh
		var at: Transform3D = p[1]
		var paint: Dictionary = p[2]
		var from := mesh.surface_get_arrays(0)
		if not from[Mesh.ARRAY_INDEX]:  # the tool would lose the triangles of this one
			var again := SurfaceTool.new()
			again.create_from(mesh, 0)
			again.index()
			mesh = again.commit()
			from = mesh.surface_get_arrays(0)
		var points: PackedVector3Array = from[Mesh.ARRAY_VERTEX]
		tool.append_from(mesh, 0, at)
		places.append_array(points)
		normals.append_array(_turned(from[Mesh.ARRAY_NORMAL], at.basis))
		edges.append_array(Transform3D(at.basis.scaled_local(Vector3.ONE * paint.line), Vector3.ZERO) * (from[Mesh.ARRAY_NORMAL] as PackedVector3Array))
		var c := PackedColorArray()
		if paint.spots and from[Mesh.ARRAY_COLOR]:
			c = from[Mesh.ARRAY_COLOR]
			if paint.srgb or paint.colour != Color.WHITE:
				var was := Color(-1, 0, 0)
				var now := was
				for i in c.size():
					if c[i] != was:  # they come in long rows of the same one
						was = c[i]
						now = (was.srgb_to_linear() if paint.srgb else was) * paint.colour
					c[i] = now
		else:
			c.resize(points.size())
			c.fill(paint.colour)
		colours.append_array(c)
		c = PackedColorArray()
		c.resize(points.size())
		c.fill(paint.shine)
		shines.append_array(c)
	var out := tool.commit_to_arrays()
	out[Mesh.ARRAY_NORMAL] = normals
	out[Mesh.ARRAY_COLOR] = null
	out[Mesh.ARRAY_TEX_UV] = null
	out[Mesh.ARRAY_TANGENT] = null
	out[Mesh.ARRAY_CUSTOM0] = colours.to_byte_array().to_float32_array()
	out[Mesh.ARRAY_CUSTOM1] = shines.to_byte_array().to_float32_array()
	out[Mesh.ARRAY_CUSTOM2] = edges.to_byte_array().to_float32_array()
	out[Mesh.ARRAY_CUSTOM3] = places.to_byte_array().to_float32_array()
	var joined := ArrayMesh.new()
	joined.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out, [], {}, FORMAT)
	_made[key] = weakref(joined)
	return joined


static func _turned(normals: PackedVector3Array, basis: Basis) -> PackedVector3Array:
	var size := basis.get_scale().abs()
	if size.is_equal_approx(Vector3.ONE * size.x):
		return Transform3D(basis.orthonormalized(), Vector3.ZERO) * normals
	var out: PackedVector3Array = Transform3D(basis.inverse().transposed(), Vector3.ZERO) * normals
	for i in out.size():
		out[i] = out[i].normalized()
	return out
