extends RefCounted
## A companion investigates a nearby resource when the pilgrim stops to look.
## One shared trail keeps the party together. Only Use can claim the find.
const State = preload("res://core/state.gd")
const Space = preload("res://combat/space.gd")
const Nutrition = preload("res://journey/nutrition.gd")
const Nodes = preload("res://journey/nodes.gd")
const Orchard = preload("res://journey/orchard.gd")
const FX = preload("res://combat/effects.gd")
const MEMORY := &"companion_scout"
const INTEREST := {
	"lily":["apple","bush"],
	"elena":["herb","mushroom"],
	"garrett":["ore","tree"],
	"marcus":["tree"],
	"eldric":["mushroom","ore"]
}
const LABEL := {"apple":"Apples","bush":"Berries","herb":"Herbs","mushroom":"Mushrooms","ore":"Ore","tree":"Timber"}
const REST := 1.0
const LOOK := 2.4
const RECALL := 8.0

static func _available(s: State, cell: Vector2i, item: String) -> bool:
	if s.blocks.has(cell) or Nodes.depleted(s,cell):return false
	if item=="apple":return Orchard.ripe(s,cell)
	var tile:=s.tile(cell)
	if tile.get("object","")!=item or tile.get("region",s.region)>s.unlocked:return false
	# Give the pilgrim a chance to shake ripe fruit before suggesting timber.
	return item!="tree" or not Orchard.ripe(s,cell)

static func _search(s: State, mate: String, m: Dictionary) -> Dictionary:
	var choice: Dictionary={}
	var best: float=-INF
	var center:=Vector2i(s.pos.round())
	for dy in range(-4,5):
		for dx in range(-4,5):
			var cell:=center+Vector2i(dx,dy)
			var p:=Vector2(cell)
			var distance:=s.pos.distance_squared_to(p)
			# Leave anything already on the interaction button to the player.
			if distance<=4.41 or distance>18.0 or cell in m.seen:continue
			var item: String=s.tile(cell).get("object","")
			if item=="tree" and Orchard.ripe(s,cell):item="apple"
			if not LABEL.has(item) or not _available(s,cell,item):continue
			# Face the find from the near side, including solid ore and trees.
			var direction:=s.pos.direction_to(p)
			var stand:=p-direction*1.1
			if not Space.fits(s,stand) or not Space.visible(s,s.pos,stand):continue
			for id: String in [s.companion,mate]:
				if not INTEREST.has(id):continue
				var rank: int=INTEREST[id].find(item)
				if rank<0:continue
				var scout: Vector2=s.battle.companion if id==s.companion else s.get_meta(&"support_motion",{}).get("p",s.pos)
				if scout.distance_squared_to(s.pos)>4 or not Space.visible(s,scout,stand):continue
				var score: float=2.0*s.facing.dot(direction)-sqrt(distance)-2.5*rank
				if item in ["herb","mushroom"] and s.hp<s.max_hp*0.65:score+=6.0
				if item in ["apple","bush"] and Nutrition.level(s)<45.0:score+=6.0
				if score>best:
					best=score
					choice={"id":id,"item":item,"cell":cell,"stand":stand,"expires":s.elapsed+2.5,"marked":false}
	return choice

# Combat effects survive an archive round trip. Remove the two short-lived
# discovery marks on first load, leaving the rest of the battle untouched.
static func _clear_signal(s: State) -> void:
	for i in range(s.battle.fx.size()-1,-1,-1):
		if s.battle.fx[i].get("scout",false):s.battle.fx.remove_at(i)

static func _cancel(s: State, m: Dictionary) -> void:
	if m.finding.is_empty():return
	_clear_signal(s)
	m.finding={}

static func reset(s: State) -> void:
	if not s.has_meta(MEMORY):return
	_cancel(s,s.get_meta(MEMORY))
	s.remove_meta(MEMORY)

static func _busy(s: State) -> bool:
	var b:=s.battle
	return b.aggro or b.moving or b.swing>0.0 or b.roll>0.0 or b.guard or s.has_meta(&"timber_action")

static func tick(s: State, mate: String) -> void:
	if s.mode!="field" or s.hp<=0.0 or not s.tile_fn.is_valid() or s.companion.is_empty():
		reset(s)
		return
	var m: Dictionary=s.get_meta(MEMORY,{})
	if m.is_empty() or m.day!=s.day or m.lead!=s.companion or m.mate!=mate:
		if m.is_empty():_clear_signal(s)
		else:reset(s)
		m={"day":s.day,"lead":s.companion,"mate":mate,"start":s.pos,"at":s.elapsed+REST,"next":0.0,"seen":[],"finding":{}}
		s.set_meta(MEMORY,m)
	if _busy(s) or m.start.distance_squared_to(s.pos)>0.01:
		m.start=s.pos
		m.at=s.elapsed+REST
		_cancel(s,m)
		return
	if s.elapsed<m.at:return
	if m.finding.is_empty():
		if s.elapsed<m.next:return
		# Do not repeat searches while idling in the same spot.
		m.at=INF
		if not Space.fits(s,s.pos):return
		m.finding=_search(s,mate,m)
		if m.finding.is_empty():return
		m.at=s.elapsed
	var f: Dictionary=m.finding
	if s.elapsed>=f.expires or not _available(s,f.cell,f.item) or not Space.fits(s,f.stand) or not Space.visible(s,s.pos,f.stand):
		_cancel(s,m)
		m.at=INF
		return
	if f.marked:return
	var support: Dictionary=s.get_meta(&"support_motion",{})
	var who: Vector2=s.battle.companion if f.id==s.companion else support.get("p",Vector2.INF)
	if who.distance_squared_to(f.stand)>0.03:return
	f.marked=true
	f.expires=s.elapsed+LOOK
	m.next=s.elapsed+RECALL
	if m.seen.size()>=12:m.seen.pop_front()
	m.seen.append(f.cell)
	if f.id==mate and not support.is_empty():support.gesture=0.32
	if not s.flags.get("hints",true):return
	var hue:=FX.ICE if f.item in ["ore","mushroom"] else FX.SUN if f.item=="tree" else FX.ROOT
	var point:=Vector2(f.cell)
	FX.add(s,"burst",point,point,hue,LOOK,"",0.56)
	FX.add(s,"text",point,point,hue,LOOK,"%s · %s"%[f.id.capitalize(),LABEL[f.item]])
	s.battle.fx[-2].scout=true
	s.battle.fx[-1].scout=true

static func destination(s: State, id: String) -> Vector2:
	if s.mode!="field" or not s.has_meta(MEMORY) or _busy(s):return Vector2.INF
	var m: Dictionary=s.get_meta(MEMORY)
	var f: Dictionary=m.finding
	if f.get("id","")!=id or s.elapsed>=f.expires or m.start.distance_squared_to(s.pos)>0.01:return Vector2.INF
	return f.stand
