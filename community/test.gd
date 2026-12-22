extends SceneTree
## Disposable fixtures, canonical stock operations. No user:// reads or writes.
const State = preload("res://core/state.gd")
const Social = preload("res://community/social.gd")
const Stock = preload("res://craft/stock.gd")
const Craft = preload("res://craft/craft.gd")
const Workshop = preload("res://craft/workshop.gd")
const Market = preload("res://community/market.gd")
const Voices = preload("res://community/voices.gd")
const Tavern = preload("res://community/tavern.gd")
const Notes = preload("res://community/guestbook.gd")
const World = preload("res://world/world.gd")

var service := Social.new()
var s: State
var world := World.new()
var checks := 0
var failures := 0

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		printerr("COMMUNITY FAIL   ",what)
		failures += 1

func nearby(id: String) -> bool:
	for a: Dictionary in world.anchors:
		if a.id == id and s.pos.distance_to(Vector2(a.p)) <= 2.4:
			return true
	return false

func fresh() -> void:
	s = State.new()
	service.start(s)
	s.trade_fn = Stock.trade
	s.mod_fn = service.bonus
	s.near_fn = nearby
	s.craft = {"serial":0, "mastery":{}, "jobs":{}, "finished":0, "collected":0, "hoppers":{}, "buffs":{}}
	world.configure(s)

func reload_fixture() -> void:
	var data := var_to_bytes([s.social, s.bag, s.blocks, s.gold, s.craft])
	var restored: Array = bytes_to_var(data)
	s.social = restored[0]
	s.bag = restored[1]
	s.blocks = restored[2]
	s.gold = restored[3]
	s.craft = restored[4]
	check(var_to_bytes([s.social, s.bag, s.blocks, s.gold, s.craft]) == data, "binary persistence")

func visit(id: String) -> void:
	var poi := world.lookup(id)
	check(not poi.is_empty(), "POI "+id)
	s.pos = Vector2(poi.p) + Vector2.DOWN

func row_id(page: String, starts: String) -> String:
	var panel := service.panel(s,page)
	for entry: Dictionary in panel.rows:
		if entry.label.begins_with(starts):
			return entry.id
	check(false, page + " missing entry " + starts)
	return ""

func choose(page: String, starts: String) -> String:
	var id := row_id(page,starts)
	if id:
		service.act(s,id)
	return id

func next_day() -> void:
	s.day += 1
	service.day(s)
	world.schedule(s)

func shop() -> void:
	fresh()
	visit("martha")
	s.gold = 700
	s.bag = {"seed":15}
	var first := choose("shop","Buy Seed")
	service.act(s,first)
	check(s.count("seed")==16 and s.gold==685,"ECON-01 first seed and duplicate")
	var second := row_id("shop","Buy Seed")
	reload_fixture()
	check(second == row_id("shop","Buy Seed"),"quotes stable")
	s.gold = 0
	service.act(s,second)
	check(s.count("seed")==16 and s.gold==0,"no funds")
	s.gold = 10000
	s.bag = {"sword":36}
	service.act(s,second)
	check(s.count("seed")==0 and s.gold==10000,"no room")
	s.bag = {}
	for _i: int in 7:
		choose("shop","Buy Seed")
	choose("shop","Buy Seed")
	check(s.count("seed")==7,"stock depleted")
	next_day()
	choose("shop","Buy Seed")
	check(s.count("seed")==8,"next delivery")
	s.bag["fish_pie@2"] = 1
	var gold := s.gold
	choose("sell","Sell Gold Fish Pie")
	reload_fixture()
	choose("shop","Buy back Gold Fish Pie")
	check(s.gold == gold and s.count("fish_pie@2") == 1,"quality buyback")
	var price := Market.buy_price(s,0,"herb")
	s.flags.faction = "free"
	check(Market.buy_price(s,0,"herb") < price,"free port discount")
	for i: int in 12:
		visit("town%d"%i)
		check(Market.city(s)==i,"city %d reachable"%i)
		check(service.panel(s,"market").rows.size() > 2,"vendor %d"%i)

