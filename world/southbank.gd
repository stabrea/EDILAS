extends RefCounted
## World coordinates are metres. The anchor sits four cells in front of
## the floor centre, leaving the ordinary Use radius at the sill.
const PLOTS := {"home":Vector2i(-15,16),"tavern":Vector2i(3,20),"shop":Vector2i(19,12)}
const OFFSET := Vector2i(0,4)
const SIZE := Vector2i(15,11)
const WARD := [Rect2(-23,5,18,19),Rect2(-6,9,18,15),Rect2(11,2,17,14)]

static func warded(point:Vector2) -> bool:
	for box: Rect2 in WARD:
		if box.has_point(point): return true
	return false

static func footprint(door: Vector2i) -> Rect2i:
	return Rect2i(door-OFFSET-Vector2i(7,5),SIZE)

static func lay_out(atlas:RefCounted) -> void:
	# Leave the central green, forge, fishing pond, mines and northern
	# workshops intact. The homes face the south road. Keep access to the ruin.
	for a:Dictionary in atlas.anchors:
		if a.kind!="room" or not PLOTS.has(a.id):continue
		for x in range(-1,2):
			for y in range(-1,2):atlas._solids.erase(a.p+Vector2i(x,y))
		a.p=PLOTS[a.id]
		a.full_size=true
		var area:=footprint(a.p)
		atlas._clear(area.grow(1))
		atlas._clear(Rect2i(Vector2i(a.p)+Vector2i(-6,2),Vector2i(13,7)))
		for x in range(area.position.x,area.end.x):
			for y in range(area.position.y,area.end.y):
				var p:=Vector2i(x,y)
				atlas._props.erase(p)
				atlas._landscape.erase(p)
				atlas._water.erase(p)
				atlas._roads.erase(p)
				atlas._solids[p]=true
				atlas._safe[p]=true
	for line in [[-5,4,-5,5],[-5,5,-7,5],[-7,5,-7,23],[-16,18,-7,18],[-7,22,11,22],[-3,23,2,23],[11,11,11,22],[11,14,21,14],[10,1,10,10],[10,10,10,11],[10,11,11,11],[8,0,10,0],[10,0,10,1]]:
		atlas._lane(Vector2i(line[0],line[1]),Vector2i(line[2],line[3]))
	for p:Vector2i in [Vector2i(-6,11),Vector2i(-6,14),Vector2i(-17,19),Vector2i(-4,23),Vector2i(5,23),Vector2i(12,16),Vector2i(18,15)]:
		atlas._lamp(p)
	const Post = preload("res://community/porch_post.gd")
	atlas.post_runner={"id":Post.ID,"art":"worker3","kind":"npc","name":"Neri","region":0,"p":Post.DEPOT}
	atlas.anchors.append(atlas.post_runner)
	# Recover trees and plant a windbreak on the backs of the old lots.
	for p:Vector2i in [Vector2i(-12,6),Vector2i(-17,6),Vector2i(-1,-6),Vector2i(-6,-1),Vector2i(5,-5),Vector2i(-4,24),Vector2i(9,24)]:
		if not atlas._roads.has(p) and not atlas._solids.has(p) and not atlas._props.has(p):
			atlas._props[p]="tree"

# Find a navigable turn around the building, never a sight line through a wall.
# Memoize only one path. Player construction or a blocked step invalidates it.
var _key := ""
var _steps: Array[Vector2i]=[]
var _cursor := 0
func guide(s:RefCounted, destination:Dictionary) -> Dictionary:
	if s.mode!="field" or not s.flags.get("southbank",false) or destination.is_empty():return destination
	var source:=Vector2i(s.pos.round())
	var goal:=Vector2i(destination.p)
	if destination.get("full_size",false):goal.y+=2
	elif not destination.id in ["well","town0"]:return destination
	else:goal+=Vector2i.DOWN*(2 if destination.id=="town0" else 1)
	if source.distance_squared_to(goal)<9 or absi(source.x)>30 or absi(source.y)>28:return destination
	var key:="%d/%s/%d"%[s.get_instance_id(),destination.id,s.blocks.size()]
	if key!=_key or _steps.is_empty() or _steps[_cursor].distance_squared_to(source)>4:
		_key=key
		_steps=_route(s,source,goal)
		_cursor=0
	if _steps.is_empty():return destination
	for i in range(_cursor,mini(_cursor+5,_steps.size())):
		if _steps[i].distance_squared_to(source)<_steps[_cursor].distance_squared_to(source):_cursor=i
	var idx:=mini(_cursor+1,_steps.size()-1)
	if s.blocked(_steps[idx]):
		_steps.clear()
		return destination
	while idx+1<_steps.size() and idx<_cursor+7 and _steps[idx+1]-_steps[idx]==_steps[idx]-_steps[idx-1]:
		idx+=1
	if idx==_steps.size()-1:return destination
	return {"id":"turn","name":"South road" if _steps[idx].y>5 else "Haven","kind":"turn","p":_steps[idx]}

func _route(s:RefCounted,start:Vector2i,goal:Vector2i)->Array[Vector2i]:
	var queue:Array[Vector2i]=[start]
	var parent:={start:start}
	var cursor:=0
	var route:Array[Vector2i]=[]
	while cursor<queue.size() and cursor<3300:
		var here:=queue[cursor]
		cursor+=1
		if here==goal:
			while here!=start:
				route.push_front(here)
				here=parent[here]
			route.push_front(start)
			break
		for d:Vector2i in [Vector2i.DOWN,Vector2i.UP,Vector2i.LEFT,Vector2i.RIGHT]:
			var cell:=here+d
			if parent.has(cell) or absi(cell.x)>30 or absi(cell.y)>28 or s.blocked(cell):continue
			parent[cell]=here
			queue.append(cell)
	return route
