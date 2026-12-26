extends SceneTree
## Exercise the player commands and saved record, not just the food ledger.
const Market = preload("res://community/market.gd")
const Folio = preload("res://ui/folio.gd")
const Icons = preload("res://icons/icons.gd")
const Actors = preload("res://actors/actors.gd")
const Pack = preload("res://ui/pack_panel.gd")
const Session = preload("res://core/session.gd")
const Archive = preload("res://core/archive.gd")
const Pantry = preload("res://craft/pantry.gd")
const Home = preload("res://craft/home.gd")
const Works = preload("res://craft/workshop.gd")
const Tavern = preload("res://community/tavern.gd")
const Refuges = preload("res://community/refuges.gd")
const Stock = preload("res://craft/stock.gd")
var game := Session.new()
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL freshness ",label)

func command(request: String) -> bool:
	var s := game.s
	return game.pantry.act(s,request+":%d:%d"%[Pantry.serial(s),s.day])=="page:store"

func home() -> void:
	game.begin(1,317,1)
	game.enter("home")
	game.s.pos=Vector2(-4,1)

func _initialize() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	_run.call_deferred()

func _run() -> void:
	_herbs()
	_larder()
	_pack()
	_chest()
	_tavern()
	_refuge()
	_queue()
	_market()
	_mix()
	_migration()
	await _screen()
	print("Food freshness ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)

func _herbs() -> void:
	home()
	var s := game.s
	var starter := s.count("herb")
	check(s.trade({},{"herb":4,"fish":1}),"bundle fresh herbs")
	check(command("put:cold:herb:1") and s.flags.pantry.lots[0].until==13,"seven plus five at most")
	var archive := Archive.new("test_drying",true)
	check(archive.write(s) and archive.read_slot(1)!=null,"store dried and chilled herbs")
	game.advance(4*1440)
	check(s.count("herb")==starter+3 and s.count("fish")==0,"loom fibres last past fish expiry")
	game.advance(3*1440)
	check(s.count("herb")==starter,"one week expiry")
	check(command("take:0") and command("put:cold:herb:1") and s.flags.pantry.lots[0].until==13,"no refresh on cold return")
	game.advance(5*1440)
	check(s.flags.pantry.lots[0].spoiled,"even chilled bundles expire")

func _larder() -> void:
	home()
	var s := game.s
	check(s.trade({},{"fish":2}) and command("put:shelf:fish:2"),"first deposit")
	game.advance(2*1440)
	check(command("take:0") and command("put:shelf:fish:1"),"withdraw one and redeposit")
	check(s.flags.pantry.lots[1].until==4,"shelf loop preserves expiry")
	check(command("chill:1") and command("all:1") and command("put:cold:fish:1"),"reuse cold store")
	check(s.flags.pantry.lots[1].until==9,"icebox gives only one extension")
	game.advance(1440)
	check(s.flags.pantry.lots[0].spoiled and not s.flags.pantry.lots[1].spoiled,"one sibling stays chilled")
	check(command("all:1") and command("put:shelf:fish:1"),"cold back to shelf")
	check(not command("chill:1") and s.flags.pantry.lots[1].until==9,"cold credit cannot stack")
	game.advance(5*1440)
	check(s.flags.pantry.lots[1].spoiled,"cold lot expires at original deadline")

func _pack() -> void:
	home()
	var s:=game.s
	check(s.trade({},{"apple":2,"stew@1":1}),"day one pickup")
	game.advance(1440)
	check(s.trade({},{"apple":1,"stew@2":1}),"second pickup")
	s.hp = 10
	check(Works.eat(s,"apple",false),"eat one")
	check(not s.trade({"apple":3},{}),"overdraw blocked")
	game.advance(2*1440)
	check(s.count("apple")==1 and s.count("stew@1")==0 and s.count("stew@2")==1,"oldest spent first and grade preserved")
	game.advance(1440)
	check(s.count("apple")==0 and s.count("stew@2")==0,"second pickup deadline")

func _chest() -> void:
	home()
	var s:=game.s
	check(s.trade({},{"stew@2":4}) and command("put:shelf:stew@2:1") and command("seal:0"),"sealed graded meal")
	check(command("put:shelf:stew@2:3") and command("restock:all"),"bulk return two histories")
	check(Home.transfer(s,"home",true,"stew@2",3),"chest deposit")
	var db:=Archive.new("fresh_"+Crypto.new().generate_random_bytes(10).hex_encode())
	check(db.write(s),"write record")
	var saved:=db.read_slot(1)
	check(saved!=null,"reopen record")
	if saved==null:return
	game.restore(saved)
	s=game.s
	game.advance(1440)
	check(Home.transfer(s,"home",false,"stew@2",1),"withdraw one after reload")
	game.advance(2*1440)
	check(not s.craft.chests.home.has("stew@2") and s.count("stew@2")==1,"original deadlines survive chest and archive")
	check(command("put:shelf:stew@2:1") and s.flags.pantry.lots[0].until==0,"seal survives mixed transfer")

func _tavern() -> void:
	game.begin(1,317,1)
	game.enter("tavern")
	var s:=game.s
	check(s.trade({},{"stew":2}),"tavern supplies")
	for i:int in 2:
		Tavern.act(s,("bar:%d:list:stew"%s.social.inn.rev).split(":"))
	check(s.social.inn.stock.get("stew")==2,"two on slate")
	game.advance(2*1440)
	Tavern.act(s,("bar:%d:take:stew"%s.social.inn.rev).split(":"))
	check(s.count("stew")==1,"take back one")
	game.advance(1440)
	check(not s.social.inn.stock.has("stew") and s.count("stew")==0,"listed food and returns age together")

func _refuge() -> void:
	game.begin(1,912,1)
	var s:=game.s
	var at:=Vector2i(40,12)
	s.pos=Vector2(at)
	s.blocks[at]=["flag"]
	check(s.trade({},{"carrot":5}),"refuge supplies")
	Refuges.act(s,"site:0:0:deposit:carrot:5".split(":"))
	check(s.social.sites[at].goods.get("carrot")==5,"refuge deposit")
	game.advance(2*1440)
	Refuges.act(s,("site:0:%d:collect"%s.social.sites[at].rev).split(":"))
	check(s.count("carrot")>=5,"refuge returns stock")
	game.advance(1440)
	check(s.count("carrot")<=1,"refuge cannot renew carrots")

func _queue() -> void:
	game.begin(1,317,1)
	game.enter("tavern")
	var s:=game.s
	s.pos=Vector2(-5,-2)
	check(s.trade({},{"berry":4}),"brew supplies")
	game.advance(2*1440)
	check(Works.make(s,"ale",1,false,s.craft.serial) and Works.collect(s,Works.BAR,true),"cancel brew")
	game.advance(1440)
	check(s.count("berry")<=3,"refund follows ingredient date")
	check(s.trade({},{"berry":2}) and Works.make(s,"ale",1,false,s.craft.serial),"queue second brew")
	Works.tick(s,16.0)
	game.advance(3*1440)
	check(not s.craft.jobs.has(Works.BAR),"finished drink ages while uncollected")

func _market() -> void:
	game.begin(1,317,1)
	game.enter("shop")
	var s:=game.s
	s.gold=90
	check(s.trade({},{"berry":2}),"market fruit")
	game.advance(2*1440)
	var start:=s.gold
	var price:=Market.sell_price(s,0,"berry")
	Market.act(s,Market._ticket(s,"sell",0,"berry",price).split(":"))
	check(s.gold==start+price,"sold berry")
	Market.act(s,Market._ticket(s,"undo",0,"berry",price).split(":"))
	check(s.gold==start and s.count("berry")==5,"meal buyback")
	price=Market.sell_price(s,0,"berry")
	Market.act(s,Market._ticket(s,"sell",0,"berry",price).split(":"))
	Market.act(s,Market._ticket(s,"buy",0,"berry",Market.buy_price(s,0,"berry")).split(":"))
	check(s.count("berry")==5,"merchant repurchase")
	game.advance(1440)
	check(s.count("berry")==3,"neither market route resets age")
	check(s.trade({},{"stew@3":1}),"graded vendor supply")
	Market.act(s,Market._ticket(s,"sell",0,"stew@3",Market.sell_price(s,0,"stew@3")).split(":"))
	check(s.social.market.has("sale_food"),"daily shipment holds receipt")
	game.advance(1440)
	check(not s.social.market.has("sale_food"),"daily stock rotation clears receipts")

func _mix() -> void:
	home()
	var s:=game.s
	check(s.trade({},{"apple":2,"meat":1,"fish":1}) and command("put:shelf:meat:1") and command("put:shelf:fish:1"),"one shelf slot remains")
	game.advance(1440)
	check(s.trade({},{"apple":3}),"mix two harvest dates")
	var before:=var_to_bytes([s.bag,s.flags])
	check(not command("put:shelf:apple:5") and before==var_to_bytes([s.bag,s.flags]),"split needs two slots, no partial charge")
	check(command("take:0") and command("put:shelf:apple:5"),"split after freeing space")
	var lots: Array=s.flags.pantry.lots
	check(lots.size()==3 and lots[1].n==2 and lots[1].until==4 and lots[2].n==3 and lots[2].until==5,"split keeps count and age")
	check(command("restock:all"),"bulk receive both dates")
	s.craft.chests.home={"stone":99*Stock.CHEST}
	before=var_to_bytes([s.bag,s.craft.chests,s.flags])
	check(not Home.transfer(s,"home",true,"apple",1) and before==var_to_bytes([s.bag,s.craft.chests,s.flags]),"failed transfer leaves dates untouched")
	s.craft.chests.home={}
	game.advance(2*1440)
	check(s.count("apple")==3,"only later harvest remains")
	game.advance(1440)
	check(s.count("apple")==0,"later harvest expires on schedule")

func _migration() -> void:
	home()
	var s:=game.s
	s.flags.erase("food_lots")
	s.flags.pantry={"serial":1,"lots":[{"where":"cold","id":"stew@4","n":1,"until":9,"spoiled":false,"warned":false}]}
	var db:=Archive.new("fresh_old_"+Crypto.new().generate_random_bytes(10).hex_encode())
	check(db.write(s),"old record without bag dates")
	var loaded:=db.read_slot(1)
	check(loaded!=null,"old archive reload")
	if loaded==null: return
	game.restore(loaded)
	s=game.s
	game.advance(4*1440)
	check(s.count("berry")==3 and s.count("carrot")==1,"untouched old provisions retain grace")
	check(command("all:0") and command("put:cold:stew@4:1") and s.flags.pantry.lots[0].until==9,"legacy cold lot retains its date")
	check(s.trade({},{"apple":2}) and db.write(s),"save mixed record")
	var data: Dictionary = {}
	for key: String in db._types: data[key]=s.get(key)
	for bad: Variant in [null,{"sword":[{"n":1,"until":7,"cold":false}]},{"apple":[{"n":3,"until":7,"cold":false}]},{"apple":[{"n":1,"until":222,"cold":true}]},{"apple":[{"n":-2,"until":6,"cold":false}]},{"apple":[{"n":1,"until":6,"cold":"yes"}]}]:
		var altered:=data.duplicate(true)
		altered.flags.food_lots=bad
		check(not db._valid(altered,s.slot),"reject malformed food record")
	check(db.read_slot(1)!=null,"last valid save retained")
	check(Home.transfer(s,"home",true,"berry",1),"first legacy transfer applies timer")
	game.advance(3*1440)
	check(s.count("berry")==2 and not s.craft.chests.home.has("berry"),"moved unit ages, untouched stock remains")
	game.begin(2,215,1)
	check(not game.s.flags.has("food_lots") and not game.s.flags.has("chest_food"),"no cross-record food")

func _screen() -> void:
	home()
	var s:=game.s
	check(s.trade({},{"stew@2":2}),"freshness label setup")
	var page:=Folio.new()
	var host:=Control.new()
	root.add_child(host)
	host.add_child(page)
	page.setup(Icons.new(),Actors.new())
	page.set_touch_mode(true)
	for screen: Vector2 in [Vector2(1280,600),Vector2(1536,720),Vector2(1371,720),Vector2(1382.4,720),Vector2(1388,720)]:
		host.size=screen
		page.open_panel("craft:bag",game.craft.panel(s,"bag"),1.0)
		for i:int in 6: await process_frame
		var pack:=page.book as Pack
		for b:Button in page.rows:
			if b.get_meta("id")=="page:eat:stew@2":
				b.pressed.emit()
				break
		for i:int in 6: await process_frame
		check(pack._condition.visible and pack._condition.text.contains("day 4") and pack.commit.text=="Eat","graded meal and action "+str(screen))
		var size:=pack.grid.size
		var bar:=pack.scroll.get_v_scroll_bar().visible
		for i:int in 6: await process_frame
		check(size==pack.grid.size and pack.scroll.get_v_scroll_bar().visible==bar and pack.size==screen.floor(),"stable grid "+str(screen))
		check(pack._reader.get_global_rect().encloses(pack._condition.get_global_rect()) and host.get_global_rect().encloses(pack.commit.get_global_rect()),"age and button on screen "+str(screen))
		page.close()
	host.free()
