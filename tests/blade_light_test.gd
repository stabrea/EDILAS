extends SceneTree
## Replay production input and sample the 3D presentation after each tick.
## No saved campaign or display driver is needed.
const Arena = preload("res://arena/arena.gd")
const State = preload("res://core/state.gd")
const Stage = preload("res://pilgrimage3d/arena_view.gd")
const Light = preload("res://pilgrimage3d/blade_light.gd")
const Hero = preload("res://pilgrimage3d/hero.gd")
const SIZE := Vector2(1280,720)
var arena := Arena.new()
var canvas := Node2D.new()
var s := State.new()
var view: Stage
var fx: Light
var checks := 0
var failures := 0
var peak := 0
var frames := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures<=12: printerr("FAIL blade light ",label," ",s.arena.id," ",s.arena.time)

func enter(id: String, weapon: String = "sword") -> void:
	s = State.new()
	s.mode = "arena"
	s.place = id
	s.weapon = weapon
	s.bag = {weapon:1}
	s.mark = {"mastery":{weapon:1}}
	s.battle = {"imprint_cd":0.0}
	arena.enter(s,id)
	arena.present_3d(canvas,s,SIZE,false)
	view = arena._volume as Stage
	fx = view.blade
	check(fx._burst<0 and fx.lead.edges.is_empty() and fx.rival.edges.is_empty(),"new bout")
	check(fx.get_child_count()==1 and not fx._pool.shadow_enabled,"single unshadowed lamp")

func edge(track: Light.Sweep, actor: Hero) -> void:
	var count := track.edges.size()
	check(count<=15 and track.stamps.size()==count and track.centers.size()==count and track.roots.size()==count,"bounded history")
	if count==0: return
	check(s.arena.time-track.stamps[0] <= Light.KEEP+0.0001,"short trail")
	if track.stamps[-1]!=s.arena.time: return
	var actual := actor._weapon.global_transform
	var end := Hero.Hands.GRIP+Vector3.BACK*0.93
	if actor._weapon_name=="axe": end=Vector3(0,-0.268,0.544)
	check(track.edges[-1].distance_to(actual*end)<0.0001,"animated weapon edge")
	check(track.roots[-1].distance_to(actual*(Hero.Hands.GRIP+Vector3.BACK*0.12))<0.0001,"hilt")

func step(hz: int, keys: Dictionary) -> void:
	check(arena.tick(s,1.0/hz,keys)=="","within encounter")
	var before := s.arena.duplicate(true)
	arena.present_3d(canvas,s,SIZE,false)
	frames += 1
	check(before==s.arena,"presentation preserves combat")
	edge(fx.lead,view.hero)
	if view.foe is Hero: edge(fx.rival,view.foe as Hero)
	check(fx.mesh.get_surface_count()<=1,"one draw surface")
	if fx.mesh.get_surface_count()>0:
		var count: int = fx.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size()
		peak = maxi(peak,count)
		check(count>0 and count%6==0 and count<4096,"bounded quads")
	if fx._pool.visible:
		check(fx._pool.position.is_finite() and fx._pool.light_energy>0 and fx._pool.light_energy<2.5,"bounded light")

func duel(hz: int) -> void:
	enter("marcus")
	var a := s.arena
	var seen_miss := false
	var seen_foe := false
	var parried := false
	var hit := false
	var countered := false
	var bursts := 0
	var t0 := -1.0
	for i in hz*4:
		var keys := {}
		if i==0: keys.attack=true
		if a.time>0.44 and a.bx-a.x>46: keys.move=Vector2.RIGHT
		if a.state=="tell" and a.until<0.055: keys.guard=true
		if parried and not countered:
			keys.heavy = true
			countered = true
		var prior: float = a.life
		step(hz,keys)
		if a.time<0.44:
			check(fx._burst<0 and a.attack_count==0,"clean miss without sparks")
			if fx.lead.edges.size()>=2 and fx.mesh.get_surface_count(): seen_miss=true
		if a.state=="tell" and fx.rival.edges.size()>=2: seen_foe=true
		if fx._burst!=t0 and fx._burst>=0:
			bursts += 1
			t0 = fx._burst
			check(t0==a.time and a.life<prior,"contact on exact gameplay tick")
			check(fx._pool.visible and fx.mesh.get_surface_count()==1,"lamp and contact batch")
			if not parried:
				parried = a.counter>0
				check(parried and fx._parry and fx._accent==Light.TIDE,"deflect before return strike")
				check(fx._spark.distance_to(view.hero.position+Vector3.UP)<0.6,"on guard")
			else:
				hit = true
				check(a.attack_count==1 and fx.lead.force and not fx._parry and fx._accent==Light.DAWN,"heavy connects once")
				check(fx._spark.distance_to(view.foe.position+Vector3.UP)<0.72,"impact on victim")
				var count := fx.lead.edges.size()
				arena.present_3d(canvas,s,SIZE,false)
				check(fx.lead.edges.size()==count and fx._burst==t0,"pause does not resample")
	check(seen_miss and seen_foe and parried and hit and bursts==2,"duel at %d Hz"%hz)
	check(not fx._pool.visible and fx.mesh.get_surface_count()==0,"clean fade")
	arena.enter(s,"marcus")
	arena.present_3d(canvas,s,SIZE,false)
	check(fx._last==0 and fx._burst<0 and fx.lead.edges.is_empty() and fx.rival.edges.is_empty(),"rewind clears both sides")

