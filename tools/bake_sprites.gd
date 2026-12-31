extends Node
## Renders every soldier, hero and weapon into pixel-art sheets.
## xvfb-run godot --path . res://tools/bake_sprites.tscn -- <raw folder>
## then tools/finish_sprites.py turns the raw renders into assets/sprites.

var out := ""

func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	DB.settings.style = "ps2"
	var jobs: Array = []
	for fid in DB.factions:
		var f: Dictionary = DB.factions[fid]
		for c in f.classes:
			jobs.append([Sprites.sheet_name(fid, c.id), fid, c.get("colors", f.colors), c.get("helmet", f.helmet), c.id, str(f.get("look", "")), 0, c.weapons[0], f.colors])
		var s: Dictionary = Mode.stalker(fid)
		jobs.append([Sprites.sheet_name(fid, s.id), fid, f.colors, f.helmet, s.id, str(f.get("look", "")), 0, s.weapons[0], f.colors])
		for id in f.heroes:
			if jobs.any(func(j): return j[0] == "hero_" + str(id)):
				continue
			var h: Dictionary = DB.heroes[id]
			jobs.append(["hero_" + str(id), h.name, h.get("colors", f.colors), h.get("helmet", f.helmet), "hero", str(h.get("look", "")), int(h.get("variant", 0)), h.weapons[0], h.get("colors", f.colors)])
	for id in DB.heroes:
		if not jobs.any(func(j): return j[0] == "hero_" + str(id)):
			var h: Dictionary = DB.heroes[id]
			jobs.append(["hero_" + str(id), h.name, h.colors, h.get("helmet", "steel"), "hero", str(h.get("look", "")), int(h.get("variant", 0)), h.weapons[0], h.colors])
	for job in jobs:
		await _soldier(job, _poses(), "")
		await _soldier(job, _falls(), "_die")
		await _soldier(job, _actions(), "_act")
		await _portrait(job)
	for id in DB.weapons:
		await _weapon(str(id))
	await _hand()
	await _vehicle("tank", "menu_tank", Vector2i(360, 160), 4.6, 90.0)
	await _vehicle("saucer", "menu_saucer", Vector2i(360, 150), 4.0, 25.0)
	await _vehicle("walker", "menu_walker", Vector2i(240, 260), 6.6, 90.0)
	print("BAKE done %d soldiers" % jobs.size())
	get_tree().quit()

func _stage(size: Vector2i, ortho: float) -> SubViewport:
	var view := SubViewport.new()
	view.size = size
	view.transparent_bg = true
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.msaa_3d = Viewport.MSAA_4X
	add_child(view)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#a8acb8")
	env.ambient_light_energy = 0.72
	var world := WorldEnvironment.new()
	world.environment = env
	view.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 34, 0)
	sun.light_color = Color("#fff0da")
	sun.light_energy = 1.65
	view.add_child(sun)
	# cool light from the sky side, and a rim from behind to lift the outline
	for spec in [[Vector3(-10, -65, 0), Color("#8ca4d8"), 0.55], [Vector3(-20, 162, 0), Color("#ffe0b0"), 1.25]]:
		var lamp := DirectionalLight3D.new()
		lamp.rotation_degrees = spec[0]
		lamp.light_color = spec[1]
		lamp.light_energy = spec[2]
		view.add_child(lamp)
	var cam := Camera3D.new()
	if ortho > 0.0:
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = ortho
		cam.position = Vector3(0, 0, 20)
	view.add_child(cam)
	cam.make_current()
	return view

func _shoot(view: SubViewport, name: String) -> void:
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	for i in 2:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png("%s/%s.png" % [out, name])
	view.queue_free()

func _flash(parent: Node3D, at: Vector3, size: float, color: Color) -> void:
	var g := Geo.new()
	g.ellipsoid("glow", Vector3.ZERO, Vector3(size, size, size * 0.6), color, [0, 0, 0.0], 5, 8)
	for k in 6:
		var a := TAU * k / 6.0
		g.tube("glow", [[Vector3.ZERO, size * 0.5, size * 0.5, color], [Vector3(cos(a), sin(a), 0) * size * 2.4, 0.001, 0.001, Color("#ff8020")]], 4)
	Meshes.instance(g.commit(), parent, at)

