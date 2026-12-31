extends Node
## Headless test suite.  godot --headless --path . res://tests/tests.tscn
## Add `-- --bench` for simulation timings.

var fails := 0
var checks := 0
var game: Game

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		printerr("FAIL: ", what)

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func new_game(cfg: Dictionary) -> Game:
	if game:
		game.free()
		await frames(2)
	game = Game.new()
	add_child(game)
	game.setup(cfg)
	await frames(2)
	return game

## Story heroes arrive on cue, look right, and leave the player's hero slot free.
func test_arrivals() -> void:
	await new_game(Campaign.config("sevenarms"))
	var u: Soldier = game.spawn_ally("minhapi", Vector3(0, 0, 0))
	check(u != null and u.is_hero and u.team == 0 and u.display_name == "Goddess Min-Hapi", "Min-Hapi arrives as an ally")
	check(u != null and u.hero_time < 100.0, "her manifestation is temporary")
	check(game.hero_out[0] == null, "an arrival leaves the hero slot free")
	var j: Soldier = game.spawn_ally("jacob", Vector3(3, 0, 0))
	check(j != null and j != u and j.hero_time > 1000.0, "Sir Jacob arrives and stays")

## Every effect, loop and piece of music makes a noise and does not clip.
func test_sound() -> void:
	var bank: Dictionary = Sfx.build_bank()
	for id in DB.weapons:
		var d: Dictionary = DB.weapons[id]
		check(not d.has("sound") or bank.has(d.sound), "weapon %s has a sound" % id)
	var all := {}
	for name in bank:
		for i in bank[name].size():
			all["%s %d" % [name, i]] = bank[name][i]
	for kind in ["tank", "walker", "hover", "saucer"]:
		all["engine " + kind] = Sfx.engine_loop(kind)
	for kind in ["wind", "snow", "water", "cavern"]:
		all["ambience " + kind] = Sfx.ambience_loop(kind)
	for theme in ["menu", "north", "south"]:
		all["music " + theme] = Sfx.compose(theme)
	for name in all:
		var s: AudioStreamWAV = all[name]
		var bytes := s.data
		var peak := 0
		var energy := 0.0
		for i in bytes.size() / 2:
			var v := bytes.decode_s16(i * 2)
			peak = maxi(peak, absi(v))
			energy += float(v) * v
		check(peak > 6000 and peak < 32001 and sqrt(energy / (bytes.size() / 2)) > 250.0, "%s is audible and unclipped (peak %d)" % [name, peak])
		check(s.loop_mode == (AudioStreamWAV.LOOP_FORWARD if name.begins_with("engine") or name.begins_with("ambience") or name.begins_with("music") else AudioStreamWAV.LOOP_DISABLED), name + " loops only if it should")

func _pose(changes: Dictionary) -> int:
	var p := {"speed": 0.0, "crouching": false, "airborne": false, "hurt": false, "recoil": 0.0, "swing": -1.0, "melee": false, "reload": -1.0, "aiming": false, "phase": 0.0, "clock": 0.0}
	p.merge(changes, true)
	return Sprites.pose(p.speed, p.crouching, p.airborne, p.hurt, p.recoil, p.swing, p.melee, p.reload, p.aiming, p.phase, p.clock)

## What a soldier is doing picks the right row, and the sheets hold every row.
func test_animation() -> void:
	var R := Sprites.Row
	check(_pose({}) == R.IDLE and _pose({"clock": 0.7}) == R.IDLE2, "standing still breathes")
	check(_pose({"aiming": true}) == R.AIM and _pose({"recoil": 1.0}) == R.FIRE and _pose({"recoil": 0.4}) == R.FIRE2, "aiming and firing")
	check(_pose({"hurt": true, "recoil": 1.0}) == R.PAIN and _pose({"airborne": true}) == R.JUMP and _pose({"reload": 0.1}) == R.RELOAD and _pose({"reload": 0.9, "speed": 3.0}) == R.RELOAD + 2 and _pose({"reload": 0.5, "crouching": true}) == R.CRELOAD, "flinch, jump and reload")
	var walk := {}
	var run := {}
	var creep := {}
	for i in 64:
		walk[_pose({"speed": 2.5, "phase": i * 0.1})] = true
		run[_pose({"speed": 7.0, "phase": i * 0.1})] = true
		creep[_pose({"speed": 1.5, "crouching": true, "phase": i * 0.1})] = true
	check(walk.size() == 8 and run.size() == 6 and creep.size() == 4, "walk, run and crouch-walk cycle through every frame")
	check(_pose({"melee": true, "swing": 0.95}) == R.MELEE and _pose({"melee": true, "swing": 0.1}) == R.MELEE + 2, "a swing plays in order")
	for name in ["kpa_rifleman", "hero_minhapi"]:
		check(Sprites.sheet(name).get_size() == Vector2(Sprites.CELL.x * Sprites.COLUMNS, Sprites.CELL.y * Sprites.ROWS), name + " holds every pose")
	for id in DB.weapons:
		for frame in (4 if DB.weapons[id].type == "melee" else 6):
			check(ResourceLoader.exists("res://assets/sprites/weapon_%s_%d.png" % [id, frame]), "%s frame %d" % [id, frame])
	for name in ["kpa_rifleman", "hero_minhapi"]:
		check(Sprites.sheet(name + "_die").get_size() == Vector2(Sprites.CELL.x * Sprites.COLUMNS, Sprites.CELL.y * Sprites.DEATHS * Sprites.DIE_FRAMES), name + " holds every fall")
	for name in Effects.STRIPS:
		var art := Sprites.sheet("fx_" + name)
		check(art != null and art.get_width() == art.get_height() * Effects.STRIPS[name][0], "effect strip " + name)
	check(Hud.weapon_frame(false, 1.0, -1.0, 0.0) == 1 and Hud.weapon_frame(false, 0.3, -1.0, 0.0) == 2 and Hud.weapon_frame(false, 0.0, -1.0, 0.0) == 0, "gun fire frames")
	check(Hud.weapon_frame(false, 0.0, 0.1, 0.0) == 3 and Hud.weapon_frame(false, 0.0, 0.5, 0.0) == 4 and Hud.weapon_frame(false, 0.0, 0.8, 0.0) == 5, "reload frames in order")
	check(Hud.weapon_frame(true, 0.0, -1.0, 0.95) == 1 and Hud.weapon_frame(true, 0.0, -1.0, 0.6) == 2 and Hud.weapon_frame(true, 0.0, -1.0, 0.3) == 3 and Hud.weapon_frame(true, 0.0, -1.0, 0.0) == 0, "blade frames")

## The player's own weapon fires, settles, reloads and finishes while their body
## is hidden in first person, and each way of dying has its own fall.
func test_first_person() -> void:
	DB.settings.style = "retro"
	await new_game({"bots": 2})
	for x in game.units:
		x.brain = null if x != game.player else x.brain
	game.deploy(game.player, game.posts[0], DB.factions.kpa.classes[0])
	var u: Soldier = game.player
	u.set_model_visible(false)
	await frames(30)
	var w := u.weapon()
	u.fire = true
	await frames(3)
	check(w.kick > 0.0 and w.mag < int(w.def.mag), "a shot kicks")
	u.fire = false
	await frames(30)
	check(w.kick == 0.0 and u.model.recoil < 0.05, "the firing frame clears (%.2f, %.2f)" % [w.kick, u.model.recoil])
	u.want_reload = true
	await frames(20)
	check(w.reload > 0.0 and u.model.reload > 0.0, "the reload is animated in first person")
	await frames(120)
	check(w.reload <= 0.0 and w.mag == int(w.def.mag), "the reload finishes")
	u.set_weapon(1)
	var side := u.weapon()
	side.heat = 0.6
	u.want_reload = true
	await frames(5)
	check(side.reload > 0.0, "an energy weapon can be vented")
	await frames(120)
	check(side.heat == 0.0 and side.reload <= 0.0, "venting cools it")
	side.cd = 0.0
	side.heat = 0.99
	u.try_fire()
	check(side.overheated and side.reload > 0.0, "overheating vents by itself")
	await frames(120)
	check(not side.overheated, "and recovers")
	u.crouch = true
	await frames(4)
	check((u._shape.shape as CapsuleShape3D).height < 1.5, "a crouched soldier is smaller")
	u.crouch = false
	await frames(4)
	u.knock = Vector3(8, 4, 0)
	check(u._death_kind(null) == Sprites.Death.BLAST, "a blast throws the body")
	u.knock = Vector3.ZERO
	var other: Soldier = game.units[1]
	other.global_position = u.global_position - Vector3(u.aim.x, 0, u.aim.z).normalized() * 6.0
	check(u._death_kind(other) == Sprites.Death.FORWARD, "shot from behind, they fall forward")
	other.global_position = u.global_position + Vector3(u.aim.x, 0, u.aim.z).normalized() * 6.0
	check(u._death_kind(other) in [Sprites.Death.BACK, Sprites.Death.CRUMPLE], "shot from the front, back or down")
	u.take_damage(20.0, other)
	check(game.hurts.size() == 1, "the screen is told where the shot came from")
	u.take_damage(1e9, other)
	await frames(2)
	check(u.model._dead and u.model._flat.texture == u.model._die_sheet, "the player's own fall is shown")
	u.spawn_at(game.posts[0].position)
	check(u.model._flat.texture == u.model._sheet and u.model._flat.vframes == Sprites.ROWS, "and they stand again")
	DB.settings.style = "ps2"

