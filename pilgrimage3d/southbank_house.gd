extends Node3D
## Both sides of the threshold use the room generator, its cell coordinates,
## prop builder and the same local metre. The origin is the middle of the floor.
const Plans = preload("res://world/southbank.gd")
const Street = preload("res://pilgrimage3d/street_house.gd")
const Floor = preload("res://pilgrimage3d/terrain.gd")
const Props = preload("res://pilgrimage3d/props.gd")
const Rooms = preload("res://world/rooms.gd")
const State = preload("res://core/state.gd")
const Timber = preload("res://pilgrimage3d/prop_batch.gd")

class Survey extends RefCounted:
	var layout:Rooms
	var enclosed:=false
	func tile(p:Vector2i)->Dictionary:
		# The shell owns its four independently removable walls. Generating
		# a second set in the floor mesh would block the camera from inside.
		return layout.cells.get(p,layout.wall if enclosed else layout.cells[Vector2i.ZERO])

class StreetView extends Node3D:
	var hinge:Node3D
	var frame:MeshInstance3D
	var canopy:MeshInstance3D

	func sync_door(lens:Vector3,actor:Vector2)->void:
		# Match the room shader's south-wall cutaway. The open leaf swings
		# north of the wall and may also pass between the lens and the body.
		frame.visible=lens.z<5.30 or actor.y>5.72
		# Keep both jambs in view through the open door. The lens and the
		# shoulders must both clear the door, including the swinging side.
		if canopy:
			var aligned:=absf(lens.x)<.54 and absf(actor.x)<.49 and lens.y<2.68
			frame.visible=frame.visible or aligned
			canopy.visible=aligned and lens.z>5.72
		var leaf:=AABB(Vector3(-1.23,0,3.82),Vector3(.70,2.52,1.96))
		hinge.visible=frame.visible and leaf.intersects_segment(Vector3(actor.x,1.2,actor.y),lens)==null

var door:=Node3D.new()
var room:=Node3D.new()
var kind: String
var _open:=0.0
var _built:=false
var _walls:Dictionary={}
var _hide_roof:=false
var fixtures:Dictionary={}
var boards:MeshInstance3D
var street:StreetView

static func _part(parent:Node3D,mesh_data: ArrayMesh,label:String)->MeshInstance3D:
	var m:=MeshInstance3D.new()
	m.mesh=mesh_data
	m.name=label
	parent.add_child(m)
	return m

func construct(id:String)->void:
	kind=id
	name="Southbank_"+kind
	var parts:=Street.parts(kind)
	for part in ["Footing","Front","Back","East","West","Roof"]:
		_walls[part]=_part(self,parts[part],part)
	door.position=Street.HINGE
	door.name="Hinge"
	add_child(door)
	_part(door,parts.Door,"OakDoor").position=-Street.HINGE
	room.name="FloorPlan"
	room.visible=false
	add_child(room)

func _furniture(s:State,quiet:bool)->void:
	_built=true
	var inside:=State.new()
	inside.mode="room"
	inside.place=kind
	inside.flags=s.flags.duplicate()
	inside.seed_value=s.seed_value
	inside.day=s.day
	var source:=Survey.new()
	source.layout=Rooms.new(inside)
	# Inside and out, a single floor carries the loft, walls and movable
	# furnishings. The facade supplies the outside face of each wall.
	source.enclosed = kind=="home"
	boards=Floor.build(source,inside,Rect2i(-7,-5,15,11))
	boards.name="Boards"
	boards.position.y=0. if source.enclosed else .018
	room.add_child(boards)
	room.add_child(Props.dressing(kind))
	if kind=="home":
		var loft:=preload("res://pilgrimage3d/home_loft.gd").build()
		street=StreetView.new()
		street.name="StreetView"
		street.hinge=door
		street.frame=_walls.Front
		street.canopy=_walls.Roof
		room.add_child(street)
		room.add_child(loft)
	for a:Dictionary in source.layout.anchors:
		if a.kind=="npc" or (not source.enclosed and a.kind in ["exit","washdoor"]):continue
		_prop(inside,a.p,a.art,a.id,quiet)
	var contents:Array[Dictionary]=[]
	for p:Vector2i in source.layout.cells:
		var item:String=source.layout.cells[p].object
		if not item.is_empty():
			_prop(inside,p,item,p,quiet)
			contents.append({"art":item,"p":p,"id":item,"kind":item,"region":inside.region,"reduced":quiet})
	boards.set_meta("resources",contents)