## How the figure stands in each row of a sheet.
func _poses() -> Array:
	var rows: Array = []
	rows.resize(Sprites.ROWS)
	var R := Sprites.Row
	rows[R.IDLE] = {}
	rows[R.IDLE2] = {"pitch": 0.07, "lift": 0.022}
	rows[R.AIM] = {"aim": true}
	rows[R.FIRE] = {"aim": true, "recoil": 1.0, "flash": 0.085}
	rows[R.FIRE2] = {"aim": true, "recoil": 0.45, "flash": 0.045}
	for i in Sprites.RELOAD_FRAMES:
		rows[R.RELOAD + i] = {"reload": [0.22, 0.52, 0.78][i], "pitch": [-0.08, -0.12, 0.0][i]}
	rows[R.CRELOAD] = {"crouch": 1.0, "reload": 0.5}
	rows[R.PAIN] = {"recoil": 1.0, "pitch": -0.5, "crouch": 0.2}
	rows[R.JUMP] = {"aim": true, "crouch": 0.55, "speed": 4.0, "phase": PI * 0.5, "lift": 0.16}
	rows[R.CROUCH] = {"aim": true, "crouch": 1.0}
	rows[R.CFIRE] = {"aim": true, "crouch": 1.0, "recoil": 0.8, "flash": 0.08}
	for i in Sprites.CWALK_FRAMES:
		rows[R.CWALK + i] = {"aim": true, "crouch": 1.0, "speed": 2.2, "phase": i * TAU / Sprites.CWALK_FRAMES}
	for i in Sprites.WALK_FRAMES:
		rows[R.WALK + i] = {"speed": 3.3, "phase": i * TAU / Sprites.WALK_FRAMES}
	for i in Sprites.RUN_FRAMES:
		rows[R.RUN + i] = {"speed": 7.0, "phase": i * TAU / Sprites.RUN_FRAMES}
	for i in Sprites.MELEE_FRAMES:
		rows[R.MELEE + i] = {"aim": true, "swing": [0.88, 0.52, 0.1][i], "speed": 2.0, "phase": PI * 0.5}
	return rows

