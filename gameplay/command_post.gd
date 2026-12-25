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

func setup(i: int, data: Dictionary) -> void:
	index = i
	post_name = data.name
	owner_team = int(data.owner)
	meter = 1.0 if owner_team >= 0 else 0.0
	var stone := Color("#6e6a60")
	var brass := Color("#b08a3a")
	Meshes.instance(Meshes.build([
		["cyl", Vector3(0, 0.15, 0), Vector3(1.4, 0.3, 8), stone],
		["cyl", Vector3(0, 0.5, 0), Vector3(0.7, 0.4, 8), stone.darkened(0.2)],
		["cyl", Vector3(0, 2.2, 0), Vector3(0.09, 3.2, 6), brass],
		["cyl", Vector3(0, 0.9, 0), Vector3(0.45, 0.25, 8), brass]]), self)
	_holo = Meshes.flat_material(Color(1, 1, 1, 0.55), true)
	var disc := CylinderMesh.new()
	disc.top_radius = 0.75
	disc.bottom_radius = 0.75
	disc.height = 0.06
	disc.radial_segments = 7
	disc.material = _holo
	_star = Node3D.new()
	_star.position.y = 4.4
	add_child(_star)
	var mi := Meshes.instance(disc, _star)
	mi.rotation.x = PI / 2
	var torus := TorusMesh.new()
	torus.inner_radius = RADIUS - 0.18
	torus.outer_radius = RADIUS
	torus.rings = 40
	torus.ring_segments = 4
	_ring = Meshes.flat_material(Color(1, 1, 1, 0.35), true)
	torus.material = _ring
	Meshes.instance(torus, self, Vector3(0, 0.12, 0))
	_paint()

func _paint() -> void:
	var c: Color = COLORS[owner_team]
	_holo.albedo_color = Color(c, 0.6)
	_ring.albedo_color = Color(c, 0.4)

func _process(delta: float) -> void:
	_star.rotation.y += delta * 1.5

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