## What the computer soldiers can now do.
func test_ai() -> void:
	await new_game({"bots": 4, "spectate": true})
	var a: Soldier = game.units[0]
	var b: Soldier = game.units[1]
	var foe: Soldier = game.units.filter(func(x): return x.team != a.team)[0]
	for x in game.units:
		if x not in [a, b, foe]:
			x.brain = null
	game.deploy(a, game.posts[0], DB.factions.kpa.classes[0])
	game.deploy(b, game.posts[0], DB.factions.kpa.classes[0])
	game.deploy(foe, game.posts[game.posts.size() - 1], DB.factions.rok.classes[0])
	await frames(3)
	var brain: BotBrain = a.brain
	foe.global_position = a.global_position + Vector3(0, 0, 30)
	foe.velocity = Vector3(6, 0, 0)
	brain.skill = 2.0
	check(brain._lead(foe, 140.0).x > foe.global_position.x + 0.8, "shots lead a running target")
	brain.target = null
	brain.following = false
	brain.heard(Vector3(10, 0, 10))
	check(brain.last_seen == Vector3(10, 0, 10) and brain._search > 0.0, "a sound gives somewhere to look")
	b.brain.target = null
	b.global_position = a.global_position + Vector3(2, 0, 0)
	b.brain.squad = brain.squad
	game._squads[a.team * 1000 + brain.squad] = [a, b]
	brain._notice(foe)
	check(b.brain.last_seen.distance_to(foe.global_position) < 0.1, "a squadmate is warned")
	game.projectiles.grenade(foe, a.global_position + Vector3(2, 0.5, 0), Vector3.ZERO)
	brain._look_around()
	check(brain._flee_time > 0.0 and brain._flee.x < 0.0, "a grenade is run from")
	a.aim = Vector3.FORWARD
	brain._turn(Vector3.RIGHT, 0.016)
	check(a.aim.dot(Vector3.RIGHT) > 0.05 and a.aim.dot(Vector3.RIGHT) < 0.9, "the gun swings round, it does not snap")

## One-off actions play through, vehicles move on their springs, and the newer
## tactics hold.
func test_actions() -> void:
	for act in Sprites.ACTS:
		var a: Array = Sprites.ACTS[act]
		check(Sprites.act_row(act, 0.0) == a[0] and Sprites.act_row(act, a[2] * a[1] * a[3] + 0.01) == -1, "action %d starts and ends" % act)
		check(a[0] + a[1] <= Sprites.ACT_ROWS, "action %d is on the sheet" % act)
	check(Sprites.sheet("kpa_rifleman_act").get_size() == Vector2(Sprites.CELL.x * Sprites.COLUMNS, Sprites.CELL.y * Sprites.ACT_ROWS), "action sheet size")
	for name in ["hand_throw_0", "hand_throw_1", "hand_throw_2", "hand_cast", "fx_fire", "fx_grenade", "fx_warp"]:
		check(Sprites.sheet(name) != null, "art " + name)
	DB.settings.style = "retro"
	await new_game({"bots": 4, "spectate": true})
	var u: Soldier = game.units[0]
	var foe: Soldier = game.units.filter(func(x): return x.team != u.team)[0]
	for x in game.units:
		x.brain.reset()
		if x != u:
			x.brain = null
	game.deploy(u, game.posts[0], DB.factions.kpa.classes[0])
	await frames(5)
	var brain: BotBrain = u.brain
	u.brain = null
	u.is_player = true
	u.want_grenade = true
	u._handle_weapon(0.016)
	check(u.model.acting() == Sprites.Act.THROW, "a throw is animated")
	u.model._process(0.6)
	check(u.model.acting() < 0, "and finishes")
	u.model.play(Sprites.Act.FIDGET)
	u.model.animate(0.1, Vector3(0, 0, -3), 0.0, false, -1.0, false)
	check(u.model.acting() < 0, "walking off ends the idle business")
	game.cheer(u.team)
	check(u.model.acting() == Sprites.Act.CHEER, "a victory is cheered")
	# an aimed lob comes down where it was sent
	u.brain = brain
	u.is_player = false
	brain.skill = 100.0
	u.grenades = 2
	var at := u.global_position + Vector3(0, 0, 18)
	foe.alive = false
	check(brain._lob(at), "a grenade is lobbed")
	var v := u.throw_velocity
	var t := 18.0 / 17.0
	var lands := u.muzzle() + v * t + Vector3(0, -10.0 * t * t, 0)
	check(lands.distance_to(at) < 1.5, "the lob reaches its mark (%.1f m off)" % lands.distance_to(at))
	check(brain._priority(u) == 1.0, "an ordinary foe has ordinary priority")
	brain._attacker = u
	check(brain._priority(u) < 0.5, "whoever is shooting comes first")
	brain.post = game.posts[0]
	brain.place = 0
	var first := brain._guard_spot()
	brain.place = 1
	check(first.distance_to(brain._guard_spot()) > 3.0, "guards stand apart")
	# a battered vehicle burns, rides its springs, and loses its turret
	var tank: Vehicle = game.vehicles.filter(func(x): return x.kind == "tank").front()
	if tank != null:
		tank.health = float(tank.def.health) * 0.2
		await frames(5)
		check(tank._fire != null and tank._fire.visible, "a badly hit tank burns")
		tank.velocity = Vector3(0, 0, -8)
		tank._ride(0.05)
		check(absf(tank._chassis.rotation.x) > 0.001, "it pitches as it moves off")
		check(tank._flat != null and tank._flat_top != null, "a retro tank is a hull sprite and a turret sprite")
		var was := tank._cycle
		tank._process(0.1)
		check(tank._cycle != was, "its tracks run")
		var cam := Camera3D.new()   # headless battles have no camera of their own
		game.add_child(cam)
		cam.global_position = tank.global_position + Vector3(0, 2, 14)
		cam.make_current()
		tank._kick = 1.0
		tank._process(0.01)
		check(tank._flat_top.frame_coords.y % 2 == 1, "its gun recoils")
		var wreck := Wreck.new()
		wreck.game = game
		game.add_child(wreck)
		wreck.take(tank)
		check(wreck._body != null and wreck._turret != null and wreck._flames.size() == 3, "the wreck burns and throws its turret")
		for i in 40:
			wreck._process(0.05)
		check(wreck._blasts == 4 and wreck._thrown != Vector3.ZERO, "ammunition cooks off as the turret flies")
		wreck.queue_free()
	DB.settings.style = "ps2"

## Every soldier and hero has a sprite sheet, and figures use it in the retro look.
func test_retro() -> void:
	var sheets := 0
	for fid in DB.factions:
		var f: Dictionary = DB.factions[fid]
		for c in f.classes + [Mode.stalker(fid)]:
			check(Sprites.sheet(Sprites.sheet_name(fid, c.id)) != null, "sprites for %s %s" % [fid, c.id])
	for id in DB.heroes:
		check(Sprites.sheet(Sprites.sheet_name(DB.heroes[id].name, "hero")) != null, "sprites for hero " + str(id))
	for id in DB.weapons:
		check(ResourceLoader.exists("res://assets/sprites/weapon_%s_0.png" % id) and ResourceLoader.exists("res://assets/sprites/weapon_%s_1.png" % id), "weapon art for " + str(id))
	check(Sprites.column(Vector3(0, 0, -5)) == 0 and Sprites.column(Vector3(0, 0, 5)) == 4 and Sprites.column(Vector3(5, 0, 0)) == 2, "columns follow the viewing angle")
	DB.settings.style = "retro"
	await new_game({"bots": 2, "spectate": true})
	var u: Soldier = game.units[0]
	u.brain = null
	game.units[1].brain = null
	game.deploy(u, game.posts[0], DB.factions.kpa.classes[0])
	await frames(5)
	check(u.model._flat != null and u.model.skeleton.get_children().filter(func(n): return n is MeshInstance3D).is_empty(), "a retro soldier is a sprite, not a mesh")
	u.die(null)
	await frames(3)
	check(u.model._dead, "a fallen sprite lies down")
	for i in 40:
		u.model._process(0.02)
	check(u.model.death_frame() == Sprites.DIE_FRAMES - 1, "the fall plays through")
	u.model.stop_ragdoll()
	check(not u.model._dead and u.model.position == Vector3.ZERO, "a redeployed sprite stands again")
	DB.settings.style = "ps2"

func _battle(mode: String, extra := {}) -> void:
	var cfg := {"mode": mode, "bots": 16, "spectate": true, "map": "kaesong", "pace": "arcade", "respawn": 2.0}
	cfg.merge(extra, true)
	await new_game(cfg)

