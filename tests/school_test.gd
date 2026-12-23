extends SceneTree
## Test real station receipts, field tutoring and paid service with a
## synthetic session. The archive is encoded in memory, never written.
const Session = preload("res://core/session.gd")
const State = preload("res://core/state.gd")
const Academy = preload("res://community/school.gd")
const Works = preload("res://craft/workshop.gd")
const Magic = preload("res://mark/attunement.gd")
const Archive = preload("res://core/archive.gd")
var run := Session.new()
var school := Academy.new()
var s: State
var checks := 0
var failures := 0

func check(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		printerr("FAIL Academy ",why)
		failures += 1

func at(id: String) -> void:
	s.pos = Vector2(run.world.lookup(id).p)
	if id=="garrett": s.pos = Vector2(7,0)

func action(page: String, suffix: String) -> String:
	for row: Dictionary in school.panel(s,page).rows:
		if row.id.ends_with(suffix): return row.id
	return ""

func claim(id: String, mode: String) -> void:
	var token := action("lesson:"+id,mode+":"+id)
	var gold := s.gold
	var count: int = Academy.record(s).credits.size()
	var bond: int = s.social.bonds[id]
	check(not token.is_empty(),"lesson available for "+id)
	check(school.act(s,token)=="page:campus","turn in "+id)
	school.act(s,token)
	check(s.gold==gold+(8 if mode=="shift" else 0),"pay just once "+id)
	check(s.social.bonds[id]==bond+(10 if mode=="shift" else 20),"bond just once "+id)
	var d:=Academy.record(s)
	check(d.credits.size()==count+1 and d.credits.get(id)==mode and d.last==s.day,"progress "+id)

func save_and_reopen() -> State:
	var vault := Archive.new("test_academy",true)
	var data := {}
	for key: String in vault._types:
		data[key]=s.get(key)
	var encoded := vault._encode(s.slot,1,var_to_bytes(data))
	var restored := vault._hydrate(encoded,s.slot)
	check(restored!=null and restored.flags.get(Academy.KEY)==s.flags.get(Academy.KEY),"school round trip")
	return restored

func bar(cmd: String, item := "") -> void:
	run.social.act(s,"bar:%d:%s:%s"%[s.social.inn.rev,cmd,item])

func _initialize() -> void:
	quit(1)
	run.begin(1,1927,1)
	s=run.s
	var flags := s.flags.duplicate(true)
	var signup := action("campus","join:roll")
	check(not signup.is_empty() and flags==s.flags,"browsing does not enroll")
	school.act(s,signup)
	check(school.panel(s,"campus").rows.size()==5 and s.gold==90,"free enrollment")
	for id: String in Academy.TEACHERS:
		check(not Academy._done(s,id),"no false credit "+id)
		check(not action("campus","lesson:"+id).is_empty(),"entry "+id)
	at("elena")
	check(action("lesson:elena","poultice")=="go:craft:recipe:poultice","existing first aid pattern")
	check(Works.make(s,"poultice",1,false,s.craft.serial),"first aid work")
	var held := action("lesson:elena","shift:elena")
	s.pos=Vector2(14,-4)
	school.act(s,held)
	check(Academy.record(s).credits.is_empty() and s.gold==90,"no remote credit")
	at("elena")
	s.battle.aggro=true
	school.act(s,held)
	s.battle.aggro=false
	check(Academy.record(s).credits.is_empty(),"danger locks class")
	claim("elena","share")
	school.act(s,signup)
	check(Academy.record(s).credits.size()==1,"second enrollment blocked")
	at("garrett")
	check(not action("lesson:garrett","recipes:furnace").is_empty(),"forge shortcut")
	s.trade({},{"ore":2})
	check(Works.make(s,"iron",1,false,s.craft.serial),"start furnace")
	Works.tick(s,9.9)
	check(not Academy._done(s,"garrett"),"no credit until ready")
	Works.tick(s,0.11)
	check(Academy._done(s,"garrett") and Works.collect(s,Works.TOWN_FURNACE,false),"iron ready")
	check(action("lesson:garrett","shift:garrett")=="","only one stamp per day")
	school.act(s,Academy._ticket(s,Academy.record(s),"shift","garrett"))
	check(Academy.record(s).credits.size()==1,"daily guard also enforced by action")
	run.advance(1440)
	var early := action("lesson:garrett","shift:garrett")
	run.advance(1440)
	school.act(s,early)
	check(s.gold==90,"wrong day")
	claim("garrett","shift")
	var reopened := save_and_reopen()
	if reopened==null: return
	run.restore(reopened)
	s=run.s
	run.advance(1440)
	at("eldric")
	check(action("lesson:eldric","lessons")=="go:mark:lessons","study route")
	run.mark.act(s,"lesson:learn:warden")
	check(not Academy._done(s,"eldric"),"must cast")
	check(Magic.invoke(s) and Academy._done(s,"eldric"),"actual field spell")
	claim("eldric","share")
	run.advance(1440)
	run.enter("tavern")
	s.pos=Vector2.ZERO
	check(action("lesson:harold","social:tavern")=="go:social:tavern","tavern operation")
	s.trade({},{"stew":1})
	bar("list","stew")
	bar("seat")
	check(not Academy._done(s,"harold"),"seating is not a sale")
	bar("serve","stew")
	check(s.social.inn.total==1,"service")
	claim("harold","share")
	check("Friend" in school.panel(s,"campus").body,"study partner grows close")
	run.move_to("field","",0)
	run.advance(1440)
	at("marcus")
	var duel := action("lesson:marcus","spar:marcus")
	check(school.act(s,duel)=="do:rematch:marcus","training ground")
	run.fight("marcus",true)
	run._resolve_match("lost")
	check(not Academy._done(s,"marcus"),"loss is practice only")
	run.fight("marcus",true)
	run._resolve_match("won")
	check(Academy._done(s,"marcus"),"spar receipt")
	claim("marcus","shift")
	var ready := save_and_reopen()
	if ready==null: return
	var guard := action("campus","graduate:guard")
	var carry := action("campus","graduate:carry")
	var old := s.mod("armor")
	var old_regen := s.mod("stamina")
	school.act(s,guard)
	school.act(s,guard)
	school.act(s,carry)
	check(s.mod("armor")==old+1 and s.mod("stamina")==old_regen,"one armor award")
	run.restore(ready)
	s=run.s
	school.act(s,carry)
	check(s.mod("stamina")==old_regen+1 and s.mod("armor")==old,"alternative stamina award")
	var grad := save_and_reopen()
	if grad==null: return
	run.restore(grad)
	s=run.s
	school.act(s,carry)
	check(s.mod("stamina")==old_regen+1,"no duplicate graduation")
	run.begin(2,987,0)
	s=run.s
	check(Academy.record(s).is_empty() and s.mod("armor")==0,"new slot independent")
	for bad: Variant in [1,null,{},{"credits":[],"last":0,"gift":""},{"credits":{"ghost":"shift"},"last":1,"gift":""},{"credits":{},"last":0,"gift":"guard"}]:
		s.flags[Academy.KEY]=bad
		var before := var_to_bytes(s.flags)
		school.act(s,signup)
		check(school.panel(s,"campus").rows[0].id=="close" and before==var_to_bytes(s.flags),"protect malformed record")
	print("Academy ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
