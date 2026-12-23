extends SceneTree
## Use only a disposable player. Exercise movement through the actual simulation.
const Session = preload("res://core/session.gd")
const Archive = preload("res://core/archive.gd")
const State = preload("res://core/state.gd")
const Swimming = preload("res://journey/swimming.gd")
const Space = preload("res://combat/space.gd")
const Hero = preload("res://pilgrimage3d/hero.gd")
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL swimming ",label)

func row(rows: Array, id: String) -> Dictionary:
	for item: Dictionary in rows:
		if item.id.begins_with(id):
			return item
	return {}

func _test_fins() -> void:
	var hero := Hero.new()
	hero.configure({},false)
	hero.set_fins(true)
	hero.pose(0.2,1.0,"swim",0.0)
	check(hero._fins.size()==2,"paired fins on both ankles")
	if hero._fins.size()==2:
		var left: MeshInstance3D = hero._fins[0]
		var right: MeshInstance3D = hero._fins[1]
		check(left.visible and right.visible and left.mesh==right.mesh and left.mesh.get_surface_count()==1,"shared visible fin surface")
		var stride := hero._thighs[0].rotation.x-hero._thighs[1].rotation.x
		hero.pose(0.2+PI/10.0,1.0,"swim",0.0)
		check(stride*(hero._thighs[0].rotation.x-hero._thighs[1].rotation.x)<0,"flutter kick alternates")
		check(left==hero._fins[0] and right==hero._fins[1],"pose reuses fins")
		hero.pose(0.8,1.0,"walk",0.0)
		check(not left.visible and not right.visible,"fins stowed on land")
		hero.configure({"outfit":1},false)
		hero.pose(1.0,0.9,"swim",0.0)
		check(hero._fins.size()==2 and hero._fins[0].visible,"changing clothes preserves gear")
		hero.set_fins(false)
		check(not hero._fins[0].visible,"stow instantly")
	hero.free()

func _initialize() -> void:
	quit(1)
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		return
	var session := Session.new()
	session.begin(1,1927,1)
	var s := session.s
	var fish := Vector2i(4,6)
	s.pos = Vector2(4,5)
	check(not Swimming.active(s),"shore stays dry")
	check(s.blocked(fish) and not Space.fits(s,Vector2(fish)),"water remains solid to ordinary ground actors")
	check(Space.fits(s,Vector2(fish),true),"outdoor fish tiles allow swimming")
	check(not Space.move_safe(s,s.pos,Vector2.DOWN*4).is_equal_approx(Vector2(4,9)),"land-only sweep cannot cross pond")
	check(session.eco.gather(s,fish,"fish") == "go:eco:fish","line casts from shore")
	for tick in 60:
		session.step(1.0/60.0,{"move":Vector2.DOWN})
	check(Swimming.active(s) and s.battle.moving and s.pos.y > 6.5,"stepping into the millpond swims without gear")
	check(s.flags.get("swim_hint",false),"first crossing explains gear")
	var middle := Vector2(4,8)
	s.pos = middle
	s.modifiers["speed"] = 0.6
	for tick in 30:
		session.step(1.0/60.0,{"move":Vector2.RIGHT,"dodge":true,"attack":true})
	var normal_distance := s.pos.x-middle.x
	check(absf(normal_distance-Swimming.PADDLE/2.0)<0.002,"no land sprint or roll exploit")
	check(s.battle.swing<=0 and s.battle.roll<=0,"no underwater weapon swing")
	s.pos = middle
	session.craft.act(s,"fins:on")
	check(not Swimming.equipped(s),"cannot equip missing fins")
	var old_wood := s.count("wood")
	var old_herbs := s.count("herb")
	check(not row(session.craft.panel(s,"recipes:hand").rows,"page:recipe:reed_fins").is_empty(),"hand recipe")
	var recipe := row(session.craft.panel(s,"recipe:reed_fins").rows,"make:reed_fins:1:")
	check(not recipe.is_empty(),"one pair craft action")
	if recipe.is_empty():
		return
	session.craft.act(s,recipe.id)
	session.craft.act(s,recipe.id)
	check(s.count(Swimming.FINS)==1 and s.count("wood")==old_wood-2 and s.count("herb")==old_herbs-1,"single charge even on stale double tap")
	var equip := row(session.craft.panel(s,"bag").rows,"fins:on")
	check(equip.get("category","") == "Gear" and not Swimming.equipped(s),"equipping is deliberate")
	session.craft.act(s,equip.id)
	check(Swimming.equipped(s),"equipped from pack")
	for tick in 30:
		session.step(1.0/60.0,{"move":Vector2.RIGHT})
	check(absf(s.pos.x-middle.x-Swimming.KICK/2.0)<0.002 and s.pos.x-middle.x>normal_distance*1.5,"fins make swimming faster")
	var archive := Archive.new("swim_"+str(Time.get_ticks_usec()),true)
	var pos := s.pos
	check(archive.write(s),"snapshot in water "+archive.error)
	var saved := archive.read_slot(1)
	check(saved != null,"read in water "+archive.error)
	if saved == null:
		return
	session = Session.new()
	session.restore(saved)
	s = session.s
	check(s.pos == pos and Swimming.active(s) and Swimming.equipped(s),"exact location and equipment after reload")
	var before := s.bag.duplicate(true)
	session.craft.act(s,"fins:off")
	check(not Swimming.equipped(s) and before == s.bag,"unequip costs nothing")
	for tick in 125:
		session.step(1.0/60.0,{"move":Vector2.UP})
	check(s.pos.y < 5.5 and not Swimming.active(s),"return to shore")
	var span := Vector2i(5,7)
	s.blocks[span] = ["bridge"]
	s.pos=Vector2(span)
	check(not Swimming.active(s) and Space.fits(s,s.pos),"bridge is a dry path")
	s.blocks[span] = ["wall"]
	check(not Space.fits(s,s.pos,true),"built wall impassable")
	var fake := State.new()
	fake.block_fn = func(_p: Vector2i) -> bool: return true
	fake.tile_fn = func(p: Vector2i) -> Dictionary:
		return {"ground":"water" if p.x!=3 else "hazard","region":1 if p.x==2 else 0,"swimmable":p.x!=4}
	check(Space.fits(fake,Vector2.ONE,true),"unlocked outdoor water")
	check(not Space.fits(fake,Vector2(2,1),true),"locked region remains sealed")
	check(not Space.fits(fake,Vector2(3,1),true),"hazard cannot be swum")
	check(not Space.fits(fake,Vector2(4,1),true),"solid footprint cannot be swum")
	fake.mode = "dungeon"
	check(not Space.fits(fake,Vector2.ONE,true),"dungeon water remains a puzzle obstacle")
	_test_fins()
	print("Swimming checks ",checks,", failures ",failures)
	quit(1 if failures else 0)
