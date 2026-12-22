extends SceneTree
const State = preload("res://core/state.gd")
const Craft = preload("res://craft/craft.gd")
const Market = preload("res://community/market.gd")
const Tavern = preload("res://community/tavern.gd")
const Kitchen = preload("res://kitchen/kitchen.gd")
var s := State.new()
var kitchen := Kitchen.new()
var craft := Craft.new()
var checks := 0
var failures := 0
var xp := 0
var at := true

func expect(ok: bool, name: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("KITCHEN FAIL ",name)

func input_id(op: String) -> String:
	return "%s:%d" % [op,s.flags.kitchen.serial]

func send(op: String) -> void:
	var id := input_id(op)
	var token: int = s.flags.kitchen.serial
	var menu := kitchen.panel(s, "table")
	var listed := false
	for button: Dictionary in menu.rows:
		if button.id == id:
			listed = true
	expect(listed, "Off-screen command " + id)
	kitchen.act(s,id)
	expect(s.flags.kitchen.serial==token+1, "token " + op)
	var after := var_to_bytes([s.flags,s.craft,s.bag,xp])
	kitchen.act(s,id)
	expect(var_to_bytes([s.flags,s.craft,s.bag,xp])==after,"duplicate "+op)

func _initialize() -> void:
	s.mode = "room"
	s.place = "home"
	s.difficulty = 1
	s.near_fn = func(id: String) -> bool: return at and id=="stove"
	s.trade_fn = craft.trade
	s.award_fn = func(_state: State, skill: String,n: int) -> void:
		expect(skill=="cooking","wrong skill")
		xp += n
	craft.start(s)
	kitchen.start(s)
	kitchen.forage(s,6)
	expect(s.flags.kitchen.jars.is_empty(),"locked region")
	s.unlocked = 6
	s.bag = {"fish":70,"carrot":70,"berry":70,"egg":70,"meat":70,"herb":70}
	var art := Image.create(58*7,58*4,false,Image.FORMAT_RGBA8)
	for region: int in 7:
		var item: String = Kitchen.DISH[region]
		expect(not Craft.Book.RECIPES.has(item) and Craft.Book.MEALS.has(item), "stove exclusivity")
		expect(Tavern.SIGNATURES.has(item) and Market.value(item)>0,"service "+item)
		for k: int in 40:
			kitchen.forage(s,region)
		for made: int in range(13):
			expect(kitchen._loss(Vector2i(1,0),kitchen._goal(region,made),3)==0,"goal")
		expect(s.flags.kitchen.jars[region]==Kitchen.CAP,"capacity")
		for step: int in 4:
			var img := kitchen._art.paint(region,step,1+step,step==3)
			art.blit_rect(img,Rect2i(0,0,58,58),Vector2i(region,step)*58)
		for serving: int in 6:
			var before := s.bag.duplicate()
			send("begin:%d"%region)
			send("hint")
			for j: int in 3:
				var choice := ""
				for row: Dictionary in kitchen.panel(s,"table").rows:
					if row.detail.contains("Harold’s pick"):
						choice = "move:" + str(row.id).get_slice(":",1)
						break
				if choice == "":
					quit(1)
					return
				send(choice)
			expect(s.flags.kitchen.pot.at==s.flags.kitchen.pot.goal,"hint reached goal")
			send("finish")
			expect(s.bag==before,"prep no debits")
			var id := kitchen._item(s,s.flags.kitchen.pot)
			expect(id==item+("@3" if serving < 5 else "@4"),"quality")
			var served := s.count(id)
			var doses: int = s.flags.kitchen.jars[region]
			send("plate")
			expect(s.count(id)==served+1 and s.flags.kitchen.jars[region]==doses-2,"plate and spice")
			for key: String in Kitchen.COST[region]:
				expect(s.count(key)==before[key]-1,"wrong bill")
			expect(Craft.Works.eat(s,id,true),"food buff")
			expect(s.craft.buffs.has(Craft.Book.MEALS[item][1]),"slot")
	expect(xp==420,"XP once")
	s.bag = {"carrot":2,"berry":2,"wood":99*34}
	kitchen.forage(s,0)
	send("begin:0")
	send("move:1")
	send("move:0")
	send("move:2")
	var stale := input_id("plate")
	var before_commit := var_to_bytes([s.bag,s.flags,s.craft,xp])
	kitchen.act(s,stale)
	expect(var_to_bytes([s.bag,s.flags,s.craft,xp]) == before_commit,"overflow unchanged")
	s.bag.wood = 2
	at = false
	kitchen.act(s,stale)
	expect(s.count("carrot")==2 and s.flags.kitchen.jars[0]==1,"station")
	at = true
	send("plate")
	expect(s.count("carrot")==1 and s.flags.kitchen.jars[0]==0,"recovery")
	if "--proof" in OS.get_cmdline_user_args():
		art.resize(art.get_width()*2,art.get_height()*2,Image.INTERPOLATE_NEAREST)
		art.save_png("res://kitchen/proof/pans.png")
	print("KITCHEN %d checks, %d failures. 7 regional dishes, 42 confirmed and eaten, full bag recovery." % [checks,failures])
	quit(1 if failures else 0)
