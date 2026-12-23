extends SceneTree
## Exercise the real atlas, clock, trade and archive codec with no file access.
const Board = preload("res://community/relay_board.gd")
const Session = preload("res://core/session.gd")
const Archive = preload("res://core/archive.gd")
var game:=Session.new()
var board:=Board.new()
var checks:=0
var failures:=0

func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL relay ",label)

func lookup(suffix: String,page: String="feed") -> String:
	for row: Dictionary in board.panel(game.s,page).rows:
		if row.id.ends_with(suffix): return row.id
	return ""

func click(suffix: String,page: String="feed") -> void:
	var id:=lookup(suffix,page)
	check(id.begins_with("relay:"),"found "+suffix)
	board.act(game.s,id)
	var receipt:=var_to_bytes([game.s.flags,game.s.gold,game.s.bag,game.s.social])
	board.act(game.s,id)
	check(var_to_bytes([game.s.flags,game.s.gold,game.s.bag,game.s.social])==receipt,"double tap "+suffix)
	check(Board.valid(game.s.flags),"valid "+suffix)

func reload() -> void:
	var db:=Archive.new("relay_sim",true)
	var data:Dictionary={}
	for key: String in db._types: data[key]=game.s.get(key)
	var buf:=db._encode(game.s.slot,1,var_to_bytes(data))
	check(db._envelope(buf,game.s.slot),"record codec")
	var restored:=db._hydrate(buf,game.s.slot)
	check(restored!=null,"archive hydration")
	if restored!=null: game.restore(restored)

func desk() -> void:
	game.move_to("field","",0,1,Vector2.ZERO)
	check(game.cross("skyline"),"crossing")
	check(board.panel(game.s,"desk").title=="Haven relay","not at computer")
	game.s.pos=Vector2(game.world.lookup("research_lab").p)+Vector2.DOWN
	check(board.panel(game.s,"desk").title=="Skyline computer","computer in reach")
	check(lookup("go:science:lab","desk")!="","linked research desk")

func fish() -> void:
	game.s.pos=Vector2(4,5)
	check(game.eco.gather(game.s,Vector2i(4,6),"fish")=="go:eco:fish","at pond")
	game.eco.act(game.s,game.eco.panel(game.s,"fish").rows[0].id)
	check(lookup("letter:silas")=="","no credit for casting")
	for i in 8:
		var safe: String=""
		for row: Dictionary in game.eco.panel(game.s,"fish").rows:
			if row.id.begins_with("line:") and not row.detail.contains("escapes"):
				safe=row.id
				break
		if safe=="" or game.eco.act(game.s,safe)=="close": break
	check(lookup("letter:silas")!="","angler reacts to actual catch")

