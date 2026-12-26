extends SceneTree
## Both jobs consume one hour. The wage, one daily shift and tram benefits
## must all belong to the same committed, reloadable generation.
const Game = preload("res://main.gd")
const Grid = preload("res://world/crossings.gd")
const Transit = preload("res://world/transit.gd")
var g := Game.new()
var checks := 0
var errors := 0

func _initialize() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		printerr("FAIL payday ",what)

func offered(action: String) -> bool:
	for button: Button in g.folio.rows:
		if button.get_meta("id","")==action and not button.disabled:
			return true
	return false

func exercise(slot: int, station: String, begin: int) -> void:
	var rail := station=="tram"
	var place := "skyline" if rail else "rainmarket"
	var stamp := "crossing_tram" if rail else "market_shift"
	var wage := 18 if rail else 12
	var title := "%s at %d "%[place,begin]
	g.session.begin(slot,1927,1)
	g._activate()
	if not g.session.cross(place):
		check(false,title+"district reachable")
		return
	var s := g.s
	# Fixture: Toma already has light and his daughter has caught the bus.
	if not rail:
		s.flags.market_lights=true
		s.flags.market_fare=true
	s.pos=Vector2(g.session.world.lookup(station).p)+Vector2.DOWN
	s.minute=begin
	var start_day := s.day
	var finish_day := start_day+int(begin+60>=1440)
	var cash := s.gold
	var action := "site:%s:%d:shift"%[station,start_day]
	var route := "expedition:"+station
	check(g.save(false),title+"pre-shift save")
	var serial := int(g.archive._current(slot).serial)
	g._dispatch(g.session.interact(g.session.world.lookup(station)))
	check(offered(action),title+"menu offers work")
	g._select(action)
	check(g.stack.is_empty() and s.gold==cash+wage,title+"paid once")
	check(s.day==finish_day and s.minute==(begin+60)%1440,title+"elapsed hour")
	var pick := g.archive._current(slot)
	check(int(pick.get("serial",-1))==serial+1,title+"single write including time")
	var loaded := g.archive.read_slot(slot)
	if not loaded:
		check(false,title+"saved record readable")
		return
	check(loaded.gold==cash+wage and loaded.day==finish_day and loaded.minute==(begin+60)%1440,title+"payout and clock saved together")
	check(loaded.flags.get(stamp,0)==finish_day,title+"completion day saved")
	g._restore_record(g.archive,loaded)
	g._open(route)
	var repeated := "site:%s:%d:shift"%[station,finish_day]
	check(not offered(repeated),title+"no immediate second shift")
	g._select(action)
	check(g.s.gold==cash+wage and g.s.minute==(begin+60)%1440,title+"stale receipt cannot pay")
	if rail:
		check(Grid.surplus(g.s) and Transit.fare(g.s)==0,title+"unused power and free fare after reload")
		g._select("site:tram:%d:rail"%finish_day)
		g.s.stamina=10.
		g._open(route)
		g._select("site:tram:%d:draw"%finish_day)
		check(g.s.stamina==40. and not Grid.surplus(g.s),title+"exactly one power charge")
		var spent := g.archive.read_slot(slot)
		check(spent!=null and not Grid.surplus(spent) and Transit.fare(spent)==0,title+"spending power preserves pass")
	g._resume()
	g.session.advance(1440-g.s.minute)
	g._open(route)
	check(offered("site:%s:%d:shift"%[station,finish_day+1]),title+"work available next day")
	if rail:check(not Grid.surplus(g.s) and Transit.fare(g.s)>0,title+"pass expires at next midnight")
	g._resume()

func run() -> void:
	g.testing=true
	g.touch_platform=true
	g.field.use_3d=true
	root.add_child(g)
	g.set_process(false)
	g.set_physics_process(false)
	await process_frame
	if not g.archive._directory.begins_with("user://test_"):
		quit(2)
		return
	var slot := 1
	for station: String in ["tram","market_bus"]:
		for minute: int in [1379,1380,1410]:
			exercise(slot,station,minute)
			slot+=1
	check(not g.archive.occupied(slot),"next slot untouched")
	await g.music.shutdown()
	g.queue_free()
	await process_frame
	print("Payday ",checks," checks, ",errors," failures")
	quit(int(errors>0))
