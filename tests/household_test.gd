extends SceneTree
## Only synthetic records, with the real proposal, vows and calendar.
const Session=preload("res://core/session.gd")
const Archive=preload("res://core/archive.gd")
const Family=preload("res://community/household.gd")
const Scene=preload("res://pilgrimage3d/household.gd")
const Ensemble=preload("res://pilgrimage3d/ensemble.gd")
const Voices=preload("res://community/voices.gd")
var game:=Session.new()
var family:=game.household
var failures:=0
var tests:=0

func _initialize()->void:
	run.call_deferred()

func check(ok: bool,msg: String)->void:
	tests+=1
	if not ok:
		failures+=1
		printerr("FAIL household ",msg)

func choice(prefix: String,page: String="home")->String:
	for item: Dictionary in family.panel(game.s,page).rows:
		if item.id.begins_with(prefix+":"):
			return item.id
	return ""

func press(prefix: String,page: String="home")->String:
	var id:=choice(prefix,page)
	check(id!="" and family.act(game.s,id)=="page:home","available "+prefix)
	check(family.act(game.s,id)=="","spent "+prefix)
	return id

func start()->void:
	game.begin(1,1927,1)
	game.move_to("room","home",0)

func marry(id: String)->void:
	start()
	var s:=game.s
	if id=="wanderer":
		s.cycle=1
		s.chapter=3
		game.move_to("room","tavern",0)
	else:
		game.move_to("field","",0)
		s.pos=Vector2(game.world.lookup(id).p)+Vector2.DOWN
	s.social.bonds[id]=800
	s.social.done[id]=true
	s.trade({},{"crystal":2,"iron":1})
	game.social.act(s,"court:"+id)
	check(s.social.partner==id and not s.social.married,"court "+id)
	game.move_to("room","home",0)
	check(choice("ask","adopt")=="","no early adoption")
	if id=="wanderer":
		game.move_to("room","tavern",0)
	else:
		game.move_to("field","",0)
		s.pos=Vector2(game.world.lookup(id).p)+Vector2.DOWN
	s.social.bonds[id]=1100
	game.social.act(s,"vows:"+id)
	check(s.social.married and Family.partner(s)==id,"vows "+id)
	game.move_to("room","home",0)

func add_days(days: int)->void:
	game.advance(1440*days)

