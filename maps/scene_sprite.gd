class_name SceneSprite
extends Sprite3D
## A single piece of scenery that faces a way (a truck, a stack of drums) or
## turns on the spot (a supply pack): picks its column from where it is seen.

var kind := "crates"
var heading := 0.0
## Columns a second, for things that spin.
var spin := 0.0
var _turned := 0.0
var _struck := 0.0

static func make(k: String, yaw := 0.0, snowy := false) -> SceneSprite:
	var art := Sprites.sheet(Scenery.sheet_name(k, snowy))
	if art == null:
		return null
	var spec: Dictionary = Scenery.KINDS[k]
	var node := SceneSprite.new()
	node.kind = k
	node.heading = yaw
	node.texture = art
	node.hframes = spec.across
	node.pixel_size = spec.pixel
	node.offset = Vector2(0, spec.cell.y * 0.5 - float(spec.below) / float(spec.pixel))
	node.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	node.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	node.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

## A flash and a jolt where it has been hit.
func struck() -> void:
	_struck = 0.12

func column(seen: Vector3) -> int:
	var rel := Basis(Vector3.UP, heading).inverse() * seen
	return posmod(int(round(atan2(rel.x, -rel.z) / TAU * hframes)) + int(_turned), hframes)

func _process(delta: float) -> void:
	_turned = fposmod(_turned + spin * delta, float(hframes))
	_struck = maxf(_struck - delta, 0.0)
	modulate = Color(1.9, 1.5, 1.3) if _struck > 0.0 else Lighting.at(global_position)
	offset.x = sin(_struck * 180.0) * 2.0 if _struck > 0.0 else 0.0
	var cam := get_viewport().get_camera_3d()
	if cam:
		frame = column(cam.global_position - global_position)
