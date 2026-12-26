extends RefCounted
## One recollection per resident and named tree. The date of the cut identifies
## the tree's current life. The time of learning determines which story is told.
const State = preload("res://core/state.gd")
const Nodes = preload("res://journey/nodes.gd")
const Space = preload("res://combat/space.gd")
const Voices = preload("res://community/voices.gd")
const Party = preload("res://community/party.gd")
const PEOPLE := ["lily","silas","garrett","thomas","rosalind","eldric","martha","marcus","elena"]

static func _now(s: State) -> int:
	return 1440*s.day+s.minute

static func _eyes(s: State,id: String) -> Vector2:
	if Voices.resting(s,id):return Vector2.INF
	if id==s.companion:return s.battle.get("companion",Vector2.INF)
	if id==Party.second_id(s):
		var mate: Dictionary=s.get_meta(Party.MOTION,{})
		if mate.get("zone")!=Party._zone(s) or mate.get("swam",false):return Vector2.INF
		return mate.get("p",Vector2.INF)
	if not s.locate_fn.is_valid():return Vector2.INF
	var person: Dictionary=s.locate_fn.call(id)
	if person.get("kind")!="npc" or person.get("id")!=id:return Vector2.INF
	return Vector2(person.p)

static func _sees(s: State,eyes: Vector2,p: Vector2i,action: bool) -> bool:
	if not eyes.is_finite() or s.blocks.has(p):return false
	var range_m:=3.0 if s.minute<360 or s.minute>=1080 else 6.5
	if s.weather=="storm":range_m=2.5
	elif s.weather in ["rain","snow"]:range_m=minf(5.25,range_m)
	elif s.weather=="fog":range_m=minf(3.5,range_m)
	var tree:=Vector2(p)
	if eyes.distance_squared_to(tree)>range_m*range_m:return false
	if action and (eyes.distance_squared_to(s.pos)>range_m*range_m or not Space.visible(s,eyes,s.pos)):return false
	# A returned tree is solid. Stop the sight ray just outside its own cell.
	var delta:=eyes-tree
	var span:=maxf(absf(delta.x),absf(delta.y))
	if span>.51:tree+=delta*(.51/span)
	return Space.visible(s,eyes,tree)

static func stage(s: State,r: Dictionary,p: Vector2i) -> String:
	if int(s.depleted.get(p,0))<=s.day:return "tree"
	return "shoot" if r.shoots.has(p) else "cut"

static func _notes(r: Dictionary,p: Vector2i) -> Dictionary:
	var entries: Variant=r.get("eyes")
	if entries is not Dictionary or entries.size()>r.cuts.size():return {}
	var notes: Variant=entries.get(p)
	return notes if notes is Dictionary and notes.size()<=PEOPLE.size() else {}

static func known(s: State,r: Dictionary,p: Vector2i,id: String) -> Dictionary:
	var note: Variant=_notes(r,p).get(id)
	if note is not Dictionary or note.get("date")!=r.cuts[p] or note.get("at") is not int:return {}
	if note.at<1440*r.cuts[p] or note.at>_now(s) or s.day>r.cuts[p]+3:return {}
	if note.get("via") not in ["seen","found","told"] or note.get("stage") not in ["cut","shoot","tree"]:return {}
	if note.stage=="shoot" and (not r.shoots.has(p) or note.at<1440*r.shoots[p]):return {}
	if note.stage=="tree" and (note.via=="seen" or stage(s,r,p)!="tree"):return {}
	return note

static func remember(s: State,r: Dictionary,p: Vector2i,id: String,via: String) -> void:
	var what:=stage(s,r,p)
	var old:=known(s,r,p,id)
	if old and old.stage==what and (old.via!="told" or via!="found"):return
	if r.get("eyes") is not Dictionary or r.eyes.size()>r.cuts.size():r.eyes={}
	var notes:=_notes(r,p)
	notes[id]={"date":r.cuts[p],"at":_now(s),"stage":what,"via":via}
	r.eyes[p]=notes

static func contact(s: State,r: Dictionary,p: Vector2i) -> void:
	# A failed swing, a remote helper or a panel preview isn't an eyewitness event.
	if s.pos.distance_squared_to(Vector2(p))>Nodes.REACH*Nodes.REACH or stage(s,r,p)=="tree":return
	for id: String in PEOPLE:
		if _sees(s,_eyes(s,id),p,true):
			remember(s,r,p,id,"seen")

static func inspect(s: State,r: Dictionary,id: String) -> void:
	if id not in PEOPLE or s.mode!="field" or s.region!=0 or r.is_empty():return
	var eyes:=_eyes(s,id)
	for p: Vector2i in r.cuts:
		if s.day<=r.cuts[p]+3 and _sees(s,eyes,p,false):
			# Seeing an intact tree means little unless they knew it was gone.
			if stage(s,r,p)=="tree" and known(s,r,p,id).is_empty():continue
			remember(s,r,p,id,"found")

static func latest(s: State,r: Dictionary,id: String) -> Dictionary:
	var at:=-1
	var best: Dictionary={}
	for p: Vector2i in r.cuts:
		var note:=known(s,r,p,id)
		if note and (note.at>at or (note.at==at and r.last==p)):
			at=note.at
			best={"p":p,"note":note}
	return best


# A small, one-time gesture per neighbor. Replanting the same spot again
# cannot be turned into a source of unlimited friendship.
static func thanks(s: State,r: Dictionary,id: String) -> bool:
	if not r or id not in PEOPLE or s.mode!="field" or s.region!=0 or Voices.resting(s,id):return false
	var prior: Variant=r.get("thanks",{})
	if prior is not Dictionary or prior.has(id) or prior.size()>=PEOPLE.size():return false
	for p: Vector2i in r.cuts:
		var note:=known(s,r,p,id)
		if note.get("stage")=="shoot" and note.via=="seen":
			prior[id]=true
			r.thanks=prior
			return true
	return false
