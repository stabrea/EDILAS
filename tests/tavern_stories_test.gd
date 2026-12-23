extends SceneTree
## Reactions ride the existing payment, guestbook and greeting transactions.
const Session = preload("res://core/session.gd")
const Archive = preload("res://core/archive.gd")
const Tavern = preload("res://community/tavern.gd")
const Book = preload("res://community/guestbook.gd")
const Talk = preload("res://community/table_talk.gd")
const Voices = preload("res://community/voices.gd")
var run := Session.new()
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL tavern stories ",label)

func arrive() -> void:
	run.begin(1,1927,1)
	run.enter("tavern")
	run.s.pos = Vector2.ZERO

func order(cmd: String) -> String:
	var action := "bar:%s:%s" % [run.s.social.inn.rev,cmd]
	run.social.act(run.s,action)
	return action

func visit(id: String) -> String:
	if id=="harold":
		run.move_to("room","tavern",0)
	else:
		run.move_to("field","",0)
	run.s.pos = Vector2(run.world.lookup(id).p)+Vector2.DOWN
	check(run.social.talk(run.s,id)=="go:social:npc:"+id,"talk to "+id)
	return run.social.panel(run.s,"npc:"+id).body

func tomorrow() -> void:
	run.advance(1440)

func serve_first() -> void:
	run.s.trade({},{"stew":1})
	order("list:stew")
	order("seat:")
	order("serve:stew")

func _initialize() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	quit(1)
	var archive := Archive.new("table_"+str(OS.get_process_id()),true)
	arrive()
	check(not run.s.flags.has(Talk.KEY),"legacy records")
	check(archive.write(run.s),"write legacy")
	run.restore(archive.read_slot(1))
	var balance := run.s.gold
	serve_first()
	var inn: Dictionary = run.s.social.inn
	check(inn.note.contains("Martha") and inn.note.contains("guestbook"),"receipt names next resident")
	check(run.s.gold==balance+66 and inn.rep==5 and inn.dirty==1,"original payout")
	check(archive.write(run.s),"save pending story "+archive.error)
	run.restore(archive.read_slot(1))
	check(visit("martha").contains("ladder"),"remember after process restore")
	check(archive.write(run.s),"save greeting")
	run.restore(archive.read_slot(1))
	tomorrow()
	check(not visit("martha").contains("ladder"),"one greeting day")
	run.s.social.bonds.martha = 100
	tomorrow()
	check(visit("martha").contains("apron"),"one-heart reminiscence")
	tomorrow()
	check(not visit("martha").contains("apron"),"trust line expires")
	for index: int in Book.GUESTS.size():
		var id: String = Book.GUESTS[index]
		var dialogue: Array = Talk.STORIES[id]
		var villager: String = dialogue[0]
		var dish: String = Tavern.PATRONS[index][1]+"@1"
		check(Voices.PEOPLE.has(villager),"valid villager "+id)
		for path: int in 2:
			arrive()
			inn = run.s.social.inn
			inn.table = index
			inn.seated = run.s.minute
			inn.stock[dish] = 2
			var price := Tavern._price(inn,dish)
			var tip := Tavern._tip(inn,Tavern._score(run.s,dish),price)
			var before := run.s.gold
			var stale := order("serve:"+dish)
			check(inn.note.contains(dialogue[1]) and inn.answers[id]==-1,"true favourite "+id)
			check(run.s.gold==before+price+tip and inn.stock[dish]==1 and inn.total==1,"single settlement "+id)
			var snapshot := var_to_bytes([run.s.social,run.s.flags,run.s.gold])
			run.social.act(run.s,stale)
			run.social.panel(run.s,"tavern")
			check(snapshot==var_to_bytes([run.s.social,run.s.flags,run.s.gold]),"stale idempotent "+id)
			check(run.s.social.bonds[villager]==0,"no service bond "+id)
			run.s.trade({},Book.NOTES[id][2+path][1])
			run.social.act(run.s,"letter:%s:%d"%[id,path])
			inn.table = index
			check(run.social.panel(run.s,"tavern").body.contains(dialogue[4+path]),"decision changes greeting "+id)
			order("serve:"+dish)
			check(inn.note.contains(Tavern.PATRONS[index][3]),"return visit different "+id)
			if path==1:
				run.s.social.bonds[villager]=100
			check(visit(villager).contains(dialogue[2+path]),"bond-specific reply "+id)
			var bond: int = run.s.social.bonds[villager]
			check(bond==20+100*path,"original talk points "+id)
			check(visit(villager).contains(dialogue[2+path]) and run.s.social.bonds[villager]==bond,"no repeat rewards "+id)
	arrive()
	run.s.flags.ritual = true
	serve_first()
	check(visit("martha").contains("old walls"),"main story priority")
	tomorrow()
	check(visit("martha").contains("ladder"),"pending until story heard")
	arrive()
	run.s.gold = 2147483647
	serve_first()
	check(not run.s.flags.has(Talk.KEY) and run.s.social.inn.stock.stew==1,"declined payment")
	arrive()
	run.s.social.inn.rate = 2
	serve_first()
	check(not run.s.flags.has(Talk.KEY),"low satisfaction")
	arrive()
	run.s.trade({},{"ale":1})
	order("list:ale")
	order("seat:")
	order("serve:ale")
	check(not run.s.flags.has(Talk.KEY),"wrong meal")
	arrive()
	run.s.flags[Talk.KEY]={"nell":42}
	check(Talk.line(run.s,"martha").is_empty(),"invalid optional record")
	serve_first()
	check(visit("martha").contains("ladder"),"recover optional record")
	arrive()
	run.s.trade({},{"stew":2})
	order("list:stew")
	order("list:stew")
	order("seat:")
	order("seat:")
	var next: int = run.s.social.inn.waiting[0].patron
	order("serve:stew")
	check(run.s.social.inn.table==next and run.s.flags[Talk.KEY].keys()==["nell"],"payment belongs to first guest")
	check(run.s.messages.any(func(text: String) -> bool: return text.contains("Nell") and text.contains("Martha")),"receipt available during next order")
	arrive()
	serve_first()
	run.s.day=21
	check(visit("martha").contains("remembered the day"),"birthday has priority")
	tomorrow()
	check(visit("martha").contains("ladder"),"greeting after birthday")
	arrive()
	run.s.flags[Talk.KEY]={"":{"heard":2,"day":1}}
	check(Talk.line(run.s,"marcus").is_empty(),"unknown malformed record")
	print("Tavern stories ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
