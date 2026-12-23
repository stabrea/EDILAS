extends SceneTree
const State = preload("res://core/state.gd")
const People = preload("res://pilgrimage3d/rain_people.gd")
const Figure = preload("res://pilgrimage3d/figures.gd")
var n:=0
var errors:=0

func check(ok:bool,label:String) -> void:
	n+=1
	if not ok:
		if errors<6:printerr("FAIL ",label)
		errors+=1

func hand(f:Figure,side:String) -> Vector3:
	return f._body.transform*f._joints["arm"+side].transform*f._joints["wrist"+side].transform*Figure.GRIP

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	quit(1)
	var s:=State.new()
	var cast:=People.new()
	var copy:=People.new()
	cast.sync(s,false)
	copy.sync(s,false)
	var draws:=0
	var tris:=0
	for model:MeshInstance3D in cast.find_children("*","MeshInstance3D",true,false):
		check(copy.get_node(cast.get_path_to(model)).mesh==model.mesh,"shared meshes")
		draws+=model.mesh.get_surface_count()
		tris+=int(model.mesh.surface_get_array_index_len(0)/3)
	print("Rainmarket cast ",draws," surfaces ",tris," triangles")
	check(draws<=45 and tris<23000,"budget")
	check(cast.find_children("*","CollisionObject3D",true,false).is_empty(),"unobstructed")
	for f:Figure in [cast.mina,cast.toma,cast.suri]:
		check(f.position.distance_to(Vector3(roundf(f.position.x),0,roundf(f.position.z)))<.4,"at station")
	var start:=cast.pin.position
	var rolled:=false
	var lifted:=false
	var hailed:=false
	for powered in [false,true]:
		s.flags.market_lights=powered
		var initial:=var_to_bytes([s.flags,s.bag,s.pos])
		var boarded:=[false,false]
		var visited:=[false,false]
		for j in 541:
			s.elapsed=j/30.
			cast.sync(s,false)
			var phase:=fposmod(s.elapsed+9.,18.)-9.
			check(hand(cast.mina,"_l").distance_to(cast.pin.position-Vector3.RIGHT*.248)<.002,"left handle")
			check(hand(cast.mina,"_r").distance_to(cast.pin.position+Vector3.RIGHT*.248)<.002,"right handle")
			check(hand(cast.suri,"_r").distance_to(cast.driver.transform*(Vector3.UP*.166))<.002,"screwdriver")
			check(hand(cast.toma,"_l").distance_to(cast.signal_disc.position)<.002,"paddle")
			if cast.pin.position.z>start.z+.15:rolled=true
			if cast.driver.position.y>People.SOCKET.y+.12:lifted=true
			if cast.signal_disc.position.y>1.35:hailed=true
			for i in 2:
				var who:=cast.riders[i]
				if not who.visible:
					check(powered and absf(phase)<=2.5,"no missing shift")
					boarded[i]=true
					continue
				if who.position.z< -5.45:check(powered and absf(phase)<2.5 and absf(who.position.x)<.35,"door timing")
				check(hand(who,"_r").distance_to(cast.umbrellas[i].position)<.002,"rain grip")
				check(who.transform.is_finite() and who.position.y>=0,"ground")
				if absf(who.position.x)>2.7 and who.position.z> -1.8:visited[i]=true
		check(visited==[true,true] and boarded==[powered,powered],"walk and board")
		check(initial==var_to_bytes([s.flags,s.bag,s.pos]),"no gameplay mutation")
	check(rolled and lifted and hailed,"work cycles")
	check(copy.pin.position==start,"independent")
	for quiet in [true,false]:
		s.elapsed=8.0
		cast.sync(s,quiet)
		var nodes:=cast.find_children("*","Node3D",true,false)
		var saved:Array[Transform3D]=[]
		for node:Node3D in nodes:saved.append(node.transform)
		if quiet:s.elapsed=27.7
		cast.sync(s,quiet)
		for i in nodes.size():check(saved[i]==nodes[i].transform,"held pose "+str(nodes[i].name))
	s.minute=1300
	cast.sync(s,true)
	check(cast.riders[0].position.x>2.5 and cast.riders[1].position.x< -2.5,"evening shift")
	# Run the world clock normally through dusk. A new route only
	# begins after passing through the door of the shuttle.
	for powered in [false,true]:
		s.flags.market_lights=powered
		s.pos=Vector2(0,3)
		var last:=[Vector3.INF,Vector3.INF]
		for j in 481:
			s.elapsed=9.+j/20.
			s.minute=1011+floori(j/20.)
			s.clock=fposmod(s.elapsed,1.)
			cast.sync(s,false)
			for k in 2:
				var walker:=cast.riders[k]
				if last[k].is_finite() and walker.visible:
					check(walker.position.distance_to(last[k])<.085,"continuous shift")
				last[k]=walker.position if walker.visible else Vector3.INF
			check(cast.riders[0].position.distance_to(cast.riders[1].position)>.62 or not (cast.riders[0].visible and cast.riders[1].visible),"rider separation")
	copy.free()
	cast.free()
	print("Rainmarket people ",n," checks ",errors," failures")
	quit(1 if errors else 0)
