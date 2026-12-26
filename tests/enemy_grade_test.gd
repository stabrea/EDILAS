extends SceneTree
## Exercised in memory only. Enemies and field guide are the production types.
const Catalog = preload("res://combat/catalog.gd")
const Combat = preload("res://combat/combat.gd")
const Encounter = preload("res://combat/encounters.gd")
const State = preload("res://core/state.gd")
const Stock = preload("res://craft/stock.gd")
const View = preload("res://pilgrimage3d/combat_effects.gd")
var checks := 0
var failures := 0

func check(passed: bool, what: String) -> void:
	checks += 1
	if not passed:
		printerr("FAIL enemy threat ",what)
		failures += 1

func _initialize() -> void:
	var grades := {}
	var combat := Combat.new()
	for species: String in Catalog.SPECIES:
		var grade := Catalog.threat_grade(species)
		grades[grade] = true
		var idx := Catalog.THREAT.find(grade)
		check(idx>=0 and View.GRADE_INK.has(grade),"known grade "+species)
		check(Catalog.threat_grade(species,true)==Catalog.THREAT[mini(5,idx+1)],"one elite step")
		check(Catalog.threat_grade(species,true,true)==Catalog.THREAT[mini(5,idx+2)],"no double-counting elite sentinels")
		if species in Catalog.TITANS: check(grade=="S","titan grade ceiling")
	check(grades.size()==6,"all six threat grades represented")
	check(Catalog.threat_grade("Green Slime")=="E" and Catalog.threat_grade("Wild Wolf")=="D","starter order")
	check(Catalog.threat_grade("unknown")=="?","no invented grade")
	for mode: String in ["field","dungeon","shadow_field"]:
		for tier in 3:
			var s := State.new()
			s.mode = mode
			s.difficulty = tier
			s.place = "dungeon0" if mode=="dungeon" else ""
			combat.start(s)
			var wolf := Encounter.create(s,"wolf",Vector2(1,1),0,"Wild Wolf","Burning")
			check(View.grade_for(wolf)=="C","elite wolf at all difficulties")
			wolf.hp=0.05
			s.level=50
			wolf.active=true
			var before:=var_to_bytes(wolf)
			check(View.grade_for(wolf)=="C" and before==var_to_bytes(wolf),"stable and read-only")
			s.battle.by_kind["Wild Wolf"]=3
			var guide:Dictionary=combat.panel(s,"guide")
			check(guide.rows[0].label.contains("Threat D") and guide.rows[0].detail.contains("Weak to"),"spoken base grade and weakness")
			check(guide.rows[0].id=="page:entry:Wild Wolf","navigation unchanged")
			var entry:Dictionary=combat.panel(s,"entry:Wild Wolf")
			check(entry.title=="Wild Wolf" and entry.body.contains("Base threat D"),"guide entry retains creature identity")
	for scale_ui: float in [1.0,1.14]:
		var viewport:=Rect2(0,0,1280,720)
		var occupied: Array[Rect2] = []
		for i in 5:
			var hp := View.meter_bounds(Vector2(480,300),54*scale_ui,scale_ui,true,occupied,viewport)
			check(occupied.back().encloses(hp),"bar within warning and grade footprint")
			for j in i:
				check(not occupied[j].intersects(occupied.back()),"overlapping pack separated")
		for p: Vector2 in [Vector2(-1,22),Vector2(1279,697)]:
			var hp:=View.meter_bounds(p,94*scale_ui,scale_ui,true,occupied,viewport)
			check(viewport.encloses(occupied.back()) and viewport.encloses(hp),"edge badge is visible")
	# Compare a legal strike outside Haven with and without reading the grade.
	var first := strike(combat,true,Vector2(12,0))
	var second := strike(combat,false,Vector2(12,0))
	check(first==second and first[0]<35 and first[1]<100,"reading the threat does not alter hits or stamina")
	# At the original origin the lamps repel the wolf before impact. Reading
	# the same grade must neither break protection nor refund a spent swing.
	first = strike(combat,true,Vector2.ZERO)
	second = strike(combat,false,Vector2.ZERO)
	check(first==second and first==[35.,95.,100.,0],"reading the threat preserves Haven and the single swing cost")
	print("Enemy grades ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)

func strike(game: Combat, read: bool, origin: Vector2) -> Array:
	var s:=State.new()
	s.mode="field"
	s.pos=origin
	game.start(s)
	s.trade_fn=Stock.trade
	var empty: Array[Vector2i]=[]
	var foe := Encounter.create(s,"wolf",s.pos+Vector2.RIGHT,0,"Wild Wolf")
	s.battle.mobs.append(foe)
	for i in 12:
		if read:View.grade_for(foe)
		game.tick(s,1.0/60,empty,{"attack":i==0,"aim":Vector2.RIGHT})
	return [foe.hp,s.stamina,s.hp,s.battle.kills]