func kitchen() -> void:
	fresh()
	s.mode = "room"
	s.place = "tavern"
	world.configure(s)
	s.bag = {"carrot":1, "herb":2, "berry":2}
	visit("stove")
	check(Workshop.make(s,"stew",1,true,0),"seasoned stew")
	check(s.bag == {"berry":2,"stew@1":1},"quantity debited on craft")
	visit("brew")
	check(Workshop.make(s,"ale",1,false,1),"brew")
	Workshop.tick(s,15.1)
	reload_fixture()
	check(Workshop.collect(s,"tavern:brew",false),"collect ale")
	visit("bar")
	var listed := choose("list","Silver Stew")
	service.act(s,listed)
	choose("list","Ale")
	choose("star","Silver Stew")
	check(s.social.inn.stock == {"stew@1":1, "ale":1} and s.bag == {},"food escrow")
	s.bag = {"sword":36}
	choose("take","Ale")
	check(s.social.inn.stock.has("ale") and not s.bag.has("ale"),"full pack return blocked")
	s.bag = {}
	choose("hire","Pip")
	choose("tavern","Seat")
	var serve := row_id("tavern","Serve Silver")
	reload_fixture()
	service.act(s,serve)
	service.act(s,serve)
	var inn: Dictionary = s.social.inn
	check(inn.today.covers == 1 and inn.stock == {"ale":1},"once-only table")
	check(inn.today.paid == 92 and inn.today.tips == 46 and inn.today.wages == 20 and s.gold==208,"ECON-02 exact settlement")
	check(inn.total == 1 and inn.today.cost==45 and inn.rep==10 and inn.dirty==1,"renown, food, plates")
	choose("tavern","Wash")
	check(inn.dirty == 0,"plates cleaned")
	choose("tavern","Seat")
	next_day()
	check(inn.last.missed==1 and inn.stock=={"ale":1} and inn.table<0 and inn.server=="","close with guest")
	choose("take","Ale")
	check(inn.stock.is_empty() and s.count("ale")==1,"stock returned")
	check(service.panel(s,"books").body.contains("73g margin"), "ledger renders")
	for d: int in 7:
		s.bag = {"stew":3}
		for j: int in 3:
			choose("list","Stew")
		var before := s.gold
		choose("hire","Ada")
		for j: int in 3:
			choose("tavern","Seat")
			choose("tavern","Serve")
		check(inn.today.covers == 3 and inn.today.cost == 90 and inn.today.wages == 15 and inn.dirty==0,"week stock day %d"%d)
		check(before + inn.today.paid + inn.today.tips - inn.today.wages == s.gold, "week receipts day %d"%d)
		next_day()
	check(inn.total == 22 and s.bag.is_empty() and inn.stock.is_empty(),"week balance")

