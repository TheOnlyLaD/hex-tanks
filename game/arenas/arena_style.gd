class_name ArenaStyle
extends RefCounted
## How the arenas look. Each art style is one folder with a script that extends this and builds its own floor, walls,
## edge, scenery, light and house rules. Nothing here can change the game: walls and pieces come from Maps, in scripts/maps.gd.
##
## The look follows Style.ACTIVE. ArenaView rebuilds itself on its next setup() when that changes.
## Tests can force one with ArenaStyle.use("cartoon"), and "" goes back to following.
## To add one: copy a folder, change it, and add a line to ALL.

const ALL := {
	"cardboard": "res://arenas/styles/cardboard/arena.gd",
	"night": "res://arenas/styles/night/arena.gd",
	"ink": "res://arenas/styles/ink/arena.gd",
	"sweet": "res://arenas/styles/sweet/arena.gd",
	"cartoon": "res://arenas/styles/cartoon/arena.gd",
}
const U := Shapes.U
const HALF := Vector2(Sim.W, Sim.H) * U / 2.0
const WALL := 1.9       ## Wall height in metres. The same in every style, so walls hide equally little.
const HOLE := 34.0 * U  ## The deadly part of the Hungry Hole.

static var _forced := ""  ## Set by tests.
static var _made := {}

# What is being built right now.
const Pieces := preload("res://arenas/pieces.gd")
const Toys := preload("res://arenas/toys.gd")
var root: Node3D
var map := 0
var rules := []
var rng := RandomNumberGenerator.new()
var desk_mat: ShaderMaterial  ## Set by scenery(), so gaps can be cut out of the desk too.

# Every style sets these.
var themes: Array[Dictionary] = []       ## One look per map in Maps.LIST, in the same order. They repeat if there are fewer.
var dark := Color("05080f")              ## Lights Out.
var shine_from := 1.0                    ## Things brighter than this show a little in the dark...
var shine_to := 2.2                      ## ...and at this brightness they show the most.
var danger := Color("ff4a2a")            ## The ring where a meteor lands, its filling, and dashes in the ring (0: solid).
var danger_disc := Color.BLACK
var danger_dashes := 0.0


static func id() -> String:
	var wanted := _forced if _forced != "" else str(Style.ACTIVE)
	return wanted if ALL.has(wanted) else str(ALL.keys()[0])


static func current() -> ArenaStyle:
	var wanted := id()
	if not _made.has(wanted):
		_made[wanted] = load(ALL[wanted]).new()
	return _made[wanted]


static func use(id: String) -> void:
	_forced = id