## The falls, a band of seven rows each. A frame gives the lean across the
## screen (positive is backwards), crouch, head pitch, lift, arm and leg
## directions, and how far the body has turned. The figure faces -Z.
func _falls() -> Array:
	var out_l := [Vector3(-0.85, 0.15, 0.2), Vector3(-0.55, 0.8, -0.25)]
	var out_r := [Vector3(0.85, 0.15, 0.1), Vector3(0.6, 0.7, -0.4)]
	var up_l := [Vector3(-0.6, 0.75, 0.25), Vector3(-0.2, 0.95, 0.2)]
	var up_r := [Vector3(0.55, 0.8, 0.2), Vector3(0.1, 0.98, 0.15)]
	var limp_l := [Vector3(-0.3, -0.95, 0.0), Vector3(-0.05, -0.98, -0.2)]
	var limp_r := [Vector3(0.3, -0.95, 0.0), Vector3(0.05, -0.98, -0.2)]
	var reach_l := [Vector3(-0.35, -0.35, -0.85), Vector3(0.0, -0.3, -0.95)]
	var reach_r := [Vector3(0.35, -0.35, -0.85), Vector3(0.0, -0.3, -0.95)]
	var flat_l := [Vector3(-0.92, 0.3, 0.05), Vector3(-0.55, 0.83, 0.0)]
	var flat_r := [Vector3(0.95, -0.2, 0.0), Vector3(0.6, -0.8, 0.0)]
	var kick := [Vector3(0.1, -0.55, -0.83), Vector3(0.05, -0.95, 0.3)]
	var stand := [Vector3(-0.1, -0.99, 0.0), Vector3(-0.02, -1.0, 0.05)]
	var splay_l := [Vector3(-0.35, -0.9, -0.2), Vector3(-0.15, -0.98, 0.1)]
	var splay_r := [Vector3(0.3, -0.92, -0.25), Vector3(0.45, -0.85, 0.25)]
	var bands := {
		Sprites.Death.BACK: [
			{"lean": 8, "crouch": 0.15, "pitch": -0.55, "l": out_l, "r": out_r},
			{"lean": 19, "crouch": 0.4, "pitch": -0.5, "l": up_l, "r": out_r, "rl": kick},
			{"lean": 36, "crouch": 0.55, "pitch": -0.3, "l": up_l, "r": up_r, "rl": kick},
			{"lean": 57, "crouch": 0.5, "pitch": -0.1, "l": up_l, "r": up_r, "ll": kick},
			{"lean": 79, "crouch": 0.3, "l": flat_l, "r": up_r, "ll": kick},
			{"lean": 87, "crouch": 0.2, "pitch": 0.2, "lift": 0.1, "l": flat_l, "r": flat_r, "rl": splay_r},
			{"lean": 90, "l": flat_l, "r": flat_r, "ll": splay_l, "rl": splay_r, "head": 0.55}],
		Sprites.Death.FORWARD: [
			{"lean": -3, "crouch": 0.35, "pitch": 0.45, "l": out_l, "r": out_r},
			{"lean": -6, "crouch": 0.85, "pitch": 0.4, "l": limp_l, "r": limp_r},
			{"lean": -15, "crouch": 1.0, "pitch": 0.35, "l": limp_l, "r": limp_r},
			{"lean": -32, "crouch": 0.85, "pitch": 0.2, "l": reach_l, "r": limp_r},
			{"lean": -56, "crouch": 0.55, "l": reach_l, "r": reach_r},
			{"lean": -80, "crouch": 0.25, "lift": 0.07, "l": reach_l, "r": reach_r},
			{"lean": -90, "crouch": 0.08, "l": up_l, "r": flat_r, "rl": splay_r, "head": 0.7}],
		Sprites.Death.CRUMPLE: [
			{"lean": 0, "crouch": 0.35, "pitch": 0.35, "l": limp_l, "r": limp_r},
			{"lean": 2, "crouch": 0.7, "pitch": 0.5, "l": limp_l, "r": limp_r},
			{"lean": 7, "crouch": 1.0, "pitch": 0.6, "l": limp_l, "r": limp_r},
			{"lean": 22, "crouch": 1.0, "pitch": 0.55, "l": limp_l, "r": reach_r},
			{"lean": 45, "crouch": 0.95, "pitch": 0.45, "l": reach_l, "r": reach_r},
			{"lean": 70, "crouch": 0.85, "pitch": 0.3, "l": reach_l, "r": limp_r},
			{"lean": 86, "crouch": 0.75, "pitch": 0.2, "l": reach_l, "r": flat_r, "head": 0.6}],
		Sprites.Death.BLAST: [
			{"lean": 40, "crouch": 0.25, "pitch": -0.6, "spin": true, "l": up_l, "r": out_r, "ll": kick, "rl": splay_r},
			{"lean": 125, "crouch": 0.2, "spin": true, "l": out_l, "r": up_r, "ll": splay_l, "rl": kick},
			{"lean": 215, "crouch": 0.3, "pitch": 0.3, "spin": true, "l": flat_l, "r": flat_r, "ll": splay_l, "rl": splay_r},
			{"lean": 305, "crouch": 0.25, "spin": true, "l": up_l, "r": up_r, "ll": kick, "rl": kick},
			{"lean": 80, "crouch": 0.4, "pitch": -0.4, "lift": 0.22, "l": up_l, "r": out_r, "rl": kick},
			{"lean": 93, "crouch": 0.2, "lift": 0.08, "l": flat_l, "r": flat_r, "ll": splay_l},
			{"lean": 90, "l": flat_l, "r": up_r, "ll": splay_l, "rl": splay_r, "head": -0.6}],
		Sprites.Death.HEADSHOT: [
			{"lean": 1, "crouch": 0.05, "pitch": -1.05, "l": out_l, "r": out_r},
			{"lean": 4, "crouch": 0.45, "pitch": -0.9, "l": limp_l, "r": limp_r},
			{"lean": 13, "crouch": 0.7, "pitch": -0.7, "l": limp_l, "r": limp_r},
			{"lean": 31, "crouch": 0.65, "pitch": -0.5, "l": limp_l, "r": out_r},
			{"lean": 58, "crouch": 0.45, "pitch": -0.3, "l": out_l, "r": out_r},
			{"lean": 85, "crouch": 0.2, "lift": 0.09, "l": flat_l, "r": flat_r},
			{"lean": 90, "l": flat_l, "r": limp_r, "rl": splay_r, "head": 0.4}],
		Sprites.Death.SPIN: [
			{"lean": 4, "crouch": 0.15, "turn": 25, "pitch": -0.2, "l": out_l, "r": reach_r},
			{"lean": 12, "crouch": 0.35, "turn": 65, "l": out_l, "r": out_r},
			{"lean": 27, "crouch": 0.55, "turn": 110, "l": up_l, "r": out_r, "rl": kick},
			{"lean": 47, "crouch": 0.6, "turn": 148, "l": out_l, "r": up_r, "rl": kick},
			{"lean": 70, "crouch": 0.45, "turn": 170, "l": flat_l, "r": out_r},
			{"lean": 87, "crouch": 0.25, "turn": 182, "lift": 0.08, "l": flat_l, "r": flat_r},
			{"lean": 90, "turn": 180, "l": flat_l, "r": flat_r, "ll": splay_l, "head": -0.5}]}
	# where the weapon is as it leaves the hand: [across, height, tumble]
	var drop := [[], [0.18, 1.05, 0.5], [0.3, 0.95, 1.4], [0.4, 0.66, 2.4], [0.46, 0.3, 3.1], [0.48, 0.09, 3.14], [0.48, 0.08, 3.14]]
	var rows: Array = []
	for kind in Sprites.DEATHS:
		for i in Sprites.DIE_FRAMES:
			var f: Dictionary = bands[kind][i]
			var row := {"tilt": f.lean, "crouch": f.get("crouch", 0.1), "pitch": f.get("pitch", 0.0), "lift": f.get("lift", 0.0),
				"left": f.l, "right": f.r, "spin": f.get("spin", false), "recoil": maxf(1.0 - i * 0.35, 0.0), "drop": drop[i],
				"yaw": f.get("turn", 0), "fling": kind == Sprites.Death.BLAST}
			if f.has("ll"):
				row.leg_l = f.ll
			if f.has("rl"):
				row.leg_r = f.rl
			if i > 0 and not f.has("ll") and not f.has("rl") and i >= 5:
				row.leg_l = stand
			if f.has("head"):
				row.turn = f.head
			rows.append(row)
	return rows

