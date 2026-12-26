extends SceneTree
## Walk through a generated farmhouse, then turn back. Mesh equality alone
## is insufficient: the terrain, floor, props, lights and door must survive.
const Game:=preload("res://main.gd")
const Road:=preload("res://world/southbank.gd")
const House:=preload("res://pilgrimage3d/southbank_house.gd")
const ORIGIN:=Vector2(Road.PLOTS.home-Road.OFFSET)
const STEP:=ORIGIN+Vector2(0,5.79)
var g:=Game.new()
var failures:=0
var checks:=0

func expect(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		if failures<12:printerr("FAIL continuous house ",label)

func _initialize()->void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	run.call_deferred()

func draw_at(p:Vector2)->void:
	g.s.pos=p
	g.s.elapsed+=1./60.
	g._render(1./60.)

func cross(direction:Vector2)->void:
	for i in 13:g._threshold(.02,direction)
	draw_at(g.s.pos)

func run()->void:
	root.size=Vector2i(1280,720)
	g.testing=true
	g.touch_platform=true
	root.add_child(g)
	g.set_process(false)
	g.set_physics_process(false)
	g.field.use_3d=true
	await process_frame
	for seed_id:int in [1927,7744,-154]:
		g.session.begin(1,seed_id,0)
		g._activate()
		g._resume()
		g.controls.reduced=seed_id==7744
		var s:=g.s
		var view:=g.field._scene
		s.weather="rain"
		s.facing=Vector2.UP
		g.field.orbit.reset_view(true)
		for n in 19:draw_at(STEP)
		var house:=view._objects.home.node as House
		var porch:=Vector2i(-2,2)
		var ground:Node3D=view._ground[porch]
		var front:=house.get_node("Front")
		var hinge:=house.door
		var room:=house.room
		var boards:=room.get_node("Boards")
		var fire:Node=house.fixtures.hearth.get_node("Hearthlight")
		var loft:Node=house.fixtures.bed
		var floor_origin:=room.global_position
		var origin3:=Vector3(ORIGIN.x,0,ORIGIN.y)
		expect(floor_origin.is_equal_approx(origin3),"parcel origin")
		expect(house.fixtures.size()>=10 and room.visible,"furnished open house")
		var anchors:Dictionary={}
		for key:Variant in house.fixtures:
			anchors[key]=house.fixtures[key].global_position-origin3
		for pass_id in 2:
			cross(Vector2.UP)
			await process_frame
			expect(s.mode=="room" and s.place=="home","walk through door")
			expect(is_instance_valid(house) and view._farm==house,"same house")
			if not is_instance_valid(house):break
			expect(view._street_tiles[porch]==ground and ground.position==-origin3,"same approach rebased")
			expect(view._ground[Vector2i.ZERO]==boards and view._dressing==room,"same boards and furnishing root")
			expect(view._dressing.get_node("StreetView").hinge==hinge and view._dressing.get_node("StreetView").frame==front,"one doorway")
			expect(view._objects.hearth.node.get_node("Hearthlight")==fire and view._objects.bed.node==loft,"same flame and furniture")
			for key:Variant in anchors:
				expect(view._objects.has(key) and view._objects[key].node==house.fixtures[key],"same fixture "+str(key))
				expect(house.fixtures[key].global_position.distance_to(anchors[key])<.0001,"fixture remains on parcel "+str(key))
			for n in 56:draw_at(Vector2(0,lerpf(5.1,-2.,n/55.)))
			s.weather="clear"
			for n in 56:draw_at(Vector2(0,lerpf(-2.,5.1,n/55.)))
			cross(Vector2.DOWN)
			await process_frame
			expect(s.mode=="field" and view._farm==null and view._street_tiles.is_empty(),"return to main road")
			expect(view._ground[porch]==ground and ground.position==Vector3.ZERO,"terrain restored")
			expect(view._objects.home.node==house and room.global_position==floor_origin,"parcel restored")
			for key:Variant in anchors:
				expect((house.fixtures[key].global_position-origin3).distance_to(anchors[key])<.0001,"no accumulated drift "+str(key))
			for n in 16:draw_at(STEP)
		# A save can open inside with no prior field render. The same terrain
		# and full interior must still be present on the first frame.
		g.session.move_to("dungeon","dungeon0",0,1)
		draw_at(s.pos)
		await process_frame
		expect(not is_instance_valid(house) and not is_instance_valid(ground),"no retained yard in mines")
		g.session.move_to("room","home",0,1,Vector2(0,4))
		draw_at(s.pos)
		expect(view._farm!=null and view._street_tiles.has(porch) and view._objects.has("hearth"),"direct room arrival")
		s.unlocked=6
		g.session.move_to("field","",0,1,Vector2(80,0))
		draw_at(s.pos)
		await process_frame
		expect(s.pos.x>60 and not view._objects.has("home") and view._yard.is_empty(),"far stream releases yard "+str(s.pos))
	await g.music.shutdown()
	g.queue_free()
	await process_frame
	print("Continuous house ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
