extends SceneTree
## In-memory treatment, exposure, shift and archive checks. No disk records.
const Clinic = preload("res://community/clinic.gd")
const Session = preload("res://core/session.gd")
const State = preload("res://core/state.gd")
const Frontier = preload("res://world/frontier.gd")
const Archive = preload("res://core/archive.gd")
var clinic := Clinic.new()
var run := Session.new()
var s: State
var fails := 0
var checks := 0
var site := ""

func check(ok: bool, msg: String) -> void:
	checks+=1
	if not ok:
		fails+=1
		printerr("FAIL clinic ",msg)

func water(seconds: int) -> void:
	for i in seconds*10:
		Clinic.tick(s,0.1)

func row(page: String, verb: String) -> String:
	for entry: Dictionary in clinic.panel(s,page).rows:
		if entry.id.ends_with(":"+verb): return entry.id
	return ""

func walk(to: Vector2) -> void:
	for i in 180:
		if s.pos.distance_to(to)<0.07: break
		run.step(1.0/60.0,{"move":s.pos.direction_to(to)})
	check(s.pos.distance_to(to)<0.1,"walkable "+str(to))

func at(station: String) -> void:
	site=station
	if s.place!="clinic":
		run.move_to("field","",0,1,Vector2.ZERO)
		check(run.cross("clinic"),"cross from Haven")
	var anchor:=run.world.lookup(station)
	check(not anchor.is_empty(),"real station "+station)
	if anchor.is_empty(): return
	walk(Vector2(s.pos.x,0.0))
	walk(Vector2(anchor.p.x,0.0))
	walk(Vector2(anchor.p)+Vector2.DOWN)
	check(run.interact(anchor)=="go:clinic:"+station,"physical routing "+station)

func reopen() -> void:
	var database := Archive.new("clinic_check",true)
	var fields := {}
	for field: String in database._types:
		fields[field]=s.get(field)
	var data:=database._encode(1,1,var_to_bytes(fields))
	var reopened := database._hydrate(data,1)
	check(reopened!=null,"hydrated synthetic record")
	if reopened:
		run.restore(reopened)
		s=run.s

