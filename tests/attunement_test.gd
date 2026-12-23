extends SceneTree
const Archive = preload("res://core/archive.gd")
const Session = preload("res://core/session.gd")
const State = preload("res://core/state.gd")
const Lessons = preload("res://mark/attunement.gd")
const Encounters = preload("res://combat/encounters.gd")
var checks := 0
var failures := 0
var run := Session.new()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		printerr("FAIL field art ",label)
		failures += 1

func has(panel: Dictionary,id: String) -> bool:
	return panel.rows.any(func(item: Dictionary)->bool: return item.id==id)

func _initialize() -> void:
	quit(1)
	run.begin(1,1927,1)
	var s := run.s
	var book := run.mark
	var before := var_to_bytes(s.mark)
	check(has(book.panel(s,"sheet"),"page:lessons"),"field lessons visible")
	check(not has(book.panel(s,"lessons"),"lesson:learn:healer"),"teach in person")
	check(not str(book.panel(s,"lessons")).contains("Necromancer"),"no spoiler")
	book.act(s,"lesson:learn:healer")
	book.act(s,"lesson:learn:echo")
	check(var_to_bytes(s.mark)==before,"remote lessons rejected")
	s.pos = Vector2(run.world.lookup("elena").p)
	check(has(run.social.panel(s,"npc:elena"),"go:mark:lessons"),"physician route")
	check(has(book.panel(s,"lessons"),"lesson:learn:healer"),"local teacher")
	var gold := s.gold
	book.act(s,"lesson:learn:healer")
	check(Lessons.equipped(s)=="healer" and s.gold==gold,"first teaching free")
	run.step(0.016,{"imprint":true})
	check(s.battle.imprint_cd==0 and s.mark.field_art.casts.healer==0,"no casting practice at full health")
	s.hp = 50
	s.stamina = 10
	run.step(0.016,{"imprint":true})
	check(s.hp==50 and s.battle.imprint_cd==0,"insufficient stamina")
	s.stamina = 100
	run.step(0.016,{"imprint":true})
	check(s.hp==68 and s.stamina==78 and s.battle.imprint_cd==22,"inventory-independent field cast")
	check(s.battle.fx.any(func(f: Dictionary)->bool: return f.style=="sorcery" and f.label=="healer"),"distinct field effect")
	run.step(0.016,{"imprint":true})
	check(s.hp==68 and s.mark.field_art.casts.healer==1,"cooldown rejects duplicate cast")
	s.pos = Vector2(run.world.lookup("eldric").p)
	check(has(run.social.panel(s,"npc:eldric"),"go:mark:lessons"),"scholar route")
	var cd: float = s.battle.imprint_cd
	book.act(s,"lesson:learn:warden")
	check(s.gold==gold and Lessons.equipped(s)=="healer","stale offer cannot charge")
	book.act(s,"lesson:study:warden")
	book.act(s,"lesson:study:warden")
	check(s.gold==gold-12 and Lessons.equipped(s)=="warden" and s.battle.imprint_cd==cd,"charged once with no reset")
	s.gold=0
	book.act(s,"lesson:study:vector")
	check(not s.mark.field_art.casts.has("vector"),"insufficient tuition")
	s.gold=gold-12
	book.act(s,"lesson:study:vector")
	s.battle.aggro=true
	book.act(s,"lesson:focus:healer")
	check(Lessons.equipped(s)=="vector","cannot swap midbattle")
	s.battle.aggro=false
	_casts(s)
	_discovery(s)
	_sampling(s)
	if not OS.get_cmdline_user_args().has("--no-save"):
		if not OS.get_user_data_dir().contains("EDILAS_QA_"):
			printerr("Needs disposable EDILAS_QA_ profile")
			return
		_archive()
	print("Field lessons ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)

func _ready_spell(s: State,id: String) -> void:
	s.battle.aggro=false
	run.mark.act(s,"lesson:focus:"+id)
	s.battle.imprint_cd=0.0
	s.stamina=s.max_stamina

func _casts(s: State) -> void:
	s.mode="dungeon"
	s.pos=Vector2.ZERO
	s.block_fn=func(p: Vector2i)->bool: return p.x==2
	_ready_spell(s,"vector")
	check(Lessons.invoke(s) and s.battle.imprint_cd==0,"cannot spend without target")
	var first:=Encounters.create(s,"test",Vector2.RIGHT,0,"Wild Wolf")
	first.fleeing=true
	s.battle.mobs=[first]
	check(Lessons.invoke(s) and s.battle.imprint_cd==0,"no reward for chasing a retreating mob")
	first.erase("fleeing")
	first.tell=0.45
	var behind:=Encounters.create(s,"far",Vector2(3,0),0,"Wild Wolf")
	behind.tell=0.4
	s.battle.mobs=[behind,first]
	check(Lessons.invoke(s) and first.tell==0 and first.p.x>1 and first.p.x<1.5,"collision-safe interruption")
	check(behind.tell==0.4 and behind.p.x==3,"blocked by stone")
	_ready_spell(s,"warden")
	check(Lessons.invoke(s) and s.battle.shield==1 and first.hp==25,"fire ward burns and guards")
	s.battle.imprint_cd=0.0
	check(Lessons.invoke(s) and s.battle.imprint_cd==0 and s.battle.shield==1,"no shield stacking")
	first.target=s.pos
	first.radius=1.0
	var hp:=s.hp
	Encounters._resolve(s,first)
	check(s.battle.shield==0 and s.hp==hp,"absorbs a real hit")
	s.mark.pacts.silence=1
	check(Lessons.invoke(s) and s.battle.shield==0,"pact suppresses magic")
	s.mark.pacts.clear()
	s.mode="arena"
	check(Lessons.invoke(s) and s.battle.shield==0,"duel cast unavailable")
	check(has(run.mark.panel(s,"lessons"),"back"),"duel closes the lesson book")
	s.mode="field"
	run.world.configure(s)
	run.restore(s)
	s.pos=Vector2.ZERO
	s.battle.mobs.clear()

func _discovery(s: State) -> void:
	s.flags.awakened=true
	s.minute=1200
	run.world.schedule(s)
	s.pos=Vector2(run.world.lookup("eldric").p)
	run.mark.act(s,"lesson:study:echo")
	check(not s.mark.field_art.casts.has("echo"),"research required")
	run.shadow_data().studied=true
	s.minute=750
	run.mark.act(s,"lesson:study:echo")
	check(not s.mark.field_art.casts.has("echo"),"day gate")
	s.minute=1200
	check(has(run.mark.panel(s,"lessons"),"lesson:study:echo"),"discovery")
	s.battle.kills=16
	run.mark.act(s,"lesson:study:echo")
	check(Lessons.equipped(s)=="echo","learned hidden class")
	s.mode="dungeon"
	s.block_fn=func(_cell: Vector2i)->bool: return false
	var enemy:=Encounters.create(s,"enemy",s.pos+Vector2.RIGHT,0,"Wild Wolf")
	s.battle.mobs=[enemy]
	_ready_spell(s,"echo")
	check(Lessons.invoke(s) and enemy.hp==35,"prior hunts cannot stockpile")
	s.battle.kills+=2
	check(Lessons.invoke(s) and enemy.hp==7,"fallen shade strikes")
	s.battle.imprint_cd=0.0
	check(Lessons.invoke(s) and enemy.hp==7,"one stored shade")
	s.cycle+=1
	run.mark.new_cycle(s)
	check(s.mark.field_art.tithe==0 and s.mark.field_art.casts.echo==1,"reset history but retain practice")

func _sampling(s: State) -> void:
	for i in 25:
		s.hp=1
		_ready_spell(s,"healer")
		Lessons.invoke(s)
		check(s.mark.field_art.casts.healer<=12 and s.hp<=31,"bounded advancement")
	check(s.mark.field_art.casts.healer==12 and s.hp==31,"rank III")
	s.hp=s.max_hp-1
	_ready_spell(s,"healer")
	Lessons.invoke(s)
	check(s.hp==s.max_hp,"health cap")
	run.mark.act(s,"lesson:off:healer")
	check(not Lessons.invoke(s),"hand back to original Imprint")
	for bad: Variant in [null,{},{"casts":{"vector":-1},"focus":"vector","tithe":0},{"casts":{},"focus":"vector","tithe":0},{"casts":{"vector":13},"focus":"vector","tithe":0},{"casts":{"unknown":2},"focus":"unknown","tithe":0}]:
		check(not Lessons.valid({"field_art":bad}),"invalid record rejected")
	check(Lessons.valid({}),"legacy shape")

func _archive() -> void:
	run.begin(1,557,1)
	var s:=run.s
	var vault:=Archive.new("field_spell_%d"%Time.get_ticks_usec(),true)
	s.flags.erase("world_generation")
	check(vault.write(s),"legacy record")
	check(Lessons.equipped(vault.read_slot(1))=="","legacy opens unequipped")
	for i in [1,2,3,4,5]:
		s.flags.world_generation=i
		check(vault.write(s),"valid world version")
	for invalid: Variant in [0,6,"3",2.0,false,null]:
		s.flags.world_generation=invalid
		check(not vault.write(s),"bad generation rejected")
	s.flags.world_generation=3
	s.pos=Vector2(run.world.lookup("elena").p)
	run.mark.act(s,"lesson:learn:healer")
	s.hp=33
	run.step(0.016,{"imprint":true})
	check(vault.write(s),"save cast")
	var loaded:=vault.read_slot(1)
	check(loaded!=null and Lessons.equipped(loaded)=="healer" and loaded.battle.imprint_cd==22 and loaded.mark.field_art.casts.healer==1,"lesson and clock restored")
	s.mark.field_art.casts.healer=99
	check(not vault.write(s) and vault.read_slot(1).mark.field_art.casts.healer==1,"bad rank cannot damage valid record")
