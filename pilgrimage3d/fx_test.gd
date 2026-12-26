extends SceneTree
const State = preload("res://core/state.gd")
const Combat = preload("res://combat/combat.gd")
const Encounters = preload("res://combat/encounters.gd")
const Catalog = preload("res://combat/catalog.gd")
const FX = preload("res://combat/effects.gd")
const Visualization = preload("res://pilgrimage3d/combat_effects.gd")
var failures := 0
var checks := 0
var draws := 0
var effects := Visualization.new()
var canvas := Node2D.new()
var camera := Camera3D.new()
var s := State.new()

func _initialize() -> void:
	_run.call_deferred()

func _check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		printerr("FAIL combat visual ",label)
		failures += 1

func _labels() -> void:
	effects.overlay(canvas,s,camera)
	draws += 1

func _spells() -> void:
	var outlines := {}
	for school: String in ["healer","warden","vector","echo"]:
		var reach: float = {"healer":1.0,"warden":1.5,"vector":3.0,"echo":0.6}[school]
		var aim := Vector2(3,2) if school=="echo" else s.pos
		FX.add(s,"sorcery",s.pos,aim,FX.ICE,0.77,school,reach)
		var still := {}
		var poses := {}
		for i: int in 19:
			var age := float(i)/19.0
			s.battle.fx[0].time = 0.77*(1.0-age)
			var snapshot := var_to_bytes(s.battle)
			effects.sync(s,false)
			var mesh := effects._batch
			_check(mesh.get_surface_count()==1 and mesh.get_aabb().is_finite(),"finite spell batch")
			_check(effects._faces.size()<=96*3 and effects._points.size()==effects._tints.size(),"spell triangle budget")
			poses[hash(effects._points)] = true
			effects.sync(s,true)
			still[hash(effects._points)] = true
			_check(snapshot==var_to_bytes(s.battle),"spell display is read-only")
		outlines[hash(effects._points)] = true
		_check(still.size()==1 and poses.size()==19,"distinct normal and still poses")
		s.battle.fx.clear()
	_check(outlines.size()==4,"school shapes distinguishable without hue")
	FX.add(s,"sorcery",s.pos,s.pos,FX.SUN,0.77,"unknown",0.4)
	effects.sync(s,false)
	_check(effects._batch.get_surface_count()==0,"ignore unknown spell")
	s.battle.fx.clear()

func _run() -> void:
	root.add_child(effects)
	root.add_child(camera)
	root.add_child(canvas)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 12
	camera.position = Vector3(10,13,10)
	camera.look_at(Vector3.ZERO)
	canvas.draw.connect(_labels)
	Combat.new().start(s)
	effects.sync(s,false)
	_check(effects._batch.get_surface_count()==0,"empty room, no draws")
	_spells()
	s.battle.hurt=.12
	effects.sync(s,false)
	_check(effects._faces.size()==36,"six brief drops on unguarded injury")
	effects.sync(s,true)
	_check(effects._faces.is_empty(),"reduced effects remove injury drops")
	s.battle.hurt=0.
	var enemy := Encounters.create(s,"field/raid/3",Vector2(-2,-2),0,"Wild Wolf","Shielded")
	s.battle.mobs.append(enemy)
	enemy.tell = 0.5
	enemy.tell_total = 0.75
	enemy.target = Vector2.ZERO
	enemy.radius = 0.56
	enemy.line = true
	enemy.active = true
	enemy.hurt = 0.12
	enemy.bleed = 1.0
	enemy.wounds = 2
	enemy.spirit_count = 1
	enemy.chill = 0.5
	enemy.zones = [[Vector2(3,1),0.7]]
	s.battle.guard = true
	s.battle.immune = 0.1
	s.battle.echo = 3
	effects.sync(s,false)
	_check(effects._batch.get_surface_count()==1,"warnings, effects and shield batched")
	var box := effects._batch.get_aabb()
	_check(box.end.x>3.6 and box.position.x<(-2.4),"secondary zone and whole charge lane included")
	var warnings := effects._points.duplicate()
	FX.add(s,"sorcery",s.pos,s.pos,FX.ROOT,0.77,"healer",1.0)
	effects.sync(s,false)
	_check(effects._batch.get_surface_count()==1 and effects._points.slice(-warnings.size())==warnings,"hostile tells drawn after spell")
	var samples := PackedFloat32Array([0.0,0.18,0.55,0.92])
	for weapon: String in Catalog.WEAPONS.keys()+["spin"]:
		var ranged: bool = weapon in Catalog.RANGED or weapon in ["spear","whip"]
		var spec: Dictionary = Catalog.WEAPONS.get(weapon,Catalog.WEAPONS.sword)
		var tip: Vector2 = Vector2.RIGHT*spec.reach
		s.battle.fx.clear()
		FX.add(s,"bolt" if ranged else "arc",s.pos,tip,FX.SUN,0.18,weapon,spec.reach)
		FX.add(s,"spark",tip,tip,FX.ICE,0.23)
		FX.add(s,"burst",tip,tip,FX.ROOT,0.3,"",1.3)
		FX.text(s,tip,"21!",FX.SUN)
		FX.text(s,tip,"Echo · Heavy ready",FX.ICE)
		FX.salvage(s,tip,"+1 herb",false)
		var still := 0
		var motion := {}
		for age: float in samples:
			for f: Dictionary in s.battle.fx:
				f.time = (1.0-age)*f.life
			var before := var_to_bytes(s.battle)
			effects.sync(s,false)
			_check(effects._batch.get_surface_count()==1 and effects._batch.get_aabb().is_finite(),weapon+" finite geometry")
			motion[hash(effects._points)] = true
			effects.sync(s,true)
			if age==0.0:
				still = hash(effects._points)
			_check(still==hash(effects._points),weapon+" reduced geometry stays still")
			_check(before == var_to_bytes(s.battle),weapon+" view leaves battle intact")
		_check(motion.size()==samples.size(),weapon+" changing geometry with normal effects")
		canvas.queue_redraw()
		await process_frame
	_check(draws>0,"draw overlay callback")
	Combat.new().enter(s)
	effects.sync(s,false)
	_check(effects._batch.get_surface_count()==0,"no damage trails in new scene")
	effects.queue_free()
	canvas.queue_free()
	camera.queue_free()
	await process_frame
	print("3D combat FX ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
