extends SceneTree
const State = preload("res://core/state.gd")
const Hero = preload("res://pilgrimage3d/hero.gd")
const Breakfast = preload("res://pilgrimage3d/breakfast.gd")
var scene := Breakfast.new()
var hero := Hero.new()
var s := State.new()
var errors := 0

func _initialize() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	run.call_deferred()

func expect(ok: bool,label: String) -> void:
	if ok: return
	if errors < 8: printerr("FAIL breakfast ",label)
	errors += 1

func pose(t: float, reduced := false) -> void:
	s.elapsed = 35.+t
	hero.pose(t,0.,"idle",0.)
	hero.trail_pose(t,0.,0.,0.,-1.,reduced)
	scene.sync(s,hero,reduced)

func palm(i: int) -> Vector3:
	return scene.to_local(hero._hands[i].global_transform*Hero.Hands.GRIP)

func run() -> void:
	root.add_child(hero)
	root.add_child(scene)
	s.pos = Vector2(4,-2.1)
	s.mode = "room"
	s.place = "home"
	s.day = 3
	s.flags = {"haven_day":3,"stir_start":35.}
	hero.position = Vector3(4,0,-2.1)
	var before := var_to_bytes([s.pos,s.flags,s.bag,s.hp,s.weapon])
	for i in 3:
		hero.configure(Hero.Appearance.preset(i),i==2)
		pose(-.1)
		expect(not scene.visible,"before start")
		var tool := 0.
		var board := 0.
		for f in 361:
			var t := f/30.
			pose(t)
			expect(scene.visible and not hero._weapon.visible,"visible, weapon hidden")
			if t>=.47 and t<=4.38:
				tool = maxf(tool,palm(0).distance_to(scene._knife.position))
				board = maxf(board,palm(1).distance_to(scene._board.transform*Breakfast.HANDLE))
			elif t>=5. and t<=11.53:
				tool = maxf(tool,palm(0).distance_to(scene._ladle.transform*(Vector3.BACK*.35)))
		print("Grip error (m) ",i," ",tool," board ",board)
		expect(tool<.002 and board<.002,"hand contact")
	pose(.96)
	expect(absf(scene._knife.position.y-.07-Breakfast.BOARD.y)<.001,"blade reaches board")
	pose(3.34)
	expect(scene._board.position.y>1.2 and scene._roots[2].visible,"lift to pot")
	pose(6.)
	for piece in scene._roots: expect(not piece.visible,"slice submerged")
	var dip := scene._ladle.position
	pose(7.)
	expect(dip.distance_to(scene._ladle.position)>.1 and not scene._portion.visible,"stir before plating")
	pose(10.)
	expect(scene._steam._steam.get_surface_count()==1 and scene._stream.visible,"steam and pour")
	var landing := scene._stream.transform*Vector3.DOWN
	expect(landing.distance_to(scene._bowl.position+Vector3.UP*.05)<.11,"pour lands in bowl")
	pose(11.)
	expect(scene._portion.visible and not scene._stream.visible,"served")
	pose(1.,true)
	var still := scene._ladle.transform
	pose(7.,true)
	expect(still==scene._ladle.transform,"reduced motion holds a single pose")
	pose(12.01)
	expect(hero._weapon.visible and not scene.visible,"travel resumes")
	expect(before==var_to_bytes([s.pos,s.flags,s.bag,s.hp,s.weapon]),"read-only")
	s.day += 1
	pose(3.)
	expect(not scene.visible,"prior day")
	s.day -= 1
	s.place = "tavern"
	pose(3.)
	expect(not scene.visible,"another room")
	s.place = "home"
	s.flags.stir_start = "broken"
	pose(3.)
	expect(not scene.visible,"invalid timestamp")
	scene.free()
	hero.free()
	quit(1 if errors else 0)
