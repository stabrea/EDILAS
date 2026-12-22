extends SceneTree
## Paint every real contact, including delayed effects and disabled motion,
## without advancing hero state from a drawing callback.
const State = preload("res://core/state.gd")
const Combat = preload("res://combat/combat.gd")
const Catalog = preload("res://combat/catalog.gd")
const Encounters = preload("res://combat/encounters.gd")
const Field = preload("res://view/field.gd")
const World = preload("res://world/world.gd")
const Actors = preload("res://actors/actors.gd")
const Craft = preload("res://craft/craft.gd")

var globe := World.new()
var field := Field.new()
var gear := Craft.new()
var actors := Actors.new()
var game := Combat.new()
var checks := 0
var failures := 0
var captures := false

func _initialize() -> void:
	captures = "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless"
	call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr(message)

func _run() -> void:
	root.add_child(field)
	field.bind(globe,actors,game,gear)
	for id: String in Catalog.WEAPONS:
		var s := State.new()
		s.mode = "dungeon"
		s.place = "dungeon5"
		s.region = 5
		globe.configure(s)
		s.pos = globe.spawn()
		s.tile_fn = globe.tile
		s.block_fn = func(p: Vector2i) -> bool: return globe.tile(p).solid
		gear.start(s)
		game.start(s)
		s.bag[id] = 1
		s.weapon = id
		s.mark.mastery = {id:5}
		var mob := Encounters.create(s,id,s.pos+Vector2.RIGHT,5,"Echo Copy")
		mob.active = true
		s.battle.mobs.append(mob)
		for tick in ceili(float(Catalog.WEAPONS[id].windup)*60)+3:
			s.elapsed += 1.0/60.0
			game.tick(s,1.0/60.0,[],{"attack":tick==0,"aim":Vector2.RIGHT})
		_check(mob.hp < mob.max_hp,id+" hit")
		for quiet in [false, true]:
			s.flags.reduced = quiet
			var before := var_to_bytes(s.battle)
			field.refresh(s,{},"",Vector2i.ZERO,true,quiet)
			await process_frame
			await process_frame
			_check(var_to_bytes(s.battle) == before,id+" changed during draw")
			if captures and not quiet and id in ["totem","claws","whip"]:
				_check(root.get_texture().get_image().save_png("res://combat/proof/"+id+".png")==OK,"write "+id)
	print("Field weapon style checks=",checks," failures=",failures)
	quit(int(failures>0))