func wave(jump: bool) -> void:
	# Isolate the second phase. The encounter chooses and resolves its own wave.
	enter("slime")
	s.arena.phase = 2
	var saw_wave := false
	var jumped := false
	for i in 200:
		var a := s.arena
		var keys := {}
		if a.state=="tell" and a.move=="slimewave" and a.until<0.23 and not jumped:
			jumped=jump
			keys.jump=jump
		step(60,keys)
		if a.state=="strike": saw_wave=true
		check(fx.rival.edges.is_empty(),"non-weapon attack")
		if jump: check(fx._burst<0,"jump clears ground wave")
		elif a.hurt>0:
			check(fx._accent==Light.COAL and fx._burst>0 and not fx._parry,"incoming damage only")
	check(saw_wave and jumped==jump and (s.hp<100)==(not jump),"wave contact matches decision")

func brace(exhausted: bool) -> void:
	enter("marcus")
	if exhausted:
		s.stamina=0.0
		s.arena.stamina_delay=3.6
	for i in 220:
		step(60,{"move":Vector2.RIGHT if s.arena.bx-s.arena.x>46.0 else Vector2.ZERO,"guard":s.arena.state=="tell"})
		if s.arena.connected:
			check(fx._burst==s.arena.time and not fx._parry,"held guard is not a timed parry")
			if exhausted:
				check(s.arena.hurt>0.0 and fx._accent==Light.COAL,"stamina failure is a real hit")
			else:
				check(s.arena.hurt==0.0 and fx._accent==Light.TIDE,"paid block has guard sparks")
			return
	check(false,"guard encounter")

func axe(mobile: bool) -> int:
	enter("grimm","axe")
	fx._mobile=mobile
	var high := 0
	var stamped := false
	var rival := false
	for i in 186:
		var a := s.arena
		step(60,{"move":Vector2.RIGHT if a.bx-a.x>46.0 else Vector2.ZERO,"heavy":i==62})
		stamped = stamped or (fx.lead.edges.size()>=2 and fx.lead.force)
		rival = rival or fx.rival.edges.size()>=2
		if fx.mesh.get_surface_count()>0:
			high=maxi(high,fx.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size())
	check(stamped and rival and s.arena.attack_count==1,"two moving axe edges")
	fx._mobile=OS.has_feature("mobile")
	return high

func projectile(weapon: String) -> void:
	enter("grimm",weapon)
	for i in 120:
		var a := s.arena
		step(60,{"attack":i==45,"move":Vector2.RIGHT})
		if fx._ray_time<0: continue
		check(fx._beam==(weapon=="staff") and fx.lead.edges.is_empty(),"ranged identity")
		check(fx._ray_end.is_equal_approx(Stage.point(a.impact,view.foe.position.z)),"shot endpoint")
		check(fx._ray_time==a.time and fx._burst==a.time,"shot timing")
		var old:=a.duplicate(true)
		arena.present_3d(canvas,s,SIZE,true)
		check(fx._burst<0 and fx._ray_time<0 and not fx._pool.visible and fx.mesh.get_surface_count()==0,"reduced effects")
		arena.present_3d(canvas,s,SIZE,false)
		check(fx._burst<0 and fx._ray_time<0,"no replay on resume")
		for j in 5: step(60,{})
		s.arena=old
		arena.present_3d(canvas,s,SIZE,false)
		check(fx._ray_time<0 and fx._burst<0 and not fx._pool.visible,"rewind through resolved shot")
		return
	check(false,"expected projectile")

func run() -> void:
	root.add_child(canvas)
	for hz: int in [30,60,120]:
		duel(hz)
		await process_frame
	for jump: bool in [true,false]:
		wave(jump)
		await process_frame
	for empty: bool in [true,false]:
		brace(empty)
		await process_frame
	var desktop := axe(false)
	var compact := axe(true)
	check(compact>0 and compact<desktop,"mobile batch budget")
	await process_frame
	for weapon: String in ["bow","staff"]:
		projectile(weapon)
		await process_frame
	canvas.free()
	print("Blade light ",checks," checks, ",failures," failures. ",frames," frames, peak ",peak," vertices.")
	quit(1 if failures else 0)
