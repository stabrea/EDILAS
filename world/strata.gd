extends "res://world/rooms.gd"
## The Old Mines below the King's seam. All generated content is reconstructed
## from the save's run/cycle, seed and absolute depth. No geometry is serialized.
##
##     A B C D E
##     F G H I J
##     K L M N O
##     P Q R S T
##
## Every fifth floor preserves a surveyed route. Letters describe cardinal cuts
## and slashes begin branches. The four intermediate floors grow new galleries
## with mining methods characteristic of their era. Each has a navigable bypass
## and a collapsed shortcut the player can reopen by mining its keystone.

const SURVEYS := [
	"AFKLMHCBG/MRST/HID",
	"PKFABCDEJIHGLQ/LMNO",
	"CBGFKPQRMNIJ/ML/NS",
	"TOJEDCBGHMLK/HIN",
	"FKLMNOJIHGBCDE/KPQ",
	"PQRSNIHGFABCDEJ/GL",
	"ABCDIJONMLKF/FGH",
	"EDCBGHIJOTSRMLKP/KFA",
	"QPKFGHCB/HIJON/GLM",
	"AFKPQRSTOJEDCBGHM",
	"SRQLGHIJEDCBAFK/IN",
	"ABCDEJIHMLQPKF/INST",
	"EJOTSRMHGBAFKL/BC",
	"PKFGBCDINOTS/GHM",
	"AFKLMHIDEJOTSRQ/HCB",
	"PQRMHCBGFK/HIN",
	"JEDCBGHINMLKPQRS/KFA",
	"FKPQLGBCDIHMRSTOJ/FA",
	"TOJEDINSRMLGBAFK/BCH",
	"AFGHIJEDCB/GLMNO/MR",
	"RQLMHGBCDINOTS/GFA",
	"JEDCBAFKPQRSTONIH/HGL",
	"KPQRSTOJEDCBAFGHINM/GL"
]
const DISPATCHES := [
	["My name is Nell. I light twenty lamps. The last one keeps going out.",
	"The switch is a root. It curls when the morning whistle blows.",
	"I drew a white line across its tip, for luck.",
	"The root grew past my line in a single shift. Our clock hardly moved.",
	"I brought my kitchen clock down. We worked four hours longer than we were paid."],
	["Bess brings a bag of torn sleeves for polishing lenses.",
	"First I thought the stitches in each cuff were the work of a child.",
	"One black cross for every extra hour. She keeps no paper in the damp.",
	"Her longest sleeve has forty little graves.",
	"We sewed it to the lining of my coat. I will carry her time out."],
	["The flour merchant sent a boy to collect at Vera’s door.",
	"He came down in the cage with us. He wanted to see how we lived.",
	"We showed him where the roots grow through our lunch tins.",
	"He shared his bread with Vera. She gave him the softest piece.",
	"On the way up he slipped her the receipt. Someone had paid the mill in her name."],
	["The floor rose with a long, slow breath. The foreman called it settling.",
	"Below the lifted boards, seven pay envelopes had taken root.",
	"Six were full of leaves. The seventh held a child’s copper ring.",
	"Vera knew that ring. Her boy had died here before my first shift.",
	"Every week since, someone has signed his name."],
	["Every hook on the kiln line gets a brass tag. One tag for one worker.",
	"Grimm’s apprentice says the new batch is too light.",
	"I held two up to the fire. Both were stamped with my number.",
	"I took one to the office. A clerk asked which Nell I was.",
	"The other Nell draws twice my wage and has never once burned her hands."],
	["They keep the books above the annealing room.",
	"The boards are thin. From below I hear a key turn twice.",
	"A name read out, a handful of coins, a second, heavier handful.",
	"Tonight the second handful fell. A coin came through a crack.",
	"Stamped on the back is a little house on a hill. The owners’ seal."],
	["The potter came asking for her missing clay.",
	"Someone had ordered a hundred little moulds in the shape of a thumb.",
	"She showed me how to make a print with warm wax.",
	"The thumb on my pay slip has a crescent scar.",
	"I have two good thumbs. Neither has that scar."],
	["A spark found the rag bin during the night shift.",
	"We put out the fire with a kettle, then another sprang up in the office.",
	"The clerk had already carried his good coat outside.",
	"I ran in for the ledger. The latch was hot enough to take skin.",
	"Bess came back with the iron covers. The paper crumbled on her apron."],
	["Bess knocked on my door at dawn with an old sheet of tin.",
	"The top page of a ledger leaves a mark on the plate underneath.",
	"We rubbed soot over it and held it at an angle.",
	"Names came up sideways like faces under ice.",
	"The plate says the second wage went to the pumping works. We follow the pipes."],
	["The pumps stopped twenty winters ago.",
	"A white crust seals the last turn of the valve.",
	"Down here the rocks still remember the sea. You can taste it.",
	"On the wall of the pump house, a brand new coat of paint.",
	"Under it a sign reads PRIVATE WHARF. The mine once had a tide."],
	["A bell in the water rang four times. Nothing moved.",
	"On the fifth stroke an empty basket broke the surface.",
	"A chain carries it up through a hole the width of a coin.",
	"The chain is slick with fresh oil.",
	"We sent up a polished stone. An hour later a clerk sent it back with a bill."],
	["The diver let me borrow her hood. I went under with a lamp.",
	"A row of little windows opened onto a drowned counting room.",
	"At every desk a glass jar with a brass lid.",
	"I took a jar and left my lamp behind. I could still see it from the bank.",
	"The paper inside was dry. It listed payments to people who were never born."],
	["A pale fish has built a nest in my lamp.",
	"The diver says I should leave it there until the eggs have hatched.",
	"We came back with mirrors to light our way.",
	"Reflected in the floor, the desk tops show a map of the old channels.",
	"The owners’ house stands directly over the widest one."],
	["They opened the sluices as we crossed the low bridge.",
	"Vera caught my collar. The jar was gone before I could reach for it.",
	"I thought we had lost everything.",
	"Bess unbuttoned her cuff. Tiny black stitches ran all the way up her arm.",
	"She had sewn the names in, every one."],
	["The water went down and left a white shore.",
	"We found the rib of an animal too large to picture.",
	"There are names on it. Not the owners’ names.",
	"The oldest is a wheel with four spokes. The youngest is a sewing needle.",
	"Bess laid her hand against the needle and heard her mother laugh."],
	["My lamp throws two shadows in this hall.",
	"One holds the lamp. The other raises its hand for quiet.",
	"I turned the wick down and heard a woman counting.",
	"She was teaching a little boy to add.",
	"Vera sat down on the floor. She knew his voice at once."],
	["The bone keeps the sound of whatever touches it.",
	"A hammer rings here long after the blacksmith goes home.",
	"We pressed the pay plate to a polished joint.",
	"From the other side came the clerk’s voice, clear as a bell.",
	"He said he could hide a family in the rounding. And then he laughed."],
	["Someone came after us with a saw.",
	"The blade jammed half a finger into the white wall.",
	"All at once the whole gallery was full of sawing.",
	"Our visitor dropped his tools and fled up the passage.",
	"We wrapped the cut in cloth. The wall quieted when we sang."],
	["An old ward stands on three feet in the lowest vault.",
	"One foot rests in a pool, one in chalk, one in a bed of ash.",
	"The names on the ribs run down to meet it.",
	"When Vera spoke her boy’s name the ash stirred.",
	"Under the ash we found a stair made of black glass."],
	["Every step down shows a different face in the glass.",
	"I saw myself as a girl, one tooth missing.",
	"Then a woman in a coat sewn with the names of the dead.",
	"I asked Bess which face was mine.",
	"She said she knew me by the lamp."],
	["The old builders left a machine that remembers light.",
	"I held up the pay plate and waited for the shadows to settle.",
	"Every mark appeared again on the far wall.",
	"We turned the plate away. The marks remained.",
	"We spent the night copying the names in Bess’s coat."],
	["The machine offered to show me a room where everyone had been paid.",
	"There was bread in the cupboard. Vera’s boy was at the table.",
	"I watched him steal a piece of crust.",
	"Vera took my hand. She had seen the room too.",
	"She asked me to turn the lamp around. We still had work to do."],
	["I put my lamp on the lowest step. In its light the glass went clear.",
	"Above us, through a hundred layers of rock, I saw the beams of the old hall.",
	"The other lamps were there. Nineteen little stars.",
	"We set each one to shine on a different name. I kept the last for the living.",
	"If you can read this, leave a light on when you go. Someone is still on shift."]
]