func run()->void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	var db:=Archive.new("family_"+str(Time.get_ticks_usec()),true)
	start()
	check(game.modules.get("family")==game.household,"family module connected")
	var before:=var_to_bytes(game.s.flags)
	family.panel(game.s,"friends")
	family.panel(game.s,"adopt")
	family.day(game.s)
	check(Family.age(game.s)==23 and var_to_bytes(game.s.flags)==before,"old record is read-only")
	check(db.write(game.s),"write legacy "+db.error)
	game.restore(db.read_slot(1))
	check(family.act(game.s,"welcome:1:0")=="" and choice("ask","adopt")=="","no forced household")
	game.s.social.bonds.harold=299
	check(choice("invite/harold","friends")=="","three hearts")
	game.s.social.bonds.harold=300
	var guest:=choice("invite/harold","friends")
	game.move_to("field","",0)
	check(family.act(game.s,guest)=="","cannot invite remotely")
	game.move_to("room","home",0)
	press("invite/harold","friends")
	check(choice("invite/harold","friends")=="" and choice("sit")!="","friend can join without marriage")
	var brunch:=choice("meal")
	game.s.bag.erase("carrot")
	check(family.act(game.s,brunch)=="" and choice("sit")!="","no ingredient no loss")
	press("sit")
	check(game.s.social.bonds.harold==305 and choice("meal")=="","one occasion per day")
	check(db.write(game.s),"save friend")
	game.restore(db.read_slot(1))
	check(Family.record(game.s).friend=="harold","restored friend")
	game.s.day=1+37*Family.YEAR
	press("feast")
	check(db.write(game.s),"save legacy")
	game.restore(db.read_slot(1))
	check(game.s.social.inn.rep==5 and choice("feast")=="" and Family.age(game.s)==60,"legacy remains after restart")
	press("birthday")
	check(db.write(game.s),"save celebration")
	game.restore(db.read_slot(1))
	check(choice("birthday")=="" and choice("sit")!="","birthday cannot be repeated after reload")

	for id: String in Voices.ROMANCE:
		marry(id)
		check(choice("invite/"+id,"friends")=="","spouse and best friend distinct")
		check(choice("welcome","adopt")=="","cannot skip question")
		press("ask","adopt")
		check(choice("welcome","adopt")=="","time to decide")
		add_days(1)
		check(game.s.messages.any(func(msg:String)->bool: return msg.contains("letter at the farmhouse")),"calendar letter")
		var n:=game.s.messages.size()
		family.day(game.s)
		check(game.s.messages.size()==n,"no duplicate letter")
		check(choice("welcome","adopt")!="" and Family.record(game.s).joined==0,"Wren waits for consent")
		press("welcome","adopt")
		check(Family.child_age(game.s,Family.record(game.s))==8 and choice("ask","adopt")=="","one child")
		check(choice("lamp")=="","no early milestone")
		game.s.hp=49
		game.s.flags.fullness_v1=35.0
		game.s.trade({},{"carrot":1})
		press("meal")
		check(game.s.hp==59 and game.s.flags.fullness_v1==55 and Family.record(game.s).care==1,"breakfast")
		add_days(7)
		var lamp:=id in ["lily","marcus"]
		var other:=choice("garden" if lamp else "lamp")
		game.s.trade({},{"seed":1,"wood":1})
		press("lamp" if lamp else "garden")
		check(family.act(game.s,other)=="","one keepsake")
		check(family.panel(game.s,"home").body.contains("window lamp" if lamp else "flowers"),"family remembers")
		press("sit")
		add_days(1)
		press("sit")
		check(family.panel(game.s,"home").body.contains("code" if lamp else "neighbourhood"),"family code after three occasions")
		add_days(6)
		var present := "cloth" if lamp else "seed"
		var prev := game.s.count(present)
		press("gift")
		check(game.s.count(present)==prev+1 and choice("meal")=="","Wren packs a gift")
		add_days(13)
		check(Family.age(game.s)==24,"birthday")
		press("birthday")
		add_days(1)
		check(Family.child_age(game.s,Family.record(game.s))==9,"first birthday")
		check(choice("cook")=="","adulthood required")
		add_days(9*Family.YEAR)
		var adult:=Family.child_age(game.s,Family.record(game.s))
		check(adult==18,"Wren grown")
		var rep: int=game.s.social.inn.rep
		press("cook" if lamp else "cartographer")
		check(game.s.social.inn.rep==rep+(3 if lamp else 0) and choice("cook")=="" and choice("cartographer")=="","one calling")
		for ending: String in ["paradise","ascension","sacrifice"]:
			game.s.ending=ending
			check(family.panel(game.s,"home").body.contains(Family.LATER[ending]) and choice("album")!="","ending "+ending)
		game.s.ending=""
		check(choice("album")=="","no early legacy")
		game.s.day=1+37*Family.YEAR
		press("album")
		check(Family.age(game.s)==60 and choice("feast")=="" and choice("sit")!="","life after legacy")
	marry("lily")
	press("ask","adopt")
	var archive:=Archive.new("adopt_"+str(Time.get_ticks_usec()),true)
	check(archive.write(game.s),"save pending")
	game.restore(archive.read_slot(1))
	add_days(1)
	press("welcome","adopt")
	check(archive.write(game.s),"save welcome "+archive.error)
	game.restore(archive.read_slot(1))
	var actors:=Ensemble.new()
	root.add_child(actors)
	Scene.draw(game.s,0.5,false,actors._person,actors._bodies)
	check(actors._bodies.size()==2 and actors._bodies.has("kin_partner") and actors._bodies.has("kin_wren"),"visible family")
	var wren: Scene.Figure = actors._bodies.kin_wren.actor
	var size:=wren.scale.y
	var pose: Vector3 = wren._head.rotation
	var prior:=var_to_bytes(game.s.flags)
	for i: int in 20:
		Scene.draw(game.s,0.5,false,actors._person,actors._bodies,0.05)
	check(actors._bodies.kin_wren.family_time>0.99 and pose!=wren._head.rotation,"motion while reading")
	check(var_to_bytes(game.s.flags)==prior,"presentation time detached")
	Scene.draw(game.s,0.0,true,actors._person,actors._bodies,0.05)
	pose=wren._head.rotation
	Scene.draw(game.s,0.0,true,actors._person,actors._bodies,0.05)
	check(wren._head.rotation==pose,"reduced motion")

	add_days(7)
	Scene.draw(game.s,1.0,true,actors._person,actors._bodies)
	check(wren.scale.y>size and wren.scale.y<1.0,"seasonal growth")
	actors.reset()
	game.s.companion="lily"
	Scene.draw(game.s,0.0,true,actors._person,actors._bodies)
	check(not actors._bodies.has("kin_partner"),"no duplicate escort")
	actors.reset()
	game.begin(2,8374,1)
	game.move_to("room","home",0)
	Scene.draw(game.s,0.0,false,actors._person,actors._bodies)
	check(actors._bodies.is_empty() and not game.s.flags.has(Family.KEY),"slot isolation")
	game.s.flags[Family.KEY]={"joined":"broken"}
	check(Family.child_age(game.s,Family.record(game.s))==0,"damaged optional state")
	actors.free()
	print("Household ",tests," checks, ",failures," failures")
	quit(1 if failures else 0)
