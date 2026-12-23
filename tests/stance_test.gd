extends SceneTree
## Actions through the same combat ticks and rig used by exploration.
const Stance = preload("res://journey/stance.gd")
const Session = preload("res://core/session.gd")
const Field = preload("res://view/field.gd")
const Cast = preload("res://pilgrimage3d/ensemble.gd")
const Encounters = preload("res://combat/encounters.gd")
const Swimming = preload("res://journey/swimming.gd")
const DT := 1.0/60
var checks := 0
var failures := 0
var game := Session.new()
var field := Field.new()
var cast := Cast.new()

func check(ok: bool, why: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		if failures<16: printerr("FAIL stance ",why)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	root.add_child(cast)
	root.add_child(field)
	game.begin(1,1927,1)
	field._world=game.world
	var s:=game.s
	var hero:=cast.hero
	var rod:=field.angling
	cast._dt=DT
	cast._pilgrim(s,{},false,rod)
	var natural:=hero._head.global_position
	var lowest:=Vector3(8,8,8)
	var highest:=Vector3(-8,-8,-8)
	for mode:String in ["crouch","prone","stand"]:
		check(Stance.choose(s,mode),"enter "+mode)
		for i:int in 90:
			s.elapsed+=DT
			s.battle.moving=i>=30
			Stance.step(s,DT,{"move":Vector2.UP})
			cast._pilgrim(s,{},false,rod)
			check(hero._head.global_transform.is_finite() and hero._hands[0].global_transform.is_finite(),"poses finite")
			for leg in 2:
				check(hero._knees[leg].global_position.y>0 and hero._feet[leg].global_position.y>0.07,"joint stays above ground "+mode+" "+str(i))
			if i==28:
				match mode:
					"stand":
						check(hero._weapon.visible and absf(hero._head.global_position.y-natural.y)<0.03,"return upright")
					"crouch":
						check(hero._head.global_position.y<1.35 and hero._head.global_position.y>0.66,"crouch silhouette")
					"prone":
						check(not hero._weapon.visible and hero._head.global_position.y<0.6,"chest down")
			if mode=="prone" and i>30:
				for j in 2:
					var heights := Vector3(hero._hands[j].global_position.y,hero._knees[j].global_position.y,hero._feet[j].global_position.y)
					lowest=lowest.min(heights)
					highest=highest.max(heights)
	print("Prone hands, knees and ankles ",lowest, " to ",highest)
	check(lowest.x>0.0 and lowest.y>0.0 and lowest.z>0.0,"joint depth")
	check(Stance.choose(s,"jump") and s.stamina==92,"pay once")
	check(not Stance.choose(s,"jump") and s.stamina==92,"no double jump")
	s.battle.moving=false
	var peak:=0.0
	for i in 42:
		Stance.step(s,DT,{})
		s.elapsed+=DT
		cast._pilgrim(s,{},false,rod)
		peak=maxf(peak,hero._root.global_position.y)
		check(hero.position.y==0,"contact shadow remains on floor")
		for j in 2:
			check(hero._feet[j].global_position.y>0.094,"launch and landing feet stay planted")
	check(peak>1.50 and peak<1.7,"jump crest")
	check(Stance.current(s)=="stand","landing")
	check(Stance.choose(s,"prone"),"prone")
	cast._pilgrim(s,{},true,rod)
	check(hero._head.global_position.y<0.6,"quiet snaps to pose")
	Stance.step(s,DT,{"attack":true})
	check(Stance.current(s)=="stand","attack cancels prone")
	s.stamina=7.9
	check(not Stance.choose(s,"jump") and not Stance.choose(s,"sprint") and s.stamina==7.9,"low stamina safe")
	s.stamina=100
	check(Stance.choose(s,"sprint"),"sprint ready")
	for i in 60: Stance.step(s,DT,{})
	check(s.stamina==100,"stopped sprint free")
	for i in 60: Stance.step(s,DT,{"move":Vector2.DOWN})
	check(absf(s.stamina-87.0)<0.01,"bounded sprint drain")
	for i in 500: Stance.step(s,DT,{"move":Vector2.DOWN})
	check(s.stamina>=0 and Stance.current(s)=="stand","no overdraft")
	s.stamina=100
	Stance.choose(s,"prone")
	s.mode="arena"
	check(Stance.current(s)=="stand" and not Stance.choose(s,"jump"),"no stance in a duel")
	s.mode="field"
	s.pos=Vector2(4,6)
	check(not Stance.choose(s,"jump") and not Stance.choose(s,"prone"),"water blocks posture")
	s.pos=Vector2.ZERO
	check(not Stance.choose(s,"unknown"),"unknown ignored")
	integration()
	stealth()
	cast.free()
	field.free()
	print("Stances ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)

func integration() -> void:
	for mode:String in ["jump","sprint","crouch","prone","stand"]:
		game.begin(1,1927,1)
		var s:=game.s
		check(Stance.choose(s,mode),"choose "+mode)
		var rate:=Stance.pace(s)
		for i in 10: game.step(DT,{"move":Vector2.UP})
		check(absf(s.pos.y+4.10*DT*10*rate)<0.01,"speed "+mode+" "+str(s.pos))
		s.pos=Vector2(-8,4)
		for i in 30: game.step(DT,{"move":Vector2.LEFT})
		check(s.pos.x> -8.29,"tree remains solid "+mode)
		Stance.reset(s)
		s.pos=Vector2(4,5)
		check(Stance.choose(s,mode),"shore "+mode)
		for i in 35: game.step(DT,{"move":Vector2.DOWN})
		check(Swimming.active(s) and Stance.current(s)=="stand","swimming clears "+mode)
	game.begin(1,1927,1)
	var s:=game.s
	Stance.choose(s,"prone")
	game.enter("home")
	check(Stance.current(s)=="stand","room reset")

func stealth() -> void:
	game.begin(1,1927,1)
	var s:=game.s
	# Test first detection on a known open stretch without Haven's ward.
	s.mode="dungeon"
	s.place="dungeon0"
	s.block_fn=func(_p:Vector2i)->bool: return false
	var foe:=Encounters.create(s,"stealth-1",Vector2(4,0),0,"Green Slime")
	Stance.choose(s,"crouch")
	Encounters._think(s,foe,DT,true,1.0)
	check(not foe.active,"crouch delays first detection")
	foe.p=Vector2(3,0)
	Stance.choose(s,"prone")
	Encounters._think(s,foe,DT,true,1.0)
	check(not foe.active,"crawl quieter than crouch")
	Stance.choose(s,"stand")
	Encounters._think(s,foe,DT,true,1.0)
	check(foe.active,"stand restores detection")
	Stance.choose(s,"prone")
	Encounters._think(s,foe,DT,true,1.0)
	check(foe.active,"no erasing active threat")
	var titan:=Encounters.create(s,"stealth-2",Vector2(4,0),1,"The Hollow")
	Encounters._think(s,titan,DT,true,1.0)
	check(titan.active,"titan ignores stealth")
	game.begin(2,321,0)
	s=game.s
	check(Stance.current(s)=="stand","no posture leak across slots")
	for action:String in ["guard","attack","dodge","imprint","heavy"]:
		game.begin(1,1927,1)
		s=game.s
		Stance.choose(s,"sprint")
		game.step(DT,{action:true})
		check(Stance.current(s)=="stand","input cancels sprint "+action)
	game.begin(1,1927,1)
	s=game.s
	Stance.choose(s,"jump")
	game.fight("marcus",true)
	check(not s.has_meta(Stance.KEY) and s.mode=="arena","duel resets movement")