## The other ways to fight.
func test_modes() -> void:
	# carrying a flag home scores, and a flag is not lost when its carrier falls
	await _battle("ctf2", {"bots": 2})
	var m: Mode = game.mode
	check(m != null and m.flags.size() == 2 and game.posts.all(func(p): return p.locked), "two flags, fixed posts")
	var u: Soldier = game.units[0]
	u.brain = null
	game.units[1].brain = null
	game.deploy(u, game.posts[0], DB.factions.kpa.classes[0])
	u.global_position = m.flag_position(m.flags[1]) + Vector3(0, 0.2, 0)
	await frames(3)
	check(m.carried_by(u) == m.flags[1], "touching the enemy flag takes it")
	u.global_position = m.flags[0].home + Vector3(1, 0.2, 1)
	await frames(3)
	check(m.score[0] == 1 and m.at_home(m.flags[1]), "bringing it home scores")
	u.global_position = m.flags[1].home + Vector3(0, 0.2, 0)
	await frames(3)
	u.global_position = Vector3(20, 0.2, 20)
	await frames(3)
	u.die(null)
	await frames(3)
	check(m.flags[1].carrier == null and not m.at_home(m.flags[1]) and m.flag_position(m.flags[1]).distance_to(Vector3(20, 0, 20)) < 3.0, "a fallen carrier drops the flag where they fell")
	# computer players take the flag and run it a real distance on their own
	# (an even match may end without a capture, as the traces show)
	for kind in ["ctf2", "ctf1"]:
		await _battle(kind, {"limit": 1})
		fast(true)
		var ticks := 0
		var farthest := 0.0
		while not game.over and ticks < 60 * 400 and farthest < 12.0:
			await get_tree().physics_frame
			ticks += 1
			for f in game.mode.flags:
				if f.carrier != null:
					farthest = maxf(farthest, game.mode.flag_position(f).distance_to(f.home))
		fast(false)
		check(farthest >= 12.0 or game.over, "%s: bots carry a flag (%.0f m)" % [kind, farthest])
	await _battle("assault", {"tickets": 6, "bots": 8})
	fast(true)
	var all_heroes := true
	var ticks := 0
	while not game.over and ticks < 60 * 300:
		await get_tree().physics_frame
		ticks += 1
		for x in game.units:
			if x.alive and not x.is_hero:
				all_heroes = false
	fast(false)
	check(all_heroes, "Hero Assault fields only heroes")
	check(game.over, "Hero Assault ends (%s)" % str(game.tickets))
	await _battle("hunt", {"tickets": 8, "factions": ["kpa", "kharzathi"]})
	fast(true)
	var blades := true
	ticks = 0
	while not game.over and ticks < 60 * 300:
		await get_tree().physics_frame
		ticks += 1
		for x in game.units:
			if x.alive and x.team == 1 and x.weapons.map(func(w): return w.id) != ["blade"]:
				blades = false
	fast(false)
	check(blades, "the hunted carry only blades")
	check(game.over, "a Hunt ends (%s)" % str(game.tickets))

## Trees, shrubs and rocks are sprites that keep their cover, and drums still burn.
func test_scenery() -> void:
	for kind in Scenery.KINDS:
		var spec: Dictionary = Scenery.KINDS[kind]
		for snowy in [false, true]:
			var art := Sprites.sheet(Scenery.sheet_name(kind, snowy))
			check(art != null and art.get_size() == Vector2(spec.cell.x * spec.across, spec.cell.y), "scenery sheet " + Scenery.sheet_name(kind, snowy))
	DB.settings.style = "retro"
	for id in DB.maps:
		var map := BattleMap.new()
		add_child(map)
		map.build(DB.maps[id])
		var wanted: int = DB.maps[id].objects.filter(func(o): return o.type in Scenery.NATURAL).size()
		var drawn := 0
		for kind in Scenery.NATURAL:
			drawn += map.scenery.count(kind)
		check(drawn == wanted, "%s: every tree, shrub and rock is drawn (%d of %d)" % [id, drawn, wanted])
		var blockers := map.blockers.size()
		map.free()
		DB.settings.style = "ps2"
		var solid := BattleMap.new()
		add_child(solid)
		solid.build(DB.maps[id])
		check(solid.blockers.size() == blockers, "%s: sprites block the same ground as the 3D scenery" % id)
		solid.free()
		DB.settings.style = "retro"
	await new_game({"bots": 2, "spectate": true})
	var drums: Array = game.map.structures.filter(func(s): return s.kind in ["barrels", "crates", "truck"])
	check(not drums.is_empty() and drums.all(func(s): return is_instance_valid(s._picture)), "destructible props are sprites")
	var s: Structure = drums[0]
	s.take_damage(1.0, null)
	check(s._picture._struck > 0.0, "a hit prop jolts")
	s.destroy(null)
	await frames(3)
	check(not is_instance_valid(s._picture), "and leaves rubble when destroyed")
	var truck := SceneSprite.make("truck", 0.0)
	check(truck.column(Vector3(0, 0, -5)) == 0 and truck.column(Vector3(5, 0, 0)) == 4, "a truck shows its own side")
	truck.free()
	var pack := Pickup.new()
	pack.game = game
	game._pickups.add_child(pack)
	await frames(2)
	check(pack.get_child(0) is SceneSprite, "a supply pack is a spinning sprite")
	game.map.scenery.blast(Vector3(5, 0, 5))
	game.map.scenery._process(0.1)
	check(game.map.scenery._blasts.any(func(b): return b.w < 0.2), "a blast reaches the branches")
	DB.settings.style = "ps2"

## Flashes light the sprites, hits are marked, the face reacts and the
## deployment screen shows who is going.
func test_polish() -> void:
	Lighting.set_scene({"cavern": true})
	var dim := Lighting.tint
	check(dim.r < 0.8, "underground the figures stand in gloom")
	Lighting.flash(Vector3.ZERO, Color(1.0, 0.6, 0.2), 8.0, 0.5)
	check(Lighting.at(Vector3(1, 0, 0)).r > dim.r + 0.5 and Lighting.at(Vector3(30, 0, 0)) == dim, "a flash lights what is near it")
	Lighting.tick(0.6)
	check(Lighting.flashes.is_empty() and Lighting.at(Vector3.ZERO) == dim, "and dies away")
	for id in DB.heroes:
		var face := Sprites.sheet(Sprites.sheet_name(DB.heroes[id].name, "hero") + "_face")
		check(face != null and face.get_size() == Vector2(320, 64), "portrait for hero " + str(id))
	for fid in DB.factions:
		for c in DB.factions[fid].classes:
			check(Sprites.sheet(Sprites.sheet_name(fid, c.id) + "_face") != null, "portrait for %s %s" % [fid, c.id])
	DB.settings.style = "retro"
	var app: Node = load("res://interfaces/main.tscn").instantiate()
	add_child(app)
	await frames(3)
	app.menu.queue_free()
	app.menu = null
	if game:
		game.free()   # or two battlefields would stand in the same place
	app.start_battle({"map": "kaesong", "bots": 4})
	game = app.game
	await frames(5)
	app.spawn.visible = true
	app.spawn.refresh()
	await frames(5)
	check(app.spawn._parade != null and app.spawn._sheet != null, "the deployment screen parades the chosen fighter")
	for u in game.units:
		if u != game.player:
			u.brain = null
	app._on_deploy(game.posts[0], DB.factions.kpa.classes[3], false)
	var me := game.player
	var foe: Soldier = game.units.filter(func(x): return x.team != me.team)[0]
	game.deploy(foe, game.posts[game.posts.size() - 1], DB.factions.rok.classes[0])
	await frames(3)
	foe.take_damage(5.0, me)
	check(game.hit_mark > 0.9 and game.kill_mark == 0.0, "a hit is marked")
	foe.take_damage(1e9, me)
	check(game.kill_mark > 0.9 and game.last_kill == foe.display_name, "a kill is named")
	app.hud.face_frame(me, 0.016)
	me.health = me.max_health * 0.5
	check(app.hud.face_frame(me, 0.016) == 3, "the face winces when struck")
	for i in 80:
		app.hud.face_frame(me, 0.05)
	me.health = me.max_health * 0.05
	app.hud.face_frame(me, 1.0)
	app.hud._ouch = 0.0
	check(app.hud.face_frame(me, 0.016) == 4, "and hangs when nearly gone")
	app.pc.zoomed = true
	check(app.hud.scoped(me), "a marksman looks through a scope")
	app.pc.first_person = false
	check(not app.hud.scoped(me), "but not from behind")
	app.pc.first_person = true
	for w in DB.weapons.values():
		var label: String = "2 " + w.name
		var s: int = app.hud.fit_size(label, 122.0, 13)
		check(app.hud.font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x <= 122.0, "%s fits the status bar" % w.name)
	# a comrade standing in the viewer's face is left out of the picture
	var mate: Soldier = game.units.filter(func(x): return x != me and x.team == me.team)[0]
	game.deploy(mate, game.posts[0], DB.factions.kpa.classes[0])
	mate.global_position = app.pc.camera.global_position + Vector3(0.3, -1.6, 0.3)
	mate.model._process(0.016)
	var crowded: bool = mate.model._flat.visible
	mate.global_position = app.pc.camera.global_position + Vector3(0, -1.6, 6.0)
	mate.model._process(0.016)
	check(not crowded and mate.model._flat.visible, "a sprite too close to the eye is not drawn")
	me.health = me.max_health
	game.finish(0)
	await frames(40)
	check(app.hud._ended > 0.3, "the verdict slides in")
	game = null
	app.queue_free()
	await frames(2)
	DB.settings.style = "ps2"