func _initialize() -> void:
	quit(1)
	run.begin(1,1927,1)
	s=run.s
	var old := var_to_bytes(s.flags)
	clinic.panel(s,"field")
	clinic.panel(s,"clinic_desk")
	Clinic.tick(s,0.1)
	check(var_to_bytes(s.flags)==old,"no write on browse or safe land")
	var pool := Vector2(Frontier.reef(s.seed_value))
	s.pos=pool
	s.unlocked=1
	s.region=1
	check(s.tile(Vector2i(pool)).get("depth",0)==3,"seeded deep channel")
	Clinic.tick(s,3.0)
	check(Clinic.status(s).contains("8s"),"large frame cannot skip warning")
	water(6)
	check(Clinic.bonus(s,"stamina")==0,"early escape")
	s.pos=Vector2(Frontier.crossing(s.seed_value))
	Clinic.tick(s,0.02)
	check(not s.has_meta(Clinic.CONTACT),"planks stop exposure")
	s.pos=pool
	s.flags.wearing_fins=true
	s.trade({},{"reed_fins":1})
	water(10)
	check(Clinic.status(s)=="" and not s.flags.has(Clinic.KEY),"fins protect")
	s.flags.wearing_fins=false
	s.difficulty=0
	water(10)
	Clinic.fallen(s)
	check(not s.flags.has(Clinic.KEY),"story unaffected")
	s.difficulty=1
	s.flags.world_generation=3
	water(10)
	Clinic.fallen(s)
	check(not s.flags.has(Clinic.KEY),"old maps unaffected")
	s.flags.world_generation=4
	s.hp=1
	water(9)
	check(Clinic.bonus(s,"stamina")==-2 and s.hp==1,"nonlethal contact")
	Clinic.fallen(s)
	check(Clinic.bonus(s,"stamina")==-2 and Clinic.bonus(s,"damage")==0,"no stacking")
	reopen()
	check(Clinic.status(s).contains("sprain") and Clinic.status(s).contains("Reedlight"),"survives archive")
	var kit := row("field","wrap")
	var herbs := s.count("herb")
	s.battle.aggro=true
	clinic.act(s,kit)
	check(s.count("herb")==herbs,"no treatment during combat")
	s.battle.aggro=false
	clinic.act(s,kit)
	clinic.act(s,kit)
	check(Clinic.status(s)=="" and s.count("herb")==herbs-1,"one herb only")
	water(10)
	check(Clinic.status(s)=="","same day protection")
	s.day+=1
	water(10)
	Clinic.fallen(s)
	s.gold=0
	s.trade({"herb":s.count("herb")},{})
	clinic.act(s,row("field","wrap"))
	check(Clinic.bonus(s,"stamina")==-2,"no free remote treatment")
	at("apothecary")
	var lift := row("apothecary","lift")
	at("ward_bed")
	clinic.act(s,lift)
	check(Clinic.status(s).contains("Reedlight"),"cannot reach across room")
	at("apothecary")
	clinic.act(s,lift)
	check(not Clinic.status(s).contains("Reedlight") and s.gold==0,"free parasite removal")
	at("ward_bed")
	clinic.act(s,row("ward_bed","sling"))
	check(Clinic.status(s)=="" and s.gold==0,"free injury care")
	s.exposure=75.0
	s.stamina=8.0
	var rest := row("ward_bed","rest")
	clinic.act(s,rest)
	check(s.hp==s.max_hp and s.stamina==s.max_stamina and s.exposure==0.0 and s.social.healed==s.day,"bed recovery")
	s.hp=14.0
	clinic.act(s,rest)
	check(s.hp==14.0 and row("ward_bed","rest")=="","shared doctor cooldown")
	s.flags.injured=true
	s.social.injury={"marcus":s.day+1,"lily":s.day+1}
	s.trade({},{"herb":2})
	check(row("ward_bed","marcus")=="","story injury stays")
	clinic.act(s,row("ward_bed","lily"))
	check(s.social.injury.has("marcus") and not s.social.injury.has("lily") and s.count("herb")==1,"treat temporary injury")
	at("clinic_desk")
	reopen()
	check(s.place=="clinic" and s.near("clinic_desk"),"restore clinic visit")
	var before := s.gold
	var cases := {}
	for i in 3:
		var correct: String = Clinic._case(s)[2]
		cases[correct]=true
		var wrong := "jar" if correct=="bed" else "bed"
		var old_ticket := row(site,correct)
		clinic.act(s,row(site,wrong))
		clinic.act(s,old_ticket)
		check(s.gold==before+i*10 and clinic.panel(s,site).body.contains("hint"),"kind retry")
		var choice := row(site,correct)
		clinic.act(s,choice)
		clinic.act(s,choice)
		check(s.gold==before+(i+1)*10 and row(site,correct)=="","one shift")
		s.day+=1
		clinic.act(s,choice)
		check(s.gold==before+(i+1)*10,"old day blocked")
	check(cases.size()==3 and s.social.bonds.elena==30,"three different cases")
	at("apothecary")
	var protect := row(site,"seal")
	clinic.act(s,protect)
	clinic.act(s,protect)
	check(s.count("herb")==0 and Clinic._data(s).ward==s.day,"prevention paid once")
	Clinic.fallen(s)
	s.day+=1
	check(Clinic.bonus(s,"stamina")==0,"overnight recovery")
	for bad: Variant in [1,null,{},{"rev":false}]:
		s.flags[Clinic.KEY]=bad
		clinic.act(s,protect)
		Clinic.fallen(s)
		check(s.flags[Clinic.KEY]==bad and Clinic.bonus(s,"stamina")==0,"malformed optional data")
	run.begin(2,1928,2)
	check(not run.s.flags.has(Clinic.KEY),"independent slot")
	s=run.s
	var unhurt := s.mod("stamina")
	run.fall()
	check(s.mod("stamina")==unhurt-2 and Clinic.status(s).contains("Sprain"),"session fall affects actual stamina regeneration")
	run.rest()
	check(Clinic.status(s)=="","sleep clears the effect")
	print("Clinic ",checks," checks, ",fails," failures")
	quit(1 if fails else 0)
