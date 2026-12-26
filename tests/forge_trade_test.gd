extends SceneTree
## World-driven production and one physical, equipable copy per sale.
const Session = preload("res://core/session.gd")
const State = preload("res://core/state.gd")
const Archive = preload("res://core/archive.gd")
const Gear = preload("res://craft/gear.gd")
const Stock = preload("res://craft/stock.gd")
const Forge = preload("res://community/forge_trade.gd")
var game := Session.new()
var checks := 0
var failures := 0

func expect(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL forge ",msg)

func restored(s: State) -> State:
	var archive := Archive.new("test_forge",true)
	var data := {}
	for key: String in archive._types:data[key] = s.get(key)
	return archive._hydrate(archive._encode(s.slot,1,var_to_bytes(data)),s.slot)

func work(s: State, seconds: float) -> void:
	s.elapsed+=seconds
	Forge.tick(s,seconds)

func _initialize() -> void:
	game.begin(1,1927,0)
	var s:=game.s
	expect(restored(s)!=null and not s.flags.has(Forge.KEY),"legacy record")
	s.pos=Vector2(7,1)
	var count:=s.count("sword")
	var initial_gold:=s.gold
	var current: String=s.craft.gear.equipped_weapon
	expect(Forge.counter(s),"at a working forge")
	for i in 23*30:game.step(1./30.,{"move":Vector2.ZERO})
	expect(s.flags.has(Forge.KEY) and not Forge.on_tray(s),"not for sale while unfinished")
	if not s.flags.has(Forge.KEY):quit(1);return
	expect(s.flags[Forge.KEY].till==0 and s.flags[Forge.KEY].due==24.,"real inputs paid")
	var before: Dictionary=s.flags[Forge.KEY].duplicate()
	for i in 12:game.social.panel(s,"forge")
	expect(before==s.flags[Forge.KEY],"inspection cannot advance work")
	var snapshot:=restored(s)
	expect(snapshot!=null,"save partway through")
	if snapshot==null:quit(1);return
	game.restore(snapshot)
	s=game.s
	for i in 30:game.step(1./30.,{"move":Vector2.ZERO})
	expect(Forge.on_tray(s),"sword placed on tray at second 24")
	expect(game.social.talk(s,"garrett")=="go:social:npc:garrett","talk to smith")
	var rows: Array=game.social.panel(s,"npc:garrett").rows
	expect(rows.any(func(a:Dictionary)->bool:return a.id=="page:forge"),"forge reachable in social menu")
	var request: String=game.social.panel(s,"forge").rows[0].id
	expect(request=="blade:buy:1","dated offer")
	s.pos=Vector2.ZERO
	expect(game.social.act(s,request)=="" and s.gold==initial_gold,"remote purchase denied")
	s.pos=Vector2(7,1)
	s.gold=Forge.PRICE-1
	expect(game.social.act(s,request)=="" and Forge.on_tray(s),"insufficient funds")
	s.gold=initial_gold
	var saved_bag:=s.bag.duplicate()
	s.bag.wood=99*Stock.CAPACITY
	expect(game.social.act(s,request)=="" and s.gold==initial_gold and Forge.on_tray(s),"no partial purchase")
	s.bag=saved_bag
	expect(game.social.act(s,"blade:buy:1:x")=="" and Forge.on_tray(s),"malformed token")
	var serial:="g%d" % s.craft.gear.next
	expect(game.social.act(s,request)=="close","buy from Garrett")
	expect(s.count("sword")==count+1 and s.gold==initial_gold-Forge.PRICE,"one item for exact price")
	expect(not Forge.on_tray(s) and s.flags[Forge.KEY].till==Forge.PRICE,"till and tray")
	expect(s.craft.gear.equipped_weapon==current,"keep previous weapon equipped")
	expect(Gear.equip(s,serial) and is_equal_approx(Gear.weapon_multiplier(s),1.12),"keen weapon ready")
	snapshot=restored(s)
	expect(snapshot!=null,"sale persisted")
	if snapshot==null:quit(1);return
	game.restore(snapshot)
	s=game.s
	expect(s.craft.gear.equipped_weapon==serial and s.flags[Forge.KEY].sold==s.day,"saved gear, sold stock")
	work(s,90)
	expect(not Forge.on_tray(s) and game.social.act(s,request)=="" and s.gold==initial_gold-Forge.PRICE,"no double sale")
	s.day+=1
	s.weather="rain"
	work(s,30)
	expect(not Forge.on_tray(s) and not Forge.counter(s),"rain suspends work")
	s.weather="clear"
	s.companion="garrett"
	work(s,30)
	expect(not Forge.on_tray(s),"cannot forge while traveling")
	s.companion=""
	s.minute=1110
	work(s,30)
	expect(not Forge.on_tray(s),"closed overnight")
	s.minute=520
	work(s,.1)
	expect(s.flags[Forge.KEY].till==Forge.PRICE-Forge.MATERIALS,"paid tomorrow's bill")
	work(s,55)
	expect(Forge.on_tray(s),"daily replacement")
	expect(game.social.act(s,request)=="" and Forge.on_tray(s),"old offer cannot buy new blade")
	s.day+=1
	work(s,99)
	expect(s.flags[Forge.KEY].batch==2 and Forge.on_tray(s),"unsold sword remains")
	expect(game.social.act(s,"blade:buy:2")=="close" and s.count("sword")==count+2,"carryover can sell once")
	expect(restored(s)!=null,"next day receipt valid")
	s.flags[Forge.KEY].stock=2
	expect(restored(s)==null,"corrupt ledger rejected")
	print("Forge ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