## Rows of the action sheet: throw, cast, roll, idle business, cheer. Arms are
## given as [upper arm, forearm] directions, the figure facing -Z.
func _actions() -> Array:
	var rows: Array = []
	rows.append({"left": [Vector3(-0.55, 0.1, 0.8), Vector3(-0.2, 0.95, 0.25)], "pitch": 0.15})
	rows.append({"left": [Vector3(-0.45, 0.88, 0.05), Vector3(-0.1, 0.55, -0.83)], "speed": 2.0, "phase": PI * 0.5})
	rows.append({"left": [Vector3(-0.3, 0.05, -0.95), Vector3(-0.1, -0.55, -0.83)], "pitch": -0.3, "crouch": 0.25})
	rows.append({"left": [Vector3(-0.85, -0.2, -0.45), Vector3(-0.35, 0.55, -0.75)], "right": [Vector3(0.85, -0.2, -0.45), Vector3(0.35, 0.55, -0.75)], "glow": 0.07, "nogun": true})
	rows.append({"left": [Vector3(-0.6, 0.75, -0.2), Vector3(-0.15, 0.98, -0.1)], "right": [Vector3(0.6, 0.75, -0.2), Vector3(0.15, 0.98, -0.1)], "glow": 0.13, "nogun": true, "pitch": 0.2})
	for i in 4:
		rows.append({"crouch": 1.0, "tilt": [50, 140, 230, 320][i], "spin": true, "low": true})
	rows.append({"turn": 0.85})
	rows.append({"turn": -0.85})
	rows.append({"pitch": -0.45, "raise": 0.55})
	rows.append({"pitch": -0.55, "raise": 0.75, "turn": 0.2})
	rows.append({"right": [Vector3(0.75, 0.45, -0.3), Vector3(0.1, 0.99, -0.1)], "aloft": true})
	rows.append({"right": [Vector3(0.4, 0.9, -0.15), Vector3(0.05, 1.0, 0.0)], "aloft": true, "lift": 0.07, "pitch": 0.15})
	rows.append({"right": [Vector3(0.5, 0.84, -0.2), Vector3(-0.1, 0.99, 0.0)], "aloft": true, "pitch": 0.1})
	return rows

## The same for a leg.
func _leg(m: SoldierModel, side: float, thigh_dir: Vector3, shin_dir: Vector3) -> void:
	var thigh: int = SoldierModel.B.THIGH_L if side < 0 else SoldierModel.B.THIGH_R
	var hips := m.skeleton.get_bone_global_pose(SoldierModel.B.HIPS).basis.get_rotation_quaternion()
	var q_up := Quaternion(Vector3.DOWN, thigh_dir.normalized())
	var q_low := Quaternion(Vector3.DOWN, shin_dir.normalized())
	m._set_rot(thigh, hips.inverse() * q_up)
	m._set_rot(thigh + 1, q_up.inverse() * q_low)

## Swings one arm to point its two segments where asked.
func _arm(m: SoldierModel, side: float, upper_dir: Vector3, fore_dir: Vector3) -> void:
	var upper: int = SoldierModel.B.UARM_L if side < 0 else SoldierModel.B.UARM_R
	var chest := m.skeleton.get_bone_global_pose(SoldierModel.B.CHEST).basis.get_rotation_quaternion()
	var q_up := Quaternion(Vector3.DOWN, upper_dir.normalized())
	var q_low := Quaternion(Vector3.DOWN, fore_dir.normalized())
	m._set_rot(upper, chest.inverse() * q_up)
	m._set_rot(upper + 1, q_up.inverse() * q_low)
	m._set_rot(SoldierModel.B.HAND_L if side < 0 else SoldierModel.B.HAND_R, Quaternion.IDENTITY)

