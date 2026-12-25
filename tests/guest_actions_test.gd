extends SceneTree
## The host runs real combat and sends the outcome over loopback to a
## record-free guest. Use a static lane to test cover during the windup.
const Link = preload("res://multiplayer/link.gd")
const Session = preload("res://core/session.gd")
const Field = preload("res://view/field.gd")
const Foes = preload("res://combat/encounters.gd")
const Radar = preload("res://multiplayer/link_radar.gd")
const LOCAL := "127.0.0.1"
var host := Link.new()
var guest := Link.new()
var ally := Link.Couch.new()
var game := Session.new()
var field := Field.new()
var board := Radar.new()
var checks := 0
var failures := 0
var wall := false

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL guest actions ",label," / ",board.accessibility_description)

func blocked(cell: Vector2i) -> bool:
	return wall and cell.x==1

func frames(count: int, cast := false, mend := false, paused := false) -> void:
	for i in count:
		guest.feed(Vector2.ZERO,cast,mend)
		OS.delay_msec(17)
		guest.poll(null,null,false)
		host.poll(game.s,ally,paused)
		if not paused:
			game.s.elapsed += 1.0/60
			ally.step(game.s,field,1.0/60)
		board.sync(guest.radar,guest.stalled,guest.release_required)
		await process_frame

func sees(label: String) -> bool:
	return board.accessibility_description.contains(label)

func run() -> void:
	root.add_child(field)
	field.use_3d = true
	root.add_child(board)
	board.size = Vector2(480,320)
	game.begin(1,1927,1)
	var s := game.s
	host._loopback_port = 0
	if not host.host(s,ally,LOCAL):
		printerr("FAIL guest actions loopback host")
		quit(1)
		return
	guest._loopback_port = host._server.get_local_port()
	expect(guest.join(LOCAL,host.code),"loopback join")
	await frames(16)
	expect(guest.linked and guest.radar.armed and board._results().is_empty(),"clean start")
	await frames(12,true,true)
	expect(sees("HP full") and sees("Safe zone") and s.hp==s.max_hp,"full health and ward")
	game.move_to("dungeon","dungeon0",0,1)
	s.pos = Vector2.ZERO
	s.block_fn = blocked
	s.battle.mobs.clear()
	s.hp = 72
	# Deliver another packet from the same hold after the room changes.
	# A late release must not turn held buttons into fresh actions.
	await frames(8,true,true)
	expect(s.hp==72 and not ally._heal and not ally._tap and board._results().is_empty(),"held actions do not retrigger across rooms")
	await frames(8)
	expect(board._results().is_empty(),"room recall clears outcomes")
	ally.pos = Vector2(3,0)
	await frames(12,true,true)
	expect(sees("Move closer") and sees("No foe in reach") and s.hp==72,"distance and empty lane")
	await frames(5)
	ally.pos = Vector2(2,0)
	wall = true
	await frames(12,false,true)
	expect(sees("Mend · Path blocked") and s.hp==72 and guest.radar.cooldown==0,"blocked mend")
	await frames(5)
	wall = false
	ally.pos = Vector2.ZERO
	guest.feed(Vector2.ZERO,false,true)
	expect(not sees("Mend +") and s.hp==72,"input alone does not announce healing")
	await frames(12)
	expect(s.hp==79 and guest.radar.cooldown>0 and sees("Mend +7 HP"),"healing confirmed by host")
	await frames(12,false,true)
	expect(s.hp==79 and sees("Mend · Recharging"),"cooldown rejection")
	s.elapsed += 13
	s.hp = s.max_hp-1.5
	await frames(8)
	expect(board._results().is_empty(),"expired results clear")
	await frames(12,false,true)
	expect(s.hp==s.max_hp and sees("Mend +1.5 HP"),"actual capped heal")
	await frames(5)
	var mob := Foes.create(s,"dungeon0/1/0/0/2/0",Vector2(2,0),0,"Green Slime")
	mob.active = true
	var hp := float(mob.hp)
	var far := Foes.create(s,"dungeon0/1/0/0/2/1",Vector2(4,0),0,"Green Slime")
	far.active = true
	s.battle.mobs = [far,mob]
	wall = true
	await frames(12,true)
	expect(sees("Cast · Path blocked") and mob.hp==hp,"covered target")
	await frames(5)
	wall = false
	await frames(12,true)
	expect(sees("Cast · Charging") and not sees("damage") and mob.hp==hp,"windup is not a hit")
	wall = true
	await frames(18)
	expect(sees("Target lost") and mob.hp==hp,"moving behind cover cancels damage")
	wall = false
	s.elapsed += 2.5
	await frames(12,true)
	await frames(18)
	expect(mob.hp==hp-5 and sees("Cast · 5 damage") and guest.radar.cast.get("slot",-1)==1,"hit on surveyed enemy")
	board.configure(true,true)
	board.custom_minimum_size = Vector2.ZERO
	board.size = Vector2(166,105)
	await process_frame
	expect(board.relief==null and sees("5 damage"),"compact reduced mode keeps result")
	board.sync(guest.radar,true,true)
	expect(not sees("5 damage") and board._results().is_empty(),"stall hides results")
	board.sync(guest.radar,false,true)
	expect(board._results().is_empty(),"locked controls hide results")
	var wire := host._survey(s)
	expect(wire.size()==152 and guest._command().size()==16,"wire lengths unchanged")
	var probe := Link.new()
	wire.encode_u32(4,1)
	wire[Link.Result.CAST] = 255
	expect(probe._receive(wire,null) and probe.radar.cast.is_empty(),"unknown outcome ignored")
	wire = host._survey(s)
	wire.encode_u32(4,2)
	wire[Link.Result.SLOT] = 8
	expect(probe._receive(wire,null) and not probe.radar.cast.has("slot"),"off-board target ignored")
	wire.encode_u32(4,3)
	wire.encode_u16(Link.Result.CAST+1,65535)
	expect(probe._receive(wire,null) and probe.radar.cast.is_empty(),"invalid damage ignored")
	wire.encode_u32(4,4)
	for i in range(102,115): wire[i] = 0
	expect(probe._receive(wire,null) and not probe.radar.has("cast") and probe.radar.threats.size()==2,"legacy survey")
	await frames(12,true)
	expect(mob.hp==hp-5 and sees("Cast · Recharging"),"second cast during recovery")
	await frames(10,false,false,true)
	expect(sees("Host paused") and board._results().is_empty(),"pause clears results")
	await frames(15)
	expect(board._results().is_empty(),"resume cannot replay a hit")
	guest.stop()
	host.stop()
	board.free()
	field.free()
	await process_frame
	print("Guest actions ",checks," checks, ",failures," failures")
	quit(int(failures!=0))
