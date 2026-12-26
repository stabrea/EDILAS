extends SceneTree
## Exercise calendar jumps and the active clock on disposable journeys.
const Session := preload("res://core/session.gd")
const Archive := preload("res://core/archive.gd")
const Works := preload("res://craft/workshop.gd")
const Nutrition := preload("res://journey/nutrition.gd")
const Day := preload("res://journey/haven_day.gd")
const Clinic := preload("res://community/clinic.gd")
var game := Session.new()
var checks := 0
var failures := 0

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL clock ",label)

func order(batch:int)->void:
	var s:=game.s
	s.pos=Vector2(7,0)
	check(s.trade({},{"ore":batch*2,"wood":batch}),"chargeable ore and fuel")
	check(Works.make(s,"iron",batch,false,s.craft.serial),"start timed batch")

func short_sleep()->void:
	game.begin(1,1927,1)
	var s:=game.s
	order(1)
	var job:Dictionary=s.craft.jobs[Works.TOWN_FURNACE]
	s.hp=10.
	s.stamina=0.
	s.minute=419
	s.clock=.75
	s.flags.fullness_v1=5.
	Clinic.fallen(s)
	game.rest()
	check(s.day==1 and s.minute==420 and s.clock==0.,"wake on the bell without time left over")
	check(s.hp>10. and s.hp<11. and s.stamina>0. and s.stamina<100.,"a quarter minute cannot fully restore the player")
	check(Nutrition.level(s)<6.,"a short nap cannot replace a meal")
	check(Clinic.status(s)=="","keep the dawn clinic safety net")
	check(is_equal_approx(job.seconds,9.75),"charge exactly the remaining quarter minute")
	check(not s.craft.buffs.has("Sanctuary"),"no overnight bonus for a short nap")
	check(not s.messages.back().contains("fully rested"),"honest wake message")
	game.rest()
	check(s.day==2 and s.minute==420 and s.hp==s.max_hp and s.stamina==s.max_stamina,"choosing sleep at the bell reaches the next morning")
	check(Nutrition.level(s)==40. and s.craft.buffs.has("Sanctuary"),"full rest safety net")
	check(job.done and s.craft.finished==1,"furnace finishes overnight")

func night()->void:
	game.begin(1,1927,1)
	var s:=game.s
	order(2)
	s.hp=10.
	s.minute=1439
	s.clock=.25
	s.flags.fullness_v1=65.
	check(Nutrition.eat(s,"berry",false),"snack before sleep")
	check(s.trade({},{"trail_mix":1}) and Works.eat(s,"trail_mix",false),"meal before sleep")
	var food:=Nutrition.level(s)
	game.move_to("room","home",0,1,Day.BED)
	game.rest(true)
	check(s.day==2 and s.minute==420 and s.clock==0. and Day.active(s),"leisure wake after one midnight")
	check(s.hp==s.max_hp and Nutrition.level(s)==food,"overnight recovery keeps the meal")
	check(Nutrition.eat_phase(s)<0. and not s.craft.buffs.has("Vigor"),"meal animation and temporary effects end before morning")
	check(s.craft.jobs[Works.TOWN_FURNACE].done and s.craft.finished==1,"completed once before dawn")
	check(not Works.collect(s,Works.TOWN_FURNACE,false),"no remote collection at the bed")
	var db:=Archive.new("test_time_cost_%d"%OS.get_process_id(),true)
	check(db.write(s),"write synthetic morning "+db.error)
	var fresh:=db.read_slot(1)
	check(fresh!=null,"reread morning")
	if not fresh:return
	game.restore(fresh)
	game.move_to("field","",0,1,Vector2(7,0))
	var before:=fresh.count("iron")
	check(Works.collect(fresh,Works.TOWN_FURNACE,false) and fresh.count("iron")==before+4,"collect finished iron after loading")
	check(not Works.collect(fresh,Works.TOWN_FURNACE,false) and fresh.craft.finished==1,"no duplicate payout")