## A soldier in disgrace (a negative score) still has the basic classes.
func test_negative_score() -> void:
	await new_game({"bots": 4, "spectate": true})
	var u: Soldier = game.units[0]
	u.score = -3
	check(game.class_unlocked(u, DB.factions.kpa.classes[0]), "the rifleman is never locked")
	check(not game.class_unlocked(u, DB.factions.kpa.classes[5]), "rewards stay locked")
	game._spawn_bot(u)
	check(u.alive, "and a computer soldier in disgrace still respawns")

## Sights, the new falls, the new sounds and what the computer can now do.
func test_round_three() -> void:
	# every sound the game asks for is in the bank
	var bank: Dictionary = Sfx.build_bank()
	var asked := {}
	var find := RegEx.create_from_string("Sfx\\.(?:play_at|play_small|play_ui)\\(\"([a-z_]+)\"")
	for folder in ["characters", "gameplay", "interfaces", "vehicles", "maps", "campaigns", "ai"]:
		for file in DirAccess.get_files_at("res://" + folder):
			if file.ends_with(".gd"):
				for m in find.search_all(FileAccess.get_file_as_string("res://%s/%s" % [folder, file])):
					if not m.get_string(1).ends_with("_"):
						asked[m.get_string(1)] = true
	for s in ["flesh", "metal", "wood", "stone", "leaves", "water"]:
		asked["impact_" + s] = true
	for s in ["contact", "reload", "grenade", "down", "charge", "hurt"]:
		asked["shout_" + s] = true
	for s in ["mag_out", "mag_in", "bolt", "ads_in", "ads_out", "cannon", "launcher", "rifle", "vent"]:
		asked[s] = true
	var missing: Array = asked.keys().filter(func(k): return not bank.has(k))
	check(asked.size() > 40 and missing.is_empty(), "every sound asked for exists (%d, missing %s)" % [asked.size(), str(missing)])
	check(bank.shout_contact[0].data.size() > 4000 and bank.cannon[0].data.size() > 20000, "shouts and guns have length")
	for id in DB.weapons:
		if DB.weapons[id].type != "melee":
			for f in 3:
				check(Sprites.sheet("weapon_%s_ads_%d" % [id, f]) != null, "%s sights frame %d" % [id, f])
	check(Sprites.sheet("kpa_rifleman_die").get_height() == Sprites.CELL.y * 6 * 7, "six falls of seven frames")
	DB.settings.style = "retro"
	await new_game({"bots": 4, "spectate": true})
	var a: Soldier = game.units[0]
	var foe: Soldier = game.units.filter(func(x): return x.team != a.team)[0]
	var brain: BotBrain = a.brain
	for x in game.units:
		x.brain = null
	game.deploy(a, game.posts[0], DB.factions.kpa.classes[0])
	game.deploy(foe, game.posts[game.posts.size() - 1], DB.factions.rok.classes[0])
	await frames(3)
	# facing matters
	a.brain = brain
	brain.reset()
	a.aim = Vector3.FORWARD
	foe.global_position = a.global_position + Vector3(0, 0, -30)
	check(brain._can_notice(foe), "someone ahead is seen")
	foe.global_position = a.global_position + Vector3(0, 0, 30)
	check(not brain._can_notice(foe), "someone far behind is not")
	brain.on_hurt(foe)
	check(brain._can_notice(foe), "until they shoot")
	# moving up cover to cover
	brain.reset()
	brain.post = game.posts[game.posts.size() - 1]
	# stand a little short of a real piece of cover in mid-field
	var goal: Vector3 = brain.post.global_position
	var spots := Array(game.map.cover_points).filter(func(p): return p.distance_to(goal) > 40.0 and p.distance_to(goal) < 100.0)
	a.global_position = spots[0] + (spots[0] - goal).normalized() * 9.0
	a.suppression = 0.5
	var was := a.global_position.distance_to(brain.post.global_position)
	brain._plan_bound()
	check(brain.bound != Vector3.INF and brain.bound.distance_to(brain.post.global_position) < was - 3.0, "moves up to cover nearer the objective")
	a.health = a.max_health * 0.1
	brain.target = foe
	for x in game.units:
		if x != a and x.team == a.team:
			x.alive = false
	brain._check_fall_back()
	check(brain._fall_back > 0.0, "nearly dead and alone, falls back")
	# sights
	a.brain = null
	a.is_player = true
	a.health = a.max_health
	check(a.try_fire(), "fires from the hip")
	a.aiming_down = true
	a.velocity = Vector3.ZERO
	a.move = Vector3(1, 0, 0)
	a.sprint = true
	await frames(40)
	var slow := Vector2(a.velocity.x, a.velocity.z).length()
	check(slow > 0.1 and slow < float(a.class_data.speed) * float(game.pace.speed) * 0.75, "sights slow the soldier (%.1f)" % slow)
	a.is_player = false
	# falls chosen by how the blow landed
	foe.global_position = a.global_position + Vector3(8, 0, 0)
	a.aim = Vector3.FORWARD
	a.head_hit = false
	check(a._death_kind(foe) == Sprites.Death.SPIN, "hit in the side, they turn as they fall")
	a.head_hit = true
	check(a._death_kind(foe) == Sprites.Death.HEADSHOT, "a head shot drops them")
	check(game.pace.speed <= 0.5 or str(DB.settings.pace) == "arcade", "the default pace is slower")
	DB.settings.style = "ps2"

## Shots throw up what they strike.
func test_impacts() -> void:
	for name in ["hit", "chips", "leaves", "splash"]:
		var art := Sprites.sheet("fx_" + name)
		check(art != null and art.get_width() == art.get_height() * Effects.STRIPS[name][0], "effect strip " + name)
	DB.settings.style = "retro"
	await new_game({"bots": 2, "spectate": true})
	var shots := game.projectiles
	check(shots.surface_of(game.units[0], Vector3.ZERO) == "soldier", "a soldier")
	check(shots.surface_of(game.vehicles[0], Vector3.ZERO) == "metal", "a vehicle")
	var crate: Array = game.map.structures.filter(func(s): return s.kind == "crates")
	check(crate.is_empty() or shots.surface_of(crate[0], Vector3.ZERO) == "wood", "a crate")
	var trees: Array = DB.maps.kaesong.objects.filter(func(o): return o.type in ["tree", "pine"])
	var at := Vector3(trees[0].pos[0], game.map.height_at(trees[0].pos[0], trees[0].pos[1]) + 1.0, trees[0].pos[1])
	check(shots.surface_of(null, at) == "leaves", "a tree sheds leaves")
	check(shots.surface_of(null, Vector3(0.0, 1.0, 0.0)) == "stone", "open ground")
	DB.settings.style = "ps2"

## Crows, watch fires, landing and turning.
func test_ambient() -> void:
	DB.settings.style = "retro"
	await new_game({"bots": 2, "spectate": true})
	var a := game.ambient
	check(a != null and a.fires.size() == game.posts.size() and a.birds.size() == Ambient.FLOCK * 2, "watch fires and two flocks")
	var b: Dictionary = a.birds[0]
	var before: Vector3 = b.node.position
	a.startle(b.centre)
	a._process(0.1)
	check(b.fright > 0.0 and b.node.position != before, "gunfire startles the crows")
	var u: Soldier = game.units[0]
	u.brain = null
	game.deploy(u, game.posts[0], DB.factions.kpa.classes[0])
	u.model.stop_ragdoll()
	u.model.airborne = true
	u.model.animate(0.05, Vector3.ZERO, 0.0, true, -1.0, false)
	u.model.airborne = false
	u.model.animate(0.05, Vector3.ZERO, 0.0, false, -1.0, false)
	check(u.model._row == Sprites.Row.CROUCH, "the knees give on landing")
	u.model.aiming = false
	u.model.turning = 3.0
	for i in 8:
		u.model.animate(0.05, Vector3.ZERO, 0.0, false, -1.0, false)
	check(u.model._row >= Sprites.Row.WALK and u.model._row < Sprites.Row.WALK + Sprites.WALK_FRAMES, "the feet move to turn on the spot")
	DB.settings.style = "ps2"

## Every faction has every vehicle drawn, from all round and from above.
func test_vehicle_sprites() -> void:
	for fid in DB.factions:
		for kind in Sprites.VEHICLES:
			var spec: Dictionary = Sprites.VEHICLES[kind]
			var name := "veh_%s_%s" % [kind, fid]
			var art := Sprites.sheet(name)
			check(art != null and art.get_size() == Vector2(spec.cell.x * Sprites.VCOLUMNS, spec.cell.y * spec.frames * 2), "sheet " + name)
			if spec.turret:
				var top := Sprites.sheet(name + "_top")
				check(top != null and top.get_size() == Vector2(spec.cell.x * Sprites.VCOLUMNS, spec.cell.y * 4), "turret " + name)
	check(Sprites.vehicle_column(Vector3(0, 0, -5)) == 0 and Sprites.vehicle_column(Vector3(5, 0, 0)) == 4 and Sprites.vehicle_column(Vector3(0, 0, 5)) == 8, "vehicle angles")
	check(Vehicle.view_band(Vector3(0, 1, 10)) == 0 and Vehicle.view_band(Vector3(0, 6, 10)) == 1, "low and high views")