static func passage(floor_no: int) -> String:
	if floor_no < 6 or floor_no > 120:
		return ""
	return DISPATCHES[floori((floor_no - 6) / 5.0)][(floor_no - 6) % 5]

# A carving plan contains only chamber numbers and cardinal cuts. Every graph
# starts connected. The miner's shortcut is added afterwards, never required.
var _cuts: Dictionary = {}
var _entry: int
var _down: int
var _seal: int
var _cache: int
var _book: int
var _depth: int
var breach := Vector2i.ZERO

func _dungeon(s: State) -> void:
	_depth = s.floor_no
	if _depth % 5 == 0:
		_survey(SURVEYS[floori((_depth-6) / 5.0)])
	else:
		_excavate()
	var dist := _distances(_entry)
	if _down < 0:
		_down = _furthest(dist, [_entry])
	var back := _distances(_down)
	entry_passage = _passage(_entry,back)
	stair_passage = _passage(_down,dist)
	# The shrine stands on the main route, and the supplies reward a detour.
	var middle := floori(int(dist[_down]) / 2.0)
	for id: int in dist:
		if int(dist[id]) == middle and int(dist[id]) + int(back[id]) == int(dist[_down]):
			_seal = id
			break
	var detour := {}
	for id: int in dist:
		detour[id] = int(dist[id]) + int(back[id])
	_cache = _furthest(detour, [_entry, _seal, _down])
	_book = _furthest(_distances(_cache), [_entry,_seal,_down,_cache])
	for id: int in _cuts:
		_chamber(id)
	for id: int in _cuts:
		for link: int in _cuts[id]:
			if id < link:
				_cut(id,link)
	_cave_in(dist,back)
	_populate(dist)