func bonds() -> void:
	fresh()
	for id: String in Voices.PEOPLE:
		if id == "wanderer":
			continue
		s.mode = "room" if id == "harold" else "field"
		s.place = "tavern" if id == "harold" else ""
		world.configure(s)
		visit(id)
		check(service.talk(s,id)=="go:social:npc:"+id,"open once")
		service.talk(s,id)
		check(s.social.bonds[id]==20,"daily talk")
		for ending: String in ["paradise","sacrifice","ascension",""]:
			s.ending = ending
			check(service.panel(s,"npc:"+id).body.length()>20,"NPC "+id+" "+ending)
	fresh()
	visit("lily")
	s.bag = {"berry":20,"seed":4,"iron":1,"crystal":2}
	for j: int in 11:
		service.talk(s,"lily")
		var give := choose("gift:lily","Give Berry")
		service.act(s,give)
		if j == 0:
			check(s.count("berry")==19 and s.social.bonds.lily==100,"one gift")
		if j == 1:
			choose("errand:lily","Bring")
			service.act(s,"help:lily")
			choose("errand:lily","Sit")
			check(s.count("seed")==1 and s.gold==125 and s.social.bonds.lily==430,"personal request once")
		if j == 3:
			check(s.social.bonds.lily == 790,"birthday multiplier")
		if j == 4:
			choose("promise:lily","Offer")
			reload_fixture()
			check(s.social.partner=="lily","opt-in")
		if s.social.bonds.lily >= 1100:
			break
		next_day()
	choose("promise:lily","Exchange")
	check(s.social.married and s.social.bonds.lily==1200,"marriage")
	choose("npc:lily","Travel")
	check(s.companion == "lily","companion recruited")
	var here := s.pos
	s.pos = Vector2(130,170)
	check(service.act(s,"speak:lily")=="go:social:companion:lily","field discussion")
	check(service.panel(s,"companion:lily").body.contains("Traveling with you"),"companion label")
	s.pos = here
	service.death(s)
	service.act(s,"ally:lily")
	check(s.companion=="" and s.social.injury.lily==s.day+1,"one day recovery")
	next_day()
	service.act(s,"ally:lily")
	check(s.companion=="lily","return")
	visit("thomas")
	s.bag = {"carrot":3,"fish":2,"berry":4}
	choose("repair","Open")
	check(s.bag == {} and s.mod("stamina") == 1.0, "pantry")
	s.bag = {"stew":1,"stew@2":1,"stew@4":1,"ale@3":1,"fish_pie@1":1}
	check(service.panel(s,"repair").rows[2].detail.contains("Gold Stew"), "show grades")
	choose("repair","Host")
	check(s.bag == {"stew@4":1} and s.mod("sell")==0.05, "lowest grades first")
	visit("martha")
	s.social.bonds.martha = 120
	choose("errand:martha","Bring")
	check(s.bag.is_empty() and s.social.done.has("martha"), "chef mastery won't block errands")
	visit("thomas")
	while s.day < 12:
		next_day()
	s.bag = {"wood":3}
	choose("town","Lantern")
	service.act(s,"festival")
	check(s.bag == {"wood":2} and s.social.festival == 12, "festival once")

func town() -> void:
	fresh()
	var at := Vector2i(40,12)
	s.pos = Vector2(at)
	s.blocks[at] = ["flag"]
	s.blocks[at + Vector2i.LEFT] = ["bed"]
	s.blocks[at + Vector2i.RIGHT] = ["workbench"]
	var snap := var_to_bytes(s.social)
	service.panel(s,"town")
	service.panel(s,"site:0")
	check(var_to_bytes(s.social)==snap,"SETTLE-01 passive inspection")
	choose("site:0","Sponsor")
	choose("role:0:Rowan","Forester")
	s.pos = Vector2.ZERO
	next_day()
	service.day(s)
	reload_fixture()
	var home: Dictionary = s.social.sites[at]
	check(home.goods=={"wood":3} and s.gold==75,"one day of work")
	choose("site:0","Stored")
	check(s.count("wood")==0,"no remote transfer")
	s.pos = Vector2(at)
	s.bag = {"sword":36}
	choose("site:0","Collect")
	check(home.goods=={"wood":3},"full bag")
	s.bag = {}
	var collect := choose("site:0","Collect")
	service.act(s,collect)
	check(home.goods=={} and s.count("wood")==3,"collect exactly once")
	for i: int in range(1,10):
		s.blocks[at+Vector2i(0,i)] = ["floor","bed" if i < 3 else ("stove" if i==3 else "wall")]
	choose("site:0","Sponsor")
	choose("site:0","Sponsor")
	choose("role:0:Dara","Guard")
	choose("role:0:Tam","Forester")
	choose("site:0","Charter the guild")
	choose("route:0","Send Wood")
	choose("site:0","Levy tax")
	next_day()
	check(home.gold==18 and home.goods.wood==5,"ECON-03 caravan, levy, focus")
	while s.day < 7:
		next_day()
	check(home.raid==8,"raid warning")
	var before: int = home.gold
	next_day()
	check(home.raid==0 and home.gold>=before+30 and home.wounded==0,"guard holds")
	while s.day < 14:
		next_day()
	for i: int in range(4,10):
		s.blocks[at+Vector2i(0,i)] = ["floor","garden"]
	before = home.gold
	next_day()
	check(home.wounded==17 and home.gold==before,"breach pauses route")
	next_day()
	check(home.gold==before,"wounded")
	next_day()
	check(home.gold>before, "recovery")
	for i: int in 9:
		next_day()
	check(home.goods.wood<=24,"bounded holdings")