func _soldier(job: Array, poses: Array, suffix: String) -> void:
	var rows := poses.size()
	var cell := Vector2(Sprites.CELL) * Sprites.PIXEL
	var view := _stage(Sprites.CELL * Vector2i(Sprites.COLUMNS, rows), cell.y * rows)
	var colors: Dictionary = job[2]
	var melee: bool = DB.weapons[job[7]].type == "melee"
	for row in rows:
		var p: Dictionary = poses[row]
		for col in Sprites.COLUMNS:
			var at := Vector3((col - (Sprites.COLUMNS - 1) * 0.5) * cell.x, ((rows - 1) * 0.5 - row) * cell.y - cell.y * 0.5 + (Sprites.CELL.y - Sprites.GROUND) * Sprites.PIXEL, 0)
			var pivot := Node3D.new()
			pivot.position = at
			view.add_child(pivot)
			var m := SoldierModel.new()
			pivot.add_child(m)
			m.setup(job[1], colors, job[3], job[4], job[5], job[6])
			m.scale = Vector3.ONE * (1.0 if job[5] != "pleiadian" else 1.04)
			# nothing but the figure itself: no blob, and full detail at any range
			for n in m.find_children("*", "MeshInstance3D", true, false):
				var mi := n as MeshInstance3D
				if mi == m._blob:
					mi.visible = false
				elif mi.visibility_range_begin > 0.0:
					mi.visible = false
				else:
					mi.visibility_range_end = 0.0
			m.gun.mesh = WeaponModels.mesh(job[7], Color(job[8].glow), Color(job[8].accent))
			m.aiming = p.get("aim", false)
			m._raise = p.get("raise", 1.0 if m.aiming else 0.0)
			m._crouch = p.get("crouch", 0.0)
			m._phase = p.get("phase", 0.0)
			m.recoil = p.get("recoil", 0.0)
			m.reload = p.get("reload", -1.0)
			var speed: float = p.get("speed", 0.0)
			m.animate(0.0, Vector3(0, 0, -speed), p.get("pitch", 0.0), m._crouch > 0.5, p.get("swing", -1.0), melee)
			if p.has("left"):
				_arm(m, -1.0, p.left[0], p.left[1])
			if p.has("right"):
				_arm(m, 1.0, p.right[0], p.right[1])
			if p.has("leg_l"):
				_leg(m, -1.0, p.leg_l[0], p.leg_l[1])
			if p.has("leg_r"):
				_leg(m, 1.0, p.leg_r[0], p.leg_r[1])
			if p.has("turn"):
				m._set_rot(SoldierModel.B.HEAD, Quaternion.from_euler(Vector3(p.get("pitch", 0.0), p.turn, 0)))
			if p.get("aloft", false):
				# the weapon held up in the raised hand
				var hand := m.skeleton.get_bone_global_pose(SoldierModel.B.HAND_R).origin
				m.gun.transform = Transform3D(Basis.from_euler(Vector3(0.22, 1.35, 0)), hand + Vector3(0, -0.02, 0))   # held across, overhead
			if p.get("nogun", false):
				m.gun.visible = false
			if p.has("glow"):
				for side in [-1.0, 1.0]:
					var bone: int = SoldierModel.B.HAND_L if side < 0 else SoldierModel.B.HAND_R
					_flash(m, m.skeleton.get_bone_global_pose(bone).origin + Vector3(0, 0.05, -0.08), p.glow, Color(job[8].glow))
			# column k is what a camera k eighths of a turn round the figure sees
			m.rotation.y = col * TAU / Sprites.COLUMNS - PI + deg_to_rad(float(p.get("yaw", 0)))
			pivot.position.y += p.get("lift", 0.0)
			var drop: Array = p.get("drop", [])
			if not drop.is_empty():
				# the weapon has left the hand: it tumbles away and lands on its side
				m.gun.visible = false
				var away: float = (-1.0 if col < 4 else 1.0) * (1.25 if p.get("fling", false) else 1.0)
				var loose := MeshInstance3D.new()
				loose.mesh = m.gun.mesh
				loose.position = at + Vector3(away * float(drop[0]), float(drop[1]) + 0.04, 0.3)
				view.add_child(loose)
				# turned side on to the viewer, then tumbled in the plane of the picture,
				# so that it comes to rest lying flat
				loose.basis = Basis(Vector3(0, 0, 1), away * float(drop[2])) * Basis(Vector3.UP, PI * (0.5 if col < 4 else -0.5))
				loose.scale = Vector3.ONE * 1.1
			if p.has("tilt"):
				# a fall is drawn across the screen, so that it reads from any side
				var lean := deg_to_rad(p.tilt) * (1.0 if col < 4 else -1.0)
				pivot.rotation.z = lean
				if p.get("spin", false):
					var middle: float = 0.6 if p.get("low", false) else 0.9
					m.position.y = -middle    # turning about the middle of the body
					pivot.position.y += middle + 0.1
				else:
					pivot.position += Vector3(sin(lean) * 0.85, absf(sin(lean)) * 0.36, 0)
			if p.has("flash") and not melee and str(job[7]) != "repair":
				_flash(m, m.gun.transform * Vector3(0, 0.02, m.gun.mesh.get_aabb().position.z - 0.05), p.flash, Color("#ffe880"))
	await _shoot(view, str(job[0]) + suffix)

