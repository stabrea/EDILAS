extends SceneTree
## Exercise the same timed interaction used by both pointer and Use.
const Session = preload("res://core/session.gd")
const Archive = preload("res://core/archive.gd")
const Terrain = preload("res://world/terrain.gd")
const Nodes = preload("res://journey/nodes.gd")
const Timber = preload("res://journey/timber.gd")
const Gear = preload("res://craft/gear.gd")
const TREE := Vector2i(-9,4)
const TARGET := {"id":"tree","kind":"resource","p":TREE}
var checks := 0
var errors := 0

func check(ok: bool, detail: String) -> void:
	checks += 1
	if not ok:
		printerr("FAIL timber ",detail)
		errors += 1

func _initialize() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	var run := Session.new()
	run.begin(1,1927,1)
	var s := run.s
	s.pos = Vector2(TREE+Vector2i.RIGHT)
	var cut := run.eco.timber
	var wood := s.count("wood")
	var expected := int(Nodes.harvest(s,TREE,"tree").wood)
	var stamina := s.stamina
	check(s.blocked(TREE),"standing trunk collision")
	check(run.candidates().any(func(q: Dictionary) -> bool: return q.p == TREE and q.id == "tree"),"Use can target trunk")
	cut.use(run,TARGET)
	cut.step(run,0.39)
	check(Timber.frame_for(s).get("hits",-1) == 0 and s.count("wood") == wood,"windup does not award")
	cut.use(run,TARGET)
	cut.step(run,0.02)
	var frame := Timber.frame_for(s)
	check(frame.get("hits",0)==1 and frame.needed==2 and frame.impact>0.8,"first hit event, duplicate input ignored")
	check(s.facing==Vector2.LEFT and frame.get("direction")==Vector2.LEFT,"face tree")
	check(s.sounds.count("chop")==1 and s.stamina==stamina and s.blocked(TREE),"first hit feedback without debit")
	var archive := Archive.new("test_timber_"+str(OS.get_process_id()),true)
	check(archive.write(s),"mid-action save")
	var restored := archive.read_slot(1)
	check(restored and Timber.frame_for(restored).is_empty() and restored.count("wood")==wood,"no ghost harvest after reload")
	cut.step(run,0.72)
	check(s.stamina==stamina-8 and s.count("wood")==wood+expected,"ordinary haul and stamina exactly once")
	check(not s.blocked(TREE) and run.eco.depleted(s,TREE),"fall and collision synchronized")
	check(Timber.frame_for(s).get("cut",false) and Timber.frame_for(s).progress==1.0 and s.sounds.count("chop")==2,"final impact")
	cut.step(run,0.4)
	check(Timber.frame_for(s).get("fall",0.0)>0.5 and not Timber.frame_for(s).chopping,"fall outlasts backswing")
	cut.step(run,0.4)
	check(Timber.frame_for(s).is_empty(),"transient data cleaned")
	cut.use(run,TARGET)
	cut.step(run,2.0)
	check(s.count("wood")==wood+expected,"depleted trunk cannot be claimed again")
	check(archive.write(s),"save depleted node")
	var logged := archive.read_slot(1)
	check(logged and Nodes.depleted(logged,TREE) and logged.count("wood")==wood+expected,"record preserves depleted node and loot")
	run.advance(1440*3)
	check(s.blocked(TREE) and not Nodes.depleted(s,TREE),"regrowth")
	for kind: String in ["move","combat","switch","transition","low stamina","blocked"]:
		run.begin(1,1927,1)
		s = run.s
		s.pos = Vector2(TREE+Vector2i.RIGHT)
		if kind == "blocked":
			s.pos += Vector2.RIGHT
			s.block_fn = func(p: Vector2i) -> bool: return p == TREE+Vector2i.RIGHT
		cut.use(run,TARGET)
		cut.step(run,0.42)
		match kind:
			"move": s.pos += Vector2.DOWN
			"combat": s.battle.swing = 0.3
			"switch": s.weapon = "axe"
			"transition": run.move_to("room","home",0)
			"low stamina": s.stamina = 0
		cut.step(run,0.80)
		check(Timber.frame_for(s).is_empty() and s.count("wood")==wood and s.depleted.is_empty(),"cancel on "+kind)
	run.begin(1,1927,1)
	s = run.s
	s.pos = Vector2(TREE+Vector2i.RIGHT)
	check(s.trade({},{"axe":1}) and Gear.select_weapon(s,"axe"),"equip axe")
	cut.use(run,TARGET)
	cut.step(run,0.33)
	check(Timber.frame_for(s).get("needed",0)==1 and s.count("wood")==wood+expected,"equipped axe takes one swing")
	run.begin(1,1927,1)
	s = run.s
	s.pos = Vector2(TREE+Vector2i.RIGHT)
	for i: int in 36:
		s.bag[str(i)] = 1
	cut.use(run,TARGET)
	check(Timber.frame_for(s).is_empty() and s.blocked(TREE) and s.stamina==stamina,"full pack refuses before chopping")
	run.begin(1,1927,1)
	s = run.s
	s.pos = Vector2(TREE+Vector2i.RIGHT)
	cut.use(run,TARGET)
	for tick: int in 120:
		run.step(1.0/60.0,{})
		cut.step(run,1.0/60.0)
	check(s.count("wood")==wood+expected and s.sounds.count("chop")==2,"both contact events through 120 live physics steps")
	check(Timber.frame_for(s).is_empty() and not s.blocked(TREE),"fallen trunk walkable after final event")
	run.begin(1,1927,1)
	s = run.s
	s.pos = Vector2(TREE+Vector2i.RIGHT)
	cut.use(run,TARGET)
	cut.step(run,0.5)
	for i: int in 36:
		s.bag[str(i)] = 1
	cut.step(run,0.65)
	check(s.count("wood")==wood and s.stamina==stamina and s.blocked(TREE),"pack filled during backswing prevents debit")
	var seed_maps := {}
	for seed_value: int in [1,42,1927,73412,1579950320]:
		var land := Terrain.new(seed_value)
		var twin := Terrain.new(seed_value)
		var fingerprints := PackedStringArray()
		var same := true
		for x: int in range(-36,-16):
			for y: int in range(-50,-30):
				var p := Vector2i(x,y)
				var tile := land.tile(p)
				fingerprints.append(tile.ground+"/"+tile.object)
				if tile!=twin.tile(p):
					same=false
		seed_maps[hash(fingerprints)] = true
		check(same and land.tile(TREE).object=="tree","deterministic wilderness, reachable timberline")
	check(seed_maps.size()==5,"all five wilderness fingerprints differ")
	print("Timber ",checks," checks, ",errors," failures, ",seed_maps.size()," unique wilderness samples")
	quit(1 if errors else 0)
