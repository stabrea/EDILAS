extends RefCounted
## A glyph is learned once from a crafted rune. Placement references that
## learned ID. There is never a second inventory object to lose on a reset.
const State = preload("res://core/state.gd")
const Book = preload("res://mark/catalog.gd")
const GLYPHS := {
	"str":["Might","+2 Strength","str"],
	"agi":["Swiftness","+2 Agility","agi"],
	"vit":["Vitality","+2 Vitality","vit"],
	"int":["Wisdom","+2 Intelligence","int"],
	"per":["Insight","+2 Perception","per"],
	"res":["Will","+2 Resolve","res"],
	"fortune":["Fortune","+3% essence chance","essence"],
	"mastery":["Mastery","+10% weapon training","gear"],
	"corruption":["Corruption","+15% action XP but −10% exposure resistance","phase"]
}

static func _nearby(path: String) -> Array[String]:
	var order:=Book.STARS.keys()
	var i:=order.find(path)
	return [order[posmod(i-1,order.size())],path,order[(i+1)%order.size()]]

static func strength(s: State, path: String) -> int:
	var lit:=0
	for id: String in _nearby(path):
		if s.mark.board.get(id,0)>0:
			lit+=1
	return lit

static func current(s: State, path: String) -> String:
	return s.mark.get("sockets",{}).get(path,"")

static func unlocked(s: State, path: String) -> bool:
	return s.level>=21 and path in Book.STARS and s.mark.board.get(path,0)>0

static func update(s: State) -> void:
	var sockets: Dictionary=s.mark.get("sockets",{})
	var values: Dictionary={}
	for path: String in sockets:
		values[sockets[path]]=strength(s,path)
	s.mark.glyph_values=values

static func power(s: State, glyph: String) -> int:
	return s.mark.get("glyph_values",{}).get(glyph,0)

static func describe(s: State, path: String, rows: Array) -> String:
	var names: PackedStringArray=[]
	for other: String in _nearby(path):
		if s.mark.board.get(other,0)>0:
			names.append(Book.STARS[other][0])
	var sockets: Dictionary=s.mark.get("sockets",{})
	var known: Dictionary=s.mark.get("glyphs",{})
	var active:=current(s,path)
	if not active.is_empty():
		rows.append(s.row("clear:"+path+":"+active,"Lift "+GLYPHS[active][0],"Keep it for a different constellation","return"))
	for id: String in GLYPHS:
		var entry: Array=GLYPHS[id]
		var target: Variant=sockets.find_key(id)
		var verb: String
		var action: String
		if target==path:
			continue
		if id not in known:
			verb="Carve for 1 rune"
			action="carve:"
		elif target==null:
			verb="Set"
			action="set:"
		else:
			verb="Move from "+str(Book.STARS[target][0])
			action="set:"
		var label: String=entry[0]+"   ·   "+verb
		rows.append(s.row(action+path+":"+id,label,entry[1]+" per lit constellation",entry[2]))
	return "Lit together   ·   "+", ".join(names)+".\nEffects count the socket and its two neighbors. Carve once, then move freely. Replaced glyphs stay yours. You carry %d rune(s)." % s.count("rune")

static func act(s: State, verb: String, path: String, id: String) -> bool:
	if not unlocked(s,path) or id not in GLYPHS:
		return false
	var sockets: Dictionary=s.mark.get("sockets",{})
	var known: Dictionary=s.mark.get("glyphs",{})
	if verb=="clear":
		if current(s,path)!=id:
			return false
		sockets.erase(path)
		s.notify("Glyph returned to your collection.")
		return true
	if verb=="carve":
		if known.has(id):
			return false
		if not s.trade({"rune":1},{}):
			s.notify("Craft a rune at an arcane bench.")
			return false
		known[id]=true
		s.mark.glyphs=known
	elif verb!="set" or not known.has(id):
		return false
	var old: Variant=sockets.find_key(id)
	if old!=null:
		sockets.erase(old)
	sockets[path]=id
	s.mark.sockets=sockets
	s.sound("mark")
	s.notify("%s   ·   %d lit constellations" % [GLYPHS[id][0],strength(s,path)])
	return true