func journey()->void:
	game.begin(1,1927,1)
	var s:=game.s
	order(6)
	var job:Dictionary=s.craft.jobs[Works.TOWN_FURNACE]
	s.flags.fullness_v1=25.1
	s.battle.moving=true
	s.battle.aggro=true
	s.minute=1420
	s.clock=.625
	s.visited.town0=true
	game.warp("town0")
	check(not game.cross("skyline") and job.seconds==60. and s.minute==1420 and Nutrition.level(s)==25.1,"refused routes spend no time")
	s.battle.aggro=false
	check(game.cross("skyline"),"accepted crossing")
	check(s.day==2 and s.minute==0 and s.clock==.625,"trip across midnight preserves partial minute")
	check(is_equal_approx(job.seconds,40.) and s.elapsed==0.,"travel runs work once without faking rendered seconds")
	check(is_equal_approx(Nutrition.level(s),25.1-20./60.),"passenger cost independent of stale movement")
	game.leave()
	game.warp("town0")
	check(s.minute==30 and is_equal_approx(job.seconds,10.),"town warp runs another thirty minutes")
	check(is_equal_approx(Nutrition.level(s),25.1-50./60.),"both journeys counted once")
	check(s.messages.count("Hungry. Eat a snack or cook at the stove.")==1,"one low food alert")

func active_time()->void:
	game.begin(1,1927,1)
	var s:=game.s
	order(1)
	var job:Dictionary=s.craft.jobs[Works.TOWN_FURNACE]
	var minute:=s.minute
	s.clock=.5
	for i in 4:game.step(.25,{})
	check(s.minute==minute+1 and is_equal_approx(job.seconds,9.),"no second charge on a live clock boundary")
	check(is_equal_approx(Nutrition.level(s),100.-1./60.),"one second of idle hunger")
	var before:=Nutrition.level(s)
	for i in 10:game.craft.panel(s,"jobs")
	check(s.minute==minute+1 and is_equal_approx(job.seconds,9.) and Nutrition.level(s)==before,"inspecting the queue costs nothing")
	game.advance(10)
	check(Nutrition.level(s)==before,"scripted calendar jumps have no exertion")

func rest_quote()->void:
	var pages:=preload("res://ui/pages.gd").new()
	for row:Array in [[60,0.,1.0],[60,.25,359.75/360.],[240,0.,.5],[419,0.,1./360.],[1439,.99999999999999,1.]]:
		game.begin(1,1927,1)
		game.move_to("room","home",0,1,Day.BED)
		var s:=game.s
		s.minute=row[0]
		s.clock=row[1]
		s.hp=10.
		s.exposure=80.
		s.flags.eco.nerve=2.
		var menu:=pages.make(s,"rest")
		preload("res://journey/homelife.gd").decorate(s,menu)
		var fraction:float=row[2]
		check(menu.body.contains("07:00") and menu.body.contains("Full recovery" if fraction==1. else "Partial recovery"),"rest quote at "+str(s.minute))
		var start:=s.minute
		game.rest()
		check(s.minute==420 and s.day==1+int(start>=420) and s.clock==0.,"exact bell "+str(start))
		check(is_equal_approx(s.hp,10.+90.*fraction) and s.craft.buffs.has("Sanctuary")== (fraction==1.),"recovery matches quote "+str(start))
		if start==419:check(s.exposure==70. and s.flags.eco.nerve==6.,"one minute of shelter")

func shifts()->void:
	for difficulty in 3:
		game.begin(1,1927,difficulty)
		var s:=game.s
		order(7)
		game.move_to("room","skyline",0)
		s.minute=1430
		s.clock=.75
		var job:Dictionary=s.craft.jobs[Works.TOWN_FURNACE]
		game.spend_time(0,true)
		game.spend_time(-1,true)
		check(job.seconds==70. and s.minute==1430 and not s.flags.has("fullness_v1"),"invalid time ignored")
		game.spend_time(60,true)
		check(job.seconds==10. and s.minute==50 and s.day==2 and s.clock==.75,"one shift straddles midnight")
		check(is_equal_approx(Nutrition.level(s),100.-2.*Nutrition.DRAIN_SCALE[difficulty]),"indoor shift cost by difficulty")
		s.flags.fullness_v1=.01
		var health:=s.hp
		game.spend_time(60,true)
		check(Nutrition.level(s)==0. and s.hp==health and job.done,"empty food never takes health")