func _initialize() -> void:
	quit(1)
	game.begin(1,1927,1)
	board=game.modules.posts
	var baseline:=var_to_bytes(game.s.flags)
	check(board.panel(game.s,"feed").body.contains("Offline"),"local simulation disclosed")
	check(lookup("letter:thomas")!="" and lookup("letter:harold")=="" and lookup("letter:rosalind")=="","first notices")
	check(not game.s.flags.has(Board.KEY) and var_to_bytes(game.s.flags)==baseline,"reading creates no entries")
	game.s.weather="rain"
	check(board.panel(game.s,"feed").body.contains("lantern koi"),"weather bulletin")
	game.s.weather="clear"
	game.s.flags.skywatch_day=game.s.day
	check(board.panel(game.s,"feed").body.contains("Signal received"),"crew returns")
	game.s.flags.erase("skywatch_day")
	game.s.story.ember=true
	check(board.panel(game.s,"letter:thomas").body.contains("farmhouse"),"hearth news")
	game.s.story.ember=false
	board.act(game.s,"relay:1:0:reply:harold:1")
	check(not game.s.flags.has(Board.KEY),"locked reply rejected")
	var stale:=lookup("take:supper")
	click("take:river")
	board.act(game.s,stale)
	check(game.s.flags[Board.KEY].job=="river","one task")
	game.s.trade({},{"fish":1})
	desk()
	check(lookup("file:river","desk")=="","bought fish cannot count")
	game.move_to("field","",0,1,Vector2.ZERO)
	fish()
	check(board.panel(game.s,"feed").body.contains("Verified"),"task shared")
	desk()
	var id:=lookup("file:river","desk")
	var gold:=game.s.gold
	game.s.pos=Vector2(0,3)
	board.act(game.s,id)
	check(game.s.gold==gold,"walk away before filing")
	game.s.pos=Vector2(game.world.lookup("research_lab").p)+Vector2.DOWN
	reload()
	click("file:river","desk")
	check(game.s.gold==gold+Board.PAY,"one stipend after reload")
	reload()
	board.act(game.s,id)
	check(game.s.gold==gold+Board.PAY and lookup("take:supper")=="","paid flag survives reload")
	var other:=lookup("reply:silas:1","letter:silas")
	var bond:int=game.s.social.bonds.silas
	click("reply:silas:0","letter:silas")
	board.act(game.s,other)
	check(game.s.social.bonds.silas==bond+5 and lookup("visit:silas","letter:silas")=="","branch and proximity")
	game.advance(1440)
	game.move_to("field","",0,1,Vector2.ZERO)
	game.s.pos=Vector2(game.world.lookup("silas").p)+Vector2.DOWN
	var bag:=game.s.bag.duplicate()
	game.s.bag={"sword":1,"wood":99*35}
	var visit:=lookup("visit:silas","letter:silas")
	board.act(game.s,visit)
	check(lookup("visit:silas","letter:silas")==visit and visit!="","full pack retains parcel")
	game.s.bag=bag.duplicate()
	click("visit:silas","letter:silas")
	check(game.s.count("berry")==bag.get("berry",0)+3 and game.s.social.bonds.silas==bond+13,"promised item and friendship")
	check(board.panel(game.s,"letter:silas").body.contains("map"),"follow-up note")
	click("take:supper")
	game.enter("tavern")
	game.s.pos=Vector2.ZERO
	game.s.trade({},{"stew":1})
	for cmd: String in ["list:stew","seat:","serve:stew"]:
		game.social.act(game.s,"bar:%d:%s"%[game.s.social.inn.rev,cmd])
	check(lookup("letter:harold")!="" and board.panel(game.s,"feed").body.contains("Verified"),"actual service")
	game.s.minute=1090
	check(board.panel(game.s,"feed").body.contains("dishes"),"closing time")
	desk()
	var unpaid:=lookup("file:supper","desk")
	check(unpaid!="","service can be filed")
	var wallet:=game.s.gold
	game.advance(1440)
	game.s.minute=450
	check(board.panel(game.s,"feed").body.contains("fed 1 yesterday"),"next morning ledger")
	board.act(game.s,unpaid)
	check(game.s.gold==wallet and lookup("take:voices")!="","unfiled job expires")
	click("take:voices","desk")
	game.move_to("field","",0,1,Vector2.ZERO)
	game.s.pos=Vector2(game.world.lookup("thomas").p)+Vector2.DOWN
	game.social.talk(game.s,"thomas")
	desk()
	click("file:voices","desk")
	check(game.s.gold==wallet+Board.PAY,"roll call verified")
	var bad: Dictionary=game.s.flags[Board.KEY].duplicate(true)
	bad.letters.silas=[2,1,false]
	game.s.flags[Board.KEY]=bad
	check(not Board.valid(game.s.flags) and board.panel(game.s,"feed").rows.size()==1,"bad entry")
	game.begin(2,1927,1)
	check(not game.s.flags.has(Board.KEY) and lookup("letter:silas")=="","record isolation")
	game.s.flags.field_studies={"classified":{"trout":1}}
	check(lookup("letter:rosalind")=="page:letter:rosalind","scientific notice")
	click("reply:rosalind:1","letter:rosalind")
	game.s.pos=Vector2(game.world.lookup("rosalind").p)+Vector2.DOWN
	var crystal:=game.s.count("crystal")
	click("visit:rosalind","letter:rosalind")
	check(game.s.count("crystal")==crystal+1,"alternate branch parcel")
	game.s.flags.erase("field_studies")
	reload()
	check(board.panel(game.s,"letter:rosalind").body.contains("stars"),"letter retained")
	for broken: Variant in [null,[],{"rev":1},false]:
		game.s.flags[Board.KEY]=broken
		check(not Board.valid(game.s.flags) and board.act(game.s,"relay:1:0:take:supper")=="","invalid relay ignored")
	print("Relay ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