func test_run() -> void:
	Run.save_path = "user://test_run.cfg"
	DirAccess.remove_absolute(Run.save_path)
	check(Run.load_run().is_empty(), "no run at first")
	var state := Run.begin(7)
	check(state.strength == Run.START and state.stage == 0, "a run starts with its army")
	var offers := Run.offers(state)
	check(offers.size() == 2 and offers[0].map != offers[1].map, "two different battles are offered")
	check(Run.offers(state) == offers, "the offer does not change on looking again")
	state = Run.finish(state, "conquest", true, 90, 2)
	check(state.stage == 1 and state.strength == 125 and state.offers.size() == 3, "a win carries the army on and offers upgrades")
	state = Run.choose(state, "armor")
	check("armor" in Run.load_run().perks, "the chosen upgrade is saved")
	await new_game(Run.config(state, Run.offers(state)[0]).merged({"spectate": false}, true))
	var soft: float = float(DB.factions.kpa.classes[0].health) * float(game.pace.health)
	if game.mode_name() != "assault":
		game.deploy(game.player, game.posts[0], DB.factions.kpa.classes[0])
		check(game.player.max_health > soft * 1.2, "the upgrade takes effect")
	state = Run.finish(state, "conquest", false, 0, 9)
	check(state.over and not state.won, "losing a conquest ends the run")
	state = Run.begin(8)
	for i in Run.STAGES:
		check(i < Run.STAGES - 1 or Run.offers(state)[0].twist == "citadel", "the last battle is the citadel")
		state = Run.finish(state, "conquest", true, 100, 0)
		if not state.offers.is_empty():
			state = Run.choose(state, state.offers[0])
	check(state.over and state.won and Run.best() == Run.STAGES, "six victories win the run")
	DirAccess.remove_absolute(Run.save_path)

## The menu's art is present and every screen fits on a 720-line display.
func test_menu() -> void:
	for path in ["menu/logo", "menu/banner_kr", "sprites/menu_tank", "sprites/menu_saucer", "sprites/menu_walker"]:
		check(ResourceLoader.exists("res://assets/%s.png" % path), "menu art " + path)
	Run.save_path = "user://test_run.cfg"
	Run.begin(5)
	var app: Node = load("res://interfaces/main.tscn").instantiate()
	add_child(app)
	await frames(5)
	for screen in ["show_main", "show_setup", "show_campaign", "show_run", "show_settings", "show_codex", "show_main"]:
		app.menu.call(screen)
		await frames(6)
		var box: Rect2 = app.menu._panel.get_global_rect()
		check(box.end.y <= app.menu.size.y - 30 and box.end.x <= app.menu.size.x, "%s fits the screen (%s of %s)" % [screen, str(box.end), str(app.menu.size)])
	app.queue_free()
	await frames(2)
	DirAccess.remove_absolute(Run.save_path)

func _ready() -> void:
	DB.settings.style = "ps2"   # the model tests inspect the 3D figures
	seed(12345)
	if "--bench" in OS.get_cmdline_user_args():
		await bench()
	else:
		await test_data()
		test_sound()
		await test_navigation()
		await test_posts()
		await test_combat()
		await test_vehicles()
		await test_victory()
		await test_full_battle()
		await test_all_factions()
		await test_maps()
		await test_heroes()
		await test_water()
		await test_campaign()
		await test_arrivals()
		await test_campaign_ui()
		await test_retro()
		test_animation()
		await test_ai()
		await test_actions()
		test_vehicle_sprites()
		await test_ambient()
		await test_scenery()
		await test_negative_score()
		await test_round_three()
		await test_impacts()
		await test_polish()
		await test_first_person()
		await test_modes()
		await test_run()
		await test_menu()
		await test_ragdoll_and_wrecks()
		await test_destruction()
		await test_tactics()
		await test_mods()
		await test_player_input()
		await test_gamepad_menu()
	print("%d checks, %d failures" % [checks, fails])
	get_tree().quit(1 if fails else 0)

func test_data() -> void:
	check(DB.errors.is_empty(), "data validates: %s" % str(DB.errors))
	check(DB.factions.size() == 5, "five factions")
	for f in DB.factions.values():
		check(f.classes.size() == 7, "seven classes in " + f.name)
	for e in DB.lore.entries:
		check(not e.canon or e.source != "", "canon entry cites a source: " + e.name)

func test_navigation() -> void:
	await new_game({"bots": 0, "spectate": true})
	for a in game.posts:
		for b in game.posts:
			if a != b:
				var p := game.map.nav.path(a.position + Vector3(3, 0, 3), b.position + Vector3(3, 0, 3))
				check(p.size() > 0 and p[-1].distance_to(Vector3(b.position.x + 3, 0, b.position.z + 3)) < 5.0, "route %s -> %s" % [a.post_name, b.post_name])

func test_posts() -> void:
	await new_game({"bots": 0, "spectate": true})
	var p := game.posts[1]
	var long := int(1600 * float(game.pace.capture) / 2.4)   # slower paces take longer
	for i in long:
		p.tick(1.0 / 60.0, 1, 0)
	check(p.owner_team == 0, "neutral post captured")
	var before := p.meter
	p.tick(1.0, 1, 1)
	check(p.meter == before and p.contested, "contested post freezes")
	for i in long:
		p.tick(1.0 / 60.0, 0, 1)
	check(p.owner_team == -1 or p.owner_team == 1, "post neutralised by enemy")
	for i in long:
		p.tick(1.0 / 60.0, 0, 1)
	check(p.owner_team == 1, "post recaptured by enemy")

func test_combat() -> void:
	await new_game({"bots": 2, "spectate": true})
	var a := game.units[0]
	var b := game.units[1]
	a.brain = null
	b.brain = null
	a.is_player = true
	b.is_player = true
	a.move = Vector3.ZERO
	b.move = Vector3.ZERO
	var rifle: Dictionary = DB.factions.kpa.classes[0]
	game.deploy(a, game.posts[0], rifle)
	game.deploy(b, game.posts[4], DB.factions.rok.classes[0])
	a.global_position = Vector3(20, 0.1, -60)
	b.global_position = Vector3(20, 0.1, -72)
	await frames(30)
	# The muzzle follows the facing, so turn first and then converge on the target.
	for i in 3:
		a.aim = (b.global_position + Vector3(0, 1.1, 0) - a.muzzle()).normalized()
	var before: int = game.tickets[1]
	a.fire = true
	await frames(260)
	a.fire = false
	check(not b.alive, "rifle fire eliminates an enemy")
	check(a.kills == 1, "kill credited")
	check(game.tickets[1] == before - 1, "death costs a reinforcement")
	check(a.weapon().mag < int(a.weapon().def.mag), "ammunition spent")
	a.start_reload()
	await frames(150)
	check(a.weapon().mag == int(a.weapon().def.mag), "reload refills magazine")
	check(not game.deploy(b, game.posts[0], DB.factions.rok.classes[0]), "cannot deploy at enemy post")
	check(game.deploy(b, game.posts[4], DB.factions.rok.classes[0]), "respawn at own post")
	a.score = 20
	check(game.hero_available(a), "hero unlocks with score")
	game.deploy(a, game.posts[0], game.hero_data(0), true)
	check(a.is_hero and a.max_health > 400, "hero deploys")
	check(not game.hero_available(a), "one hero per side")
	a.hero_time = 0.01
	await frames(3)
	check(not a.alive, "hero manifestation expires")

func test_vehicles() -> void:
	await new_game({"bots": 2, "spectate": true})
	var a := game.units[0]
	a.brain = null
	a.is_player = true
	game.units[1].brain = null
	game.deploy(a, game.posts[0], DB.factions.kpa.classes[2])
	for kind in ["tank", "walker", "hover", "saucer", "turret"]:
		var list := game.vehicles.filter(func(v): return v.kind == kind and v.team == 0)
		check(list.size() > 0, "spawns a " + kind)
		if list.is_empty():
			continue
		var v: Vehicle = list[0]
		check(v.enter(a), "enter " + kind)
		var start := v.global_position
		a.move = Vector3(0, 0, 1)
		a.want_jump = kind == "saucer"
		a.aim = Vector3(0, 0, 1)
		a.fire = true
		await frames(120)
		if kind != "turret":
			check(Vector2(v.global_position.x - start.x, v.global_position.z - start.z).length() > 3.0, kind + " moves")
		if kind == "saucer":
			check(v.global_position.y > start.y + 5.0, "saucer flies")
		a.move = Vector3.ZERO
		a.fire = false
		a.want_jump = false
		if a.alive:
			v.exit(a)
		check(a.vehicle == null, "exit " + kind)
		if not a.alive:
			game.deploy(a, game.posts[0], DB.factions.kpa.classes[2])
	var t: Vehicle = game.vehicles.filter(func(v): return v.team == 0)[0]
	t.take_damage(200, null)
	var hurt := t.health
	a.global_position = t.global_position + Vector3(3, 0, 0)
	a.set_weapon(1)
	a.fire = true
	await frames(60)
	a.fire = false
	check(t.health > hurt, "engineer repairs vehicle")
	var count := game.vehicles.size()
	t.take_damage(1e6, null)
	check(game.vehicles.size() == count - 1, "destroyed vehicle removed")

func test_victory() -> void:
	await new_game({"bots": 4, "tickets": 1, "spectate": true})
	await frames(30)
	game.units[2].take_damage(1e9, game.units[0])
	await frames(5)
	check(game.over and game.winner == 0, "tickets exhausted ends the battle")

