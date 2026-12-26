extends SceneTree
const State = preload("res://core/state.gd")
const Session = preload("res://core/session.gd")
const Party = preload("res://community/party.gd")
const Scout = preload("res://community/party_scout.gd")
const Space = preload("res://combat/space.gd")
const Orchard = preload("res://journey/orchard.gd")
const Archive = preload("res://core/archive.gd")
const DT := 1.0/30.0
var game:=Session.new()
var checks:=0
var failures:=0
var resources: Dictionary={}
var walls: Dictionary={}
var probes:=0

func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		if failures<15:printerr("FAIL scout ",label)

func blocked(p: Vector2i) -> bool:
	return walls.has(p) or resources.get(p,"") in ["tree","ore"]

func tile(p: Vector2i) -> Dictionary:
	probes+=1
	return {"object":resources.get(p,""),"region":0}

func start(id: String,other: String="",haven:=false) -> State:
	game.begin(1,1927,1)
	var s:=game.s
	s.companion=id
	s.social.bonds[id]=1000
	if other:
		s.social.bonds[other]=1000
		s.flags[Party.KEY]={"lead":id,"mate":other,"rev":1,"ready":0.0}
	s.pos=Vector2(-7,6) if haven else Vector2.ZERO
	s.battle.companion=s.pos
	s.facing=Vector2.LEFT if haven else Vector2.RIGHT
	resources.clear()
	walls.clear()
	probes=0
	if not haven:
		s.block_fn=blocked
		s.tile_fn=tile
	return s

func steps(frames: int) -> void:
	var s:=game.s
	for i in frames:
		s.elapsed+=DT
		var old: Vector2=s.battle.companion
		game.combat._friend(s,DT)
		game.party.tick(s,DT)
		check(old.distance_to(s.battle.companion)<=4.51*DT,"bounded escort step")

func label(s: State) -> String:
	for effect: Dictionary in s.battle.fx:
		if effect.style=="text":return effect.label
	return ""

func _initialize() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	quit(1)
	var s:=start("lily","",true)
	var before:=var_to_bytes([s.bag,s.gold,s.xp,s.depleted])
	for i in 71:
		game.step(DT,{})
		if i in [32,44,60,69]:print("HAVEN ",i," position ",s.battle.companion," mark ",label(s))
	check(label(s)=="Lily · Apples" and s.battle.companion.distance_to(Vector2(-8.9,6))<0.05,"Haven fruit tree")
	check(before==var_to_bytes([s.bag,s.gold,s.xp,s.depleted]) and Orchard.ripe(s,Orchard.HAVEN_TREE),"the player owns the harvest")
	var db:=Archive.new("test_scout_"+str(Time.get_ticks_usec()),true)
	check(db.write(s),"save during investigation")
	var restored:=db.read_slot(1)
	check(restored and not restored.has_meta(Scout.MEMORY) and restored.companion=="lily","no saved scout state")
	var recall:=Session.new()
	recall.restore(restored)
	recall.step(DT,{})
	check(label(restored).is_empty(),"no stray signal on reopening")
	game.step(DT,{"move":Vector2.LEFT})
	check(label(s).is_empty() and not Scout.destination(s,"lily").is_finite(),"movement recalls her")
	s.pos=Vector2(-9,6)
	var apples:=s.count("apple")
	Orchard.pluck(s,Orchard.HAVEN_TREE)
	check(s.count("apple")==apples+3,"real harvest still available")
	for role: String in ["marcus","garrett","elena","lily","eldric"]:
		s=start(role)
		var resource: String={"marcus":"tree","garrett":"ore","elena":"herb","lily":"bush","eldric":"mushroom"}[role]
		resources[Vector2i(3,0)]=resource
		steps(24)
		check(probes==0 and s.battle.companion==s.pos,"no scan before rest")
		steps(39)
		check(Scout.destination(s,role).is_finite() and label(s)==role.capitalize()+" · "+Scout.LABEL[resource],"specialty "+role+" "+label(s))
		check(Space.fits(s,s.battle.companion) and s.battle.fx.size()==2,"stays outside resource")
		steps(80)
		check(s.battle.companion.length()<=1.05 and label(s)=="","regroups")
		var scans:=probes
		steps(360)
		check(probes==scans,"no continuous tile sweep")
		s.battle.moving=true
		steps(2)
		s.battle.moving=false
		steps(53)
		check(label(s)=="","no repeated label at same deposit")
	s=start("garrett","elena")
	resources={Vector2i(3,0):"ore",Vector2i(0,3):"herb"}
	s.hp=31
	steps(62)
	check(label(s)=="Elena · Herbs" and s.hp==31,"one party scout favors treatment supplies")
	check(s.get_meta(Party.MOTION).p.distance_to(Vector2(0,1.9))<0.1,"support walks to herbs")
	s.battle.aggro=true
	steps(1)
	check(s.battle.fx.is_empty(),"danger cancels investigation")
	s=start("garrett","lily")
	s.flags.fullness_v1=20.0
	resources={Vector2i(3,0):"ore",Vector2i(0,3):"bush"}
	steps(63)
	check(label(s)=="Lily · Berries","hungry party favors food")
	s.depleted[Vector2i(0,3)]=s.day+1
	steps(1)
	check(label(s)=="","depletion cancels immediately")
	for condition: String in ["wall","out","depleted","built","near","room","guard","swimming","solo"]:
		s=start("elena")
		var spot:=Vector2i(3,0)
		match condition:
			"wall":walls[Vector2i(1,0)]=true
			"out":spot=Vector2i(5,0)
			"depleted":s.depleted[spot]=s.day+1
			"built":s.blocks[spot]=["floor"]
			"near":spot=Vector2i(2,0)
			"room":s.mode="room"
			"guard":s.battle.guard=true
			"swimming":walls[Vector2i.ZERO]=true
			"solo":s.companion=""
		resources[spot]="herb"
		steps(66)
		check(label(s).is_empty() and s.battle.companion==s.pos,"no response "+condition)
	s=start("garrett")
	resources[Vector2i(3,0)]="ore"
	s.flags.hints=false
	steps(64)
	check(label(s)=="" and s.battle.companion.x>1.5,"quiet search with hints off")
	print("Companion scouts ",checks," checks, ",failures," failures")
	quit(int(failures>0))
