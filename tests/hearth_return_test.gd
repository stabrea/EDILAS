extends SceneTree
const Game=preload("res://core/session.gd")
const Archive=preload("res://core/archive.gd")
const Night=preload("res://community/hearth_evenings.gd")
const Family=preload("res://community/household.gd")
const Stage=preload("res://pilgrimage3d/household.gd")
const Ensemble=preload("res://pilgrimage3d/ensemble.gd")
const Gift=preload("res://pilgrimage3d/hearth_gift.gd")
var g:=Game.new()
var cast:=Ensemble.new()
var gift:=Gift.new()
var checks:=0
var failures:=0

func check(ok:bool,why:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL light ",why)

func _initialize()->void:
	run.call_deferred()

func page()->Dictionary:
	return g.household.panel(g.s,"evening")

func press(verb:String)->String:
	return g.household.act(g.s,"pair:%s:%d:%s"%[g.s.social.partner,g.s.day,verb])

func draw(still:bool=false,open:bool=true)->void:
	Stage.draw(g.s,g.s.elapsed,still,cast._person,cast._bodies,.05,open)

func run()->void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	root.add_child(cast)
	var lines:Dictionary={}
	for who:String in Night.STORIES:
		for kept:String in ["own","shared"]:
			for path:String in ["window","road"]:
				var db:=Archive.new("hearth_return_"+str(Time.get_ticks_usec()),true)
				g.begin(1,1927,1)
				g.move_to("room","home",0,1,Vector2(1,1))
				var s:=g.s
				s.minute=1120
				s.chapter=3
				s.cycle=1
				s.social.married=true
				s.social.partner=who
				s.social.bonds[who]=1200
				check(press("window")=="" and press("listen")=="page:evening","requires invitation")
				s.day=2
				check(press(kept)=="page:evening" and press("road")=="","keep first choice")
				s.day=3
				s.minute=1079
				check(press(path)=="","wait for dusk")
				s.minute=1120
				var before:=var_to_bytes(s.flags)
				var pair:=var_to_bytes(s.flags[Night.KEY])
				check(page().rows.size()==3 and page().body==Night.Light.LINES[who][kept],"invitation")
				lines[page().body]=true
				check(press("back")=="" and var_to_bytes(s.flags)==before,"no cost to defer")
				s.place="tavern"
				check(press(path)=="","farmhouse only")
				s.place="home"
				s.social.married=false
				check(press(path)=="","adults after marriage")
				s.social.married=true
				cast.reset()
				draw()
				var lamp:Stage.Lantern=cast._bodies.kin_partner.lamp
				var actor:Stage.Figure=cast._bodies.kin_partner.actor
				check(lamp.visible and not lamp.wick.visible and var_to_bytes(s.flags)==before,"waiting")
				gift.sync(s,false,.05)
				var token:=gift._piece.mesh
				check(press(path)=="page:evening" and press("window")=="" and press("road")=="" and press("answer")=="","one lighting")
				gift.sync(s,false,.05)
				check(gift._piece.mesh!=token and gift._light==path,"matched token")
				draw()
				var initial:=lamp.position
				var stamp:=s.elapsed
				for i in 45:draw()
				check(lamp.position.y>initial.y+.3 and lamp.wick.visible and lamp.glass.visible and lamp.beat==path,"lift and light")
				var grip:=actor._body.transform*actor._joints.arm_r.transform*actor._joints.wrist_r.transform*Stage.Figure.GRIP
				check(grip.distance_to(lamp.position)<.003,"grip")
				draw(true)
				var pose:=lamp.transform
				draw(true)
				check(lamp.transform==pose and s.elapsed==stamp,"still and paused")
				draw(false,false)
				check(not lamp.visible,"clean up on close")
				check(var_to_bytes(s.flags[Night.KEY])==pair and not s.flags.has(Family.KEY),"legacy unchanged")
				check(db.write(s),"save pending "+db.error)
				g.restore(db.read_slot(1))
				s=g.s
				check(press(path)=="" and press("answer")=="","no replay")
				s.day=4
				var story:Dictionary=Night.STORIES[who]
				var xp:int=s.mark.skills.get(story.skill,0)
				var bond:int=s.social.bonds.get(story.neighbor,0)
				var stale:String=page().rows[0].id
				lines[page().body]=true
				# The player misses two evenings. Run the real midnight hooks
				# so a perishable gift can spoil while the invitation persists.
				g.advance(2*1440)
				check(s.day==6 and s.minute==1120,"two missed evenings")
				if kept=="own" and story.item=="carrot":
					check(s.count("carrot")==1,"gift spoiled, opening provision kept")
				check(g.household.act(s,stale)=="" and press("answer")=="page:evening","late return")
				check(s.mark.skills.get(story.skill,0)==xp+(15 if path=="window" else 0),"practice")
				check(s.social.bonds.get(story.neighbor,0)==bond+(15 if path=="road" else 0),"friendship")
				check(db.write(s),"save finished "+db.error)
				g.restore(db.read_slot(1))
				check(press("answer")=="" and page().body.contains(Night.Light.memory(g.s,Night._read(g.s,who))),"remember once")
				g.s.day=29
				check(page().title.contains("Anniversary") and press("together")=="page:evening" and press("visit")=="page:evening","other occasions intact")
				g.s.flags[Night.Light.KEY]={"night":"bad"}
				check(press("answer")=="" and press(path)=="","ignore damage")
	check(lines.size()==16,"eight invitations and eight replies")
	cast.free()
	gift.free()
	print("Hearth return ",checks," checks, ",failures," failures")
	quit(int(failures>0))
