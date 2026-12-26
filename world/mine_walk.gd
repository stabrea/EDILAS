extends RefCounted
## A single strip of floor connects the road to the first mine gallery.
## Coordinates on either side describe the same point, translated by ORIGIN.
const SURFACE:=Vector2(14,-6)
const MOUTH:=Vector2(-11,22)
const ORIGIN:=SURFACE-MOUTH
const RISE:=4.
const SILL:=.86
const EXIT:=1.19
const State=preload("res://core/state.gd")

static func first(s:State)->bool:
	return s.mode=="dungeon" and s.place=="dungeon0" and s.floor_no==1

static func level(z:float)->float:
	return -RISE*smoothstep(1.55,10.5,-z)

static func height(s:State)->float:
	return RISE+level(s.pos.y-MOUTH.y) if first(s) else 0.

static func add_path(rooms:RefCounted)->void:
	# The first chamber ends at y=11. The grade and upper sill are
	# collision cells in the same walkable graph as that chamber.
	for y in range(12,24):
		for side in range(-1,2):
			if side!=0 and y>=21:continue
			rooms._floor(Vector2i(-11+side,y),true,"road")

static func can_enter(s:State)->bool:
	return s.mode=="field" and s.story.arrivals.has(0) and not s.battle.get("aggro",false) and s.battle.swing<=0.

static func step(session:RefCounted,move:Vector2)->bool:
	var s:State=session.s
	if s.mode=="field":
		var offset:=s.pos-SURFACE
		if move.y>=-.12 or absf(offset.x)>.275 or offset.y<0. or offset.y>SILL:return false
		if not can_enter(s):return false
		var face:=s.facing
		session.story.interact(s,"dungeon0")
		s.travel.outside=s.pos
		s.travel.origin=s.region
		session.move_to("dungeon","dungeon0",0,1,s.pos-ORIGIN)
		s.facing=face
		session.checkpoint.emit()
		return true
	if first(s) and move.y>.12 and s.pos.y>=MOUTH.y+EXIT and absf(s.pos.x-MOUTH.x)<.28:
		var face:=s.facing
		s.travel.outside=s.pos+ORIGIN
		s.travel.origin=0
		session.leave()
		s.facing=face
		return true
	return false