func midnight_batch()->void:
	for live:bool in [true,false]:
		for fraction:float in [0.,.125]:
			game.begin(1,1927,1)
			var s:=game.s
			game.move_to("room","tavern",0)
			s.pos=Vector2(game.world.lookup("brew").p)+Vector2.DOWN
			s.minute=1425
			s.clock=fraction
			check(Works.make(s,"ale",1,false,s.craft.serial),"queue at tavern")
			if live:
				for i in 60:game.step(.25,{})
			else:game.spend_time(15)
			var job:Dictionary=s.craft.jobs[Works.BAR]
			var output:String=job.output.keys()[0]
			var production_day:=1 if fraction==0. else 2
			check(job.done and s.day==2 and s.minute==0 and s.clock==fraction,"finished on correct minute")
			check(job.food_lots[output][0].until==production_day+Works.Food.SHELF,"same batch date live and skipped")

func hopper_line(g:Session)->void:
	g.begin(1,1927,1)
	var s:=g.s
	var line:=["chest","hopper","furnace","hopper","chest"]
	for i in line.size():
		var p:=Vector2i(i,7)
		s.blocks[p]=[line[i]]
		if line[i]=="hopper":
			s.craft.hoppers[p]=true
			s.craft.rot[p]=0
	s.craft.chests[Vector2i(0,7)]={"ore":12,"wood":6}
	s.craft.chests[Vector2i(4,7)]={}
	s.craft.pulse=.375
	s.craft.buffs.Sanctuary=preload("res://craft/home.gd").sanctuary(12)
	s.craft.buffs.Sanctuary.left=28.

func automation()->void:
	var frames:=Session.new()
	hopper_line(game)
	hopper_line(frames)
	for span:int in [1,8,2,2,34,45,400]:
		for i in span*4:frames.craft.tick(frames.s,.25)
		game.spend_time(span)
		var here:=game.s.craft
		var there:=frames.s.craft
		check(here.jobs==there.jobs and here.chests==there.chests and here.pulse==there.pulse,"line pulse and inventory "+str(span))
		check(here.mastery==there.mastery and game.s.mark.skills==frames.s.mark.skills,"same mastery and XP "+str(span))
	check(game.s.craft.finished==6 and game.s.craft.chests[Vector2i(4,7)].iron==12,"six batches reach storage")

	check(game.s.sounds.count("craft")==1,"one audible completion instead of a burst after a long jump")

func legacy_and_morning()->void:
	game.begin(1,1927,1,null,false)
	var s:=game.s
	s.flags.eco.erase("nerve")
	s.hp=10.
	game.rest()
	check(s.flags.eco.nerve==100. and s.hp==s.max_hp and Nutrition.level(s)==100.,"rest without optional flags")
	game.begin(1,1927,1)
	s=game.s
	order(1)
	s.flags.haven_day=s.day
	s.minute=719
	var job:Dictionary=s.craft.jobs[Works.TOWN_FURNACE]
	for i in 16:game.step(.25,{})
	check(s.minute==721 and job.seconds==6.,"one slow minute and one ordinary minute cost four live seconds")
	check(is_equal_approx(Nutrition.level(s),100.-4./60.),"no hunger loss from the clock speed change")
	s.hp=0.
	s.stamina=0.
	game.fall()
	check(s.hp==s.max_hp and s.stamina==s.max_stamina,"emergency return remains immediate")

func _initialize()->void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	short_sleep()
	night()
	journey()
	active_time()
	rest_quote()
	shifts()
	midnight_batch()
	automation()
	legacy_and_morning()
	print("Time cost ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
