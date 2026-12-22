extends SceneTree
## Disposable in-memory service fixture. Stock uses the real transaction code.
const State = preload("res://core/state.gd")
const Stock = preload("res://craft/stock.gd")
const Tavern = preload("res://community/tavern.gd")
const Market = preload("res://community/market.gd")
const Grid = preload("res://view/grid.gd")
const Habitation = preload("res://view/habitation.gd")
var checks := 0
var failures := 0

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("GROUP FAIL ",message)

func action(s: State, cmd: String, item: String = "") -> String:
	return "bar:%d:%s:%s" % [s.social.inn.rev,cmd,item]

func select(s: State, cmd: String, item: String = "") -> void:
	Tavern.act(s,PackedStringArray(action(s,cmd,item).split(":")))

func occupants(s: State) -> Dictionary:
	var grid := Grid.new()
	grid.frame(Vector2.ZERO,true,Vector2(1280,720))
	var entries: Array[Grid.Entry] = []
	Habitation.append_inn(s,grid,entries)
	var found := {}
	for entry: Grid.Entry in entries:
		if entry.id.begins_with("patron"):
			found[entry.id] = entry.cell
	return found

func _initialize() -> void:
	var s := State.new()
	s.social = {"inn":Tavern.initial()}
	s.trade_fn = Stock.trade
	s.mode = "room"
	s.place = "tavern"
	s.gold = 100
	s.bag = {"stew":4}
	select(s,"server")
	check(s.gold == 80 and s.social.inn.today.wages == 20,"wage once")
	for i: int in 4:
		select(s,"list","stew")
	var inn: Dictionary = s.social.inn
	check(s.count("stew")==0 and inn.stock.stew==4,"food transferred once")
	select(s,"seat")
	s.minute += 10
	select(s,"seat")
	s.minute += 10
	select(s,"seat")
	check(inn.table == 0 and inn.waiting.size()==2 and inn.turns==3,"three guests")
	check(inn.waiting[0].patron != 0 and inn.waiting[1].patron != 0 and inn.waiting[0].patron != inn.waiting[1].patron,"unique names")
	var seats := occupants(s)
	check(seats.size()==3 and seats.values().count(Vector2i(-3,2))==1 and seats.values().count(Vector2i(3,2))==1 and seats.values().count(Vector2i(5,2))==1,"three physical tables")
	var at_capacity := action(s,"seat")
	Tavern.act(s,PackedStringArray(at_capacity.split(":")))
	check(inn.turns==3 and inn.waiting.size()==2,"capacity enforced")
	var stale := action(s,"attend","0")
	var waiting_id: int = inn.waiting[0].patron
	s.minute += 20
	select(s,"attend","0")
	check(inn.table==waiting_id and inn.seated==490 and occupants(s)==seats,"switch keeps arrival and physical places")
	Tavern.act(s,PackedStringArray(stale.split(":")))
	check(inn.table==waiting_id and inn.waiting.size()==2,"stale command ignored")
	var serialized := var_to_bytes(inn)
	s.social.inn = bytes_to_var(serialized)
	inn = s.social.inn
	check(var_to_bytes(inn)==serialized and occupants(s)==seats,"queue survives serialization")
	var expected_price := Tavern._price(inn,"stew")
	var expected_tip := Tavern._tip(inn,Tavern._score(s,"stew"),expected_price)
	select(s,"serve","stew")
	check(inn.today.covers==1 and inn.stock.stew==3 and s.gold==80+expected_price+expected_tip,"payment and stock settled once")
	check(inn.today.paid==expected_price and inn.today.tips==expected_tip and inn.today.cost==Market.value("stew") and inn.today.wages==20,"single shared ledger")
	check(inn.table == 0 and inn.waiting.size()==1,"next named guest promoted")
	var old_action := action(s,"serve","stew")
	select(s,"serve","stew")
	Tavern.act(s,PackedStringArray(old_action.split(":")))
	check(inn.today.covers==2 and inn.stock.stew==2 and inn.waiting.is_empty() and inn.table>=0,"duplicate serving rejected")
	select(s,"refuse")
	check(inn.today.missed==1 and inn.table==-1 and inn.stock.stew==2,"refusal leaves stock")
	# Day closure counts every seated patron once without removing stock.
	select(s,"seat")
	select(s,"seat")
	check(Tavern._occupancy(inn)==2,"two waiting at close")
	Tavern.dawn(inn)
	check(inn.last.covers==2 and inn.last.missed==3 and inn.stock.stew==2,"closing reconciles all patrons")
	check(inn.table==-1 and inn.waiting.is_empty() and inn.server=="" and inn.turns==0,"shift reset")
	# Existing single-guest saves lack these newer fields.
	inn.erase("waiting")
	inn.erase("seat_slot")
	select(s,"seat")
	select(s,"seat")
	check(inn.waiting.size()==1 and inn.waiting[0].slot==1,"old save can seat a group")
	select(s,"attend","0")
	check(Tavern._occupancy(inn)==2 and occupants(s).size()==2,"old save can switch")
	print("GROUP service checks=",checks," failures=",failures)
	quit(int(failures != 0))