func test_full_battle() -> void:
	await new_game({"bots": 32, "tickets": 90, "spectate": true})
	Engine.time_scale = 8.0
	Engine.physics_ticks_per_second = 480
	Engine.max_physics_steps_per_frame = 64
	var captures := [0]
	var drives := [0]
	var top := [0]
	game.message.connect(func(t): if "captured" in t: captures[0] += 1)
	var ticks := 0
	while not game.over and ticks < 60 * 900:
		await get_tree().physics_frame
		ticks += 1
		if ticks % 60 == 0:
			var n := game.units.filter(func(u): return u.vehicle != null).size()
			drives[0] += n
			top[0] = maxi(top[0], n)
	var kills := 0
	for u in game.units:
		kills += u.kills
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 60
	print("  AI battle: %.0fs game time, tickets %s, %d captures, %d kills, peak %d in vehicles, winner %d" % [game.elapsed, str(game.tickets), captures[0], kills, top[0], game.winner])
	check(game.over, "AI-only battle reaches a victory condition")
	check(captures[0] >= 2, "bots capture command posts")
	check(kills > 30, "bots fight")
	check(drives[0] > 0, "bots use vehicles")

func test_all_factions() -> void:
	for pair in [["pleiadian", "kharzathi"], ["minhapi", "rok"]]:
		await new_game({"bots": 16, "factions": pair, "spectate": true})
		for u in game.units:
			u.score = 30
		await frames(600)
		check(game.units.any(func(u): return u.alive), "battle runs: %s v %s" % pair)

func test_mods() -> void:
	var dir := "user://mods/zz_test"
	DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(dir + "/weapons.json", FileAccess.WRITE)
	f.store_string('{"modgun": {"name": "Mod Gun", "type": "heat"}}')
	f.close()
	DB.load_all()
	check(DB.weapons.has("modgun") and DB.weapons.has("rifle"), "mod merges over base data")
	DirAccess.remove_absolute(dir + "/weapons.json")
	DirAccess.remove_absolute(dir)
	DB.load_all()
	check(not DB.weapons.has("modgun"), "removing the mod restores base data")

func press(action: String, n := 3) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	Input.parse_input_event(e)
	await frames(n)
	e = InputEventAction.new()
	e.action = action
	Input.parse_input_event(e)
	await frames(2)

## Every battlefield: clear spawns, connected posts, and an AI battle to the end.
func test_maps() -> void:
	check(DB.maps.size() == 13, "thirteen battlefields")
	for id in DB.maps:
		await new_game({"map": id, "bots": 32, "tickets": 60, "spectate": true})
		for p in game.posts:
			check(not game.map.nav.is_blocked(p.position + Vector3(3, 0, 3)), "%s: %s is open ground" % [id, p.post_name])
			for q in game.posts:
				if p != q:
					var path := game.map.nav.path(p.position + Vector3(3, 0, 3), q.position + Vector3(3, 0, 3))
					check(path.size() > 0 and path[-1].distance_to(Vector3(q.position.x + 3, 0, q.position.z + 3)) < 5.0, "%s: route %s -> %s" % [id, p.post_name, q.post_name])
		for v in game.map.data.vehicles:
			var post: CommandPost = game.posts[int(v.post)]
			var at := post.position + Vector3(v.offset[0], 0, v.offset[1])
			check(not game.map.nav.is_blocked(at), "%s: %s bay at post %d is clear" % [id, v.kind, v.post])
		var taken := [0]
		game.message.connect(func(t): if "captured" in t: taken[0] += 1)
		fast(true)
		var ticks := 0
		while not game.over and ticks < 60 * 600:
			await get_tree().physics_frame
			ticks += 1
		fast(false)
		print("  %s: %.0fs, %d captures, winner %d" % [id, game.elapsed, taken[0], game.winner])
		check(game.over and taken[0] >= 1, id + ": AI battle captures and finishes")

func fast(on: bool) -> void:
	Engine.time_scale = 8.0 if on else 1.0
	Engine.physics_ticks_per_second = 480 if on else 60
	Engine.max_physics_steps_per_frame = 64 if on else 8

func test_heroes() -> void:
	var seen := {}
	for pair in [["kpa", "rok"], ["minhapi", "kharzathi"], ["pleiadian", "kharzathi"]]:
		await new_game({"bots": 4, "factions": pair, "spectate": true})
		for u in game.units:
			u.brain = null
		for t in 2:
			var u: Soldier = game.units.filter(func(x): return x.team == t)[0]
			var foe: Soldier = game.units.filter(func(x): return x.team != t)[0]
			var friend: Soldier = game.units.filter(func(x): return x.team == t)[1]
			for id in game.heroes_for(t):
				for x in game.units:
					if x.alive:
						x.die(null)
				game.tickets = [100, 100]
				u.score = 40
				game.hero_used.clear()
				check(game.deploy(u, game.owned_posts(t)[0], game.hero_data(t, id), true), "deploy hero " + id)
				game.deploy(friend, game.owned_posts(t)[0], DB.factions[pair[t]].classes[0])
				game.deploy(foe, game.owned_posts(1 - t)[0], DB.factions[pair[1 - t]].classes[1])
				friend.global_position = u.global_position + Vector3(2, 0, 0)
				foe.global_position = u.global_position + Vector3(0, 0, 3)
				friend.health = 20
				var before := [u.health, u.shield, friend.health, friend.shield, foe.health]
				check(u.use_ability(), id + " ability fires")
				await frames(5)
				var after := [u.health, u.shield, friend.health, friend.shield, foe.health]
				check(before != after or u.rally_time > 0.0, id + " ability has an effect")
				seen[id] = true
	check(seen.size() == DB.heroes.size(), "every hero belongs to a playable faction")
	# Min-Hapi manifests once and is exposed after casting.
	await new_game({"bots": 2, "factions": ["minhapi", "rok"], "spectate": true})
	var u := game.units[0]
	u.brain = null
	u.score = 40
	game.deploy(u, game.posts[0], game.hero_data(0, "minhapi"), true)
	u.use_ability()
	var hp := u.health
	u.take_damage(10, null)
	check(is_equal_approx(u.health, hp - 20.0), "Min-Hapi takes double damage after casting")
	u.die(null)
	u.score = 40
	check(not game.hero_ready(u, "minhapi") and game.hero_ready(u, "moshe"), "Min-Hapi manifests only once per battle")

func pad(button: JoyButton) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = button
		e.pressed = down
		Input.parse_input_event(e)
		await get_tree().process_frame
		await get_tree().process_frame

func test_gamepad_menu() -> void:
	var app: Node = load("res://interfaces/main.tscn").instantiate()
	add_child(app)
	await frames(5)
	await pad(JOY_BUTTON_A)
	await frames(3)
	check(app.menu != null and app.menu.get_viewport().gui_get_focus_owner() is OptionButton or app.menu.get_viewport().gui_get_focus_owner() is Button, "menu takes controller focus")
	var labels: Array = app.menu._box.find_children("*", "Button", true, false).map(func(b): return b.text)
	check(labels.any(func(t): return "Armistice" in t), "A button opens the campaign")
	await pad(JOY_BUTTON_A)
	await frames(3)
	labels = app.menu._box.find_children("*", "Button", true, false).map(func(b): return b.text)
	check("BEGIN MISSION" in labels, "A button opens the briefing")
	app.queue_free()
	await frames(2)

## Does whatever the current objective asks, by moving the player or removing targets.
func satisfy(g: Game) -> void:
	var d := g.director
	var o := d.objective()
	var u := g.player
	u.health = u.max_health
	match o.type:
		"reach":
			u.global_position = d.marker() + Vector3(0, 0.2, 0)
		"scan":
			u.global_position = d.marker() + Vector3(1.0, 0.2, 0)
		"capture":
			g.posts[int(o.post)].force_owner(0)
		"hold":
			g.posts[int(o.post)].force_owner(0)
		"eliminate":
			for e in g.units:
				if e.team == 1 and e.alive:
					e.take_damage(1e9, u)
					break
		"destroy":
			for v in d.targets.duplicate():
				if is_instance_valid(v):
					v.take_damage(1e9, u)
		"duel":
			d.rival.take_damage(60.0, u)

func start_mission(id: String) -> Game:
	await new_game(Campaign.config(id))
	for x in game.units:
		x.brain = null if x.team == 0 else x.brain
	game.deploy(game.player, game.posts[0], DB.factions.kpa.classes[0])
	await frames(3)
	return game

## Every post can be walked to, rivers stop soldiers but not shots, and allies
## from a second people take the field.
func test_water() -> void:
	for id in DB.maps:
		await new_game({"map": id, "bots": 0, "spectate": true})
		var home: Vector3 = game.posts[0].global_position
		for p in game.posts:
			var route := game.map.nav.path(home + Vector3(3, 0, 3), p.global_position + Vector3(3, 0, 0))
			var near := route.size() > 0 and Vector2(route[-1].x - p.global_position.x, route[-1].z - p.global_position.z).length() < 9.0
			check(near or p == game.posts[0], "%s: %s is reachable on foot" % [id, p.post_name])
			check(not game.map.in_water(p.position.x, p.position.z), "%s: %s is on land" % [id, p.post_name])
	await new_game({"map": "taedong", "bots": 2, "spectate": true})
	var u: Soldier = game.units[0]
	u.brain = null
	u.is_player = true
	game.deploy(u, game.posts[0], DB.factions.kpa.classes[0])
	u.global_position = Vector3(-30, 0.2, -16)
	u.move = Vector3(0, 0, 1)
	await frames(150)
	check(u.global_position.z < -10.5, "a soldier cannot wade the river (z %.1f)" % u.global_position.z)
	u.global_position = Vector3(0, 0.2, -16)
	await frames(150)
	check(u.global_position.z > -9.0, "the bridge carries a soldier over (z %.1f)" % u.global_position.z)
	check(ray_blocked(Vector3(-30, 1.4, -14), Vector3(-30, 1.4, 14)) == null, "shots cross the river")
	await new_game(Campaign.config("contact"))
	var peoples := {}
	for x in game.units:
		if x.team == 0:
			peoples[x.faction_id] = int(peoples.get(x.faction_id, 0)) + 1
	check(int(peoples.get("pleiadian", 0)) >= 6 and int(peoples.get("kpa", 0)) >= 6, "allies fight beside the company %s" % str(peoples))

