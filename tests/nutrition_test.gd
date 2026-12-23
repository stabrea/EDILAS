extends SceneTree
## Time, food and persistence exercise only an isolated test journey.
const Session = preload("res://core/session.gd")
const Archive = preload("res://core/archive.gd")
const Nutrition = preload("res://journey/nutrition.gd")
const Book = preload("res://craft/book.gd")
const Works = preload("res://craft/workshop.gd")
var checks := 0
var failures := 0

func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL Nutrition ",label)

func _initialize() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	var session := Session.new()
	session.begin(1,771,1)
	var s := session.s
	var db := Archive.new("test_nutrition_"+str(OS.get_process_id()),true)
	expect(Nutrition.level(s)==100 and not s.flags.has("fullness_v1"),"old saves get a read-only full stomach")
	var pack := session.craft.panel(s,"bag")
	expect(pack.rows.any(func(row: Dictionary) -> bool: return row.id=="page:uses:berry" and row.category=="Food"),"berries appear under Food")
	var berry := session.craft.panel(s,"uses:berry")
	expect(berry.rows.front().id=="eat:berry" and berry.rows.any(func(row: Dictionary) -> bool: return row.id=="page:recipe:trail_mix"),"snack and craft from same stock")
	expect(session.craft.act(s,"eat:berry")=="" and s.count("berry")==3,"full stomach protects ingredients")
	expect(Nutrition.quick_item(s)=="" and not Nutrition.eat_best(s) and s.count("berry")==3,"no wasted snack")
	expect(Nutrition.future_item(s)=="berry","a full pilgrim can preview the next snack")
	var baseline := s.mod("stamina")
	session.step(1.0/60.0,{})
	expect(Nutrition.level(s)<100 and Nutrition.level(s)>99.9,"real session tick")
	s.flags.fullness_v1 = 100.0
	s.battle.moving = true
	s.battle.aggro = false
	Nutrition.tick(s,1440.0)
	expect(is_equal_approx(Nutrition.level(s),52.0),"one full day of walking")
	s.flags.fullness_v1 = 100.0
	for frame in 14400:
		Nutrition.tick(s,0.1)
	expect(is_equal_approx(Nutrition.level(s),52.0),"independent of frame time")
	var before := Nutrition.level(s)
	for mode: String in ["arena","room"]:
		s.mode = mode
		Nutrition.tick(s,3600)
		expect(Nutrition.level(s)==before,"protected "+mode)
	s.mode = "field"
	Nutrition.tick(s,-1.0)
	Nutrition.tick(s,INF)
	session.advance(10)
	expect(Nutrition.level(s)==before,"no negative, nonfinite or skipped-time drain")
	var alerts := s.messages.size()
	Nutrition.tick(s,2500)
	Nutrition.tick(s,2500)
	expect(s.messages.size()==alerts+1,"one hungry notice only")
	expect(Nutrition.level(s)==0.0 and s.hp==s.max_hp and is_equal_approx(s.mod("stamina"),baseline-3),"nonlethal hunger")
	s.difficulty = 0
	expect(Nutrition.stamina_bonus(s)==0.0,"Story difficulty protects stamina")
	s.difficulty = 1
	s.hp = 50
	expect(Nutrition.quick_item(s)=="berry" and Nutrition.eat_best(s),"starter berry available")
	expect(s.hp==54 and s.count("berry")==2 and Nutrition.level(s)==10,"one berry restores HP and fullness")
	expect(Nutrition.eat_phase(s)==0 and not Nutrition.eat_best(s) and s.count("berry")==2,"bite animation prevents double spend")
	s.elapsed += 0.4
	expect(is_equal_approx(Nutrition.eat_phase(s),0.5),"mid bite")
	s.elapsed += 0.5
	expect(Nutrition.eat_phase(s)==-1.0,"bite finishes")
	expect(session.craft.act(s,"eat:berry")=="back" and s.count("berry")==1 and Nutrition.level(s)==20.0 and s.hp==58,"eat one from pack")
	expect(Works.eat(s,"poultice",true) and s.hp==88 and Nutrition.level(s)==20,"medicine heals only")
	session.move_to("room","home",0)
	s.pos = Vector2(session.world.lookup("stove").p)+Vector2.DOWN
	expect(Works.make(s,"stew",1,false,s.craft.serial),"home stove makes food")
	expect(Works.eat(s,"stew",false) and s.hp==100 and Nutrition.level(s)==75.0,"meal restores heart and fullness")
	expect(s.craft.buffs.Heart.item=="stew","buff preserved")
	s.elapsed += 1
	expect(s.trade({"berry":1},{"stew":1,"fish_pie":1,"camp_fish@1":1,"poultice":2}),"pack ingredients without changing equipped gear")
	expect(Nutrition.quick_item(s).is_empty() and not Nutrition.eat_best(s),"quick eat does not overwrite a buff or use valuable items")
	expect(s.count("stew")==1 and Nutrition.level(s)==75.0,"declined meal leaves inventory intact")
	expect(s.trade({},{"trail_mix":1}),"pack trail mix")
	expect(Nutrition.quick_item(s)=="trail_mix" and Nutrition.eat_best(s),"free role used")
	expect(Nutrition.level(s)==100.0 and s.craft.buffs.has("Vigor"),"ordinary meal supports buff stacking")
	expect(Works.eat(s,"camp_fish@1",true) and Nutrition.level(s)==100.0,"explicit replacement capped")
	for item: String in Book.MEALS:
		expect(Nutrition.nourishment(item)>0 and Works.meal_label(item).contains("food"),"meal reports nourishment "+item)
	s.flags.fullness_v1 = 9.5
	expect(db.write(s),"write synthetic slot "+db.error)
	var saved := db.read_slot(1)
	expect(saved!=null and is_equal_approx(Nutrition.level(saved),9.5),"read hunger value")
	if saved:
		session.restore(saved)
		session.rest()
		expect(Nutrition.level(saved)==40.0,"dawn restores a safe minimum")
		saved.flags.fullness_v1 = 82
		session.rest()
		expect(Nutrition.level(saved)==82.0,"rest preserves larger meal")
		saved.flags.fullness_v1 = "invalid"
		expect(Nutrition.level(saved)==100,"invalid legacy value")
	print("Nutrition ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