func _passage(id: int, remaining: Dictionary) -> Vector2i:
	# Follow a surveyed connection. A collapsed shortcut is not an approach.
	for neighbor: int in _cuts[id]:
		if remaining[neighbor] < remaining[id]:
			return (_point(neighbor)-_point(id)).sign()
	return Vector2i.ZERO

func _survey(description: String) -> void:
	var paths := description.split("/")
	for path: String in paths:
		for i: int in range(1,path.length()):
			_link(path.unicode_at(i-1)-65, path.unicode_at(i)-65)
	_entry = paths[0].unicode_at(0)-65
	_down = paths[0].unicode_at(paths[0].length()-1)-65

func _link(a: int, b: int) -> void:
	if not _cuts.has(a):
		_cuts[a] = []
	if not _cuts.has(b):
		_cuts[b] = []
	_cuts[a].append(b)
	_cuts[b].append(a)

func _neighbors(id: int) -> Array[int]:
	var out: Array[int] = []
	if id % 5 != 0: out.append(id-1)
	if id % 5 != 4: out.append(id+1)
	if id >= 5: out.append(id-5)
	if id < 15: out.append(id+5)
	return out

func _excavate() -> void:
	_mirror = _rng.randi_range(0,1) == 1
	_turn = _rng.randi_range(0,1) == 1
	var corner := _rng.randi_range(0,2)*5 + _rng.randi_range(0,3)
	# Three sides of the first prospecting loop ensure a possible cave-in.
	_link(corner,corner+1)
	_link(corner+1,corner+6)
	_link(corner+6,corner+5)
	var count := 7 + (_depth - 6) % 5 + _rng.randi_range(0,2)
	var recent := corner + 5
	while _cuts.size() < count:
		var best := -1
		var cut := Vector2i.ZERO
		for id: int in _cuts:
			for adj: int in _neighbors(id):
				if adj in _cuts:
					continue
				var score := _rng.randi_range(1,100)
				var east := absi(adj-id) == 1
				match region:
					1: # Unplanned root runs branch from earlier shafts.
						if _cuts[id].size() == 2: score += 22
					2: # Kiln rails favor service lanes running east to west.
						if east: score += 53
					3: # A long, meandering chain of pump chambers.
						if id == recent: score += 68
					4: # Strips of burial niches off a main transept.
						if not east: score += 64
					5: # Avoid the interior of the broken central mirror.
						if adj < 5 or adj >= 15 or adj % 5 in [0,4]: score += 35
				if score > best:
					best = score
					cut = Vector2i(id,adj)
		_link(cut.x,cut.y)
		recent = cut.y
	_entry = _furthest(_distances(corner), [])
	_down = -1

func _distances(origin: int) -> Dictionary:
	var out := {origin:0}
	var pending: Array[int] = [origin]
	var idx := 0
	while idx < pending.size():
		var id := pending[idx]
		idx += 1
		for adj: int in _cuts[id]:
			if adj not in out:
				out[adj] = int(out[id]) + 1
				pending.append(adj)
	return out