## The fighter's face for the status bar: ahead, to the left, to the right,
## struck, and hanging.
func _portrait(job: Array) -> void:
	var poses := [[0.0, 0.0, 0.0], [0.0, 0.75, 0.0], [0.0, -0.75, 0.0], [0.42, 0.15, 0.22], [-0.55, 0.1, -0.1]]
	var strip := Image.create_empty(64 * poses.size(), 64, false, Image.FORMAT_RGBA8)
	for i in poses.size():
		# the goddess's picture takes in her whole Atef crown
		var crowned := str(job[0]) == "hero_minhapi"
		var view := _stage(Vector2i(64, 64), 0.86 if crowned else 0.46)
		var m := SoldierModel.new()
		view.add_child(m)
		m.setup(job[1], job[2], job[3], job[4], job[5], job[6])
		for n in m.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			if mi == m._blob or mi.visibility_range_begin > 0.0:
				mi.visible = false
			else:
				mi.visibility_range_end = 0.0
		m.gun.visible = false
		m.animate(0.0, Vector3.ZERO, 0.0, false, -1.0, false)
		m._set_rot(SoldierModel.B.HEAD, Quaternion.from_euler(Vector3(poses[i][0], poses[i][1], poses[i][2])))
		m.rotation.y = -PI
		m.position.y = -(1.84 if crowned else 1.64) * m.scale.y
		view.render_target_update_mode = SubViewport.UPDATE_ONCE
		for k in 2:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var picture := view.get_texture().get_image()
		picture.convert(Image.FORMAT_RGBA8)
		strip.blit_rect(picture, Rect2i(0, 0, 64, 64), Vector2i(64 * i, 0))
		view.queue_free()
	strip.save_png("%s/%s_face.png" % [out, job[0]])

## The weapon as its holder sees it, with both hands. Frames for a gun: ready,
## firing, recovering, reloading. For a blade: ready, drawn back, cutting, through.
func _weapon(id: String) -> void:
	var f: Dictionary = DB.factions.kpa.colors
	var def: Dictionary = DB.weapons[id]
	var melee: bool = def.type == "melee"
	for frame in (4 if melee else 6):
		var view := _stage(Vector2i(400, 250), 0.0)
		var cam := view.get_camera_3d()
		cam.fov = 50.0
		var held := Node3D.new()
		held.position = Vector3(0.1, -0.2, -0.62)
		held.rotation = Vector3(0.05, 0.06, 0)
		view.add_child(held)
		if melee:
			# ready, drawn back high, across the middle, low on the far side
			var swings := [[Vector3(0.2, -0.24, -0.62), Vector3(0.25, 0.35, 0.2)], [Vector3(0.3, -0.17, -0.66), Vector3(1.0, -0.35, -0.35)],
				[Vector3(0.05, -0.17, -0.7), Vector3(0.5, 0.6, 0.6)], [Vector3(-0.16, -0.21, -0.68), Vector3(0.12, 1.2, 1.1)]]
			held.position = swings[frame][0]
			held.rotation = swings[frame][1]
		elif frame == 1:
			held.position += Vector3(0, 0.008, 0.06)
			held.rotation.x += 0.09
		elif frame == 2:
			held.position += Vector3(0, 0.022, 0.1)
			held.rotation.x += 0.17
		elif frame == 3 or frame == 4:
			# held up and rolled over, so that the hand at work is in view
			held.position += Vector3(-0.04, 0.085, -0.04)
			held.rotation += Vector3(0.05, 0.42, 0.7)
		elif frame == 5:
			held.position += Vector3(-0.02, 0.0, 0.05)
			held.rotation += Vector3(-0.06, 0.12, 0.28)
		if id == "launcher":
			held.position += Vector3(0.06, -0.04, -0.34)   # the long tube is held further out
		var gun := Meshes.instance(WeaponModels.mesh(id, Color(def.get("color", "#40ffa0")), Color(f.accent)), held)
		gun.scale = Vector3.ONE * 1.1
		var sleeve := Color("#6c6a40")
		var turns := [SoldierModel._hand_basis(Vector3(0, -0.2, -1), Vector3(0, 1, -0.2)), SoldierModel._hand_basis(Vector3(1, 0.25, 0), Vector3(0, 0, -1))]
		var support := Vector3(0, -0.02, 0.15) if melee else Vector3(0.0, -0.045, -0.24)
		if not melee and frame == 3:
			support = Vector3(-0.05, -0.17, -0.03)    # the spent charge pulled away
		elif not melee and frame == 4:
			support = Vector3(-0.02, -0.085, -0.06)   # the new one driven home
		elif not melee and frame == 5:
			support = Vector3(-0.035, 0.035, 0.03)    # the action worked
		var hands := [[Vector3(0, -0.07, 0.05), Vector3(0.16, -0.34, 0.4)], [support, Vector3(-0.34, -0.34, 0.2)]]
		for i in (1 if melee else 2):
			var s := 1.0 if i == 0 else -1.0
			var h: Basis = turns[0 if melee else i]
			var wrist: Vector3 = hands[i][0] - h * Vector3(-s * SoldierModel.GRIP_AT.x, SoldierModel.GRIP_AT.y, SoldierModel.GRIP_AT.z)
			var part := Geo.new()
			part.textured = true
			SoldierModel.add_hand(part, "skin", Vector3.ZERO, s, Color("#b88860"), [0, 0, 0.0])
			var palm := MeshInstance3D.new()
			palm.mesh = part.commit_with(Meshes.atlas_material())
			palm.transform = Transform3D(h, wrist)
			held.add_child(palm)
			var arm := Geo.new()
			arm.textured = true
			arm.region = "sleeve"
			arm.tube("cloth", [[wrist, 0.03, 0.03, sleeve], [wrist.lerp(hands[i][1], 0.5), 0.055, 0.055, sleeve], [hands[i][1], 0.075, 0.075, sleeve]], 12)
			var sleeve_mesh := MeshInstance3D.new()
			sleeve_mesh.mesh = arm.commit_with(Meshes.atlas_material())
			held.add_child(sleeve_mesh)
			if i == 1 and (frame == 3 or frame == 4) and not melee:
				Meshes.instance(Meshes.build([["box", Vector3.ZERO, Vector3(0.05, 0.14, 0.065), Color(def.get("color", "#c8a050")), Vector3(10, 0, 0), "metal"]]), held, support + Vector3(0, 0.05, 0))
		if not melee and id != "repair" and (frame == 1 or frame == 2):
			_flash(held, Vector3(0, 0.02, gun.mesh.get_aabb().position.z * 1.1 - 0.04), 0.042 if frame == 1 else 0.018, Color(def.get("color", "#ffe880")).lightened(0.4))
		await _shoot(view, "weapon_%s_%d" % [id, frame])
	if not melee:
		await _sights(id)

