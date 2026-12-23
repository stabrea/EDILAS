extends SceneTree
## Real marriage and archive round trips, isolated from player records.
const Game=preload("res://core/session.gd")
const Archive=preload("res://core/archive.gd")
const Night=preload("res://community/hearth_evenings.gd")
const Family=preload("res://community/household.gd")
const Voices=preload("res://community/voices.gd")
const Plate=preload("res://story/vignette.gd")
var g:=Game.new()
var checks:=0
var fails:=0

func _initialize()->void:
	run.call_deferred()

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		printerr("FAIL evenings ",label)
		fails+=1

func marry(who:String)->void:
	g.begin(1,1927,1)
	var s:=g.s
	g.advance(1440*2)
	if who=="wanderer":
		s.cycle=1
		s.chapter=3
		g.move_to("room","tavern",0)
	else:
		s.pos=Vector2(g.world.lookup(who).p)+Vector2.DOWN
	s.trade({},{"crystal":2,"iron":1})
	s.social.done[who]=true
	s.social.bonds[who]=800
	g.social.act(s,"court:"+who)
	s.social.bonds[who]=1100
	g.social.act(s,"vows:"+who)
	check(Family.partner(s)==who and s.flags.get("vow_day_v1")==3,"vows recorded for "+who)
	g.move_to("room","home",0)

func page()->Dictionary:
	return g.household.panel(g.s,"evening")

func pick(verb:String)->String:
	for row: Dictionary in page().rows:
		if row.id.begins_with("pair:") and row.id.ends_with(":"+verb):
			return row.id
	return ""

func use(verb:String)->void:
	var button:=pick(verb)
	check(button!="" and g.household.act(g.s,button)=="page:evening","commit "+verb)
	check(g.household.act(g.s,button)=="","no replay of "+verb)

func reload_slot(db:Archive)->void:
	check(db.write(g.s),"write "+db.error)
	var saved:=db.read_slot(1)
	check(saved!=null,"restore")
	if saved:g.restore(saved)

func run()->void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	var db: Archive
	g.begin(1,737,1)
	g.move_to("room","home",0)
	g.s.minute=1090
	check(pick("kiss")=="" and g.household.act(g.s,"pair:lily:1:kiss")=="","single")
	var voices:Dictionary={}
	var memories:Dictionary={}
	for spouse: String in Voices.ROMANCE:
		for shared: bool in [false,true]:
			db=Archive.new("evenings_"+str(Time.get_ticks_usec()),true)
			marry(spouse)
			var story:Dictionary=Night.STORIES[spouse]
			var before:=var_to_bytes(g.s.flags)
			check(g.household.panel(g.s,"home").rows.any(func(r: Dictionary)->bool:return r.id=="page:evening"),"entry")
			g.s.minute=1079
			check(pick("kiss")=="" and page().rows.size()==1,"daytime preview")
			g.s.minute=1080
			check(page().rows.size()==3 and page().portrait==spouse and page().vignette in Plate.CELS,"choices plus back")
			check(not page().body.contains("Wren") and not page().body.contains("adopt"),"spouse only")
			check(var_to_bytes(g.s.flags)==before,"leaving changes nothing")
			voices[page().body]=true
			var kiss:=pick("kiss")
			var quiet:=pick("listen")
			g.move_to("field","",0)
			check(g.household.act(g.s,kiss)=="" and pick("listen")=="","out of room")
			g.move_to("room","home",0)
			g.s.social.married=false
			check(g.household.act(g.s,kiss)=="","no longer eligible")
			g.s.social.married=true
			g.advance(1440)
			check(g.household.act(g.s,kiss)=="" and g.household.act(g.s,quiet)=="","stale night")
			use("listen" if shared else "kiss")
			check(page().rows.size()==1 and page().body==story["listen" if shared else "kiss"],"recall tonight")
			check(g.household.panel(g.s,"home").rows.any(func(r:Dictionary)->bool:return r.id=="page:adopt"),"adoption preserved")
			reload_slot(db)
			g.advance(1440)
			check(page().body==story.letter,"letter tomorrow")
			var count:=g.s.count(story.item)
			var points:int=g.s.social.bonds.get(story.neighbor,0)
			if not shared:
				var fn:=g.s.trade_fn
				g.s.trade_fn=Callable()
				check(g.household.act(g.s,pick("own"))=="" and pick("shared")!="","unavailable storage preserves choice")
				g.s.trade_fn=fn
			use("shared" if shared else "own")
			check(g.s.count(story.item)==count+(0 if shared else 1),"one item")
			check(g.s.social.bonds.get(story.neighbor,0)==points+(15 if shared else 0),"community choice")
			reload_slot(db)
			check(page().body==story["shared" if shared else "own"],"memento remembered")
			check(pick("visit")=="","one new invitation per season")
			for season in 3:
				g.advance((3 if season==0 else 7)*1440)
				check(pick("visit")!="","seasonal invitation")
				var previous:=g.s.stamina
				g.s.stamina=43
				use("visit")
				check(g.s.stamina==63,"rest together")
				check(page().body==Night.SEASONS[spouse][season+1][2],"unique seasonal scene")
				memories[page().body]=true
				g.s.stamina=previous
				reload_slot(db)
				check(pick("visit")=="","no repeat visit after save")
			g.advance(8*1440)
			check(pick("supper")=="","no early anniversary")
			g.advance(1440)
			check(g.s.messages.any(func(msg:String)->bool:return msg.contains("anniversary")),"single annual reminder")
			var size:=g.s.messages.size()
			g.household.day(g.s)
			check(size==g.s.messages.size(),"no reminder spam")
			g.advance(4*1440)
			var rep:int=g.s.social.inn.rep
			var xp:int=g.s.mark.skills.get(story.skill,0)
			use("supper" if shared else "together")
			check(g.s.mark.skills.get(story.skill,0)==xp+(0 if shared else 15),"unique partner skill")
			check(g.s.social.inn.rep==rep+(2 if shared else 0),"shared celebration")
			reload_slot(db)
			check(pick("supper")=="" and pick("together")=="","cannot claim twice through reload")
			g.advance(24*1440)
			check(page().title.contains("2"),"next year")
			use("together")
			use("visit")
			memories[page().body]=true
	check(memories.size()==16,"four seasons per partner")
	check(voices.size()==4,"four distinct invitations")
	db=Archive.new("legacy_evenings_"+str(Time.get_ticks_usec()),true)
	marry("lily")
	g.s.flags.erase("vow_day_v1")
	g.s.minute=1081
	g.s.flags[Night.KEY]={"partner":"lily","first":"broken"}
	reload_slot(db)
	check(page().body.contains("annual celebration"),"legacy household chooses its date")
	use("listen")
	g.advance(1440*28)
	use("supper")
	check(pick("own")!="","unread gift waits")
	g.begin(2,7453,1)
	check(not g.s.flags.has(Night.KEY),"new record isolation")
	print("Evenings ",checks," checks, ",fails," failures")
	quit(1 if fails else 0)