func letters() -> void:
	for choice: int in [0,1]:
		fresh()
		s.mode = "room"
		s.place = "tavern"
		world.configure(s)
		visit("bar")
		for index: int in Notes.GUESTS.size():
			var guest: String = Notes.GUESTS[index]
			var food: String = Tavern.PATRONS[index][1]
			var offer: Array = Notes.NOTES[guest][choice+2]
			# Place each patron at a table. Serving, billing and the offer
			# that follows are resolved by ordinary panel actions.
			s.social.inn.table = index
			s.social.inn.seated = s.minute
			s.social.inn.stock[food] = 1
			s.social.inn.dirty = 0
			if index == 0:
				s.flags.depths = {"verdict":"done"}
				check(service.panel(s,"tavern").body.contains("count the windows"),"strata reaction")
			choose("tavern","Serve")
			check(s.social.inn.answers[guest] == -1,"note left "+guest)
			var page := "notes:"+guest
			var cmd := row_id(page,offer[0])
			s.bag = {}
			service.act(s,cmd)
			check(s.social.inn.answers[guest] == -1, "request still open")
			s.bag = offer[1].duplicate()
			service.act(s,cmd)
			check(s.bag == (offer[2] if choice == 0 else {}),"exact letter reward")
			check(service.panel(s,page).body.contains(offer[3]),"ending "+guest)
			reload_fixture()
			service.act(s,"letter:%s:%d"%[guest,1-choice])
			check(s.social.inn.answers[guest] == choice, "no overwrite")
		check(Tavern._ambience(s) == 3*choice,"lamp warmth")
		check(Tavern._limit(s.social.inn) == 4+choice, "extra seats")
		check(Tavern._tip(s.social.inn,80,100) == 30+2*choice, "return tips")
		s.social.inn.dirty = 2
		next_day()
		check(s.social.inn.dirty == 2-choice, "apprentice")

func built_sites() -> void:
	fresh()
	var craft := Craft.new()
	s.craft = {}
	craft.start(s)
	s.tile_fn = world.tile
	s.unlocked = 3
	s.bag = {"wood":100,"stone":100,"hide":3}
	var visited: Array[Vector2i] = []
	for site: int in range(3):
		var located := false
		for dx: int in range(35,58):
			for y: int in range(-8,8):
				var tile := Vector2i(dx+site*37,y)
				s.pos = Vector2(tile)
				if not craft.can_place(s,tile,"flag").is_empty():
					continue
				if s.tile(tile+Vector2i.LEFT).solid or s.tile(tile+Vector2i.RIGHT).solid:
					continue
				if s.tile(tile+Vector2i.LEFT).object or s.tile(tile+Vector2i.RIGHT).object:
					continue
				if s.tile(tile+Vector2i.LEFT).protected or s.tile(tile+Vector2i.RIGHT).protected:
					continue
				if s.tile(tile+Vector2i.LEFT).ground=="hazard" or s.tile(tile+Vector2i.RIGHT).ground=="hazard":
					continue
				if int(s.tile(tile+Vector2i.LEFT).region)>3 or int(s.tile(tile+Vector2i.RIGHT).region)>3:
					continue
				check(craft.place_block(s,tile,"flag"),"place settlement flag")
				visited.append(tile)
				check(not craft.place_block(s,tile,"remove"),"flag permanent")
				check(craft.place_block(s,tile+Vector2i.LEFT,"bed"),"place settlement bed")
				check(craft.place_block(s,tile+Vector2i.RIGHT,"workbench"),"place joinery")
				var page := "site:%d"%site
				choose(page,"Sponsor")
				choose(row_id(page,"Assign").trim_prefix("page:"),"Forester")
				located = true
				break
			if located:
				break
		check(located,"find and staff settlement")
	check(visited.size()==3 and s.social.sites.size()==3, "three staffed sites")
	next_day()
	reload_fixture()
	for p: Vector2i in visited:
		check(s.social.sites[p].goods=={"wood":3},"independent production")
	s.pos=Vector2(visited[1])
	choose("site:1","Collect")
	check(s.social.sites[visited[1]].goods.is_empty() and s.social.sites[visited[0]].goods=={"wood":3},"independent collection")
	check(s.count("wood")==61 and s.count("stone")==91 and s.count("hide")==0,"materials conserved")