func _prop(s:State,p:Vector2i,item:String,key:Variant,quiet:bool)->void:
	var obj:=Props.make({"art":item,"p":p,"reduced":quiet if kind=="home" else true},kind,s)
	obj.name="Haven_%s_%d_%d"%[item,p.x,p.y]
	obj.position=Vector3(p.x,.0 if kind=="home" else .018,p.y)
	fixtures[key]=obj
	if kind=="home":obj.position.y+=preload("res://pilgrimage3d/home_loft.gd").height(p)
	room.add_child(obj)

func near_door(s:State,eye:Vector2,axis:Vector2,reach:float,dt:float,quiet:bool)->void:
	var local:=eye-Vector2(position.x,position.z)
	var at_door:=local.distance_to(Vector2(0,5.5))
	var amount:=1.-smoothstep(.75,2.65,at_door)
	var cam:=local+axis*reach
	# Allow the follow camera through after the last foot crosses.
	# Otherwise the closing leaf slices through the view of the walker.
	var in_entry:=kind=="home" and absf(local.x)<.49 and absf(cam.x)<.54 and cam.y<5.78 and local.y>=5.1
	if in_entry:amount=1.
	# Test the whole boom. A diagonal view around a corner can intersect
	# two walls while both ends are outside the building.
	var shell:=AABB(Vector3(-7.62,-1,-5.62),Vector3(15.24,2,11.24))
	var inside:=shell.intersects_segment(Vector3(local.x,0,local.y),Vector3(cam.x,0,cam.y))!=null
	inside=inside or (absf(cam.x)<7.76 and absf(cam.y)<5.78)
	var target:=amount if not quiet else float(amount>.44)
	_open=target if quiet or dt<=0 else move_toward(_open,target,dt*3.88)
	door.rotation.y=1.72*smoothstep(0.,1.,_open)
	if not _built and (at_door<4.8 or inside):_furniture(s,quiet)
	room.visible=_built and (_open>0. or inside)
	if _hide_roof!=inside:
		_hide_roof=inside
		_walls.Roof.visible=not inside
	# Only cut the wall between the lens and the character. The structure
	# stays full height at the sides and when looking in from the street.
	_walls.Front.visible=not (inside and maxf(local.y,cam.y)>5.48 and minf(local.y,cam.y)<5.78)
	_walls.Back.visible=not (inside and minf(local.y,cam.y)< -5.48 and maxf(local.y,cam.y)> -5.78)
	_walls.East.visible=not (inside and maxf(local.x,cam.x)>7.48 and minf(local.x,cam.x)<7.76)
	_walls.West.visible=not (inside and minf(local.x,cam.x)< -7.48 and maxf(local.x,cam.x)> -7.76)
	if in_entry and street and room.visible and _open>.85:
		# The camera is still inside while the player steps out.
		_walls.Front.visible=true
	door.visible=_walls.Front.visible

func occupy(s:State,quiet:bool)->void:
	# This doorway is the normal spill of daylight into a loaded house.
	if not _built:_furniture(s,quiet)
	_open=1.
	door.rotation.y=1.72
	_hide_roof=true
	room.visible=true
	for part:String in ["Back","East","West","Roof"]:_walls[part].hide()

func vacate()->void:
	for part:String in ["Back","East","West","Roof"]:_walls[part].show()
	_hide_roof=false
	# The chest can be hidden by its inspect view, restore it for the street.
	for obj:Node3D in fixtures.values():obj.show()

static func outside_view(s:State,atlas:RefCounted)->Node3D:
	var outside:=StreetView.new()
	outside.name="StreetView"
	var origin:Vector2i=Plans.PLOTS[s.place]-Plans.OFFSET
	var street:=State.new()
	street.mode="field"
	street.seed_value=s.seed_value
	street.day=s.day
	street.weather=s.weather
	var terrain:=Floor.build(atlas,street,Rect2i(origin+Vector2i(-11,6),Vector2i(23,13)))
	terrain.position=Vector3(-origin.x,-.012,-origin.y)
	outside.add_child(terrain)
	var parts:=Street.parts(s.place)
	outside.hinge=Node3D.new()
	var hinge:=outside.hinge
	hinge.name="Hinge"
	hinge.position=Street.HINGE
	hinge.rotation.y=1.72
	outside.add_child(hinge)
	_part(hinge,parts.Door,"OakDoor").position=-Street.HINGE
	var frame:=Timber.new()
	for side:float in [-1.,1.]:
		frame.box(Vector3(side*.89,1.24,5.49),Vector3(.2,2.48,.29),Color("74402b"))
		frame.box(Vector3(side*.9,.15,5.49),Vector3(.27,.30,.32),Color("938377"))
	frame.box(Vector3(0,2.62,5.49),Vector3(2,.39,.30),Color("77432d"))
	outside.frame=_part(outside,frame.bake(true)[0],"Threshold")
	return outside
