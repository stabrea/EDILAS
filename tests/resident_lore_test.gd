extends SceneTree

const Session = preload("res://core/session.gd")
const Archive = preload("res://core/archive.gd")
const Memories = preload("res://community/memories.gd")
const Voices = preload("res://community/voices.gd")
var session := Session.new()
var count := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	count += 1
	if not ok:
		failures += 1
		printerr("FAIL resident story ",label)

func visit(id: String) -> void:
	if id in ["harold","wanderer"]:
		session.move_to("room","tavern",0)
		session.s.pos = Vector2(session.world.lookup("harold").p)+Vector2.DOWN
	else:
		session.move_to("field","",0)
		session.s.pos = Vector2(session.world.lookup(id).p)+Vector2.DOWN
	check(session.social.talk(session.s,id)=="go:social:npc:"+id,"talk "+id)

func has_topic(speaker: String, source: String) -> bool:
	for entry: Dictionary in session.social.panel(session.s,"npc:"+speaker).rows:
		if entry.id == "page:memory:%s:%s" % [speaker,source]:
			return true
	return false

func _initialize() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	session.begin(1,1927,1)
	var db := Archive.new("lore_"+str(OS.get_process_id()),true)
	var service := session.social
	check(not session.s.flags.has(Memories.KEY),"legacy record")
	check(service.act(session.s,"remember:marcus:marcus:4")=="","invalid choice")
	check(service.act(session.s,"remember:martha:martha:1")=="","distant shop")
	session.s.companion = "marcus"
	session.move_to("dungeon","dungeon0",0)
	check(not has_topic("marcus","marcus") and service.act(session.s,"remember:marcus:marcus:1")=="","gate memory waits for home")
	session.s.companion = ""
	session.move_to("room","tavern",0)
	check(service.act(session.s,"remember:wanderer:wanderer:1")=="","locked companion")
	visit("martha")
	check(service.act(session.s,"remember:martha:martha:0")=="page:memory:martha:martha","tea starts")
	check(db.write(session.s),"save opening choice "+db.error)
	session.restore(db.read_slot(1))
	check(service.panel(session.s,"memory:martha:martha").body.contains("foot"),"remembered on reload")
	visit("harold")
	session.s.bag.stew = 1
	for command: String in ["list:stew","seat:","serve:stew"]:
		service.act(session.s,"bar:%d:%s" % [session.s.social.inn.rev,command])
	check(session.s.social.inn.total==1,"served supper")
	check(not has_topic("harold","martha"),"wait overnight")
	session.s.day += 1
	service.day(session.s)
	check(has_topic("harold","martha"),"one supper unlocks the next visit")
	check(service.panel(session.s,"memory:harold:martha").body.contains("chair"),"matching response")
	service.act(session.s,"remember:harold:martha:public")
	check(db.write(session.s),"save supper "+db.error)
	session.restore(db.read_slot(1))
	check(service.panel(session.s,"tavern").body.contains("tea table"),"lasting public outcome")
	for id: String in Voices.PEOPLE:
		for path: int in 2:
			session.begin(1,1927,1)
			var s := session.s
			if id == "wanderer":
				s.cycle = 1
				s.chapter = 3
			visit(id)
			check(has_topic(id,id),"topic "+id)
			var record: Dictionary = Memories.STORIES[id]
			var witness: String = record.witness
			var page := "memory:%s:%s" % [id,id]
			var first: String = service.panel(s,page).rows[path].id
			check(service.act(s,first)=="page:"+page,"choose "+id)
			check(service.act(s,first)=="" and s.social.bonds[id]==35,"no repeat "+id)
			visit(witness)
			check(service.act(s,"remember:%s:%s:public" % [witness,id])=="","early follow-up")
			s.day += 1
			check(not has_topic(witness,id),"trust gate "+id)
			s.social.bonds[id]=100
			check(has_topic(witness,id),"trusted "+id)
			var second := service.panel(s,"memory:%s:%s" % [witness,id])
			check(second.body==record.paths[path][2],"two possible accounts "+id)
			var action: String = second.rows[path].id
			check(service.act(s,action)!="" and service.act(s,action)=="","one conclusion "+id)
			check(s.social.inn.rep==2*path and s.social.bonds[id]==130-30*path,"exclusive reward "+id)
			check(not has_topic(witness,id),"resolved "+id)
			visit(id)
			var outcome: String = record["public" if path else "private"][1]
			check(service.panel(s,page).body.contains(outcome),"callback "+id)
	print("Resident stories ",count," checks, ",failures," failures")
	quit(1 if failures else 0)