static func load_shader(path: String, values := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(path)
	for k in values:
		m.set_shader_parameter(k, values[k])
	return m


## A shader from the style's own folder.
func shader(file: String, values := {}) -> ShaderMaterial:
	return load_shader("%s/%s.gdshader" % [get_script().resource_path.get_base_dir(), file], values)


func begin(parent: Node3D, map_no: int, active: Array) -> void:
	root = parent
	map = map_no
	rules = active.duplicate()
	rng.seed = map * 101 + 7


func has(rule: String) -> bool:
	var card := Cards.at(rule)
	return card >= 0 and rules.has(card)


func look() -> Dictionary:
	return themes[map % themes.size()]


## A clear table with one of the arenas' mats on it, for scenes that aren't a match.
func table(parent: Node3D, theme: int) -> void:
	begin(parent, theme, [])
	light()
	var mat := floor_material()
	mat.set_shader_parameter("swap", -1.0)
	var plane := PlaneMesh.new()
	plane.size = HALF * 2.0
	Shapes.put(parent, plane, mat, Vector3.ZERO, Vector3.ZERO, false)
	rim()
	scenery()


# --- each style builds these, as children of `root` ---

## WorldEnvironment and sun.
func light() -> void: pass

## The floor. Must understand the shader values lava, swap and scorch, see the existing ones.
func floor_material() -> ShaderMaterial: return null

## The inside of the Hungry Hole. The floor itself is already cut open there.
func pit() -> void: pass

## The edge bolts bounce off, or its open version under No Edges.
func rim() -> void: pass

## The desk and everything on it. Keep tall things out of the front.
func scenery() -> void: pass

## One wall, filling `_rect` exactly at floor level.
func wall(_rect: Rect2) -> Node3D: return null

## A box that breaks after a few hits, in any round. It should look flimsier than a wall.
func soft_wall(rect: Rect2) -> Node3D: return wall(rect)

## A box that slides to and fro. It should look like something that moves.
func sliding_wall(rect: Rect2) -> Node3D: return wall(rect)

## A round thing, `r` metres wide each way, that throws tanks and bolts back.
func bumper(_at: Vector3, _r: float) -> Node3D: return null

## A bar turning around its middle, lying along X, `long` metres each way and `thick` metres to each side.
func arm(_at: Vector3, _long: float, _thick: float) -> Node3D: return null

## A tunnel mouth, opening toward `out`. Both mouths of a pair get the same number. Tanks vanish into it, so it isn't solid.
func tube(_at: Vector3, _out: Vector2, _pair: int) -> void: pass

## One that nobody hops over.
func tall_wall(rect: Rect2) -> Node3D: return Toys.spikes(self, wall(rect), rect, Pieces.TALL)

func tall_door(rect: Rect2) -> Node3D: return Toys.spikes(self, door(rect), rect, Pieces.TALL)


## The moving pieces below look the same in every style, apart from the material each one gives them. Override to change that.
func mat(c: Color, _bare := false) -> Material: return Shapes.paint(c)

## A toy train `size` metres, driving along +X. Its children are the cars, so the ones outside the arena can be hidden.
func train(size: Vector3, no: int) -> Node3D: return Pieces.train(self, size, no)

## Where a train comes out: opens toward `inward`, at the arena's edge.
func portal(at: Vector3, inward: Vector3, wide: float) -> void: Pieces.portal(self, at, inward, wide)

func planet(at: Vector3, r: float, no: int) -> Node3D: return Pieces.planet(self, at, r, no)

## A door that rises out of the floor.
func door(rect: Rect2) -> Node3D: return Pieces.door(self, rect)

## A bell on a post, `r` metres wide each way. Its child "Bell" swings when somebody rings it.
func bell(at: Vector3, r: float) -> Node3D: return Toys.bell(self, at, r)

## A keg of something that explodes, `r` metres wide each way.
func keg(at: Vector3, r: float) -> Node3D: return Toys.keg(self, at, r)

## A toy cannon on a block that fills `rect`, pointing along `way`. Its child "Barrel" kicks back when it fires.
func gun(rect: Rect2, way: Vector2) -> Node3D: return Toys.gun(self, rect, way)

## Stands outside the arena, blowing along `way`.
func fan(at: Vector3, way: Vector2, wide: float) -> Node3D: return Pieces.fan(self, at, way, wide)

## Colours for the sides and bottom of a gap: top, deep, lip, and optionally depth and waves. See cut.gdshader.
func gap_look() -> Dictionary: return {"top": Color("8a6a4a"), "deep": Color("120c0a"), "lip": Color("f0e6d0")}

## One flat bit of a broken wall. It must look like something you can drive over.
func scrap(_parent: Node3D, _at: Vector3) -> void: pass

## A falling meteor: [the node that falls, the part that tumbles].
func rock_model(_parent: Node3D) -> Array: return []

## What flies off a breaking "wall", or up as "dust" from a landing or a fall: [mesh, material].
func debris(_kind: String) -> Array: return []

## Something the wind carries: 0 is a long thin streak near the floor, 1 is a bigger thing overhead. It points along +X.
func gust(_parent: Node3D, _kind: int) -> Node3D: return null

## Called every frame, for flames and such.
func animate(_time: float) -> void: pass