func test_campaign() -> void:
	Campaign.save_path = "user://test_campaign.cfg"
	DirAccess.remove_absolute(Campaign.save_path)
	var list := Campaign.missions()
	check(list.size() == 22, "four acts, twenty-two missions")
	check(Campaign.act_of("covenant") == 1 and Campaign.act_of("contact") == 2, "missions know their act")
	check(Campaign.progress() == 0, "fresh save")
	for m in list:
		var g := await start_mission(m.id)
		check(g.director != null and g.director.index == 0, m.id + ": objectives begin on deployment")
		check(g.tickets[0] == int(m.lives), m.id + ": lives")
		# every place an objective names is open ground the player can walk to
		var from := g.posts[0].position + Vector3(3, 0, 3)
		for o in m.objectives:
			var spots: Array = o.get("points", []).duplicate()
			if o.has("at"):
				spots.append(o.at)
			if o.has("post"):
				spots.append([g.posts[int(o.post)].position.x + 3, g.posts[int(o.post)].position.z + 3])
			for t in o.get("targets", []):
				if t.kind == "relay":
					spots.append(t.at)
			for s in spots:
				var to := Vector3(s[0], 0, s[1])
				var path := g.map.nav.path(from, to)
				check(not g.map.nav.is_blocked(to) and path.size() > 0 and path[-1].distance_to(to) < 4.0, "%s: can reach %s" % [m.id, str(s)])
		# left alone, the first objective does not complete itself
		var first := g.director.index
		g.player.global_position = g.posts[0].position + Vector3(4, 0.2, 0)
		await frames(120)
		check(g.director.index == first and not g.over, m.id + ": nothing completes without the player")
		var seen := {}
		fast(true)
		var ticks := 0
		while not g.over and ticks < 60 * 300:
			if not g.player.alive and g.tickets[0] > 0:
				g.tickets[0] = int(m.lives)
				g.deploy(g.player, g.posts[0], DB.factions.kpa.classes[0])
			if g.director.index >= 0 and g.player.alive:
				seen[g.director.index] = true
				satisfy(g)
			await get_tree().physics_frame
			ticks += 1
		fast(false)
		check(g.over and g.winner == 0, "%s: completes (reached objective %d, '%s')" % [m.id, g.director.index + 1, g.director.failure])
		check(seen.size() >= m.objectives.size() - 1, m.id + ": objectives run in order")
	var g := await start_mission("armistice")
	for i in 20:
		if g.over:
			break
		if not g.player.alive:
			g.deploy(g.player, g.posts[0], DB.factions.kpa.classes[0])
		g.player.take_damage(1e9, null)
		await frames(3)
	check(g.over and g.winner == 1 and "reinforcements" in g.director.failure, "running out of lives fails the mission")
	g = await start_mission("armistice")
	g.player.global_position = g.director.marker() + Vector3(0, 0.2, 0)
	await frames(10)
	check(g.director.objective().type == "hold", "reach leads to hold")
	await frames(10)
	g.posts[2].force_owner(1)
	await frames(3)
	check(g.over and g.winner == 1, "losing the held post fails the mission")
	DirAccess.remove_absolute(Campaign.save_path)

func test_campaign_ui() -> void:
	if game:
		game.free()
		game = null
	var app: Node = load("res://interfaces/main.tscn").instantiate()
	add_child(app)
	await frames(3)
	app.menu.show_campaign()
	var buttons: Array = app.menu._box.find_children("*", "Button", true, false)
	check(not buttons[0].disabled and buttons[1].disabled, "only the first mission is unlocked")
	app.menu.show_briefing("armistice")
	app.menu.start_mission.emit("armistice")
	await frames(20)
	check(app.game != null and app.game.director != null and app.spawn.visible, "mission starts at deployment")
	app.spawn._on_deploy()
	await frames(10)
	app.game.finish(0)
	await frames(5)
	check(app.debrief != null and Campaign.progress() == 1, "victory shows debrief and saves progress")
	var next: Button = app.debrief.find_children("*", "Button", true, false)[0]
	next.pressed.emit()
	await frames(20)
	check(app.game != null and app.game.config.mission == "signal", "Next mission starts mission 2")
	app.spawn._on_deploy()
	await frames(5)
	app.game.director._fail("test")
	await frames(5)
	check(app.debrief != null and Campaign.progress() == 1, "failure does not advance progress")
	app.show_menu()
	await frames(3)
	app.menu.show_campaign()
	buttons = app.menu._box.find_children("*", "Button", true, false)
	check(not buttons[1].disabled and buttons[2].disabled, "mission 2 unlocked, mission 3 still locked")
	app.queue_free()
	await frames(2)
	DirAccess.remove_absolute(Campaign.save_path)

func test_ragdoll_and_wrecks() -> void:
	await new_game({"bots": 2, "spectate": true, "keep_wrecks": true})
	var u := game.units[0]
	u.brain = null
	game.units[1].brain = null
	game.deploy(u, game.posts[0], DB.factions.kpa.classes[0])
	await frames(10)
	var from := u.global_position
	game.explode(from + Vector3(1.5, 0.3, 0), 6.0, 500.0, null, 1)
	check(not u.alive and u.model.ragdoll != null, "a killed soldier goes ragdoll")
	await frames(180)
	var r := u.model.ragdoll
	var floor_y := game.map.height_at(from.x, from.z)
	check(Array(r.pos).all(func(p): return p.is_finite() and p.y >= floor_y - 0.2 and p.distance_to(from) < 15.0), "ragdoll stays finite, above ground and near")
	check(r.pos[Ragdoll.P.HEAD].y < floor_y + 0.8 and r.pos[Ragdoll.P.CHEST].y < floor_y + 0.8, "body comes to rest lying down")
	check(r.pos[Ragdoll.P.CHEST].x < from.x - 0.5, "the blast throws the body away from it")
	var worst := 0.0
	for i in Ragdoll.LINKS.size():
		worst = maxf(worst, absf(r.pos[Ragdoll.LINKS[i][0]].distance_to(r.pos[Ragdoll.LINKS[i][1]]) - r.rest[i]))
	check(worst < 0.12, "limbs keep their length (worst %.2f m)" % worst)
	game.deploy(u, game.posts[0], DB.factions.kpa.classes[0])
	await frames(5)
	check(u.model.ragdoll == null and u.model.skeleton.get_bone_global_pose(SoldierModel.B.HEAD).origin.y > 1.3, "respawned soldier stands again")
	for fid in DB.factions:
		var v := game.spawn_target("tank", Vector3(30, 0.0, -60))
		v.faction_id = fid
		var built := Vehicle.new()
		built.game = game
		game.add_child(built)
		built.setup("tank", fid, 0)
		var box := AABB()
		for n in built.find_children("*", "MeshInstance3D", true, false):
			if n != built._shadow:
				box = box.merge((n as MeshInstance3D).mesh.get_aabb())
		check(box.size.z > 4.5 and box.size.x > 2.5, fid + " tank has a model")
		built.queue_free()
		v.destroy(null)
	# soldiers differ in face and height; shots kick and reloads animate
	var looks := {}
	var meshes := {}
	for n in 4:
		var model := SoldierModel.new()
		game.add_child(model)
		model.setup("kpa", DB.factions.kpa.colors, "steel", "rifleman", "kpa", n)
		var near := model.skeleton.get_child(0) as MeshInstance3D
		var painted := near.material_override as ShaderMaterial
		var face := str(painted.get_shader_parameter("face_offset")) if painted else ""
		looks["%s %s" % [face, str(model.scale)]] = true
		meshes[near.mesh] = true
		model.free()
	check(looks.size() == 4, "four soldier variants")
	check(meshes.size() == 1, "variants share one mesh")
	if not u.alive:
		game.deploy(u, game.posts[0], DB.factions.kpa.classes[0])
	u.is_player = true
	u.move = Vector3.ZERO
	await frames(5)
	u.try_fire()
	check(u.model.recoil > 0.5, "firing kicks the weapon")
	u.weapon().mag = 0
	u.start_reload()
	await frames(30)
	check(u.model.reload > 0.0 and u.model.reload < 1.0, "reloading is animated")
	# each faction's craft is its own design, and fits its collision box
	for kind in ["tank", "walker", "hover", "saucer"]:
		var shapes := {}
		for fid in DB.factions:
			var built := Vehicle.new()
			built.game = game
			game.add_child(built)
			built.setup(kind, fid, 0)
			var box := AABB()
			var count := 0
			for n in built.find_children("*", "MeshInstance3D", true, false):
				if n == built._shadow:
					continue
				var mi := n as MeshInstance3D
				var rel: Transform3D = built.global_transform.affine_inverse() * mi.global_transform
				box = box.merge(rel * mi.mesh.get_aabb())
				count += mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size()
			shapes["%d %s" % [count, str(box.size.snapped(Vector3.ONE * 0.1))]] = true
			var s: Array = built.def.size
			check(box.size.x > float(s[0]) * 0.6 and box.size.x < float(s[0]) * 1.7 and box.size.z < float(s[2]) * 1.9 and box.end.y < float(s[1]) + 2.2 and box.position.y > -0.6,
				"%s %s model is in proportion %s" % [fid, kind, str(box)])
			built.free()
		check(shapes.size() == DB.factions.size(), "five distinct %s designs" % kind)
	var wrecks := game.get_children().filter(func(n): return n is Wreck)
	check(wrecks.size() >= 5 and wrecks[0].get_child_count() > 0, "destroyed vehicles leave wrecks")
	await frames(int(Wreck.LIFE * 60) + 60)
	check(game.get_children().filter(func(n): return n is Wreck).is_empty(), "wrecks are cleared away")