## The weapon brought up to the eye: the top of the front sight sits exactly at
## the middle of the picture. Frames: steady, firing, recovering.
func _sights(id: String) -> void:
	var f: Dictionary = DB.factions.kpa.colors
	var def: Dictionary = DB.weapons[id]
	var glow := Color(def.get("color", "#40ffa0"))
	var mesh := WeaponModels.mesh(id, glow, Color(f.accent))
	var box := mesh.get_aabb()
	var top := box.end.y * 1.1
	var line := top + 0.03                        # the line of sight above the grip
	var rear := minf(box.end.z * 1.1, 0.02)
	var front := box.position.z * 1.1 + 0.05
	var steel := Color("#1c1a18")
	var ring: bool = def.type != "ammo"          # energy arms carry a glass ring
	for frame in 3:
		var view := _stage(Vector2i(400, 250), 0.0)
		var cam := view.get_camera_3d()
		cam.fov = 50.0
		cam.near = 0.3
		var held := Node3D.new()
		held.position = Vector3(0, -line, -0.56 - rear)
		if frame == 1:
			held.position += Vector3(0, 0.006, 0.05)
			held.rotation.x = 0.03
		elif frame == 2:
			held.position += Vector3(0, 0.012, 0.08)
			held.rotation.x = 0.05
		view.add_child(held)
		Meshes.instance(mesh, held).scale = Vector3.ONE * 1.1
		var parts: Array = [
			["box", Vector3(0, line - 0.021, front), Vector3(0.006, 0.042, 0.006), steel, Vector3.ZERO, "metal"],
			["box", Vector3(0, top + 0.003, front), Vector3(0.026, 0.008, 0.02), steel, Vector3.ZERO, "metal"],
			["box", Vector3(0, top + 0.004, rear), Vector3(0.05, 0.01, 0.014), steel, Vector3.ZERO, "metal"]]
		if ring:
			for k in 20:
				var a := TAU * k / 20.0
				parts.append(["box", Vector3(cos(a) * 0.034, line + sin(a) * 0.034, rear), Vector3(0.0085, 0.0085, 0.012), steel, Vector3(0, 0, rad_to_deg(a)), "metal"])
			parts.append(["ball", Vector3(0, line, front), Vector3(0.0028, 0.0028, 0), glow.lightened(0.3), Vector3.ZERO, "glow"])
		else:
			for side in [-1.0, 1.0]:
				parts.append(["box", Vector3(side * 0.015, line - 0.012, rear), Vector3(0.011, 0.03, 0.012), steel, Vector3.ZERO, "metal"])
				parts.append(["box", Vector3(side * 0.012, line - 0.012, front), Vector3(0.003, 0.028, 0.006), steel, Vector3.ZERO, "metal"])
		Meshes.instance(Meshes.build(parts), held)
		var sleeve := Color("#6c6a40")
		var turns := [SoldierModel._hand_basis(Vector3(0, -0.2, -1), Vector3(0, 1, -0.2)), SoldierModel._hand_basis(Vector3(1, 0.25, 0), Vector3(0, 0, -1))]
		var hands := [[Vector3(0, -0.07, 0.05), Vector3(0.2, -0.3, 0.36)], [Vector3(0.0, -0.045, -0.24), Vector3(-0.32, -0.3, 0.12)]]
		for i in 2:
			var s := 1.0 if i == 0 else -1.0
			var h: Basis = turns[i]
			var wrist: Vector3 = hands[i][0] - h * Vector3(-s * SoldierModel.GRIP_AT.x, SoldierModel.GRIP_AT.y, SoldierModel.GRIP_AT.z)
			var part := Geo.new()
			part.textured = true
			SoldierModel.add_hand(part, "skin", Vector3.ZERO, s, Color("#b88860"), [0, 0, 0.0])
			var palm := MeshInstance3D.new()
			palm.mesh = part.commit_with(Meshes.atlas_material())
			palm.transform = Transform3D(h, wrist)
			held.add_child(palm)
			var arm := Geo.new()
			arm.textured = true
			arm.region = "sleeve"
			arm.tube("cloth", [[wrist, 0.03, 0.03, sleeve], [wrist.lerp(hands[i][1], 0.5), 0.055, 0.055, sleeve], [hands[i][1], 0.075, 0.075, sleeve]], 12)
			var sleeve_mesh := MeshInstance3D.new()
			sleeve_mesh.mesh = arm.commit_with(Meshes.atlas_material())
			held.add_child(sleeve_mesh)
		if frame > 0 and id != "repair":
			_flash(held, Vector3(0, top - 0.02, front - 0.12), 0.03 if frame == 1 else 0.012, glow.lightened(0.4))
		await _shoot(view, "weapon_%s_ads_%d" % [id, frame])