func second_pilgrimage() -> void:
	fresh()
	s.mode = "room"
	s.place = "tavern"
	world.configure(s)
	s.chapter = 3
	check(service.talk(s,"wanderer") == "", "first game stays undisclosed")
	s.cycle = 1
	s.chapter = 2
	check(service.talk(s,"wanderer") == "", "future chapter stays undisclosed")
	s.chapter = 3
	var open := row_id("tavern","Join the Wanderer")
	check(service.act(s,open) == "go:social:npc:wanderer", "guest at the window")
	s.bag = {"seed":12,"carrot":2,"crystal":2,"iron":1}
	for i: int in 12:
		service.talk(s,"wanderer")
		choose("gift:wanderer","Give Seed")
		if i == 0:
			choose("errand:wanderer","Bring")
			choose("errand:wanderer","Sit")
		if s.social.bonds.wanderer >= 800 and s.social.partner == "":
			choose("promise:wanderer","Offer")
		if s.social.bonds.wanderer >= 1100:
			break
		next_day()
	choose("promise:wanderer","Exchange")
	reload_fixture()
	check(s.social.married and s.social.partner=="wanderer" and s.social.bonds.wanderer==1200,"Wanderer vows")
	for ending: String in ["paradise","sacrifice","ascension"]:
		s.ending = ending
		check(service.panel(s,"npc:wanderer").body.contains(Voices.AFTERMATH[ending].wanderer),"Wanderer ending")

func signature_service() -> void:
	fresh()
	s.mode = "room"
	s.place = "tavern"
	s.chapter = 7
	s.unlocked = 6
	world.configure(s)
	visit("bar")
	var origin: Dictionary = {}
	var menu := service.panel(s,"pennants")
	for base: String in Tavern.SIGNATURES:
		var pair: Array = Tavern.SIGNATURES[base]
		check(Market.FOODS.has(base) and Market.value(base) > 0 and Market.value(base+"@4")==5*Market.value(base),"signature value "+base)
		check(menu.rows.any(func(row: Dictionary) -> bool: return str(row.get("detail","")).contains(Market.title(base))),"pairing visible")
		origin[pair[0]] = base
	var gold := s.gold
	# Stock the bar with finished grades. Do not force guests or reputation.
	for dish: String in Tavern.SIGNATURES:
		s.bag[dish+"@1"] = 40
	s.bag.ember_cordial = 40
	for cycle: int in 40:
		var inn: Dictionary = s.social.inn
		if inn.turns >= Tavern._limit(inn):
			next_day()
		var guest := Tavern._guest(s)
		var food: String = origin.get(guest,"ember_cordial")
		var item := food+"@1" if guest in origin else food
		var qty := s.count(item)
		choose("list",Market.title(item))
		choose("tavern","Seat")
		check(inn.table == guest and service.panel(s,"tavern").body.contains(Market.title(food)), "seated preference")
		choose("tavern","Serve")
		check(inn.table == -1 and s.count(item)==qty-1 and inn.stock.is_empty(),"single signature debit")
		if guest in origin:
			var pairing: Array = Tavern.SIGNATURES[food]
			check(inn.note.contains(pairing[3]) and inn.pennants.has(pairing[1]),"earned "+food)
		choose("tavern","Wash")
		if inn.get("pennants",{}).size() == 7:
			break
	reload_fixture()
	check(Tavern._ambience(s)==7 and s.gold>gold and s.social.inn.rep >= 30, "seven persistent pennants")
	var item := "sunrise_roast@1"
	var held := s.count(item)
	s.mode="field"
	s.place=""
	world.configure(s)
	visit("town6")
	gold = s.gold
	choose("sell","Sell Silver Sunrise Roast")
	check(s.gold>gold and s.count(item)==held-1,"regional sale")
	choose("shop","Buy back Silver Sunrise Roast")
	check(s.gold==gold and s.count(item)==held,"signature quality buyback")

func _initialize() -> void:
	shop()
	kitchen()
	bonds()
	town()
	letters()
	built_sites()
	second_pilgrimage()
	signature_service()
	check(checks>=350,"incomplete fixture run")
	print("COMMUNITY checks=", checks, " failures=", failures)
	quit(int(failures != 0))
