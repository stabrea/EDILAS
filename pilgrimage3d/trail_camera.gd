extends RefCounted
## A local perspective boom. The simulation owns collision and never takes
## displacement from the camera. Dragging changes yaw independently of facing.
const State=preload("res://core/state.gd")
const MineWalk=preload("res://world/mine_walk.gd")
const Road=preload("res://world/southbank.gd")
const UP:=Vector3.UP
const SILL:=Vector2(0,5.5)
var back:=Vector2.LEFT
var last_zone:=""
var last_session:=0
var last_reset:=-1
var arm:=0.0
var pitch:=.3
var height:=1.12
var width:=4.8
var last_t:=-1.
var obstacle:=false
var _vista:MeshInstance3D
var _street_view:=State.new()
var _door:=""
var _in_house:=false
var center:=Vector2.ZERO
var _stride:=Vector2.ZERO

static func _near_door(s:State)->String:
	if not s.flags.get("southbank",false):return ""
	if s.mode=="room" and Road.PLOTS.has(s.place) and s.pos.distance_squared_to(SILL)<2.25:
		return s.place
	if s.mode=="field":
		for id:String in Road.PLOTS:
			var sill:=Vector2(Road.PLOTS[id]-Road.OFFSET)+SILL
			if s.pos.distance_squared_to(sill)<2.25:return id
	return ""

static func _near_street(s:State)->bool:
	if s.mode!="field" or not s.flags.get("southbank",false):return false
	# The camera can still be over the road when the walker is already
	# outside the protected district. Keep a full boom of clearance.
	for area:Rect2 in Road.WARD:
		if area.grow(6.5).has_point(s.pos):return true
	return false

func frame(camera:Camera3D,s:State,orbit:RefCounted,scale:float,aspect:float,quiet:bool)->Vector2:
	var zone:="%s/%s/%d"%[s.mode,s.place,s.floor_no]
	var door:=_near_door(s)
	var house:bool=s.mode=="room" and s.flags.get("southbank",false) and Road.PLOTS.has(s.place)
	var reset:bool=last_reset!=orbit.center_revision
	var crossing:=not reset and not door.is_empty() and door==_door and house!=_in_house and last_session==s.get_instance_id()
	var mine:=MineWalk.first(s)
	var cut_mine:=not reset and last_session==s.get_instance_id() and (
		(mine and last_zone.begins_with("field/") and s.pos.y>21.) or
		(s.mode=="field" and last_zone=="dungeon/dungeon0/1" and center.y>21. and s.pos.distance_to(MineWalk.SURFACE)<2.))
	var arrival:=not crossing and not cut_mine and (last_zone!=zone or last_session!=s.get_instance_id())
	var dt:=clampf(s.elapsed-last_t,0.,.08)
	last_t=s.elapsed
	if crossing:
		# Convert just the last visible step into the new map's coordinates.
		# The simulation keeps its two valid points either side of the sill.
		var origin:=Vector2(Road.PLOTS[door]-Road.OFFSET)
		_stride=center+(-origin if house else origin)-s.pos
	if arrival or reset or quiet:_stride=Vector2.ZERO
	_stride=_stride.move_toward(Vector2.ZERO,dt*4.6)
	center=s.pos+_stride
	_door=door
	_in_house=house
	last_session=s.get_instance_id()
	last_zone=zone
	if arrival or reset:
		var forward:=s.facing.normalized()
		back=-forward if not forward.is_zero_approx() else Vector2.DOWN
		last_reset=orbit.center_revision
		if arrival:
			orbit.yaw=0.0
			orbit.tilt=0.0
			orbit.zoom=1.0
			orbit.target_yaw=0.0
			orbit.target_tilt=0.0
			orbit.target_zoom=1.0
	var axis:=back.rotated(-float(orbit.yaw))
	var danger:bool=s.battle.get("aggro",false)
	var indoor:=s.mode in ["dungeon","room"] and s.place not in ["rainmarket","skyline","moon_walk","starport","beast_market","world_tree","hours_palace"]
	var zoom:float=orbit.zoom
	var close:=smoothstep(2.6,5.8,zoom)
	# The same lens on both sides of the door, progressively tighter indoors.
	var room_weight:=smoothstep(.85,4.3,center.distance_to(SILL)) if house else float(indoor)
	if mine:
		room_weight=smoothstep(0.,3.,MineWalk.MOUTH.y-center.y)
	var base:=lerpf(4.68,4.05,room_weight)
	if danger:base=6.15
	var length:=maxf(1.35,base*(1.-scale*.12)/pow(zoom,.78))
	if danger:length=maxf(5.4,length)
	height=lerpf(lerpf(1.18,1.07,room_weight),1.425,close)
	var previous_pitch:=pitch
	pitch=clampf(lerpf(.276,.39,room_weight)+float(orbit.tilt),.085,1.09)
	if danger:pitch=maxf(.49,pitch)
	# A small swept probe in the authored grid. At arm's length the
	# camera rises above the shoulder instead of sinking into masonry.
	var ceiling:=length
	var cross:=Vector2(axis.y,-axis.x)*.14
	var aim:=cos(pitch)
	var street:=_near_street(s)
	var in_adit:=mine and center.y>10.8
	var cutaway:=house or street or in_adit
	obstacle=false
	for n in range(2,25):
		var d:=n*length/24.0
		var at:=center+axis*(d*aim)
		if in_adit and at.y>11.:continue
		if blocked(s,Vector2i((at+cross).round()),street,house) or blocked(s,Vector2i((at-cross).round()),street,house):
			ceiling=maxf(.92,d-.24)
			obstacle=true
			break
	# At a doorway a tiny boom would fill the frame with the back of
	# the pilgrim's head. Lift along the wall and use the room cutaway.
	var minimum:=minf(length,3.3 if danger else 2.82)
	if ceiling<minimum:
		# The close portrait must keep its eyeline when the wall cuts away.
		var correction:=minf(.69,acos(clampf(ceiling/minimum,.36,1.)))
		pitch=maxf(pitch,lerpf(correction,.11,close))
		ceiling=minimum
	# A rotating lens can clear a post in a single tick. The cutaway covers
	# the interval while the boom retracts or settles back to eye level.
	if cutaway and not (danger or quiet or arrival or reset) and arm>0.:
		pitch=move_toward(previous_pitch,pitch,1.65*dt)
		arm=move_toward(arm,ceiling,(8.5 if arm>ceiling else 4.8)*dt)
	elif arrival or quiet or arm<=0.0 or dt<=0.0 or arm>ceiling:arm=ceiling
	else:arm=lerpf(arm,ceiling,1.0-exp(-7.4*dt))
	if arm<2.35:
		var lift:=1.-smoothstep(.9,2.35,arm)
		height=lerpf(height,1.48,lift)
		pitch=maxf(pitch,.105+.13*lift)
	var focus:=Vector3(center.x,height,center.y)
	var eye:=focus+Vector3(axis.x*cos(pitch),sin(pitch),axis.y*cos(pitch))*arm
	camera.look_at_from_position(eye,focus,UP)
	camera.projection=Camera3D.PROJECTION_PERSPECTIVE
	camera.near=.055
	camera.far=86.
	camera.fov=clampf(lerpf(53.,42.,close)+maxf(0.,1.55-aspect)*13.5-2.7*scale,37.,68.)
	width=2.*arm*tan(deg_to_rad(camera.fov)*.5)
	camera.size=width
	return axis

