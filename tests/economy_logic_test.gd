extends SceneTree
## Probe real combat, crafting, sales and the calendar in disposable records only.
const Session = preload("res://core/session.gd")
const Archive = preload("res://core/archive.gd")
const Gear = preload("res://craft/gear.gd")
const Home = preload("res://craft/home.gd")
const Works = preload("res://craft/workshop.gd")
const Food = preload("res://journey/nutrition.gd")
const Plans = preload("res://world/southbank.gd")
const Forge = preload("res://community/forge_trade.gd")
var game:=Session.new()
var checks:=0
var broken:=0

func expect(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		printerr("FAIL economy ",label)
		broken+=1

func _initialize()->void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	_equipment()
	_comfort()
	_water()
	_wall()
	_swim()
	print("Economy ",checks," checks, ",broken," failures")
	quit(1 if broken else 0)

func _equipment()->void:
	game.begin(1,1927,1)
	var s:=game.s
	s.pos=Vector2(7,1)
	for i in 750:game.step(1./30.,{"move":Vector2.ZERO})
	expect(Forge.on_tray(s) and game.social.act(s,"blade:buy:1")=="close","Garrett sells a second sword")
	expect(Works.make(s,"dagger",1,false,s.craft.serial),"dagger made by hand")
	var plain:String=s.craft.gear.equipped_weapon
	game.craft.act(s,"gear-equip:g2")
	expect(s.craft.gear.equipped_weapon=="g2" and Gear.weapon_multiplier(s)>1.1,"Garrett's keen blade")
	game.combat._next(s)
	expect(s.weapon=="dagger","swap away")
	var book:=Archive.new("test_economy",true)
	expect(book.write(s),"save while holding the dagger")
	var loaded:=book.read_slot(1)
	expect(loaded!=null,"reload equipment")
	if loaded==null:return
	game.restore(loaded)
	s=game.s
	game.combat._next(s)
	expect(s.craft.gear.equipped_weapon=="g2" and Gear.weapon_multiplier(s)>1.1,"return to the selected keen copy after reload")
	Gear.wear_weapon(s)
	expect(s.craft.gear.instances.g2.durability==99 and s.craft.gear.instances[plain].durability==100,"wear stays on selected copy")
	game.combat._next(s)
	expect(Gear.transfer(s,"home",true,"g2"),"store the preferred copy")
	game.combat._next(s)
	expect(s.craft.gear.equipped_weapon==plain,"a blade in a chest cannot be summoned")
	game.combat._next(s)
	var held:String=s.craft.gear.equipped_weapon
	var before:=s.stamina
	game.combat._begin(s,Vector2.RIGHT)
	expect(s.battle.windup>0 and s.stamina<before,"strike paid")
	game.craft.act(s,"gear-equip:"+plain)
	expect(s.weapon=="dagger" and s.craft.gear.equipped_weapon==held,"Pack cannot substitute a weapon after windup")
	s.battle.swing=0.
	s.battle.windup=0.
	for key:String in ["roll","hurt"]:
		s.battle[key]=.1
		game.craft.act(s,"gear-equip:"+plain)
		expect(s.weapon=="dagger","finish "+key+" before equipping")
		s.battle[key]=0.
	s.battle.echo=3
	s.battle.echo_time=1.0
	s.battle.chain=2
	s.battle.chain_time=.3
	s.battle.attack_buffer=.07
	game.craft.act(s,"gear-equip:"+plain)
	expect(s.weapon=="sword" and s.battle.echo==0 and s.battle.echo_time==0.,"Pack clears charged echo on style change")
	expect(s.battle.chain==0 and s.battle.chain_time==0. and s.battle.attack_buffer==0.,"switch drops combo and buffered attack")

func _place_near(area:Rect2i)->bool:
	var s:=game.s
	for x:int in range(area.position.x,area.end.x):
		for y:int in range(area.position.y,area.end.y):
			var p:=Vector2i(x,y)
			if s.blocked(p):continue
			s.pos=p
			if game.craft.can_place(s,p,"lantern")=="":return game.craft.place_block(s,p,"lantern")
	return false

func _comfort()->void:
	game.begin(1,1927,1)
	var s:=game.s
	expect(_place_near(Rect2i(-9,-4,9,9)),"place lantern on the old green")
	game.enter("home")
	expect(Home.hearth(s)==2,"old green no longer contributes to the moved house")
	game.begin(2,1927,1)
	s=game.s
	expect(_place_near(Plans.footprint(Plans.PLOTS.home).grow(4)),"place lantern by farmhouse")
	game.enter("home")
	expect(Home.hearth(s)==3,"light near the actual house counts")
	game.begin(3,1927,1,null,false)
	s=game.s
	expect(_place_near(Rect2i(-9,-4,9,9)),"legacy lantern")
	game.enter("home")
	expect(Home.hearth(s)==3,"old map keeps original hearth")

func _water()->void:
	game.begin(1,143,1)
	var s:=game.s
	var p:=Vector2i(3,3)
	s.pos=Vector2(3,4)
	s.blocks[p]=["garden"]
	s.craft.plots[p]={"stage":0,"wet":false}
	Home.garden(s,p,"hedge")
	s.day+=1
	s.weather="rain"
	Home.day(s)
	expect(s.craft.plots[p].growth==1,"first wet dawn")
	s.day+=1
	s.weather="clear"
	Home.day(s)
	expect(s.craft.plots[p].stage==1,"single shower cannot pay for two dawns")
	Home.garden(s,p,"water")
	s.day+=1
	Home.day(s)
	expect(s.craft.plots[p].stage==2,"second watering finishes crop")

func _wall()->void:
	game.begin(1,143,1)
	var s:=game.s
	s.pos=Vector2(10,8)
	var p:=Vector2i(12,8)
	var middle:=Vector2i(11,8)
	s.blocks[p]=["chest"]
	s.blocks[middle]=["wall"]
	s.craft.chests[p]={"ore":1}
	expect(not Home.transfer(s,p,false,"ore",1) and s.craft.chests[p].ore==1,"closed wall protects stock")
	s.blocks[middle]=["door"]
	expect(Home.transfer(s,p,false,"ore",1) and s.count("ore")==1,"retrieve across open door")
	s.blocks[middle]=["wall"]
	s.blocks[p]=["garden"]
	s.craft.plots[p]={"stage":2,"wet":false,"amount":2,"crop":"carrot"}
	Home.garden(s,p,"harvest")
	expect(s.craft.plots[p].stage==2,"cannot harvest through a wall")
	s.blocks[p]=["workbench"]
	expect(Works.station_key(s,"workbench")==null,"ordinary recipe cannot bypass the wall via a blocked workbench")
	s.blocks[middle]=["door"]
	expect(Works.station_key(s,"workbench")==p,"ordinary recipe can use adjacent door")


func _swim()->void:
	game.begin(1,1927,1)
	var s:=game.s
	s.hp=60
	s.flags.fullness_v1=40.
	s.pos=Vector2(4,8)
	expect(s.trade({},{"stew":1}),"stew packed")
	var before:=s.bag.duplicate()
	expect(Food.quick_item(s)=="" and not Food.eat_best(s),"no quick bite in the water")
	expect(game.craft.act(s,"eat:berry")=="" and game.craft.act(s,"eat:stew")=="","no pack meal while swimming")
	expect(s.bag==before and s.hp==60 and Food.level(s)==40. and not s.craft.buffs.has("Heart"),"no consumption or healing")
	expect(s.messages.back().contains("shore"),"explain how to eat")
	s.blocks[Vector2i(4,8)]=["bridge"]
	expect(Food.eat_best(s) and s.count("berry")==before.berry-1,"dry bridge allows a snack")
