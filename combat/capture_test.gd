extends SceneTree
## Scripted domain commands through the real dungeon renderer.
## No input interception, live saves, debug damage, forced loot or teleport.
const State = preload("res://core/state.gd")
const World = preload("res://world/world.gd")
const Craft = preload("res://craft/craft.gd")
const Combat = preload("res://combat/combat.gd")
const Actors = preload("res://actors/actors.gd")
const Field = preload("res://view/field.gd")
const Mark = preload("res://mark/mark.gd")
const DT := 1.0/60.0

var game := Combat.new()
var world := World.new()
var craft := Craft.new()
var mark := Mark.new()
var view := Field.new()
var actors := Actors.new()
var s := State.new()
var captures := false
var logbook := PackedStringArray()
var failed := false

func _initialize() -> void:
	captures = "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless"
	call_deferred("_go")

func _go() -> void:
	root.add_child(view)
	view.bind(world,actors,game,craft)
	s.mode = "dungeon"
	s.place = "dungeon0"
	world.configure(s)
	s.pos = world.spawn()
	s.block_fn = func(cell: Vector2i) -> bool: return world.tile(cell).solid
	s.tile_fn = world.tile
	s.trade_fn = craft.trade
	s.award_fn = mark.award
	s.mod_fn = mark.bonus
	craft.start(s)
	mark.start(s)
	game.start(s)
	var points := world.combat_spawns(Vector2i(s.pos))
	var seen := {}
	var was_hit := false
	var killed_frame := -1
	for tick in 500:
		var command := {}
		if s.pos.distance_to(Vector2(points[0])) > 3.0 and not seen.has("tell"):
			command.move = Vector2.RIGHT
		if was_hit and not seen.has("swing") and s.battle.hurt <= 0:
			command.attack = true
		s.elapsed += DT
		game.tick(s,DT,points,command)
		view.refresh(s,{}, "",Vector2i.ZERO,true,false)
		if captures:
			await RenderingServer.frame_post_draw
		var stage := ""
		var hostile: Dictionary = s.battle.mobs.front()
		if hostile.tell > 0.2 and hostile.tell < 0.4:
			stage = "tell"
		if s.hp < s.max_hp and s.battle.hurt > 0:
			stage = "hurt"
			was_hit = true
		if s.battle.windup > 0:
			stage = "swing"
		if s.battle.kills > 0 and killed_frame < 0:
			killed_frame = tick
		if tick == killed_frame + 4 and killed_frame > 0:
			stage = "salvage"
		if stage != "" and not seen.has(stage):
			seen[stage] = tick
			var line := "%d %s pos=%s HP=%d stamina=%d kills=%d XP=%d herb=%d gold=%d" % [tick,stage,s.pos,s.hp,s.stamina,s.battle.kills,s.xp,s.count("herb"),s.gold]
			print(line)
			logbook.append(line)
			if captures:
				var file := "res://combat/proof/" + stage + ".png"
				if root.get_texture().get_image().save_png(file) != OK:
					failed = true
		if tick > killed_frame + 20 and killed_frame > 0:
			break
	if seen.size() != 4 or s.battle.kills != 1 or s.gold != 92 or s.xp != 10 or s.count("herb") != 4 or s.hp != 92:
		failed = true
	if captures:
		var out := FileAccess.open("res://combat/proof/replay.txt", FileAccess.WRITE)
		out.store_string("\n".join(logbook)+"\n")
	print("Mine encounter capture=",captures," failed=",failed)
	quit(int(failed))
