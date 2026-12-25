class_name CommandPost
extends Node3D
## Capturable spawn point. `meter` is the hold strength of `owner_team`, or of
## `claimant` while the post is neutral.

const RADIUS := 9.0
const CAPTURE_TIME := 9.0
const COLORS := {-1: Color("#d8d0b0"), 0: Color("#ff3830"), 1: Color("#8a5cff")}

var game: Game
var index := 0
var post_name := ""
var owner_team := -1
var claimant := -1
var meter := 0.0
var contested := false
var locked := false
var present := [0, 0]
var _holo: StandardMaterial3D
var _ring: StandardMaterial3D
var _star: Node3D
var _flag: MeshInstance3D
var _cloth: ShaderMaterial

func setup(i: int, data: Dictionary) -> void:
	index = i
	post_name = data.name
	owner_team = int(data.owner)
	meter = 1.0 if owner_team >= 0 else 0.0
	_build_station()
	# a small seven-pointed marker turns above the mast
	_holo = Meshes.flat_material(Color(1, 1, 1, 0.55), true)
	_star = Node3D.new()
	_star.position.y = 6.6
	add_child(_star)
	var points := Geo.new()
	for k in 7:
		var a := TAU * k / 7.0
		points.tube("glow", [[Vector3.ZERO, 0.1, 0.02, Color.WHITE], [Vector3(sin(a), cos(a), 0) * 0.55, 0.002, 0.002, Color.WHITE]], 4)
	var mi := Meshes.instance(points.commit(), _star)
	mi.material_override = _holo
	var torus := TorusMesh.new()
	torus.inner_radius = RADIUS - 0.18
	torus.outer_radius = RADIUS
	torus.rings = 40
	torus.ring_segments = 4
	_ring = Meshes.flat_material(Color(1, 1, 1, 0.35), true)
	torus.material = _ring
	Meshes.instance(torus, self, Vector3(0, 0.12, 0))
	_paint()

## A sandbagged signals position: mast, field radio, map table and lamp.
func _build_station() -> void:
	var g := Geo.new()
	var bag := Color("#9a8862")
	var olive := Color("#4c5438")
	var steel := Color("#4a4c4e")
	for i in 16:
		var a := TAU * i / 16.0
		for course in 2:
			var at := Vector3(cos(a + course * 0.2) * 1.15, 0.13 + course * 0.23, sin(a + course * 0.2) * 1.15)
			var along := Vector3(-sin(a), 0, cos(a)) * 0.26
			var c := bag.darkened(0.07 * ((i + course) % 3))
			if course == 0 or i % 4 != 0:
				g.tube("cloth", [[at - along, 0.04, 0.05, c], [at - along * 0.65, 0.15, 0.12, c], [at + along * 0.65, 0.15, 0.12, c], [at + along, 0.04, 0.05, c]], 8)
	g.tube("metal", [[Vector3.ZERO, 0.09, 0.09, steel], [Vector3(0, 6.0, 0), 0.05, 0.05, steel]], 8)
	g.ellipsoid("metal", Vector3(0, 6.05, 0), Vector3.ONE * 0.09, Color("#c8a040"))
	for k in 3:
		var a := TAU * k / 3.0
		g.tube("metal", [[Vector3(0, 2.6, 0), 0.012, 0.012, steel], [Vector3(cos(a) * 1.0, 0.1, sin(a) * 1.0), 0.012, 0.012, steel]], 4)
	g.box("paint", Vector3(0.55, 0.42, 0.25), Vector3(0.55, 0.45, 0.32), olive, Basis(Vector3.UP, -0.4), 0.05)
	for k in 3:
		g.ellipsoid("metal", Vector3(0.45 + k * 0.1, 0.52, 0.44 - k * 0.035), Vector3.ONE * 0.035, Color("#1c1c1c"))
	g.tube("metal", [[Vector3(0.75, 0.6, 0.15), 0.01, 0.01, steel], [Vector3(0.95, 2.1, 0.05), 0.004, 0.004, steel]], 4)
	g.box("wood", Vector3(-0.5, 0.55, -0.25), Vector3(0.7, 0.06, 0.5), Color("#6c4c2c"), Basis(Vector3.UP, 0.5), 0.015)
	g.box("plaster", Vector3(-0.5, 0.59, -0.25), Vector3(0.5, 0.01, 0.36), Color("#d8ccaa"), Basis(Vector3.UP, 0.6))
	for x in [-0.75, -0.25]:
		g.tube("wood", [[Vector3(x, 0.0, -0.25), 0.03, 0.03, Color("#4c3420")], [Vector3(x, 0.55, -0.25), 0.03, 0.03, Color("#4c3420")]], 5)
	g.ellipsoid("glow", Vector3(-0.65, 0.72, -0.15), Vector3(0.07, 0.1, 0.07), Color("#ffd890"))
	Meshes.instance(g.commit(), self)
	var sheet := QuadMesh.new()
	sheet.size = Vector2(1.9, 1.15)
	sheet.subdivide_width = 14
	sheet.subdivide_depth = 4
	_cloth = ShaderMaterial.new()
	_cloth.shader = load("res://shaders/flag.gdshader")
	sheet.material = _cloth
	_flag = Meshes.instance(sheet, self, Vector3(1.0, 5.2, 0))

func _paint() -> void:
	var c: Color = COLORS[owner_team]
	var shown: Color = COLORS[owner_team if owner_team >= 0 else claimant]
	_cloth.set_shader_parameter("cloth", shown)
	_holo.albedo_color = Color(c, 0.6)
	_ring.albedo_color = Color(c, 0.4)

func _process(delta: float) -> void:
	_star.rotation.y += delta * 1.5
	# the flag climbs the mast as the post is taken
	var want := lerpf(1.7, 5.3, meter)
	_flag.position.y = move_toward(_flag.position.y, want, delta * 2.0)
	if owner_team < 0:
		var tint: Color = COLORS[claimant if meter > 0.01 else -1]
		_cloth.set_shader_parameter("cloth", tint)

func force_owner(t: int) -> void:
	owner_team = t
	claimant = t
	meter = 1.0 if t >= 0 else 0.0
	_paint()

## Advance capture state. Called by the match each physics tick.
func tick(delta: float, north: int, south: int) -> void:
	present = [north, south]
	if locked:
		return
	contested = north > 0 and south > 0
	if contested or (north == 0 and south == 0):
		return
	var t := 0 if north > 0 else 1
	var rate := delta / (CAPTURE_TIME * float(game.pace.capture)) * minf(1.0 + 0.35 * (maxi(north, south) - 1), 2.5)
	if owner_team == t:
		meter = minf(meter + rate, 1.0)
	elif owner_team >= 0:
		meter -= rate
		if meter <= 0.0:
			var old := owner_team
			owner_team = -1
			claimant = t
			meter = 0.0
			_paint()
			game.on_post_neutralised(self, old)
	else:
		if claimant != t:
			meter -= rate
			if meter <= 0.0:
				claimant = t
				meter = 0.0
			return
		meter += rate
		if meter >= 1.0:
			meter = 1.0
			owner_team = t
			_paint()
			game.on_post_captured(self)