static func blocked(s:State,cell:Vector2i,street:bool=false,house:bool=false)->bool:
	# The room's south wall and the street shell have dedicated lens
	# cutaways. Neither half of the door is a solid wall for the boom.
	if house and cell.y>=6 and absi(cell.x)<=7:return false
	var tile:=s.tile(cell)
	if tile.get("ground","") in ["water","hazard"]:return false
	if tile.get("object","") in ["herb","fish","mushroom","bush"]:return false
	if not s.blocked(cell):return false
	if street:
		for id:String in Road.PLOTS:
			if Road.footprint(Road.PLOTS[id]).has_point(cell):return false
	return true

func atmosphere(active:bool,stage:Node3D,env:Environment,s:State)->void:
	var house:bool=s.mode=="room" and s.flags.get("southbank",false) and Road.PLOTS.has(s.place)
	var adit:=MineWalk.first(s) and s.pos.y>=16.
	var show_land:=active and (s.mode=="field" or house or adit)
	if _vista:_vista.visible=show_land
	if not active:return
	var cavern:=s.mode in ["dungeon","shadow_field"] and not adit
	var day:=smoothstep(-.23,.46,sin((s.minute-360.)*PI/720.))
	var dusk:=1.-smoothstep(.0,.5,absf(sin((s.minute-360.)*PI/720.)))
	var rain:=s.weather in ["rain","storm","fog","drizzle"]
	var haze:=Color("263748").lerp(Color("96adbb" if rain else "c0deed").lerp(Color("efb887"),dusk),day)
	if show_land:
		const Landscape = preload("res://pilgrimage3d/landscape.gd")
		if not _vista:
			_vista=Landscape.new()
			stage.add_child(_vista)
		# Keep the same hills, cloud bank and time of day through the opening.
		# The mesh samples stay in field coordinates even inside the room.
		var origin:=Vector2.ZERO
		if house or adit:
			origin=MineWalk.ORIGIN if adit else Vector2(Road.PLOTS[s.place]-Road.OFFSET)
			_street_view.seed_value=s.seed_value
			_street_view.pos=center+origin
			_street_view.day=s.day
			_street_view.minute=s.minute
			_street_view.clock=s.clock
			_street_view.weather=s.weather
		_vista.position=Vector3(-origin.x,MineWalk.RISE if adit else 0.,-origin.y)
		(_vista as Landscape).sync(_street_view if house or adit else s,haze,day,rain)
		env.background_color=haze
	if show_land or cavern:
		env.fog_enabled=true
		env.fog_mode=Environment.FOG_MODE_DEPTH
		env.fog_depth_begin=6.0 if not rain else 4.0
		env.fog_depth_end=19. if cavern else (58. if not rain else 35.)
		env.fog_depth_curve=1.9 if cavern else .93
		env.fog_density=.77 if cavern else (.85 if rain else .64)
		env.fog_light_color=Color("1b2131") if cavern else haze
		env.fog_light_energy=.96
