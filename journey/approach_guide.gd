extends RefCounted
## One local route shared by the third-person player, compass and map.
## The destination is the road in front of the gate, not the solid pivot.
const State = preload("res://core/state.gd")
const Rooms = preload("res://world/rooms.gd")
const Axis = preload("res://world/dungeon_axis.gd")
const Swimming = preload("res://journey/swimming.gd")
const CARDINAL := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const LOCAL_RANGE := 38
var _owner := 0
var _layout := 0
var _goal := Vector2i.MAX
var _origin := Vector2i.MAX
var _route: Array[Vector2i] = []
var _index := 0
var _retry := 0.
var _blocks := 0
var _track := ""

static func normal(a:Dictionary, rooms:Rooms=null) -> Vector2i:
	if a.has("approach"):return a.approach
	return Axis.approach(a,rooms)

static func lip(a:Dictionary, rooms:Rooms=null) -> Vector2i:
	return Vector2i(a.p)+normal(a,rooms)

static func _centerlines(rooms:Rooms, floor_no:int) -> Dictionary:
	var lane:Dictionary={}
	for route:Array in Rooms.FLOOR_STYLES[floor_no-1]:
		for i in range(1,route.size()):
			var p:=rooms._center(route[i-1])
			var end:=rooms._center(route[i])
			var unit:=(end-p).sign()
			while p!=end:
				lane[p]=true
				p+=unit
			lane[p]=true
	return lane

# Weight paved and tracked cells. A modest detour is preferable to leading
# players over grass or along the outside edge of a three-cell corridor.
static func search(s:State, world:RefCounted, start:Vector2i, end:Vector2i)->Array[Vector2i]:
	var indoors:=s.mode=="dungeon"
	var rooms:Rooms=world.interior
	var rails:Dictionary={}
	if indoors and s.place=="dungeon0" and s.floor_no>=1 and s.floor_no<=5:
		rails=_centerlines(rooms,s.floor_no)
	var graph:=AStarGrid2D.new()
	var region:=Rect2i(start,Vector2i.ONE).expand(end).grow(8)
	if indoors:
		for p:Vector2i in rooms.cells:region=region.expand(p)
	if region.size.x*region.size.y>12000:return []
	graph.region=region
	graph.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_NEVER
	graph.default_compute_heuristic=AStarGrid2D.HEURISTIC_MANHATTAN
	graph.default_estimate_heuristic=AStarGrid2D.HEURISTIC_MANHATTAN
	graph.update()
	for y in range(region.position.y,region.end.y):
		for x in range(region.position.x,region.end.x):
			var p:=Vector2i(x,y)
			if (indoors and not rooms.cells.has(p)) or s.blocked(p):
				graph.set_point_solid(p)
			elif not rails.is_empty():
				if not rails.has(p):graph.set_point_weight_scale(p,1.55)
			elif world.tile(p).ground!="road":
				graph.set_point_weight_scale(p,1.12 if indoors else 1.65)
	if graph.is_point_solid(start):return []
	if not graph.is_point_solid(end):return graph.get_id_path(start,end)
	# Shrines, unlike stairs, occupy a solid tile. Prefer a reachable
	# service face on the rails when two neighboring cells are equidistant.
	var best:Array[Vector2i]=[]
	var score:=INF
	for side:Vector2i in CARDINAL:
		var next:=end+side
		if graph.is_point_solid(next):continue
		var path:=graph.get_id_path(start,next)
		if path.is_empty():continue
		var cost:=0.
		for p:Vector2i in path:cost+=graph.get_point_weight_scale(p)
		if cost<score:
			score=cost
			best=path
	return best

func guide(s:State,world:RefCounted,destination:Dictionary,dt:float)->Dictionary:
	if destination.is_empty():return {}
	var indoor:=s.mode=="dungeon"
	if not indoor and (s.mode!="field" or not destination.has("approach")):return {}
	var origin:=Vector2i(s.pos.round())
	var goal:=lip(destination,world.interior)
	if indoor and destination.get("kind")=="stairs" and origin==Vector2i(destination.p):
		return {"status":"arrived","p":origin}
	if not indoor and ((origin-goal).length_squared()>LOCAL_RANGE*LOCAL_RANGE or Swimming.active(s)):
		return {"status":"bearing","p":goal}
	var current:int=world.interior.get_instance_id() if indoor else world.atlas.get_instance_id()
	_retry-=maxf(0.,dt)
	var fresh:bool=_layout!=current or _owner!=s.get_instance_id() or goal!=_goal or _track!=destination.id or s.blocks.size()!=_blocks
	if not fresh and not _route.is_empty():
		if _route[_index]!=origin:
			# Follow a player walking slightly off the lane center without
			# rebuilding the graph. Keep the corner until it is safe to turn.
			fresh=true
			for next in range(_index+1,mini(_route.size(),_index+5)):
				if _route[next]!=origin:continue
				fresh=false
				var corner:=next+1<_route.size() and _route[next+1]-origin!=origin-_route[next-1]
				if not corner or s.pos.distance_squared_to(Vector2(origin))<=.04:_index=next
				break
		if not fresh and _index+1<_route.size() and s.blocked(_route[_index+1]):fresh=true
		if not fresh and _retry<=0.:
			_retry=.35
			for n in range(_index+1,_route.size()):
				if s.blocked(_route[n]):fresh=true;break
	elif _retry<=0. or _origin!=origin:fresh=true
	if fresh:
		_owner=s.get_instance_id()
		_layout=current
		_goal=goal
		_origin=origin
		_track=destination.id
		_blocks=s.blocks.size()
		_retry=.35
		_index=0
		_route=search(s,world,origin,goal)
	if _route.is_empty():return {"status":"unreachable","p":goal}
	if _index>=_route.size()-1:return {"status":"arrived","p":goal}
	var n:=_index+1
	var along:=_route[n]-_route[_index]
	while n+1<_route.size() and _route[n+1]-_route[n]==along:
		n+=1
	return {"status":"route","p":_route[n],"remaining":_route.size()-_index-1}
