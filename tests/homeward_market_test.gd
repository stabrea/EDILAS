extends SceneTree
## A new pilgrim can pay for the hides and still afford the smith.
const Game = preload("res://main.gd")
const Market = preload("res://community/market.gd")
var game := Game.new()
var checks := 0
var failures := 0

func check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL market ",reason)

func _initialize() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	run.call_deferred()

func offer() -> String:
	for row: Dictionary in Market.panel(game.s,false).rows:
		if row.id.contains(":buy:hide:"): return row.id
	return ""

func run() -> void:
	game.testing = true
	root.add_child(game)
	await process_frame
	game.session.begin(1,1927,0)
	game._activate()
	var s := game.s
	s.pos = Vector2(game.session.world.lookup("martha").p) + Vector2.DOWN
	game._open("social:shop")
	var funds := s.gold
	var hides := s.count("hide")
	var herbs := s.count("herb")
	var ticket := offer()
	check(ticket.ends_with(":buy:hide:15"), "opening quote")
	game._select(ticket)
	check(s.gold==funds-15 and s.count("hide")==hides+1,"first sale")
	var db := game.archive
	var saved := db.read_slot(s.slot)
	check(saved != null and saved.gold==s.gold and saved.count("hide")==hides+1,"closing after first receipt is safe")
	game._select(ticket)
	check(s.gold==funds-15 and s.count("hide")==hides+1,"stale ticket")
	ticket = offer()
	check(ticket.ends_with(":buy:hide:16"),"second quote")
	s.gold = 15
	game._select(ticket)
	check(s.gold==15 and s.count("hide")==hides+1 and offer()==ticket,"insufficient funds")
	s.gold = funds-15
	game._select(ticket)
	check(s.gold==funds-31 and s.gold>=42 and s.count("hide")==hides+2,"still enough for Garrett")
	game._resume()
	s.pos = Vector2(-4,3)
	game._open("craft:recipes")
	game._open("craft:recipe:hide_coat")
	var coat := "g%d"%s.craft.gear.next
	var order := "make:hide_coat:1:0:%d"%s.craft.serial
	game._select(order)
	check(s.count("hide")==hides and s.count("herb")==herbs-1 and s.craft.gear.instances.has(coat),"bench spends materials once")
	saved = db.read_slot(s.slot)
	check(saved != null and saved.craft.gear.instances.has(coat),"finished item saved before closing Pack")
	game._resume()
	game._open("craft:bag")
	game._select("gear-equip:"+coat)
	saved = db.read_slot(s.slot)
	check(saved != null and saved.craft.gear.equipped_armor==coat and saved.gold==funds-31,"equipped exact crafted copy survives restart")
	game._resume()
	s.pos = Vector2(game.session.world.lookup("martha").p) + Vector2.DOWN
	for n in 2: game.session.social.act(s,offer())
	check(Market._stock(s,0,"hide")==0,"four units per day")
	var sold_out := offer()
	var left := s.gold
	game.session.social.act(s,sold_out)
	check(s.gold==left,"no charge on empty shelf")
	game.session.advance(1440)
	check(Market._stock(s,0,"hide")==4,"next shipment")
	game.session.social.act(s,sold_out)
	check(s.gold==left,"yesterday’s offer cannot spend gold")
	game.queue_free()
	await process_frame
	print("Market ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