func ray_blocked(from: Vector3, to: Vector3) -> Object:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	var hit := game.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.collider if hit else null

func test_destruction() -> void:
	for id in DB.maps:
		await new_game({"map": id, "bots": 0, "spectate": true})
		check(game.map.structures.size() > 10, id + " has destructible structures")
		for s in game.map.structures.duplicate():
			s.destroy(null)
		await frames(5)
		check(game.map.structures.all(func(s): return s.destroyed), id + ": everything destructible can fall")
		for p in game.posts:
			check(not game.map.nav.is_blocked(p.position + Vector3(3, 0, 3)), "%s: %s stays open after ruin" % [id, p.post_name])
	await new_game({"bots": 2, "spectate": true})
	var wall: Structure = game.map.structures.filter(func(s): return s.kind == "wall")[0]
	var c := wall.bounds.get_center()
	var from := c + Vector3(0, 0, -5)
	var to := c + Vector3(0, 0, 5)
	check(ray_blocked(from, to) == wall, "a wall stops shots")
	check(game.map.nav.is_blocked(c), "a wall blocks the way")
	var u := game.units[0]
	u.brain = null
	game.units[1].brain = null
	game.deploy(u, game.posts[0], DB.factions.kpa.classes[0])
	var start := wall.health
	for i in 10:
		game.projectiles.fire(u, from, Vector3(0, 0, 1), DB.weapons.rifle)
		await frames(6)
	check(wall.health < start and wall.health > start * 0.9, "rifle fire barely marks a wall")
	for i in 4:
		game.explode(c + Vector3(0, 0, -1.2), 5.5, 160.0, null, 0)
	await frames(5)
	check(wall.destroyed, "tank shells bring a wall down")
	check(ray_blocked(Vector3(c.x, c.y + 0.4, c.z - 5), Vector3(c.x, c.y + 0.4, c.z + 5)) != wall, "the rubble lets shots through")
	check(not game.map.nav.is_blocked(c), "the breach can be walked through")
	var drums: Array = game.map.structures.filter(func(s): return s.kind == "barrels")
	var drum: Structure = drums[0]
	var foe := game.units[1]
	game.deploy(foe, game.posts[4], DB.factions.rok.classes[0])
	foe.global_position = drum.bounds.get_center() + Vector3(2.5, 0, 0)
	var hp := foe.health
	drum.take_damage(100, u)
	await frames(5)
	check(drum.destroyed and foe.health < hp, "barrels explode and hurt those nearby")

func test_tactics() -> void:
	await new_game({"bots": 16, "spectate": true})
	check(game.map.cover_points.size() > 100, "map has cover points")
	check(game.pace == Game.PACES.tactical, "tactical pace by default")
	var u := game.units[0]
	var foe := game.units[8]
	for x in game.units:
		if x != u and x != foe:
			x.brain = null
	var brain: BotBrain = u.brain
	foe.brain = null
	game._respawns.clear()
	game.deploy(u, game.posts[0], DB.factions.kpa.classes[0])
	game.deploy(foe, game.posts[4], DB.factions.rok.classes[0])
	u.brain = brain
	check(is_equal_approx(u.max_health, 100.0 * float(Game.PACES.tactical.health)), "tactical soldiers are tougher")
	# a threat beyond a sandbag wall: there is somewhere to hide from it
	var threat := Vector3(-20, 1.5, -20)
	var spot := game.map.find_cover(Vector3(-20, 0, -64), threat)
	check(spot != Vector3.INF, "cover is found near a position")
	if spot != Vector3.INF:
		check(ray_blocked(spot + Vector3(0, 0.8, 0), threat) != null, "cover hides a crouching soldier")
	u.global_position = Vector3(0, 0.1, -75)
	foe.global_position = Vector3(0, 0.1, -48)
	await frames(2)
	brain.target = null
	brain._notice(foe)
	brain.act(1.0 / 60.0)
	check(not u.fire, "a soldier takes a moment to react")
	var shots := 0
	for i in 600:
		brain.act(1.0 / 60.0)
		shots += 1 if u.fire else 0
	check(shots > 30 and shots < 330, "fire comes in bursts with pauses (%d of 600 ticks)" % shots)
	# followers
	await new_game({"bots": 12})
	var p := game.player
	game.deploy(p, game.posts[0], DB.factions.kpa.classes[0])
	await frames(30)
	var home := p.global_position
	for x in game.units:
		if x != p and x.team == 0 and x.alive:
			x.global_position = home + Vector3(randf_range(-8, 8), 0.2, randf_range(3, 10))
	game.command_squad()
	var mine := game.followers()
	check(mine.size() > 0 and mine.size() <= 4, "up to four troops answer the order")
	p.global_position = Vector3(0, 0.2, -62)
	p.health = 1e6
	for i in 600:
		p.health = 1e6
		await get_tree().physics_frame
	var alive := mine.filter(func(x): return is_instance_valid(x) and x.alive and x.brain.following)
	var close := alive.filter(func(x): return x.global_position.distance_to(p.global_position) < 14.0)
	check(alive.is_empty() or close.size() * 2 >= alive.size(), "followers keep up (%d of %d)" % [close.size(), alive.size()])
	game.command_squad()
	check(game.followers().is_empty(), "the order can be withdrawn")

## Drives the real application through menu, deployment, controls, pause and quit.
func test_player_input() -> void:
	if game:
		game.free()
		game = null
	var app: Node = load("res://interfaces/main.tscn").instantiate()
	add_child(app)
	await frames(3)
	app.start_battle({"bots": 2, "tickets": 100})
	var g: Game = app.game
	g.units[1].brain = null
	g._respawns.erase(g.units[1])
	await frames(20)
	check(app.spawn.visible, "deployment screen shown at start")
	app.spawn._on_deploy()
	await frames(10)
	var u: Soldier = g.player
	check(u.alive and not app.spawn.visible and app.pc.enabled, "DEPLOY puts the player in the battle")
	# open road, facing straight down it
	u.global_position = Vector3(0, 0.2, -75)
	app.pc.face(Vector3(0, 0, 1))
	await frames(5)
	var from := u.global_position
	await press("forward", 40)
	check(u.global_position.distance_to(from) > 2.0, "forward key moves the player")
	var mag: int = u.weapon().mag
	await press("fire", 30)
	check(u.weapon().mag < mag, "fire button shoots")
	await press("reload", 150)
	check(u.weapon().mag == mag, "reload key")
	await press("swap")
	check(u.weapon_index == 1, "swap key")
	await press("view")
	check(app.pc.first_person, "view key toggles first person")
	var nades := u.grenades
	await press("grenade")
	check(u.grenades == nades - 1, "grenade key")
	var y := u.global_position.y
	await press("jump", 8)
	check(u.global_position.y > y + 0.2, "jump key")
	await frames(60)
	var tank: Vehicle = g.vehicles.filter(func(v): return v.kind == "tank" and v.team == 0)[0]
	u.global_position = tank.global_position + Vector3(3.2, 0, 0)
	await frames(5)
	await press("use")
	check(u.vehicle == tank, "use key enters a vehicle")
	await press("seat")
	check(u.seat == 1, "seat key switches seat")
	await press("use")
	check(u.vehicle == null, "use key exits")
	app._toggle_pause()
	check(get_tree().paused, "pause")
	app._toggle_pause()
	u.take_damage(1e9, null)
	await frames(150)
	check(app.spawn.visible, "deployment screen returns after death")
	app.show_menu()
	await frames(3)
	check(app.game == null and app.menu != null, "abandon battle returns to menu")
	app.queue_free()

func bench() -> void:
	for n in [16, 32, 64, 128]:
		await new_game({"bots": n, "tickets": 10000, "spectate": true})
		await frames(600)
		var total := 0.0
		var worst := 0.0
		for i in 600:
			await get_tree().physics_frame
			var ms := Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
			total += ms
			worst = maxf(worst, ms)
		print("  %3d combatants: simulation %.2f ms/tick average, %.2f ms worst (budget 16.7)" % [n, total / 600.0, worst])
		checks += 1