## The free hand as its owner sees it: a grenade drawn back, at the top of the
## swing and let go (throw 0-2), and raised open to call a power (cast).
func _hand() -> void:
	var sleeve := Color("#6c6a40")
	var poses := [["throw_0", Vector3(-0.2, -0.13, -0.6), Vector3(0.6, 0.35, 0.3), true],
		["throw_1", Vector3(-0.12, -0.02, -0.62), Vector3(0.1, 0.15, 0.1), true],
		["throw_2", Vector3(-0.02, -0.1, -0.75), Vector3(-0.7, -0.2, -0.2), false],
		["cast", Vector3(-0.13, -0.09, -0.6), Vector3(0.35, 0.2, -0.35), false]]
	for spec in poses:
		var view := _stage(Vector2i(400, 250), 0.0)
		view.get_camera_3d().fov = 50.0
		var held := Node3D.new()
		held.position = spec[1]
		held.rotation = spec[2]
		view.add_child(held)
		var h := SoldierModel._hand_basis(Vector3(0.1, 1, -0.3), Vector3(1, 0, 0))
		var part := Geo.new()
		part.textured = true
		SoldierModel.add_hand(part, "skin", Vector3.ZERO, -1.0, Color("#b88860"), [0, 0, 0.0])
		var palm := MeshInstance3D.new()
		palm.mesh = part.commit_with(Meshes.atlas_material())
		palm.transform = Transform3D(h, Vector3.ZERO)
		palm.scale = Vector3.ONE * 1.25
		held.add_child(palm)
		var arm := Geo.new()
		arm.textured = true
		arm.region = "sleeve"
		var elbow := Vector3(-0.18, -0.36, 0.25)
		arm.tube("cloth", [[Vector3(0, -0.02, 0.0), 0.034, 0.034, sleeve], [elbow * 0.5, 0.055, 0.055, sleeve], [elbow, 0.075, 0.075, sleeve]], 12)
		var sleeve_mesh := MeshInstance3D.new()
		sleeve_mesh.mesh = arm.commit_with(Meshes.atlas_material())
		held.add_child(sleeve_mesh)
		if spec[3]:
			Meshes.instance(Meshes.build([["ball", Vector3.ZERO, Vector3(0.05, 0.065, 0), Color("#3c4a28"), Vector3.ZERO, "metal"],
				["cyl", Vector3(0, 0.07, 0), Vector3(0.018, 0.035, 8), Color("#b0a070"), Vector3.ZERO, "metal"]]), held, Vector3(0.015, 0.1, -0.02))
		if spec[0] == "cast":
			_flash(held, Vector3(0.0, 0.14, -0.04), 0.035, Color("#80ffd0"))
		await _shoot(view, "hand_" + str(spec[0]))

func _vehicle(kind: String, name: String, size: Vector2i, ortho: float, yaw: float) -> void:
	var view := _stage(size, ortho)
	var parts := Vehicle._meshes_for(kind, "kpa")
	var root := Node3D.new()
	view.add_child(root)
	if parts.hull:
		Meshes.instance(parts.hull, root)
	if parts.rotor:
		Meshes.instance(parts.rotor, root, Vector3(0, 0.9, 0))
	for leg in parts.legs:
		Meshes.instance(leg.mesh, root, leg.at)
	var turret := Node3D.new()
	turret.position.y = parts.turret_y
	root.add_child(turret)
	if parts.top:
		Meshes.instance(parts.top, turret)
	if parts.barrel:
		Meshes.instance(parts.barrel, turret, Vector3(0, 0.3, 0))
	root.rotation.y = deg_to_rad(-yaw)
	if kind == "saucer":
		root.rotation = Vector3(deg_to_rad(12.0), deg_to_rad(yaw), 0)
		root.position.y = -0.6
	else:
		root.position.y = -ortho * 0.5 + 0.1
	await _shoot(view, name)
