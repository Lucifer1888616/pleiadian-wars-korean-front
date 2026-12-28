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
		await _soldier(job)
	for id in DB.weapons:
		await _weapon(str(id))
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
	add_child(view)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#c0c0c8")
	env.ambient_light_energy = 0.9
	var world := WorldEnvironment.new()
	world.environment = env
	view.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 30, 0)
	sun.light_energy = 1.5
	view.add_child(sun)
	var cam := Camera3D.new()
	if ortho > 0.0:
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = ortho
		cam.position = Vector3(0, 0, 20)
	view.add_child(cam)
	cam.make_current()
	return view

func _shoot(view: SubViewport, name: String) -> void:
	for i in 3:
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

func _soldier(job: Array) -> void:
	var rows := Sprites.Row.size()
	var cell := Vector2(Sprites.CELL) * Sprites.PIXEL
	var view := _stage(Sprites.CELL * Vector2i(Sprites.COLUMNS, rows), cell.y * rows)
	var colors: Dictionary = job[2]
	for row in rows:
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
			var shooting := row == Sprites.Row.FIRE
			m.aiming = shooting
			m._raise = 1.0 if shooting else 0.0
			var walking: bool = row >= Sprites.Row.WALK1 and row <= Sprites.Row.WALK4
			if walking:
				m._phase = (row - Sprites.Row.WALK1) * PI * 0.5
			m.animate(0.0, Vector3(0, 0, -3.4) if walking else Vector3.ZERO, 0.0, false, -1.0, false)
			# column k is what a camera k eighths of a turn round the figure sees
			m.rotation.y = col * TAU / Sprites.COLUMNS - PI
			if row == Sprites.Row.DEAD:
				pivot.rotation.z = PI * 0.5 if col < 4 else -PI * 0.5
				pivot.position += Vector3(0.9 if col < 4 else -0.9, 0.22, 0)
			if shooting and str(job[7]) not in ["blade", "staff", "repair"]:
				_flash(m, m.gun.transform * Vector3(0, 0.02, -0.62), 0.07, Color("#ffe880"))
	await _shoot(view, str(job[0]))

## The weapon as its holder sees it, with both hands, ready and firing.
func _weapon(id: String) -> void:
	var f: Dictionary = DB.factions.kpa.colors
	var def: Dictionary = DB.weapons[id]
	for firing in [false, true]:
		var view := _stage(Vector2i(320, 200), 0.0)
		var cam := view.get_camera_3d()
		cam.fov = 50.0
		var held := Node3D.new()
		held.position = Vector3(0.1, -0.2, -0.62)
		held.rotation = Vector3(0.05, 0.06, 0)
		view.add_child(held)
		var melee: bool = def.type == "melee"
		if melee:
			held.position = Vector3(0.2, -0.28, -0.6)
			held.rotation = Vector3(-0.2, 0.3, 0.25) if not firing else Vector3(-0.9, 0.9, 1.2)
		elif firing:
			held.position.z += 0.05
			held.rotation.x += 0.08
		var gun := Meshes.instance(WeaponModels.mesh(id, Color(def.get("color", "#40ffa0")), Color(f.accent)), held)
		gun.scale = Vector3.ONE * 1.1
		var sleeve := Color("#6c6a40")
		var turns := [SoldierModel._hand_basis(Vector3(0, -0.2, -1), Vector3(0, 1, -0.2)), SoldierModel._hand_basis(Vector3(1, 0.25, 0), Vector3(0, 0, -1))]
		var hands := [[Vector3(0, -0.07, 0.05), Vector3(0.16, -0.34, 0.4)], [Vector3(0, -0.02, 0.15) if melee else Vector3(0.0, -0.045, -0.24), Vector3(-0.34, -0.34, 0.2)]]
		for i in 2:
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
		if firing and not melee and id != "repair":
			_flash(held, Vector3(0, 0.02, -0.72), 0.06, Color(def.get("color", "#ffe880")).lightened(0.4))
		await _shoot(view, "weapon_%s_%d" % [id, 1 if firing else 0])

## A vehicle seen from the side (or a little above, for craft), for the menu.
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
