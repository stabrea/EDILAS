extends SceneTree
const Game=preload("res://main.gd")
const Day=preload("res://journey/haven_day.gd")
const Sun=preload("res://journey/pressure.gd")
var bad:=0
var count:=0
var g:=Game.new()

func _initialize()->void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):quit(2);return
	call_deferred("run")

func ok(valid:bool,label:String)->void:
	count+=1
	if not valid:
		bad+=1
		if bad<=8:printerr("FAIL dawn ",label)

func pass_time(n:int)->void:
	for i in n:
		g.session.step(1./30.,{})
		g._render(1./30.)
		var model:Node3D=g.field._scene._cast.hero
		ok(model._head.global_transform.is_finite(),"head")
		ok(model._root.global_transform.is_finite(),"pelvis")

func run()->void:
	g.testing=true
	g.touch_platform=true
	root.add_child(g)
	g.set_process(false)
	g.set_physics_process(false)
	g.field.use_3d=true
	await process_frame
	for seed_id in range(1927,1938):print("Forecast ",seed_id," ",Sun.forecast(seed_id,2))
	g.session.begin(1,1927,1)
	g._activate()
	var s:=g.s
	g.session.move_to("room","home",0,1,Day.BED)
	g._render(.02)
	g._open("root:rest")
	ok(g.folio.rows.any(func(row:Button):return row.get_meta("id")=="do:daybreak"),"morning option")
	g._select("do:daybreak")
	ok(Day.active(s) and s.minute==420 and s.day==2 and not g.paused(),"wake")
	pass_time(50)
	var bed:=g.session.world.lookup("bed")
	ok(g.session.interact(bed)=="","cannot sleep twice while getting up")
	g._pick_near(g.field.project(bed.p)-Vector2(0,28),false)
	ok(not g.paused(),"world tap cannot re-open bed")
	s.flags.fullness_v1=60.
	var berries:=s.count("berry")
	g._action("eat_quick")
	ok(s.count("berry")==berries,"no quick bite during wake")
	ok(not g.field._scene._cast.hero._weapon.visible,"no weapon")
	pass_time(161)
	ok(g.target.id=="put_on","wardrobe")
	g._action("interact")
	pass_time(185)
	ok(s.flags.put_on and not Day.linen(s),"clothes")
	s.pos=Vector2(4.32,-2)
	g._target()
	ok(g.target.id=="soup","breakfast at stove")
	var carrots:=s.count("carrot")
	s.trade({},{"stew@3":1})
	s.battle.roll=.18
	ok(Day.task(s).is_empty(),"no mid-roll cooking")
	s.battle.roll=0.
	s.battle.dodge_buffer=.15
	s.battle.attack_buffer=.2
	g._action("interact")
	g._action("interact")
	ok(g.session.interact(g.session.world.lookup("stove"))=="","no second recipe while stirring")
	var issued:=str(s.flags.get("morning_bowl",""))
	ok(not issued.is_empty(),"cooking remembers its result")
	var servings:=s.count(issued)
	g._open("craft:bag")
	g._select("eat:"+issued)
	ok(s.count(issued)==servings and not g.paused(),"pack cannot eat a simmering meal")
	pass_time(376)
	ok(s.pos.distance_to(Day.RANGE_TOP)<.015,"cooking position")
	ok(s.count("carrot")==carrots-1 and not Day._stew(s).is_empty(),"one batch")
	s.pos=Vector2(2,1)
	g._target()
	ok(g.target.id=="bowl","eat by table")
	g._action("interact")
	pass_time(68)
	ok(s.flags.get("morning_meal",false) and s.count("stew@3")==1 and s.count(s.flags.morning_bowl)==0,"consume fresh serving before packed reserve")
	ok(s.battle.swing<=0. and s.battle.roll<=0.,"no queued combat during cooking")
	ok(Day._stew(s).is_empty(),"no fallback to a saved reserve")
	ok(g.save(false),"save")
	var restored:=g.archive.read_slot(1)
	ok(restored!=null and Day.active(restored) and restored.flags.morning_meal,"restore")
	s.social.bonds["vendor_5"]=320
	ok(preload("res://story/endings.gd")._loved(s)=="Aven","the letter uses the merchant's name")
	g.session.move_to("dungeon","dungeon0",0)
	var minute_before:=s.minute
	for i in 31:g.session.step(1./30.,{})
	ok(s.minute==minute_before+1,"no slowing hazard timers in dungeons")
	g.session.advance(1440)
	ok(not Day.active(s),"expires next day")
	await g.music.shutdown()
	g.queue_free()
	await process_frame
	print("Daybreak ",count," checks, ",bad," failures")
	quit(int(bad>0))