func _furthest(costs: Dictionary, exclude: Array) -> int:
	var chosen := -1
	var best := -1
	for id: int in costs:
		if id not in exclude and costs[id] > best:
			best = costs[id]
			chosen = id
	return chosen

func _point(id: int) -> Vector2i:
	var x := 7 * ((id % 5) - 2)
	var y := 8 * floori(id / 5.0) - 12
	return Vector2i(-x if _mirror else x,-y if _turn else y)

func _chamber(id: int) -> void:
	var center := _point(id)
	var safe := id in [_entry, _cache]
	var size := _rng.randi_range(2,3)
	for dy: int in range(-3,4):
		for dx: int in range(-3,4):
			var p := center + Vector2i(dx,dy)
			var x := absi(dx)
			var y := absi(dy)
			var carve := false
			match region:
				1: carve = dx*dx + dy*dy <= _rng.randi_range(6,10)
				2: carve = x <= 2 and y <= size-1
				3: carve = x + y <= size + 1
				4: carve = x <= size-1 and y <= 3
				5: carve = (x <= 2 and y <= 2) or (x + y <= 3)
			# Leave a dividing rib of uncut stone around every room. Branches
			# cannot touch a neighbor just because of an unusually broad hall.
			if x == 3 or (x == 2 and y == 3):
				continue
			if carve or x + y <= 2:
				_floor(p, safe)
			elif region in [2,3,5]:
				cells[p] = _cell("water" if region == 3 else "hazard",true)
	if id == _entry:
		_prop(center + Vector2i(-1, -1), "lamp")
	elif id == _book:
		_prop(center + Vector2i(1,-1), "lamp")
	elif id == _down:
		_prop(center + Vector2i(-1,-1), "lamp")
	else:
		var rock := center + Vector2i(-1,1)
		_prop(rock, "ore" if id % 4 != 0 else "mushroom", id % 4 != 0)
		if region == 1 or id % 3 == 0:
			_prop(center + Vector2i(1,-1), "herb", false)

func _cut(a: int, b: int, shortcut: bool = false) -> void:
	var p := _point(a)
	var end := _point(b)
	var step := (end - p).sign()
	var wing := Vector2i(-step.y,step.x)
	var width := 0 if shortcut else 1
	while p != end:
		p += step
		for offset: int in range(-width,width+1):
			var q := p + wing*offset
			if q not in cells or cells[q].ground in ["water","hazard"]:
				_floor(q,false,"road")
	if shortcut:
		breach = _point(a) + step * (4 if step.x == 0 else 3)
		_prop(breach,"ore")
		cells[breach].cave_in = true

func _cave_in(dist: Dictionary, back: Dictionary) -> void:
	# Choose the missing cut giving the biggest reduction in travel time.
	var best := -1000
	var bridge := Vector2i.ZERO
	for id: int in _cuts:
		for adj: int in _neighbors(id):
			if adj not in _cuts or adj in _cuts[id] or adj <= id:
				continue
			var score := maxi(absi(int(dist[id])-int(dist[adj])),absi(int(back[id])-int(back[adj])))
			if score > best:
				best = score
				bridge = Vector2i(id,adj)
	_cut(bridge.x,bridge.y,true)

func _populate(dist: Dictionary) -> void:
	start = Vector2(_point(_entry))
	_place("exit", _point(_entry), "Lift to Haven",true)
	_place("stairs", _point(_down), "Raise the cage" if _depth % 5 == 0 else "Next gallery",true)
	_place("shrine",_point(_seal),SHRINES[region])
	_place("treasure",_point(_cache),"Miner’s strongbox")
	_place("ledger",_point(_book),"Nell’s lamp book")
	anchors.back().art = "crate"
	anchors.back().text = passage(_depth)
	# No ambush by the lift or the strongbox. A recognizable, flagged sentinel
	# guards the cage. IDs still derive from cycle, floor and coordinates.
	var desired := 2 + mini(3, floori(_depth / 28.0))
	var eligible: Array[int] = []
	for id: int in dist:
		if id not in [_entry,_cache,_down]:
			eligible.append(id)
	for i: int in range(1,desired):
		var index := floori((i-1) * float(eligible.size()) / (desired-1))
		var p := _point(eligible[index]) + Vector2i(1,0)
		hostiles.append(p)
	var sentry := _point(_down) + Vector2i(0,1)
	hostiles.append(sentry)
	cells[sentry].sentinel = true
